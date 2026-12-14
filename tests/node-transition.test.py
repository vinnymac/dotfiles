import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent


class NodeTransitionTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.home = Path(self.tmp.name)
        self.bin = self.home / 'bin'
        self.bin.mkdir()
        self.env = {**os.environ, 'HOME': str(self.home), 'PATH': f'{self.bin}:/usr/bin:/bin', 'TEST_LOG': str(self.home / 'calls')}
        self.make_executable(self.bin / 'mise', '#!/bin/sh\nprintf "mise %s\\n" "$*" >> "$TEST_LOG"\n')

    def make_executable(self, path, content):
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content)
        path.chmod(0o755)

    def run_exports(self, shell):
        return subprocess.check_output([shell, '-c', f'. "{ROOT}/.exports"; node'], env=self.env, text=True).strip()

    def test_mise_shims_on_path_for_both_shells(self):
        self.make_executable(self.home / '.local/share/mise/shims/node', '#!/bin/sh\necho mise-project\n')
        for shell in ('bash', 'zsh'):
            with self.subTest(shell=shell):
                self.assertEqual(self.run_exports(shell), 'mise-project')

    def test_exports_do_not_reference_volta(self):
        self.assertNotIn('volta', (ROOT / '.exports').read_text().lower())

    def test_bootstrap_installs_node_tools_via_mise(self):
        subprocess.run(['bash', str(ROOT / 'node.sh')], env=self.env, check=True)
        calls = (self.home / 'calls').read_text().splitlines()
        self.assertIn('mise use --global node@24 pnpm@11 yarn@4', calls)

    def test_tracked_config_pins_node_pnpm_yarn(self):
        config = (ROOT / 'config/mise/config.toml').read_text()
        for pin in ('node = "24"', 'pnpm = "11"', 'yarn = "4"'):
            self.assertIn(pin, config)


if __name__ == '__main__':
    unittest.main()
