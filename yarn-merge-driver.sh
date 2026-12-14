#!/usr/bin/env bash
# Git merge driver for yarn.lock, wired up in .gitconfig as
# `driver = ~/.config/git/yarn-merge-driver.sh %O %A %B`.
# Args: $1 ancestor, $2 current (result is written here), $3 other.

if ! git merge-file "$2" "$1" "$3"; then
  echo "Git merge conflict couldn't be automatically resolved."
  exit 1
fi

echo "Git conflict resolved, running yarn install."
if ! yarn install; then
  echo "Yarn install failed after conflict resolution."
  exit 1
fi
echo "Yarn merge successful."
