#!/usr/bin/env bash
#
# claude-branch: fork the current Claude Code session into a new terminal window.
#
# Works on macOS (Terminal.app via osascript) and Linux (first graphical terminal
# emulator found, or a new tmux window when running inside tmux).
#
# Environment:
#   CLAUDE_BRANCH_TERMINAL   force a specific terminal ("tmux" or a binary name)
#   CLAUDE_BRANCH_DRY_RUN    print the resolved command instead of running it
#   TERMINAL                 honoured as a fallback preference on Linux

set -euo pipefail

die() {
	printf 'claude-branch: %s\n' "$*" >&2
	exit 1
}

# POSIX single-quoting: safe for `bash -lc`, and parsed correctly by the
# GLib-based terminals (ptyxis, xfce4-terminal, tilix) that take their command
# as one string. `printf %q` is not used, as its $'...' form is bash-only.
shquote() {
	local s=${1//\'/\'\\\'\'}
	printf "'%s'" "$s"
}

# AppleScript string literal.
asquote() {
	local s=$1
	s=${s//\\/\\\\}
	s=${s//\"/\\\"}
	printf '"%s"' "$s"
}

command -v claude >/dev/null 2>&1 ||
	die "the 'claude' command was not found in PATH."

# ---------------------------------------------------------------------------
# The command the new terminal will run.
# ---------------------------------------------------------------------------

# --resume with the current session id is more precise than --continue, which
# picks the most recent conversation for this directory, which is not necessarily
# this one. Older Claude Code versions do not export the variable, hence the fallback.
if [ -n "${CLAUDE_CODE_SESSION_ID:-}" ]; then
	fork_cmd="claude --resume $(shquote "$CLAUDE_CODE_SESSION_ID") --fork-session"
else
	fork_cmd="claude --continue --fork-session"
fi

inner="cd $(shquote "$PWD") && exec $fork_cmd"

# Terminals started directly (kitty, alacritty, xterm...) inherit our
# environment, and the forked session would then believe it is a child of the
# current one. Terminals reached over D-Bus (ptyxis, gnome-terminal) start from
# the session bus environment and ignore this.
clean_env=(
	env
	-u CLAUDECODE
	-u CLAUDE_CODE_SESSION_ID
	-u CLAUDE_CODE_CHILD_SESSION
	-u CLAUDE_CODE_ENTRYPOINT
	-u CLAUDE_CODE_EXECPATH
	-u CLAUDE_CODE_MESSAGING_SOCKET
	-u CLAUDE_CODE_MESSAGING_TOKEN
	-u CLAUDE_PID
	-u CLAUDE_PLUGIN_ROOT
)

# ---------------------------------------------------------------------------
# Launching.
# ---------------------------------------------------------------------------

# Detach, so a terminal that stays in the foreground (kitty, alacritty, xterm)
# does not block the caller until its window is closed. The short wait only
# exists to report an immediate failure (a blocked D-Bus call under a sandbox, a
# missing display) instead of silently opening nothing.
launch() {
	if [ -n "${CLAUDE_BRANCH_DRY_RUN:-}" ]; then
		printf '%q ' "$@"
		printf '\n'
		return 0
	fi

	local errfile rc=0
	errfile=$(mktemp)

	# setsid is Linux-only; the ${x[@]+...} form keeps `set -u` happy with an
	# empty array on the bash 3.2 that ships with macOS.
	local detach=()
	if command -v setsid >/dev/null 2>&1; then
		detach=(setsid)
	fi

	${detach[@]+"${detach[@]}"} "${clean_env[@]}" "$@" >"$errfile" 2>&1 &
	local pid=$!

	for _ in 1 2 3 4 5; do
		kill -0 "$pid" 2>/dev/null || break
		sleep 0.1
	done

	if ! kill -0 "$pid" 2>/dev/null; then
		wait "$pid" || rc=$?
		if [ "$rc" -ne 0 ]; then
			printf 'claude-branch: %s exited with status %d\n' "$1" "$rc" >&2
			if [ -s "$errfile" ]; then
				cat "$errfile" >&2
			fi
			rm -f "$errfile"
			return 1
		fi
	fi

	rm -f "$errfile"
	return 0
}

launch_tmux() {
	command -v tmux >/dev/null 2>&1 || die "tmux was not found in PATH."
	launch tmux new-window -c "$PWD" -- bash -lc "$inner"
}

# Fills TERM_ARGV with the argument vector for a given terminal binary.
build_argv() {
	local bin=$1

	case "${bin##*/}" in
	ptyxis)
		TERM_ARGV=("$bin" --new-window -d "$PWD" -x "bash -lc $(shquote "$inner")")
		;;
	gnome-terminal | kgx | blackbox-terminal)
		TERM_ARGV=("$bin" --working-directory="$PWD" -- bash -lc "$inner")
		;;
	konsole)
		TERM_ARGV=("$bin" --workdir "$PWD" -e bash -lc "$inner")
		;;
	kitty)
		TERM_ARGV=("$bin" --directory "$PWD" bash -lc "$inner")
		;;
	alacritty)
		TERM_ARGV=("$bin" --working-directory "$PWD" -e bash -lc "$inner")
		;;
	wezterm | wezterm-gui)
		TERM_ARGV=("$bin" start --cwd "$PWD" -- bash -lc "$inner")
		;;
	foot)
		TERM_ARGV=("$bin" -D "$PWD" bash -lc "$inner")
		;;
	xfce4-terminal)
		TERM_ARGV=("$bin" --working-directory="$PWD" --command="bash -lc $(shquote "$inner")")
		;;
	tilix)
		TERM_ARGV=("$bin" -w "$PWD" -e "bash -lc $(shquote "$inner")")
		;;
	terminator)
		TERM_ARGV=("$bin" --working-directory="$PWD" -x bash -lc "$inner")
		;;
	*)
		# xterm, urxvt, x-terminal-emulator and friends: no working-directory
		# flag, but `inner` already starts with a cd.
		TERM_ARGV=("$bin" -e bash -lc "$inner")
		;;
	esac
}

