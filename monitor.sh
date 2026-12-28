#!/usr/bin/env bash
# Entry point: reads the command and calls the right function.
# Guide: docs/05-monitor.md

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
for file in common snapshot disk watcher compare events report ui; do
    source "$HERE/lib/$file.sh"
done

usage() {
    cat <<TEXT
Usage: ./monitor.sh COMMAND [FOLDER]

  start FOLDER      start monitoring a folder
  stop FOLDER       stop monitoring it
  status            show what is being monitored
  snapshot FOLDER   take an extra snapshot now
  report FOLDER     show what changed
  menu              open the menus
TEXT
}

# cmd_start FOLDER: creates a session and starts the watcher in the background
cmd_start() {
    local dir data session limit folders message
    need_command inotifywait inotify-tools
    [ -d "$1" ] || die "the folder does not exist: $1"
    dir=$(realpath "$1")
    running_session "$dir" > /dev/null && die "$dir is already monitored"

    data=$(realpath -m "$DATA_DIR")
    if [[ "$data/" == "${dir%/}/"* || "${dir%/}/" == "$data/"* ]]; then
        die "$dir overlaps the data folder $data"
    fi

    limit=$(cat /proc/sys/fs/inotify/max_user_watches)
    folders=$(find "$dir" -type d 2>/dev/null | wc -l)
    [ "$folders" -le "$limit" ] || die "too many folders ($folders), the inotify limit is $limit"

    session="$data/$(date +%Y-%m-%d_%H-%M-%S)_$(basename "$dir")"
    while [ -e "$session" ]; do    # name taken: wait for the next second
        sleep 0.2
        session="$data/$(date +%Y-%m-%d_%H-%M-%S)_$(basename "$dir")"
    done
    mkdir -p "$session/snapshots"
    echo "$dir" > "$session/monitored_path"
    date +%s > "$session/started"
    touch "$session/events.tsv"

    ( cd / && run_watcher "$session" ) < /dev/null > /dev/null 2>&1 &
    echo $! > "$session/pid"

    until [ -e "$session/ready" ]; do
        if ! is_running "$session"; then
            message=$(tail -n 1 "$session/watcher.log" 2>/dev/null)
            rm -rf "$session"    # so report never picks a failed session
            die "the watcher did not start: $message"
        fi
        sleep 0.1
    done
    echo "Monitoring started: $dir"
}

# cmd_stop FOLDER: stops the watcher and saves the final snapshot and disk sample
cmd_stop() {
    local dir session pid
    dir=$(realpath -m "$1")
    session=$(running_session "$dir") || die "$dir is not monitored"
    pid=$(cat "$session/pid")

    kill "$pid"
    while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done

    take_snapshot "$session" > /dev/null
    sample_disk "$session"
    date +%s > "$session/stopped"
    echo "Monitoring stopped: $dir"
}

# cmd_status: prints one line for every folder being monitored
cmd_status() {
    local session found=0
    for session in "$DATA_DIR"/*/; do
        session="${session%/}"
        if is_running "$session"; then
            echo "$(cat "$session/monitored_path"), since $(format_time "$(cat "$session/started")")"
            found=1
        fi
    done
    if [ "$found" -eq 0 ]; then
        echo "Nothing is being monitored"
    fi
}

# cmd_snapshot FOLDER: saves a snapshot of a monitored folder now
cmd_snapshot() {
    local dir session
    dir=$(realpath -m "$1")
    session=$(running_session "$dir") || die "$dir is not monitored"
    take_snapshot "$session" > /dev/null
    echo "Snapshot saved"
}

# cmd_report FOLDER: prints the report of the newest session of FOLDER
cmd_report() {
    local dir session
    dir=$(realpath -m "$1")
    session=$(last_session "$dir") || die "$dir was never monitored"
    print_report "$session"
}

case "${1:-}" in
    start)    cmd_start "${2:-}" ;;
    stop)     cmd_stop "${2:-}" ;;
    status)   cmd_status ;;
    snapshot) cmd_snapshot "${2:-}" ;;
    report)   cmd_report "${2:-}" ;;
    menu)     main_menu ;;
    *)        usage ;;
esac
