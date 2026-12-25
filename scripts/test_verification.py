"""Offline failure controls for the fixture and interoperability checks."""
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unittest

from compare_gs1_reference import check_counts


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
            for flags in ([], ['-O']):
                for label, text in [('intact', fixture), ('empty', ''), ('missing', fixture.replace('urn:epc:tag:', '', 1)), ('negative', changed)]:
                    with self.subTest(flags=flags, label=label):
                        (Path(work) / 'tds_vectors_test.mbt').write_text(text, encoding='utf-8')
                        result = subprocess.run([sys.executable, *flags, script, '--check'], capture_output=True)
                        self.assertEqual(result.returncode, 0 if label == 'intact' else 1, result.stderr)
                        if label != 'intact':
                            self.assertIn(b'ValueError', result.stderr)

    def test_bad_reference_counts(self):
        result = dict(total=1008, encodePass=960, decodePass=888, unexpectedDifferences=0, results=[{}] * 1008)
        check_counts(result)
        for key in result:
            with self.subTest(key=key), self.assertRaises(ValueError):
                check_counts({**result, key: [] if key == 'results' else -1})


if __name__ == '__main__':
    unittest.main()
