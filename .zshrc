# ~/.zshrc: interactive zsh.
#
# Shared bash/zsh setup (PATH, Homebrew, fzf, zoxide, mise, aliases) lives in
# ~/.shellrc. Put machine-local settings and secrets in ~/.extra, never in this
# file: ~/.extra is not in the repo, and it is sourced last so it wins.

[ -r "$HOME/.shellrc" ] && source "$HOME/.shellrc"

# Colored prompt: username@hostname: path (branch) %
setopt PROMPT_SUBST
PROMPT='%F{green}%n@%m%f%F{blue}: %~%f%F{yellow}$(parse_git_branch)%f%F{blue} %# %f'

# EDITOR=vim (set in ~/.exports) makes zsh start in vi keymaps, where Ctrl+A/E
# are unbound and self-insert. Bind them in both vi keymaps.
bindkey -M viins '^A' vi-beginning-of-line
bindkey -M viins '^E' vi-end-of-line
bindkey -M vicmd '^A' vi-beginning-of-line
bindkey -M vicmd '^E' vi-end-of-line

[ -r "$HOME/.extra" ] && [ -f "$HOME/.extra" ] && source "$HOME/.extra"
