# NCode Desktop · Intel preview

Download NCode-Intel from the NCode Intel window workflow. Unzip the artifact and NCode.zip. Keep your existing High Sierra CLI package intact, including codex-path/rg. Launch NCode.app, select the trusted bin/codex executable and choose a project directory. Use a CLI already signed in under your macOS user.

The window uses Cocoa and WKWebView. It starts codex app-server with the selected directory as cwd and inherits the CLI configuration, including MCP servers. The application sends prompts to the configured provider and can modify the selected workspace. Command and file approvals appear in chat when requested by the CLI. Unsupported requests return an error. Instant is a visual placeholder. Voice and attachment contents are not sent. Chat history is not restored by this UI.

Build on macOS with Xcode command line tools using `bash desktop/build.sh` from the repository root. The preview is ad hoc signed. A deployment target of 10.13 does not establish runtime compatibility.

Smoke test on High Sierra: choose a disposable project, ask for a read-only directory listing, check subsequent replies, click Plugins for MCP status, and inspect weekly and five-hour remaining quotas beside the profile. Quit with Command-Q.
