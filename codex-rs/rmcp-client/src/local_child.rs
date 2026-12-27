//! Uniform child-process API for local MCP servers, with platform-specific spawning.
//!
//! Commands must use the launcher's cleared environment, process group, and default
//! argv[0]. Both implementations expose Tokio stdio handles and kill on drop.

use std::io;
use std::process::Stdio;

use tokio::process::Command;

// The native launcher imports posix_spawn_file_actions_addchdir_np (10.15+).
// Tokio lets std fall back to fork/exec when the OS lacks that operation.

#[cfg(all(target_os = "macos", not(codex_high_sierra)))]
#[path = "macos_stdio.rs"]
mod macos;

#[cfg(all(target_os = "macos", not(codex_high_sierra)))]
pub(super) use macos::LocalChild;
#[cfg(any(not(target_os = "macos"), codex_high_sierra))]
pub(super) use tokio::process::Child as LocalChild;

pub(super) fn spawn(mut command: Command) -> io::Result<LocalChild> {
    command
        .kill_on_drop(true)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    #[cfg(all(target_os = "macos", not(codex_high_sierra)))]
    {
        LocalChild::spawn(command)
    }
    #[cfg(any(not(target_os = "macos"), codex_high_sierra))]
    {
        command.spawn()
    }
}

#[cfg(all(test, target_os = "macos", codex_high_sierra))]
#[tokio::test]
async fn legacy_spawn_honors_working_directory() -> anyhow::Result<()> {
    use pretty_assertions::assert_eq;

    let dir = tempfile::tempdir()?;
    std::os::unix::fs::symlink("/bin/pwd", dir.path().join("local tool"))?;
    let mut command = Command::new("./local tool");
    command.env_clear().current_dir(dir.path()).process_group(0);
    let output = spawn(command)?.wait_with_output().await?;
    assert!(output.status.success());
    assert_eq!(
        String::from_utf8(output.stdout)?.trim_end(),
        dir.path().canonicalize()?.to_string_lossy()
    );
    Ok(())
}
