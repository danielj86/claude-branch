# claude-branch

A Claude Code plugin that forks your current session into a new terminal window. The
forked session carries the full conversation history but runs independently from the
original.

## Requirements

- macOS (Terminal.app via `osascript`) or Linux (any of the terminal emulators listed
  below), plus tmux support on both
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

A new terminal window will open with a forked Claude Code session that has your full
conversation history.

## How it works

The `/branch` command runs `scripts/branch.sh`, which:

1. Builds the resume command, `claude --resume <current session id> --fork-session`
   (falling back to `claude --continue --fork-session` when Claude Code does not export
   `CLAUDE_CODE_SESSION_ID`)
2. Picks a way to open it, in this order:
   - `$CLAUDE_BRANCH_TERMINAL`, if set
   - a new tmux window, when running inside tmux (this is also what makes `/branch` work
     over SSH)
   - macOS: a new Terminal.app window through `osascript`
   - Linux: the terminal named by `$TERMINAL`, else the first one found in `PATH`
3. Starts it detached, in the current working directory, with the parent session's
   `CLAUDE_*` variables removed so the fork does not think it is a child process

### Terminals supported on Linux

`ptyxis`, `gnome-terminal`, `kgx` (GNOME Console), `konsole`, `kitty`, `alacritty`,
`wezterm`, `foot`, `xfce4-terminal`, `tilix`, `terminator`, `blackbox-terminal`,
`x-terminal-emulator`, `xterm`.

Anything else is tried with the common `-e` convention, so setting
`CLAUDE_BRANCH_TERMINAL` to an unlisted terminal usually works:

```bash
export CLAUDE_BRANCH_TERMINAL=st
```

Set it to `tmux` to always fork into a new tmux window instead of a new application
window.

### Troubleshooting

`CLAUDE_BRANCH_DRY_RUN=1 ./scripts/branch.sh` prints the command that would be run
without opening anything.

On a headless machine, or over SSH with no X11 forwarding, there is no window to open:
start Claude Code inside tmux and `/branch` will open a tmux window instead.

## License

MIT
