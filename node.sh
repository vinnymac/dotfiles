#!/usr/bin/env bash
set -euo pipefail

mise use --global node@24 pnpm@11 yarn@4
mise reshim
mise exec -- node --version
mise exec -- pnpm --version
mise exec -- yarn --version
