# Disk space: samples df and calculates the change.
# Guide: docs/03-disk.md

# sample_disk SESSION: adds one line to disk.tsv
sample_disk() {
    local session="$1" dir folder_kb total used avail mount
    dir=$(cat "$session/monitored_path")
    [ -d "$dir" ] || return 0

    folder_kb=$(du -sk "$dir" 2>/dev/null | cut -f1)

    # the mount point is asked for last, so it stays whole even if it has spaces
    read -r total used avail mount <<< "$(df -k --output=size,used,avail,target "$dir" | tail -n 1)"

    printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
        "$(date +%s)" "$mount" "$total" "$used" "$avail" "$folder_kb" >> "$session/disk.tsv"
}

# disk_change SESSION: prints how the disk and the folder changed, as one line of numbers
disk_change() {
    awk -F'\t' '
        NR == 1 { first_percent = $4 * 100 / $3; first_folder = $6 }
                { mount = $2; last_percent = $4 * 100 / $3; last_folder = $6 }
        END     { printf "%s\t%.0f\t%.0f\t%d\n", mount, first_percent, last_percent, last_folder - first_folder }
    ' "$1/disk.tsv"
}
