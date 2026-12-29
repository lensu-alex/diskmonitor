# Settings and small helpers used by every other file.
# Guide: docs/01-common.md

DATA_DIR="${DATA_DIR:-$HOME/.diskmonitor}"      # where all recorded data goes

# A setting comes from the first place that has it:
#   1. the command:            INTERVAL=5 ./monitor.sh start docs
#   2. the settings file, saved from the menu: line 1 is INTERVAL, line 2 is IGNORE
#   3. the default value below
INTERVAL="${INTERVAL:-$(sed -n 1p "$DATA_DIR/settings" 2>/dev/null)}"
IGNORE="${IGNORE:-$(sed -n 2p "$DATA_DIR/settings" 2>/dev/null)}"
INTERVAL="${INTERVAL:-60}"          # seconds between disk samples
IGNORE="${IGNORE:-(\.swp|~)$}"      # files to ignore (regular expression)

# die MESSAGE: prints an error and exits
die() {
    echo "Error: $1" >&2
    exit 1
}

# need_command COMMAND PACKAGE: exits with the install command if COMMAND is missing
need_command() {
    command -v "$1" > /dev/null || die "$1 is missing. Install it with: sudo apt install $2"
}

# format_size KB: 12345 -> 13M
format_size() {
    numfmt --to=iec --from-unit=1024 -- "$1"
}

# format_time SECONDS: seconds since 1970 -> 14:05
format_time() {
    date -d "@$1" +%H:%M
}

# is_running SESSION: succeeds if the watcher of SESSION is alive
# The second check is needed because Linux can give an old process number to another program.
is_running() {
    local pid
    pid=$(cat "$1/pid" 2>/dev/null) || return 1
    kill -0 "$pid" 2>/dev/null && grep -q monitor.sh "/proc/$pid/cmdline"
}

# all_sessions: prints every session, oldest first (their names start with the date)
all_sessions() {
    local session
    for session in "$DATA_DIR"/*/; do
        session="${session%/}"      # without the / at the end
        if [ -f "$session/started" ]; then echo "$session"; fi
    done
}

# running_sessions: prints only the sessions that are recording now
running_sessions() {
    local session
    all_sessions | while IFS= read -r session; do
        if is_running "$session"; then echo "$session"; fi
    done
}

# newest_of FOLDER: reads a list of sessions and prints the newest one of FOLDER; fails if there is none
newest_of() {
    local session newest=""
    while IFS= read -r session; do
        if [ "$(cat "$session/monitored_path")" = "$1" ]; then newest="$session"; fi
    done
    [ -n "$newest" ] && echo "$newest"
}

# running_session FOLDER: prints the session that records FOLDER now; fails if there is none
running_session() {
    running_sessions | newest_of "$1"
}

# last_session FOLDER: prints the newest session of FOLDER, running or not; fails if there is none
last_session() {
    all_sessions | newest_of "$1"
}
