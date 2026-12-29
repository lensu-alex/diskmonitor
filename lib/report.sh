# Writes the readable report.
# Guide: docs/08-report.md


# Reads the lines printed by list_actions (tabs between columns):
#
#   $1    $2         $3         $4 (only for renamed)
#   time  action     path       new path
#   1     created    draft.txt
#   2     renamed    draft.txt  final.txt
#   4     moved out  final.txt
#   6     temporary  a.txt
#
# Prints:  02:00  "draft.txt" was renamed to "final.txt"

# print_summary SESSION: the short part at the top
print_summary() { 
    local dir start end
    dir=$(cat "$1/monitored_path")
    start=$(cat "$1/started")
    end=$(cat "$1/stopped" 2>/dev/null) || end=$(date +%s) #if it didnt stop yet, get the current time

    echo "Monitored $(basename "$dir") from $(format_time "$start") to $(format_time "$end")" #basename keep the last folder/file name i.e instead of /monitored/alex/docs it keeps only "docs"

    local first last changes appeared disappeared modified
    first=$(list_snapshots "$1" | head -n 1)
    last=$(list_snapshots "$1" | tail -n 1)
    changes=$(compare_snapshots "$first" "$last")

    appeared=$(grep -c '^appeared' <<< "$changes")
    disappeared=$(grep -c '^disappeared' <<< "$changes")
    modified=$(grep -c '^modified' <<< "$changes")

    echo "Changes: $appeared appeared, $disappeared disappeared, $modified modified"

    local mount before after folder_kb folder_delta

    IFS=$'\t' read -r mount before after folder_kb < <(disk_change "$1") #get the outputs of disk change in the variables to display disk info

    folder_delta=$(format_size "$folder_kb")
    if [ "$folder_kb" -gt 0 ]; then folder_delta="+$folder_delta"; fi

    echo "Folder size: $folder_delta. Disk $mount: $before% -> $after% full"
 }

# print_timeline SESSION: what happened, in order
print_timeline() { 
    list_actions "$1" | awk -F'\t' '
        { time = strftime("%H:%M", $1) }
        $2 == "renamed"   { printf "%s  \"%s\" was renamed to \"%s\"\n", time, $3, $4; next }
        $2 == "moved out" { printf "%s  \"%s\" was moved out of the folder\n", time, $3; next }
        $2 == "moved in"  { printf "%s  \"%s\" was moved into the folder\n", time, $3; next }
        $2 == "temporary" { temp = temp sep $3; sep = ", "; next } #temp is a list and im adding all the temp files at the end with a comma separator

        #all the nexts inside the commands make sure that if respects any of those then i dont get to printing the basic actions that are all handled the same: create, modified and deleted  
                          
                          { printf "%s  \"%s\" was %s\n", time, $3, $2 }
        END { if (temp != "") printf "\nProbably temporary files: %s\n", temp }' #at the end i print the temporary file list aswell
 }


print_files() {
    local first last
    first=$(list_snapshots "$1" | head -n 1)
    last=$(list_snapshots "$1" | tail -n 1)

    compare_snapshots "$first" "$last" | awk -F'\t' '
        $1 == "appeared"    { print "  + " $3 }
        $1 == "disappeared"    { print "  - " $3 }
        $1 == "modified"    { print "  * " $3 }
    '
}

# print_report SESSION: summary, list of files, timeline
print_report() { 
    local files timeline
    if is_running "$1"; then take_snapshot "$1" > /dev/null; fi
    files=$(print_files "$1")
    timeline=$(print_timeline "$1")

    print_summary "$1"

    if [ -z "$files" ] && [ -z "$timeline" ]; then
        printf '\nNothing changed.\n'
        return
    fi
    if [ -n "$files" ]; then printf '\nFILES\n%s\n' "$files"; fi

    if [ -n "$timeline" ]; then printf '\nTIMELINE\n%s\n' "$timeline"; fi
 }


