# The background process that runs inotifywait and writes the event log.
# Guide: docs/04-watcher.md

# run_watcher SESSION: runs until it is stopped
run_watcher() {
    session="$1"    # not local: the trap needs it
    local dir line code now last_sample busy=0
    dir=$(cat "$session/monitored_path")

    trap '' HUP     # set first, so inotifywait ignores it too
    mkfifo "$session/pipe" || exit 1
    inotifywait -m -r \
        -e create,delete,close_write,moved_from,moved_to,attrib,delete_self \
        --exclude "$IGNORE" --timefmt '%s' \
        --format $'%T\t%e\t%w\t%f\t%c' "$dir" \
        > "$session/pipe" 2> "$session/watcher.log" &
    inotify_pid=$!
    echo "$inotify_pid" > "$session/inotify.pid"

    trap 'kill "$inotify_pid" 2>/dev/null; rm -f "$session/pipe" "$session/ready"' EXIT
    trap 'exit 0' TERM
    exec 3< "$session/pipe"

    until grep -q 'Watches established' "$session/watcher.log" 2>/dev/null; do
        kill -0 "$inotify_pid" 2>/dev/null || exit 1
        sleep 0.1
    done
    take_snapshot "$session" > /dev/null
    sample_disk "$session"
    touch "$session/ready"
    last_sample=$(date +%s)

    while true; do
        IFS= read -r -t 2 line <&3
        code=$?
        if [ "$code" -eq 0 ]; then
            printf '%s\n' "$line" >> "$session/events.tsv"
            busy=1
            if [[ $line == *$'\t'CREATE,ISDIR$'\t'* ]]; then
                scan_new_folder "$session" "$(awk -F'\t' '{ print $3 $4 }' <<< "$line")"
            fi
            if [[ $line == *$'\t'DELETE_SELF*$'\t'"$dir/"$'\t'* ]]; then
                take_snapshot "$session" > /dev/null    # empty: everything is gone
                date +%s > "$session/stopped"
                break
            fi
        elif [ "$code" -le 128 ]; then
            break    # inotifywait has ended
        fi

        # code above 128 means 2 quiet seconds
        now=$(date +%s)
        if { [ "$code" -gt 128 ] && [ "$busy" -eq 1 ]; } || [ $((now - last_sample)) -ge "$INTERVAL" ]; then
            sample_disk "$session"
            last_sample=$now
            if [ "$code" -gt 128 ]; then busy=0; fi
        fi
    done
}

# scan_new_folder SESSION FOLDER: logs files created before inotifywait was watching FOLDER
scan_new_folder() {
    local now
    now=$(date +%s)
    find "$2" -mindepth 1 -regextype posix-extended ! -regex ".*$IGNORE" \
        \( \( -type d -printf "$now\tCREATE,ISDIR\t%h/\t%f\t0\n" \) -o \
           -printf "$now\tCREATE\t%h/\t%f\t0\n" \) >> "$1/events.tsv" 2>/dev/null
}
