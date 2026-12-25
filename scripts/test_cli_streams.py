"""Run after moon build --target all, on the Linux CI runner."""
from pathlib import Path
import subprocess
import unittest


class CliStreams(unittest.TestCase):
    def test_error_text_is_complete_utf8_and_never_payload(self):
        for target in ('js', 'native', 'wasm', 'wasm-gc'):
            ext = {'js': 'js', 'native': 'exe'}.get(target, 'wasm')
            binary = str(Path('_build') / target / 'debug/build/cmd/main' / ('main.' + ext))
            argv = {'js': ['node', binary], 'native': [binary]}.get(target, ['moonrun', binary, '--'])
            help_run = subprocess.run([*argv, '--help'], capture_output=True, check=True, timeout=30)
            self.assertEqual(help_run.stderr, b'')
            self.assertIn(b'Usage:\n', help_run.stdout)
            for name in ('测试🐈', 'x' * 116000):
                with self.subTest(target=target, length=len(name)):
                    run = subprocess.run([*argv, name, 'input'], capture_output=True, timeout=30)
                    self.assertEqual(run.returncode, 1)
                    self.assertEqual(run.stdout, b'')
                    expected = ('error: unknown command: ' + name + '\n').encode('utf-8')
                    self.assertEqual(run.stderr, help_run.stdout + expected)


if __name__ == '__main__':
    unittest.main()
