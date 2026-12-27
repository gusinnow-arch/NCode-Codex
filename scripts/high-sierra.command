#!/bin/bash
# Finder launcher for the Intel package. Keep the project separate from the app.
set -eu
root="$(cd "$(dirname "$0")" && pwd -P)"
if [ "$#" -gt 0 ]; then
  project="$1"
else
  project="$(osascript -e 'POSIX path of (choose folder with prompt "NCode Codex — Выбери папку проекта")')" || exit 0
fi
[ -n "$project" ] || exit 0
cd -- "$project"
export PATH="$root/codex-path:$PATH"
exec "$root/bin/codex"
