#!/bin/bash
# Portable installer regression using dummy executables in a disposable HOME.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd -P)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/ncode-install-test.XXXXXXXX")
trap 'rm -rf "$WORK"' EXIT
make_package() {
  local package=$1 label=$2 version=${3:-0.180.0}
  mkdir -p "$package/bin" "$package/codex-path"
  printf '{"version":"%s"}\n' "$version" > "$package/codex-package.json"
  cp "$ROOT/scripts/install-ncode.command" "$package/Install-NCode.command"
  cat > "$package/bin/codex" <<SCRIPT
#!/bin/bash
printf '%s\\n' '$label' >> "\$NCODE_TEST_MARKER"
printf '%s\\n' 'codex-cli $version'
SCRIPT
  chmod +x "$package/bin/codex"
  for name in codex-code-mode-host codex-exec-server codex-responses-api-proxy; do
    printf '#!/bin/bash\nexit 0\n' > "$package/bin/$name"
    chmod +x "$package/bin/$name"
  done
  printf '#!/bin/bash\nexit 0\n' > "$package/codex-path/rg"
  chmod +x "$package/codex-path/rg"
  (cd "$package" && shasum -a 256 bin/codex bin/codex-code-mode-host bin/codex-exec-server bin/codex-responses-api-proxy codex-path/rg > BIN-SHA256SUMS)
}
run_installer() {
  local home=$1 marker=$2
  shift 2
  HOME="$home" NCODE_TEST_MARKER="$marker" bash "$@"
}

# An old Downloads directory must never override the package containing the installer.
home="$WORK/home-self"; old="$home/Downloads/codex-high-sierra-x86_64"; fresh="$home/Downloads/fresh/codex-high-sierra-x86_64"
make_package "$old" old 0.155.1
make_package "$fresh" fresh
run_installer "$home" "$WORK/self.marker" "$fresh/Install-NCode.command" >/dev/null
[[ -f "$old/bin/codex" && -f "$home/Applications/NCode-Codex/bin/codex" && ! -e "$fresh" ]]
[[ $(sort -u "$WORK/self.marker") == fresh ]]

# Explicit source paths always win even when the script is in another valid package.
home="$WORK/home-explicit"; primary="$home/old-script"; explicit="$home/new-binary"
make_package "$primary" primary
make_package "$explicit" explicit
run_installer "$home" "$WORK/explicit.marker" "$primary/Install-NCode.command" "$explicit" >/dev/null
[[ -f "$primary/bin/codex" && ! -e "$explicit" && -f "$home/Applications/NCode-Codex/bin/codex" ]]
[[ $(sort -u "$WORK/explicit.marker") == explicit ]]

# A missing or mismatched manifest fails before execution or modification.
for mode in missing mismatch malformed; do
  home="$WORK/home-$mode"; package="$home/fresh"
  make_package "$package" "$mode"
  case "$mode" in
    missing) rm "$package/BIN-SHA256SUMS" ;;
    mismatch) printf '# corrupted\n' >> "$package/bin/codex" ;;
    malformed) sed -e 's@bin/codex$@../../outside@' "$package/BIN-SHA256SUMS" > "$package/BIN-SHA256SUMS.new"; mv "$package/BIN-SHA256SUMS.new" "$package/BIN-SHA256SUMS" ;;
  esac
  if run_installer "$home" "$WORK/$mode.marker" "$package/Install-NCode.command" >"$WORK/$mode.log" 2>&1; then
    echo "Expected $mode integrity failure" >&2; exit 1
  fi
  [[ ! -e "$WORK/$mode.marker" && -f "$package/bin/codex" && ! -e "$home/Applications/NCode-Codex" ]]
done

# A coherent but incorrect CLI version is still rejected before moving files.
home="$WORK/home-version"; package="$home/fresh"
make_package "$package" wrong 0.155.1
if run_installer "$home" "$WORK/version.marker" "$package/Install-NCode.command" >"$WORK/version.log" 2>&1; then
  echo 'Expected version failure' >&2; exit 1
fi
grep -q 'Не та версия' "$WORK/version.log"
[[ -f "$package/bin/codex" && ! -e "$home/Applications/NCode-Codex" ]]

echo 'PASS installer: self-directory, explicit override, missing/mixed/malformed integrity, wrong version'
