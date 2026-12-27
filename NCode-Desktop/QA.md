# NCode Desktop — verification
## What was implemented
AppKit UI targets macOS 10.13 on x86_64. Uses actual local Codex app-server stdio JSON-RPC, not a cloud proxy or model substitute. Authentication and policy stay with Codex. Command and file approvals require an explicit choice; new unsupported request types fail closed.

## Evidence before macOS CI
- Official Codex 0.180.0 Linux x86_64 CLI archive verified against the GitHub release SHA-256 `5e71d014a798f154f0bf569f7b3b580b6506ddc3981fadbe8c7947c9bb8ea008`. Its generated JSON schema was used to verify message, session, model and approval methods.
- Real CLI subprocess, newline JSON: initialize, thread/list, model/list (12 visible anonymous catalog entries, not an account entitlement test), and account/read succeeded. thread/start was attempted under a private temporary home with read-only sandbox and was blocked by the Linux bubblewrap helper (socket-dir ownership/mode check). No sandbox bypass was used, and no live generation was attempted.
- Local deterministic engine and window protocol fixtures exercised synthetic request/response sequences, including UTF-8, command/diff, interruption, session resume, and literal shell-like user text. Syntax and plist/icon structure checks performed on Linux. Markdown regular expression patterns validated with ICU. The Objective-C/AppKit test executables require a real macOS runner.
- No credentials, real transcripts or unrelated personal files are distributed.

## Mac CI acceptance
The workflow compiles with a 10.13 deployment target and treats unguarded new APIs as errors, checks Mach-O and bundle minimum version, runs storage, engine and end-to-end AppKit window tests, then packages the application. Test screenshots show only local synthetic data. Follow the workflow run status and test logs for the actual result.

## Remaining physical-device acceptance
A successful modern Intel macOS CI build is not a physical High Sierra test. Install the separate compatible Codex CLI, open the GUI on an actual 10.13.6 Mac, sign in through the CLI if needed, choose an empty project, send a prompt with an entitled model, confirm stream/history/resume/stop and review a denied permission request. Account access is not enlarged by this GUI. The client cannot repair an incompatible CLI binary itself.
