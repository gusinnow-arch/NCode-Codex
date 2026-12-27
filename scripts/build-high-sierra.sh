#!/usr/bin/env bash
# Build on an Intel Mac with the pinned Rust toolchain. Never modify a user's installation.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
[[ $(uname -s) = Darwin && $(uname -m) = x86_64 ]] || { echo 'Intel macOS runner required' >&2; exit 1; }
TARGET=x86_64-apple-darwin
export MACOSX_DEPLOYMENT_TARGET=10.13
if [[ -n ${RUSTFLAGS+x} || -n ${CARGO_ENCODED_RUSTFLAGS+x} ]]; then echo 'Unset global rustflags for target-specific bounds.' >&2; exit 2; fi

OUT=${1:-$ROOT/dist/high-sierra}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd -P)
[[ ! -e $OUT/codex-high-sierra-x86_64.tar.gz ]] || { echo 'Output already exists; choose a fresh directory.' >&2; exit 2; }
WORK=$(mktemp -d "${TMPDIR:-/tmp}/ncode-0180.XXXXXXXX")
trap 'rm -rf "$WORK"' EXIT
# Build the real 10.13 ABI compatibility objects before linking. No binary patching.
# Cargo splits target-specific RUSTFLAGS on spaces; refuse an ambiguous temp path.
case "$WORK" in *[[:space:]]*) echo 'Temporary path must not contain whitespace' >&2; exit 2;; esac
bash "$ROOT/scripts/test-install-ncode.sh"
python3 "$ROOT/scripts/high-sierra-runtime/test-macho.py"
bash "$ROOT/scripts/high-sierra-runtime/build-objects.sh" "$WORK"
export CARGO_TARGET_X86_64_APPLE_DARWIN_RUSTFLAGS="--cfg codex_high_sierra --check-cfg=cfg(codex_high_sierra) -C link-arg=-mmacosx-version-min=10.13 -C link-arg=$WORK/ncode-stack-probe.o -C link-arg=$WORK/ncode-aligned-alloc.o"

PKG=$WORK/codex-high-sierra-x86_64
mkdir -p "$PKG/bin" "$PKG/codex-path" "$PKG/codex-resources"
cd "$ROOT/codex-rs"
version=$(awk -F'"' '/^version = /{print $2; exit}' Cargo.toml)
[[ "$version" = 0.180.0 ]] || { echo "Unexpected engine $version" >&2; exit 2; }
# Use the upstream verified V8 source/archive pins supplied by the CI workflow.
python3 "$ROOT/scripts/check-model-catalog.py" --catalog models-manager/models.json
cargo build --locked --release --target "$TARGET" -p codex-cli -p codex-code-mode-host -p codex-exec-server-cli -p codex-responses-api-proxy --bin codex --bin codex-code-mode-host --bin codex-exec-server --bin codex-responses-api-proxy
for bin in codex codex-code-mode-host codex-exec-server codex-responses-api-proxy; do
  install -m 755 "target/$TARGET/release/$bin" "$PKG/bin/$bin"
done
cargo install --locked --version 14.1.1 --root "$WORK/rg" --target "$TARGET" ripgrep
install -m 755 "$WORK/rg/bin/rg" "$PKG/codex-path/rg"
shopt -s nullglob
binaries=("$PKG"/bin/* "$PKG"/codex-path/rg)
# Bind the installer to the exact verified binaries in this package.
(cd "$PKG" && /usr/bin/shasum -a 256 bin/codex bin/codex-code-mode-host bin/codex-exec-server bin/codex-responses-api-proxy codex-path/rg > BIN-SHA256SUMS)
python3 "$ROOT/scripts/verify-high-sierra-macho.py" "${binaries[@]}" | tee "$OUT/macho-report.txt"
for bin in "${binaries[@]}"; do echo "=== ${bin##*/} ==="; otool -L "$bin"; nm -m -u "$bin"; done > "$OUT/dynamic-imports.txt"
"$PKG/bin/codex" --version | tee "$OUT/engine-version.txt"
grep -Eq '(^| )0\.180\.0$' "$OUT/engine-version.txt"
"$PKG/bin/codex" --help >/dev/null
python3 "$ROOT/scripts/check-model-catalog.py" --binary "$PKG/bin/codex" | tee "$OUT/catalog-report.txt"
"$PKG/bin/codex-code-mode-host" --help >/dev/null
"$PKG/codex-path/rg" --version
# No test writes to personal CODEX_HOME or calls a live model. These exercise
# fail-closed verification, child cwd/descriptor policy and real JS tool callbacks.
cargo test --locked --release --target "$TARGET" -p codex-otel --lib high_sierra_
cargo test --locked --release --target "$TARGET" -p codex-user-verification --lib unavailable_provider_never_approves_a_challenge
cargo test --locked --release --target "$TARGET" -p codex-utils-pty --lib native_launch_can_reject_executable_text_without_shell_fallback
cargo test --locked --release --target "$TARGET" -p codex-utils-pty --lib socket_stdin_preserves_bidirectional_io_and_custom_argv0
cargo test --locked --release --target "$TARGET" -p codex-utils-pty --lib detached_spawn_preserves_child_path_cwd_environment_and_arg0
cargo test --locked --release --target "$TARGET" -p codex-code-mode-host --test stdio remote_session_persists_values_forwards_delegates_and_controls_cells
cp "$ROOT/LICENSE" "$ROOT/NOTICE" "$PKG/"
cp "$ROOT/scripts/high-sierra-runtime/LICENSE-LLVM.txt" "$PKG/"
[[ ! -f "$ROOT/scripts/high-sierra.command" ]] || install -m 755 "$ROOT/scripts/high-sierra.command" "$PKG/NCode.command"
[[ ! -f "$ROOT/scripts/install-ncode.command" ]] || install -m 755 "$ROOT/scripts/install-ncode.command" "$PKG/Install-NCode.command"
printf '{"layoutVersion":1,"version":"%s","target":"%s","variant":"codex","entrypoint":"bin/codex","resourcesDir":"codex-resources","pathDir":"codex-path"}\n' "$version" "$TARGET" > "$PKG/codex-package.json"
cp "$OUT/macho-report.txt" "$PKG/BUILD-INFO.txt"
bash "$ROOT/scripts/check-high-sierra-daemon.sh" "$PKG" | tee "$OUT/daemon-report.txt"
(cd "$WORK" && tar -czf "$OUT/codex-high-sierra-x86_64.tar.gz" codex-high-sierra-x86_64)
(cd "$OUT" && shasum -a 256 codex-high-sierra-x86_64.tar.gz > SHA256SUMS && shasum -a 256 -c SHA256SUMS)
