# ~/.zshrc: interactive zsh.
#
# Shared bash/zsh setup (PATH, Homebrew, fzf, zoxide, mise, aliases) lives in
# ~/.shellrc. Put machine-local settings and secrets in ~/.extra, never in this
# file: ~/.extra is not in the repo, and it is sourced last so it wins.

[ -r "$HOME/.shellrc" ] && source "$HOME/.shellrc"

# Colored prompt: username@hostname: path (branch) %
setopt PROMPT_SUBST
PROMPT='%F{green}%n@%m%f%F{blue}: %~%f%F{yellow}$(parse_git_branch)%f%F{blue} %# %f'

# EDITOR=vim (set in ~/.exports) would otherwise switch zsh to vi keymaps,
# leaving Ctrl+A/E unbound. Keep emacs line editing on every host.
bindkey -e

[ -r "$HOME/.extra" ] && [ -f "$HOME/.extra" ] && source "$HOME/.extra"
