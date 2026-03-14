---
allowed-tools:
  - Bash
---

Fork this Claude Code session into a new Terminal window.

Run the following bash command to open a new macOS Terminal window with a forked session:

```bash
osascript -e 'tell application "Terminal"' -e 'activate' -e "do script \"cd '$PWD' && claude --continue --fork-session\"" -e 'end tell'
```

After running the command, confirm to the user that a new Terminal window has been opened with a forked session that shares the full conversation history but is independent going forward.
