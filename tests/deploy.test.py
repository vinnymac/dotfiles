import os
from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parent.parent

SYNC = 'source "$1/lib/utils.sh"; source "$1/lib/deploy.sh"; sync_dotfiles "$2" "$3"'


def sync(repo, home):
    return subprocess.run(
        ['bash', '-c', f'set -euo pipefail; {SYNC}', '_', str(ROOT), str(repo), str(home)],
        capture_output=True, text=True,
    )


def deployed(home):
    return {str(p.relative_to(home)) for p in Path(home).rglob('*') if p.is_file() or p.is_symlink()}


class RepoDeployTest(unittest.TestCase):
    """Deploys the real repo into a throwaway HOME."""

    @classmethod
    def setUpClass(cls):
        cls.tmp = tempfile.TemporaryDirectory()
        cls.home = Path(cls.tmp.name)
        result = sync(ROOT, cls.home)
        if result.returncode != 0:
            raise AssertionError(result.stdout + result.stderr)
        cls.files = deployed(cls.home)

    @classmethod
    def tearDownClass(cls):
        cls.tmp.cleanup()

    def test_deploys_shell_editor_and_git_config(self):
        for path in ('.bash_profile', '.zshrc', '.aliases', '.exports', '.tmux.conf', '.vimrc',
                     '.vim/colors/solarized.vim', '.gitconfig', '.gitignore_global', '.editorconfig',
                     '.config/git/attributes', '.git-completion.bash'):
            with self.subTest(path=path):
                self.assertIn(path, self.files)

    def test_repo_only_files_do_not_leak(self):
        leaked = {f for f in self.files if f.split('/')[0] in {
            'iTerm2_Default.json', 'yarn-merge-driver.sh', 'install.sh', 'brew.sh', 'node.sh',
            'README.md', 'LICENSE.md', 'Makefile', '.gitignore', '.macos', '.tool-versions',
            'lib', 'config', 'tests', '.github', '.pi', '.aws', '.atom', '.code', '.git',
        }}
        self.assertEqual(leaked, set())

    def test_every_deployed_file_is_tracked_in_git(self):
        tracked = set(subprocess.check_output(['git', 'ls-files'], cwd=ROOT, text=True).splitlines())
        tracked.add('.config/git/yarn-merge-driver.sh')  # deployed from yarn-merge-driver.sh
        self.assertEqual(self.files - tracked, set())

    def test_yarn_merge_driver_lands_where_gitconfig_expects_it(self):
        driver = self.home / '.config/git/yarn-merge-driver.sh'
        self.assertIn('driver = ~/.config/git/yarn-merge-driver.sh', (ROOT / '.gitconfig').read_text())
        self.assertTrue(os.access(driver, os.X_OK))

    def test_claude_md_is_a_symlink_into_the_repo(self):
        link = self.home / '.claude/CLAUDE.md'
        self.assertTrue(link.is_symlink())
        self.assertEqual(link.resolve(), (ROOT / '.claude/CLAUDE.md').resolve())


class AllowlistRulesTest(unittest.TestCase):
    """Exercises the deploy.list format against a fake repo."""

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.repo = Path(tmp.name) / 'repo'
        self.home = Path(tmp.name) / 'home'
        self.home.mkdir()
        for path in ('.claude/CLAUDE.md', '.rc', '.config/tool/a', 'script.sh', 'secret'):
            (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
            (self.repo / path).write_text(path)

    def write_list(self, *lines):
        (self.repo / 'config').mkdir(exist_ok=True)
        (self.repo / 'config/deploy.list').write_text('# comment\n\n' + '\n'.join(lines) + '\n')

    def test_directory_entries_pick_up_new_files(self):
        self.write_list('.config/')
        (self.repo / '.config/new/file').parent.mkdir(parents=True)
        (self.repo / '.config/new/file').write_text('new')
        self.assertEqual(sync(self.repo, self.home).returncode, 0)
        self.assertEqual(deployed(self.home), {'.config/tool/a', '.config/new/file', '.claude/CLAUDE.md'})

    def test_destination_column_renames(self):
        self.write_list('script.sh .local/bin/script')
        self.assertEqual(sync(self.repo, self.home).returncode, 0)
        self.assertEqual(deployed(self.home), {'.local/bin/script', '.claude/CLAUDE.md'})

    def test_missing_required_entry_fails(self):
        self.write_list('.rc', '.missing')
        result = sync(self.repo, self.home)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('.missing', result.stdout + result.stderr)

    def test_missing_optional_entry_is_skipped(self):
        self.write_list('?.missing', '.rc')
        self.assertEqual(sync(self.repo, self.home).returncode, 0)
        self.assertEqual(deployed(self.home), {'.rc', '.claude/CLAUDE.md'})

    def test_rerun_is_idempotent(self):
        self.write_list('.rc', '.config/')
        self.assertEqual(sync(self.repo, self.home).returncode, 0)
        first = deployed(self.home)
        self.assertEqual(sync(self.repo, self.home).returncode, 0)
        self.assertEqual(deployed(self.home), first)


if __name__ == '__main__':
    unittest.main()
