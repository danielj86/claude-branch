# claude-branch

A Claude Code plugin that forks your current session into a new Terminal window. The forked session carries the full conversation history but runs independently from the original.

## Requirements

- macOS (uses Terminal.app via `osascript`)
- [Claude Code](https://docs.anthropic.com/en/docs/claude-code)

## Installation

```
/install-plugin ~/Documents/GitHub/claude-branch
```

Or, if published to the marketplace:

```
/plugin marketplace add danieljaffe/claude-branch
/plugin install claude-branch
```

## Usage

From any Claude Code session, run:

```
/branch
```

A new Terminal window will open with a forked Claude Code session that has your full conversation history.

## How it works

The `/branch` command runs an `osascript` AppleScript that:

1. Opens a new macOS Terminal window
2. `cd`s to your current working directory
3. Launches `claude --continue --fork-session`

## License

MIT
