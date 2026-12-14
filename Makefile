.PHONY: install ci check lint lint-dotfiles test dry-run smoke

# Installer scripts: linted at every severity.
INSTALLER_SCRIPTS := install.sh brew.sh node.sh aws2.sh android.sh xcode.sh \
	yarn-merge-driver.sh .macos $(wildcard lib/*.sh)
# Bash dotfiles sourced by the login shell: linted at warning and above.
SHELL_DOTFILES := .bash_profile .aliases .exports $(wildcard .shellrc)

install:
	./install.sh --force

# Full unattended install with headless overrides (used by the scheduled CI job).
ci:
	./install.sh --force --config config/ci.conf

check: lint test dry-run smoke

lint:
	shellcheck -x $(INSTALLER_SCRIPTS)

lint-dotfiles:
	shellcheck -x -s bash -S warning $(SHELL_DOTFILES)

test:
	python3 tests/node-transition.test.py
	python3 tests/deploy.test.py

dry-run:
	./install.sh --dry-run

smoke:
	tests/shell-startup.sh
