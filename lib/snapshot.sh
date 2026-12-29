# Snapshots: the full list of files at one moment.
# Guide: docs/02-snapshot.md

# take_snapshot SESSION: saves the list and prints the path of the new snapshot
take_snapshot() {
    local session="$1" dir file
    dir=$(cat "$session/monitored_path")

    # never replace an existing snapshot: wait for a free second
    file="$session/snapshots/$(date +%s).tsv"
    while [ -e "$file" ]; do
        sleep 0.2
        file="$session/snapshots/$(date +%s).tsv"
    done

    find "$dir" -mindepth 1 \
        -regextype posix-extended ! -regex ".*$IGNORE" \
        -printf '%P\t%y\t%m\t%u\t%s\t%Ts\n' 2>/dev/null |
        LC_ALL=C sort > "$file"

    echo "$file"
}

# list_snapshots SESSION: prints the snapshot files, oldest first
list_snapshots() {
    local file
    for file in "$1"/snapshots/*.tsv; do
        if [ -e "$file" ]; then
            echo "$file"
        fi
    done
}
