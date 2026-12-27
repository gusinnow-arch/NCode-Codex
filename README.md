<div align="center">
<img src=".github/assets/ncode-banner.svg" alt="NCode Codex" width="100%">

# NCode Codex — 0.180.0 High Sierra candidate

**Personal Codex CLI fork by gusinnow-arch** · Intel x86_64 · Rust

</div>

This branch ports the actual upstream [Codex 0.180.0 release](https://github.com/openai/codex/releases/tag/rust-v0.180.0)
to macOS 10.13. It is an **experimental build candidate**, not a verified
High Sierra release. The existing stable branch and tested user installation are unchanged.

## Models

The executable uses the official 0.180.0 model catalog and server-model protocol,
without custom model aliases, client version spoofing or changes to account entitlements.
The upstream catalog includes GPT-6.3 Astra (minimum client 0.177.0),
GPT-6.2 Astra/Sol (0.166.0) and other models.
Actual availability depends on the signed-in account and current usage allowance.
In a Luna reserve state, other models may be temporarily unavailable.
A listed model is not proof of working tool execution.

## Building and verification

Run the read-only High Sierra candidate CI on the Intel runner,
or use the build script from the repository root on an Intel Mac with the pinned Rust toolchain.
Both the CLI and the Code Mode host must pass linking and import checks.
Any unsupported biometric verification request fails closed; ordinary login
and sandbox authorization must not be bypassed. The legacy package uses the
existing silent seasonal recap backend and fails closed for the optional managed
telemetry route requiring the modern Apple trust verifier. Ordinary TLS validation
is not relaxed.

The upstream V8 archive carries a newer deployment annotation. An executable
header alone does **not** prove High Sierra compatibility. No binary deployment
metadata is rewritten. Final acceptance requires a real macOS 10.13 run:
login, model discovery, selecting an entitled model, a simple Code Mode tool
call with normal permissions, and a working-directory/sandbox test. The candidate
must not replace the known working user installation until those checks pass.

## Launch repair for High Sierra

A loader error for `_kSecUseDataProtectionKeychain` occurs before the Rust program
starts. No command-line option can repair that binary. The original verified
0.180.0 ZIP does not import this symbol; an older mixed extraction may have been
selected. Unpack the newly downloaded ZIP and its inner tarball into a separate
empty directory. Do not copy it over a previous extraction. The new installer
prefers its own package and checks all five binary SHA-256 values before running.

The legacy build disables the unsupported optional built-in Statsig metrics
exporter, leaving explicit collector policies, TLS and authentication unchanged.
It also prevents upstream daemon auto-updates from replacing the legacy package.
After the actual executable starts, explicitly choose the compatible daemon:

```bash
./bin/codex --version
./bin/codex app-server daemon update --from-cli
./bin/codex app-server daemon start
./bin/codex app-server daemon version
```

As a temporary test with a working binary only (not a dyld workaround):

```bash
./bin/codex -c 'otel.metrics_exporter="none"' --no-daemon
```

No credentials or existing ~/.codex configuration need to be removed.

## Installation once a compatible archive is verified

Unpack the archive into Downloads and run the included installer:

```bash
bash ~/Downloads/codex-high-sierra-x86_64/Install-NCode.command
```

If the automatic discovery cannot find the correct directory, pass it explicitly.
Installation moves the whole package to `~/Applications/NCode-Codex`, preserves a
prior NCode package as a backup and configures the terminal command `codex`.
It doesn't require sudo and doesn't modify `~/.codex` authentication or config.
Open a new Terminal window and type `codex --version`.

## Diagnostics

```bash
type -a codex
codex --version
codex debug models --bundled
codex debug models
```

The `--bundled` command checks only the catalog shipped in the binary; the
ordinary debug command may use a cached account catalog. Use `/model` in a
signed-in session and an actual permitted turn to validate account availability.
High Sierra disables the standard upstream updater to avoid silently replacing
the legacy package with an incompatible binary.

## Credits and licenses

Original [OpenAI Codex](https://github.com/openai/codex), Apache-2.0.
High Sierra backport work by [NightVibes33](https://github.com/NightVibes33/codex).
NCode customization by [gusinnow-arch](https://github.com/gusinnow-arch).
See [LICENSE](LICENSE), [NOTICE](NOTICE), and [upstream README](docs/UPSTREAM-README.md).
