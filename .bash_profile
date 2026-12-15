# ~/.bash_profile: login bash.
#
# Shared bash/zsh setup (PATH, Homebrew, fzf, zoxide, mise, aliases) lives in
# ~/.shellrc. Put machine-local settings and secrets in ~/.extra, never in this
# file: ~/.extra is not in the repo, and it is sourced last so it wins.
#
# Non-interactive login shells (`bash -lc`, `ssh host cmd`) still get PATH and
# mise, so everything here must stay silent on stdout.

# Silence macOS's "default shell is now zsh" notice.
export BASH_SILENCE_DEPRECATION_WARNING=1

# shellcheck source=.shellrc
[ -r "$HOME/.shellrc" ] && . "$HOME/.shellrc"

case $- in
*i*)
  # Colored prompt: username@hostname: path (branch) $
  PS1='\[\033[01;32m\]\u@\h\[\033[01;34m\]: \w\[\033[01;33m\]$(parse_git_branch)\[\033[01;34m\] \$\[\033[00m\] '

  if [ -f "$HOME/.git-completion.bash" ]; then
    # shellcheck source=.git-completion.bash
    . "$HOME/.git-completion.bash"
    __git_complete gc _git_checkout
  fi
  ;;
esac

# shellcheck source=/dev/null
[ -r "$HOME/.extra" ] && [ -f "$HOME/.extra" ] && . "$HOME/.extra"
