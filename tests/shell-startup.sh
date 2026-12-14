#!/usr/bin/env bash
# Smoke test: deploy the dotfiles into a throwaway HOME, start a bash login
# shell, and require that it prints exactly "ok" with nothing on stderr.
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT

# shellcheck source=lib/utils.sh
source "$repo/lib/utils.sh"
# shellcheck source=lib/deploy.sh
source "$repo/lib/deploy.sh"
sync_dotfiles "$repo" "$home" >/dev/null

# Keep the caller's PATH minus anything under their real HOME (mise shims,
# ~/.local/bin), which would read config outside the throwaway HOME.
path=""
IFS=: read -r -a entries <<<"$PATH"
for entry in "${entries[@]}"; do
  [[ "$entry" == "$HOME"/* ]] || path="${path:+$path:}$entry"
done

stdout="$home/.smoke.out"
stderr="$home/.smoke.err"
status=0
# Start from / so tools that search parent directories for config (mise)
# never see the checkout's ancestors.
cd /
env -i HOME="$home" PATH="$path" USER="${USER:-$(id -un)}" TERM=dumb \
  bash -lc 'cd /tmp && echo ok' >"$stdout" 2>"$stderr" || status=$?

if [[ "$status" -ne 0 || "$(cat "$stdout")" != "ok" || -s "$stderr" ]]; then
  echo "FAIL: bash -lc 'cd /tmp && echo ok' (exit $status)" >&2
  echo "--- stdout ---" >&2
  cat "$stdout" >&2
  echo "--- stderr ---" >&2
  cat "$stderr" >&2
  exit 1
fi
echo "PASS: bash login shell printed ok with an empty stderr"
