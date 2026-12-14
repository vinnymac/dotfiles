#!/usr/bin/env bash
# Shell configuration management

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/utils.sh"

# Set up shell configuration. The rc files themselves come from the dotfiles
# sync (sync_dotfiles in lib/deploy.sh), so this only confirms they are in place.
setup_shell() {
  local shell="$1"
  local rc_file

  case "$shell" in
    bash)
      rc_file=".bash_profile"
      ;;
    zsh)
      rc_file=".zshrc"
      ;;
    *)
      log_error "Unsupported shell: $shell"
      return 1
      ;;
  esac

  log_info "Setting up $shell configuration..."
  if [[ -f "$HOME/$rc_file" && -f "$HOME/.shellrc" ]]; then
    log_success "$shell configuration found ($HOME/$rc_file, $HOME/.shellrc)"
  else
    log_warning "$HOME/$rc_file or $HOME/.shellrc is missing; sync the dotfiles to install them"
  fi

  # Optionally change default shell
  if ask_yes_no "Set $shell as default shell?" "y"; then
    change_default_shell "$shell"
  fi
}

change_default_shell() {
  local shell="$1"
  local shell_path=""
  : "${PLATFORM:?PLATFORM is exported by install.sh}"

  # Find shell path
  if [[ "$PLATFORM" == "darwin" ]] && command_exists brew; then
    shell_path="$(brew --prefix)/bin/$shell"
  else
    shell_path="$(command -v "$shell")"
  fi

  if [[ -z "$shell_path" ]]; then
    log_error "Could not find $shell"
    return 1
  fi

  # Verify shell exists
  if [[ ! -x "$shell_path" ]]; then
    log_error "Shell not executable: $shell_path"
    return 1
  fi

  # Add to /etc/shells if not present
  if ! grep -q "^$shell_path$" /etc/shells 2>/dev/null; then
    log_info "Adding $shell_path to /etc/shells..."
    echo "$shell_path" | sudo tee -a /etc/shells >/dev/null
  fi

  # Change shell
  log_info "Changing default shell to $shell..."
  chsh -s "$shell_path"

  log_success "Default shell changed to $shell"
  log_warning "You may need to log out and back in for the change to take effect"
}
