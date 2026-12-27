#!/bin/bash
# Double-click this file on macOS to build the local .app and open it.
set -euo pipefail
cd "$(dirname "$0")"
if ! xcode-select -p >/dev/null 2>&1; then
  printf '%s\n' 'Нужны Apple Command Line Tools. Выполни в Терминале: xcode-select --install'
  exit 2
fi
bash scripts/build.sh
/usr/bin/open "${BUILD_DIR:-$PWD/build}/NCode.app"
