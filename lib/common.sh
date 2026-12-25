# Settings and small helpers used by every other file.
# Guide: docs/01-common.md

DATA_DIR="${DATA_DIR:-$HOME/.diskmonitor}"   # where all recorded data goes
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
is_running() { todo is_running; }

# running_session FOLDER: prints the session that monitors FOLDER now, if there is one
running_session() { todo running_session; }

# last_session FOLDER: prints the newest session of FOLDER, running or not
last_session() { todo last_session; }
