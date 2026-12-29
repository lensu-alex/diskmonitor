# Writes the readable report.
# Guide: docs/08-report.md

# changes SESSION: what is different between the first and the last snapshot
changes() {
    compare_snapshots "$(list_snapshots "$1" | head -n 1)" "$(list_snapshots "$1" | tail -n 1)"
}

# print_summary SESSION: the short part at the top
print_summary() {
    local folder start end list mount before after folder_kb size
    folder=$(basename "$(cat "$1/monitored_path")")
    start=$(cat "$1/started")
    end=$(cat "$1/stopped" 2>/dev/null) || end=$(date +%s)      # still running: until now
    echo "Monitored $folder from $(format_time "$start") to $(format_time "$end")"

    list=$(changes "$1")
    echo "Changes: $(grep -c '^appeared' <<< "$list") appeared," \
        "$(grep -c '^disappeared' <<< "$list") disappeared," \
        "$(grep -c '^modified' <<< "$list") modified"

    IFS=$'\t' read -r mount before after folder_kb < <(disk_change "$1")
    size=$(format_size "$folder_kb")
    if [ "$folder_kb" -gt 0 ]; then size="+$size"; fi
    echo "Folder size: $size. Disk $mount: $before% -> $after% full"
}

# print_files SESSION: the files that are different now: + appeared, - disappeared, * modified
print_files() {
    changes "$1" | awk -F'\t' '
        $1 == "appeared"    { print "  + " $3 }
        $1 == "disappeared" { print "  - " $3 }
        $1 == "modified"    { print "  * " $3 }'
}

# print_timeline SESSION: everything that happened, in order
# The columns of list_actions: time, action, path, new path (only for renamed)
print_timeline() {
    list_actions "$1" | awk -F'\t' '
        # temporary files are not in the timeline, they are listed together at the end
        $2 == "temporary" { temporary = temporary separator $3; separator = ", "; next }

        $2 == "renamed"   { text = "was renamed to \"" $4 "\"" }
        $2 == "moved out" { text = "was moved out of the folder" }
        $2 == "moved in"  { text = "was moved into the folder" }
        $2 == "created" || $2 == "modified" || $2 == "deleted" { text = "was " $2 }

        { printf "%s  \"%s\" %s\n", strftime("%H:%M", $1), $3, text }

        END { if (temporary != "") printf "\nProbably temporary files: %s\n", temporary }'
}

# print_report SESSION: summary, list of files, timeline
print_report() {
    local files timeline
    if is_running "$1"; then take_snapshot "$1" > /dev/null; fi     # so the report includes this moment
    files=$(print_files "$1")
    timeline=$(print_timeline "$1")

    print_summary "$1"
    if [ -n "$files" ]; then printf '\nFILES\n%s\n' "$files"; fi
    if [ -n "$timeline" ]; then printf '\nTIMELINE\n%s\n' "$timeline"; fi
    if [ -z "$files$timeline" ]; then printf '\nNothing changed.\n'; fi
}
