#!/bin/bash
# Test the packaged CLI through the actual managed daemon entry point; no
# credentials, persisted user settings, or model requests enter this smoke test.
set -euo pipefail
[ "$#" -eq 1 ] || { echo "usage: $0 PACKAGE_DIR" >&2; exit 2; }
package=$(cd "$1" && pwd -P)
[ -x "$package/bin/codex" ] && [ -f "$package/codex-package.json" ]
umask 077
# Keep the Unix domain socket within the platform's address-length limit.
smoke=$(mktemp -d /tmp/ncode-daemon.XXXXXXXX)
mkdir -p "$smoke/home" "$smoke/codex" "$smoke/tmp"
# Exercise the release-only built-in analytics path that previously prevented
# the managed app server from reaching its socket initialization.
cat > "$smoke/codex/config.toml" <<'TOML'
cli_auth_credentials_store = "file"
check_for_update_on_startup = false
analytics.enabled = true
otel.metrics_exporter = "statsig"
TOML
run_cli() {
  (cd "$smoke" && env -i HOME="$smoke/home" CODEX_HOME="$smoke/codex" \
    TMPDIR="$smoke/tmp" PATH="$package/codex-path:/usr/bin:/bin:/usr/sbin:/sbin" \
    "$package/bin/codex" "$@")
}
cleanup() {
  status=$?
  trap - EXIT
  if [ "$status" -ne 0 ]; then
    for log in "$smoke/codex/app-server-daemon/"*.stderr.log; do
      [ ! -f "$log" ] || tail -n 40 "$log" >&2 || true
    done
  fi
  if ! run_cli app-server daemon stop >/dev/null; then
    echo "unable to stop isolated app-server; retained smoke directory: $smoke" >&2
    [ "$status" -ne 0 ] || status=1
    exit "$status"
  fi
  rm -rf "$smoke"
  exit "$status"
}
trap cleanup EXIT
# Explicitly copy and pin a complete package, as a user would to repair a stale
# daemon. Do not select the stock upstream installer.
run_cli app-server daemon update --from-cli --yes > "$smoke/pin.json"
run_cli app-server daemon start > "$smoke/start.json"
run_cli app-server daemon version > "$smoke/version.json"
python3 - "$smoke" "$package" <<'PYTHON'
import json
import os
import pathlib
import sys
smoke, package = map(pathlib.Path, sys.argv[1:])
pin = json.loads((smoke / "pin.json").read_text())
started = json.loads((smoke / "start.json").read_text())
version = json.loads((smoke / "version.json").read_text())
assert pin["status"] == "updated" and pin["installedVersion"] == "0.180.0", pin
assert started["status"] == "started", started
assert version["status"] == "running" and version["appServerVersion"] == "0.180.0", version
assert pathlib.Path(version["socketPath"]).is_socket(), version
assert not (smoke / "codex/packages/app-server-daemon/auto-update-version").exists()
managed = pathlib.Path(version["managedCodexPath"])
assert os.path.commonpath([managed.resolve(), smoke.resolve()]) == str(smoke.resolve())
# The exact pinned binary, not a stale same-version or downloaded one.
import hashlib
def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as binary:
        for chunk in iter(lambda: binary.read(1 << 20), b""):
            result.update(chunk)
    return result.digest()
assert digest(managed) == digest(package / "bin/codex")
print("PASS: fixed package pinned, managed daemon socket ready, version and binary verified")
PYTHON
# Production updates must be refused without weakening managed update policy.
if run_cli app-server daemon update > "$smoke/update.log" 2>&1; then
  echo "unexpectedly permitted an upstream daemon update" >&2
  exit 1
fi
grep -Fq "install a compatible release manually" "$smoke/update.log"
echo "PASS: upstream daemon update refused on High Sierra build"