# Ordered by how likely a desktop is to ship them as its default terminal.
LINUX_TERMINALS=(
	ptyxis
	gnome-terminal
	kgx
	konsole
	kitty
	alacritty
	wezterm
	foot
	xfce4-terminal
	tilix
	terminator
	blackbox-terminal
	x-terminal-emulator
	xterm
)

# Returns 127 when the binary is missing, so the caller can keep looking; any
# other non-zero status means the terminal was found but refused to start, which
# is worth reporting rather than hiding behind the next candidate.
launch_linux_terminal() {
	local bin=$1
	command -v "$bin" >/dev/null 2>&1 || return 127
	build_argv "$bin"
	launch "${TERM_ARGV[@]}"
}

# ---------------------------------------------------------------------------
# Dispatch.
# ---------------------------------------------------------------------------

# Explicit override wins everywhere, including on macOS.
if [ -n "${CLAUDE_BRANCH_TERMINAL:-}" ]; then
	if [ "$CLAUDE_BRANCH_TERMINAL" = "tmux" ]; then
		launch_tmux
		exit 0
	fi
	command -v "$CLAUDE_BRANCH_TERMINAL" >/dev/null 2>&1 ||
		die "CLAUDE_BRANCH_TERMINAL is set to '$CLAUDE_BRANCH_TERMINAL', which was not found in PATH."
	build_argv "$CLAUDE_BRANCH_TERMINAL"
	launch "${TERM_ARGV[@]}"
	exit 0
fi

# Inside tmux, a new window beats a new application window, and it is the only
# thing that works over SSH. Applies to macOS too.
if [ -n "${TMUX:-}" ]; then
	launch_tmux
	exit 0
fi

case "$(uname -s)" in
Darwin)
	if [ -n "${CLAUDE_BRANCH_DRY_RUN:-}" ]; then
		printf 'osascript (Terminal.app): %s\n' "$inner"
		exit 0
	fi
	osascript \
		-e 'tell application "Terminal"' \
		-e 'activate' \
		-e "do script $(asquote "$inner")" \
		-e 'end tell' >/dev/null
	;;

Linux)
	if [ -z "${WAYLAND_DISPLAY:-}" ] && [ -z "${DISPLAY:-}" ]; then
		die "no graphical display detected (WAYLAND_DISPLAY and DISPLAY are both unset).
Start Claude Code inside tmux to fork into a new tmux window instead."
	fi

	for candidate in ${TERMINAL:+"$TERMINAL"} "${LINUX_TERMINALS[@]}"; do
		rc=0
		launch_linux_terminal "$candidate" || rc=$?
		if [ "$rc" -eq 0 ]; then
			exit 0
		elif [ "$rc" -ne 127 ]; then
			exit "$rc"
		fi
	done

	die "no supported terminal emulator found in PATH.
Looked for: ${LINUX_TERMINALS[*]}.
Set CLAUDE_BRANCH_TERMINAL to the terminal you use, or run inside tmux."
	;;

*)
	die "unsupported platform '$(uname -s)'. Only macOS and Linux are handled;
set CLAUDE_BRANCH_TERMINAL, or run inside tmux."
	;;
esac
