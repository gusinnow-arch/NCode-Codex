<div align="center">

<img src="NCode-Desktop/Resources/NCode.png" width="116" alt="NCode icon">

# Codex NCode

### Native Codex for your Mac.

**A focused workspace for coding with Codex CLI, built with AppKit.**

![macOS 10.13 target](https://img.shields.io/badge/macOS-10.13%2B-24272c?style=flat-square&logo=apple)
![Intel x86_64](https://img.shields.io/badge/Intel-x86__64-5865f2?style=flat-square)
![AppKit](https://img.shields.io/badge/UI-native%20AppKit-a3a6b0?style=flat-square)
![Codex CLI](https://img.shields.io/badge/Codex%20CLI-0.180.0-35b88f?style=flat-square)

[**Download NCode Desktop**](https://github.com/gusinnow-arch/NCode-Codex/releases/tag/ncode-desktop-v0.1.0) · [Build guide / Руководство](NCode-Desktop/README.md) · [CLI backport](https://github.com/gusinnow-arch/NCode-Codex/tree/fix/high-sierra-0180)

</div>

---

## Your code, your Mac

NCode is a native graphical shell for an installed Codex CLI, not an imitation model or a web wrapper. Work in a familiar chat layout with a project folder, your real Codex sessions, live replies and visible changes.

| Workspace | Codex connection |
| --- | --- |
| Collapsible session history and search | Real app-server JSON-RPC over local stdio |
| Dark and light themes, Russian and English | Model choices supplied by your CLI |
| Markdown, code copy, command output and diffs | Explicit approvals, interrupt and resume |
| Local settings and conversation history | Existing CLI login, permissions and account limits |

## Screenshots

The release includes screenshots captured from the actual native test window with a synthetic local fixture, not generated artwork or private user messages.

<div align="center">

![Native start screen](https://github.com/gusinnow-arch/NCode-Codex/releases/download/ncode-desktop-v0.1.0/start.png)

![Native conversation with synthetic data](https://github.com/gusinnow-arch/NCode-Codex/releases/download/ncode-desktop-v0.1.0/transcript.png)

</div>

## Install

1. Download and unpack the Intel `NCode.app`.
2. Run an installed, compatible Codex CLI and sign in through the CLI if needed.
3. Launch NCode, select a project and use the composer.

No sudo. No Electron. No extra API service.

The GUI targets Intel macOS 10.13 with native AppKit. This is a **preview**, not a claim of physical High Sierra verification. Check both the GUI and your CLI on the real device; model access is decided by your Codex account. Modern official Codex binaries can require newer macOS. The [NCode CLI backport](https://github.com/gusinnow-arch/NCode-Codex/tree/fix/high-sierra-0180) is separate.

## Build from source

```bash
cd NCode-Desktop
bash scripts/build.sh
bash Tests/test.sh
open build/NCode.app
```

[Detailed compatibility and testing report](NCode-Desktop/QA.md) · [Architecture](NCode-Desktop/Sources/Engine/PROTOCOL.md)

---

NCode UI by gusinnow-arch. Codex is created by OpenAI; this independent project is a graphical client, not an official OpenAI application.
