#!/usr/bin/env bash
# Deploy the dotfiles named in config/deploy.list into a home directory.
# Requires lib/utils.sh for logging.

# sync_dotfiles <repo_dir> <home_dir>
sync_dotfiles() {
  local repo="$1" home="$2"
  local list="$repo/config/deploy.list"
  local src dest optional

  if [[ ! -f "$list" ]]; then
    log_error "Deploy allowlist not found: $list"
    return 1
  fi

  log_info "Deploying dotfiles from $list into $home"
  while read -r src dest || [[ -n "$src" ]]; do
    [[ -z "$src" || "$src" == \#* ]] && continue

    optional=false
    if [[ "$src" == \?* ]]; then
      optional=true
      src="${src#\?}"
    fi
    dest="${dest:-$src}"

    if [[ ! -e "$repo/$src" ]]; then
      if [[ "$optional" == true ]]; then
        log_info "Skipping $src (optional, not in repo)"
        continue
      fi
      log_error "Deploy allowlist entry is missing from the repo: $src"
      return 1
    fi

    mkdir -p "$(dirname "$home/$dest")"
    rsync -avh --no-perms --exclude ".DS_Store" "$repo/$src" "$home/$dest" || return 1
  done < "$list"

  # Symlinked rather than copied so edits stay in sync with the repo.
  mkdir -p "$home/.claude"
  ln -sf "$repo/.claude/CLAUDE.md" "$home/.claude/CLAUDE.md"
}
