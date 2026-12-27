<div align="center">

<img src=".github/assets/ncode-banner.svg" alt="NCode Codex" width="100%">

# NCode Codex

**A personalized Codex CLI by gusinnow-arch**

Terminal coding agent &middot; Explicit update consent &middot; Intel Mac backport

[High Sierra](#high-sierra) &middot; [Features](#features) &middot; [Build](#build) &middot; [Updates](#updates) &middot; [Security](#security) &middot; [Credits](#credits)

</div>

---

## Overview

NCode Codex is a personal fork of the Codex CLI. It builds on the
[High Sierra backport by NightVibes33](https://github.com/NightVibes33/codex),
which is based on [OpenAI Codex](https://github.com/openai/codex).

## High Sierra

**Intel Macs  &middot;  macOS 10.13.6  &middot;  Terminal**

[Download the Intel archive](https://github.com/gusinnow-arch/NCode-Codex/releases/download/v0.1.1-preview/codex-high-sierra-x86_64.tar.gz) &middot; [SHA256SUMS](https://github.com/gusinnow-arch/NCode-Codex/releases/download/v0.1.1-preview/SHA256SUMS)

Save both files in a fresh folder and open Terminal there. The original
`v0.1.0-preview` binary fails at startup on 10.13. Use `v0.1.1-preview` or later.

```bash
shasum -a 256 -c SHA256SUMS &&
tar -xzf codex-high-sierra-x86_64.tar.gz &&
cd codex-high-sierra-x86_64 &&
./bin/codex --version &&
./bin/codex
```

The legacy package keeps regular Keychain access. Native biometric verification
requires a newer Keychain API and reports unavailable in this package. Requests
that require that verification cannot be approved here. Modern builds retain
the native provider.

Double-click **NCode.command** in the extracted folder to pick a project in Finder.
This launcher adds the bundled ripgrep to PATH for the session only. For Terminal
use, run `/path/to/codex-high-sierra-x86_64/bin/codex` from your project directory.

## Features

| Feature | Behavior |
| --- | --- |
| CLI identity | Displays `OpenAI Codex By gusinnow-arch` in the session header and status view |
| Update consent | Shows an update prompt before installing |
| Safe default | The default choice skips the update |
| Reminder opt-out | Permanently disables update reminders until reset |
| Manual update | `codex update` requires interactive confirmation |
| High Sierra | Checks the 10.13 deployment target and rejects newer Keychain and process imports |

## Build

Install the Rust toolchain required by the repository and the platform build
dependencies described in [the upstream build guide](docs/install.md).

```bash
cd codex-rs
cargo build --locked -p codex-cli --bin codex
./target/debug/codex --version
```

For a standard release build, use `cargo build --locked --release -p codex-cli --bin codex`.
The High Sierra build script is in `scripts/build-high-sierra.sh` and requires
an Intel macOS build environment. Run `bash scripts/build-high-sierra.sh` from
the repository root. A deployment target alone does not establish
runtime compatibility. Test on a real macOS 10.13 machine before distributing.

## Updates

The interactive prompt offers **&#1059;&#1089;&#1090;&#1072;&#1085;&#1086;&#1074;&#1080;&#1090;&#1100;**, **&#1053;&#1077; &#1091;&#1089;&#1090;&#1072;&#1085;&#1072;&#1074;&#1083;&#1080;&#1074;&#1072;&#1090;&#1100;**, and
**&#1041;&#1086;&#1083;&#1100;&#1096;&#1077; &#1085;&#1077; &#1089;&#1087;&#1088;&#1072;&#1096;&#1080;&#1074;&#1072;&#1090;&#1100;**. Manual `codex update` requires typing `yes` in a
terminal. Noninteractive confirmation is rejected.

The opt-out marker is `$CODEX_HOME/.update-reminders-disabled`, with
`~/.codex` as the default home. Remove that marker to restore reminders.
See [update policy](NCode-update-policy.md).

## Security

This is an experimental source fork. CI runs on a newer Intel Mac. A successful
build still needs a launch test on High Sierra. Inspect code and build dependencies before use.
The inherited legacy updater can execute an installer hosted by NightVibes33
after consent. Review that installer before approving an update. The separate
ChatGPT desktop compatibility installer is inherited and has different security
properties, including quarantine removal. It is not recommended here.

Never commit authentication files, API keys, or `~/.codex` data. Report
security issues privately to the appropriate maintainer.

## Credits

Codex is created by OpenAI. The High Sierra backport is maintained by
[NightVibes33](https://github.com/NightVibes33). NCode customization is by
[gusinnow-arch](https://github.com/gusinnow-arch).

The original Apache-2.0 license and notices remain in [LICENSE](LICENSE) and
[NOTICE](NOTICE). See [the inherited README](docs/UPSTREAM-README.md) for
upstream documentation.
