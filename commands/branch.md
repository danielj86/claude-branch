---
description: Fork this session into a new terminal window
allowed-tools:
  - Bash
---

Fork this Claude Code session into a new terminal window.

Run the following bash command:

```bash
"${CLAUDE_PLUGIN_ROOT}/scripts/branch.sh"
```

The script picks the right mechanism for the current machine: Terminal.app via
`osascript` on macOS, the first available terminal emulator on Linux, or a new tmux
window when the session runs inside tmux.

If the command succeeds, confirm to the user that a new terminal has been opened with a
forked session that shares the full conversation history but is independent going
forward.

If it fails, relay the script's error message as-is: it already states what was missing
and what to do about it. Do not try to open a terminal by other means.
