# vinnymac dotfiles

Modern, cross-platform dotfiles with interactive installation.

## Quick Start

```bash
git clone https://github.com/vinnymac/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --interactive
```

## Features

- Interactive installation with component selection
- Cross-platform support (macOS and Linux)
- Shell choice between bash and zsh
- Modular component installation
- Safe file backups before modifications
- Modern CLI tools (fzf, bat, eza, zoxide)
- Comprehensive error logging
- Dry-run mode to preview changes

## Installation Modes

### Interactive Mode (Recommended)

```bash
./install.sh --interactive
```

Prompts you to select:
- Shell preference (bash or zsh)
- Components to install (dev tools, applications, Node.js, etc.)
- Package categories (CTF tools, LLM apps, etc.)
- Platform-specific options (macOS settings, Xcode, Android tools)

### Other Modes

```bash
./install.sh --force          # Automated installation with defaults
./install.sh --dry-run         # Preview without making changes
./install.sh --config FILE     # Use custom configuration
./install.sh --help            # Show all options
```

## Customization

Create a custom configuration:

```bash
cp config/default.conf config/user.conf
# Edit config/user.conf to customize preferences
./install.sh
```

`install.sh` always loads `config/default.conf` first, then one override
file: `--config FILE` if given, otherwise `config/user.conf` if it exists. An
override file only needs the settings it changes. `config/user.conf` is
gitignored.

### Machine-local and secret settings

None of these files are in the repo, and each one is loaded last, so it can
override the shared settings.

| File | For |
| --- | --- |
| `~/.extra` | Shell setup for one machine (extra `PATH` entries, completions, wrappers). Sourced by bash and zsh. |
| `~/.config/mise/conf.d/secrets.toml` | Secrets and machine env vars, age-encrypted, loaded by `mise activate`. Add one with `mise set --file ~/.config/mise/conf.d/secrets.toml --age-encrypt --prompt NAME`. Back up `~/.config/mise/age.txt`: without it the values can't be decrypted. |
| `~/.gitconfig.local` | Git settings for one machine (credential helpers, `includeIf` rules, tokens). Use `chmod 600` if it holds a token. |

## What Gets Installed

### Core Components

- Package Manager: Homebrew (macOS), apt/dnf/pacman (Linux)
- Development Tools: git, vim, python, ansible
- Modern CLI Tools: fzf, bat, eza, fd, zoxide
- Git Tools: git-lfs, gh, git-delta

### Optional Components

- GUI Applications: Firefox, VSCodium, Zed, Bitwarden, Slack
- Node.js Tools: mise, Node 24, pnpm 11, Yarn 4
- AWS CLI
- CTF/Security Tools: nmap, john, hydra, aircrack-ng
- LLM Applications: Claude Code, Codex, Gemini CLI

### Language runtimes (mise)

[mise](https://mise.jdx.dev) manages every language runtime. It replaces Volta
and asdf.

Global Node tools come from `config/mise/config.toml` (Node 24, pnpm 11, Yarn 4,
bun). `install.sh` copies it to `~/.config/mise/config.toml` only when
that file does not exist, so machine-specific tools are never overwritten.

Other runtimes are not pinned globally. Install them on demand, globally or per
project. mise reads existing `.tool-versions` files, so asdf projects keep
working:

```bash
mise use --global ruby@3   # or erlang, elixir, terraform, packer, ...
mise use terraform@1.9     # writes mise.toml in the current project
```

### macOS-Specific

- Xcode and Command Line Tools
- Android Studio and SDK
- macOS system settings (.macos script)
- Quick Look plugins

## Configuration Files

**Main Configuration:**
- `config/default.conf` - Default settings
- `config/user.conf` - Personal overrides (gitignored)
- `config/packages.conf` - Package definitions

**Shell Configuration:**
- `.bash_profile` - Bash configuration
- `.zshrc` - Zsh configuration (created if selected)
- `.aliases` - Custom aliases and functions
- `.exports` - Environment variables
- `~/.extra` - Machine-local shell settings (not in the repo)

## What Gets Deployed

`install.sh` copies only the paths listed in
[`config/deploy.list`](config/deploy.list) into your home directory. Everything
else (installer scripts, `lib/`, `config/`, tests, CI, `iTerm2_Default.json`)
stays in the repo.

| Repo path | Deployed to |
| --- | --- |
| `.bash_profile`, `.zshrc`, `.aliases`, `.exports`, `.shellrc` | `~/` |
| `.vimrc`, `.vim/`, `.tmux.conf`, `.editorconfig` | `~/` |
| `.gitconfig`, `.gitignore_global`, `.git-completion.bash` | `~/` |
| `.config/` (whole tree) | `~/.config/` |
| `.claude/CLAUDE.md` | `~/.claude/CLAUDE.md` (symlink to the repo) |

Directory entries deploy their whole tree. A new file under `.config/` deploys
automatically. A new top-level dotfile needs a line in `config/deploy.list`.
A listed path missing from the repo fails the sync, unless the line starts
with `?`.

Sync copies files over existing ones but never deletes files from your home
directory.

`iTerm2_Default.json` is an iTerm2 profile. Import it by hand from iTerm2's
Profiles settings.

## Development

```bash
make check   # lint + test + dry-run + smoke
make lint    # ShellCheck the installer scripts
make test    # Python unit tests
make smoke   # deploy into a temp HOME and start a bash login shell
```

CI runs these on Ubuntu and macOS for every pull request and push to master.
A full unattended install (`make ci`) runs biweekly and on manual dispatch.

## Platform Support

**macOS:**
- Intel and Apple Silicon
- Homebrew package manager
- System settings configuration

**Linux:**
- Ubuntu/Debian (apt)
- Fedora/RHEL (dnf/yum)
- Arch Linux (pacman)

Note: Some GUI applications may not be available on all Linux distributions.

**Windows 11:** WSL2 plus a winget bootstrap (draft, untested); see [docs/windows.md](docs/windows.md).

## Troubleshooting

**Installation Logs:**

Check `/tmp/dotfiles-install-*.log` if something goes wrong.

**Common Issues:**

Shell not changing:
- Log out and back in after changing shells
- Verify shell is in `/etc/shells`

Permissions errors:
- Don't run as root
- Script will request sudo when needed

Package installation failures:
- Individual failures won't stop installation
- Check error summary at end
- Review log file for details

## What's New in v2.0

- Interactive mode for component selection
- Improved Linux support with multiple distro detection
- Shell choice (bash or zsh)
- Dry-run mode
- Comprehensive error logging
- Configuration file system
- Modular architecture with reusable libraries
- Modern bash best practices (set -euo pipefail)
- Fixed critical bugs (brew detection, shell forcing)

## License

MIT License - see [LICENSE.md](LICENSE.md)
