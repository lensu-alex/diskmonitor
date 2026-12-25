# Settings and small helpers used by every other file.
# Guide: docs/01-common.md

DATA_DIR="${DATA_DIR:-$HOME/.diskmonitor}"   # where all recorded data goes

# The settings saved from the menu: line 1 is the interval, line 2 is what to ignore.
# A value given in the command wins (INTERVAL=5 ./monitor.sh ...), then the saved one, then the default.
INTERVAL="${INTERVAL:-$(sed -n 1p "$DATA_DIR/settings" 2>/dev/null)}"
IGNORE="${IGNORE:-$(sed -n 2p "$DATA_DIR/settings" 2>/dev/null)}"
INTERVAL="${INTERVAL:-60}"                   # seconds between disk samples
IGNORE="${IGNORE:-(\.swp|~)$}"               # files to ignore (regular expression)

# Used by functions that are not written yet. Delete it when the project is finished.
todo() { echo "Not written yet: $1" >&2; return 1; }

# die MESSAGE: prints an error and exits
die() { 
    echo "Error: $1" >&2
    exit 1
 }

# need_command COMMAND PACKAGE: exits with the install command if COMMAND is missing
need_command() { 
    command -v "$1" >/dev/null || die "$1 is missing. Install it with: sudo apt install $2"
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
is_running() { 
    local pid
    pid=$(cat "$1/pid" 2>/dev/null) || return 1
    kill -0 "$pid" 2>/dev/null && grep -q monitor.sh "/proc/$pid/cmdline"
 } #check for an active process

# running_session FOLDER: prints the session that monitors FOLDER now, if there is one
running_session() { 
    local folder="$1" session newest=""
    for session in "$DATA_DIR"/*/; do
        if [ "$(cat "$session/monitored_path" 2>/dev/null)" = "$folder" ] && is_running "$session"; then
            newest="${session%/}"
        fi
    done
    [ -n "$newest" ] && echo "$newest"
 } #for start and stop

# last_session FOLDER: prints the newest session of FOLDER, running or not
last_session() { 
    local folder="$1" session newest=""
    for session in "$DATA_DIR"/*/; do
        if [ "$(cat "$session/monitored_path" 2>/dev/null)" = "$folder" ]; then
            newest="${session%/}"
        fi
    done
    [ -n "$newest" ] && echo "$newest"
 } #for the report, to get the latest recording
