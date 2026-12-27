"""Offline failure controls for the fixture and interoperability checks."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

from compare_gs1_reference import check_counts, check_rows


class VerificationTest(unittest.TestCase):
    def test_missing_or_changed_data_fails_even_in_optimized_mode(self):
        scripts = Path(__file__).resolve().parent
        fixture = (scripts.parent / 'tds_vectors_test.mbt').read_text(encoding='utf-8')
        with tempfile.TemporaryDirectory() as work:
            folder = Path(work) / 'scripts'
            folder.mkdir()
            script = shutil.copy(scripts / 'generate_tds_vectors.py', folder)
            binary = re.search(r'"[01]{96}"', fixture).group()
            changed = fixture.replace(binary, '"' + '1' * 96 + '"', 1)
            variants = {
                'intact': fixture,
                'empty': '',
                'missing': fixture.replace('urn:epc:tag:', '', 1),
                'negative': changed,
                'commented': fixture.replace('("urn:epc:tag:', '// ("urn:epc:tag:', 1),
                'assertion': fixture.replace('assert_eq(value.encode_hex().unwrap(), expected)', '', 1),
                'missing byte order check': fixture.replace('assert_eq(bytes, expected_bytes)', '', 1),
                'missing bit order check': fixture.replace('assert_eq(bits, expected_bits)', '', 1),
                'dependent oracle': fixture.replace('tds_expected_binary(expected)',
                                                    'tds_expected_binary(value.encode_hex().unwrap())', 1),
                'swapped nibbles': fixture.replace('16 * nibbles[2 * i] + nibbles[2 * i + 1]',
                                                   '16 * nibbles[2 * i + 1] + nibbles[2 * i]', 1),
                'reversed bit order': fixture.replace('[8, 4, 2, 1]', '[1, 2, 4, 8]', 1),
                'wrong decoder': fixture.replace('decode_sgtin96', 'decode_sscc96', 1),
            }
            for flags in ([], ['-O']):
                for label, text in variants.items():
                    with self.subTest(flags=flags, label=label):
                        (Path(work) / 'tds_vectors_test.mbt').write_text(text, encoding='utf-8')
                        result = subprocess.run([sys.executable, *flags, script, '--check'], capture_output=True)
                        self.assertEqual(result.returncode, 0 if label == 'intact' else 1, result.stderr)
                        if label != 'intact':
                            self.assertIn(b'ValueError', result.stderr)

    def test_reference_rows_are_bound_to_inputs_and_counts(self):
        inputs = [dict(uri='first', hex='aa'), dict(uri='second', hex='bb')]
        rows = [dict(v, encoded=v['hex'].upper(), decoded=v['uri'],
                     encodeMatch=True, decodeMatch=True) for v in inputs]
        result = dict(results=rows, encodePass=2, decodePass=2)
        check_rows(inputs, result)
        for bad in [[], rows[:1], rows[::-1], [rows[0]] * 2, [{}, {}],
                    [rows[0], dict(rows[1], encoded='aa')],
                    [rows[0], dict(rows[1], decoded='first', decodeMatch=False)]]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                check_rows(inputs, dict(result, results=bad))

    def test_bad_reference_counts(self):
        result = dict(total=1008, encodePass=960, decodePass=888, unexpectedDifferences=0, results=[{}] * 1008)
        check_counts(result)
        for key in result:
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_counts({**result, key: [] if key == 'results' else -1})


if __name__ == '__main__':
    unittest.main()
