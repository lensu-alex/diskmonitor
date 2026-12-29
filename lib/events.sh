# Turns raw inotify events into actions people understand.
# Guide: docs/07-events.md

# list_actions SESSION: prints one action per line: time, action, path (and the new path, if renamed)
#
# awk reads three files, one after the other:
#   step 1: the first snapshot, to know which files existed at the start
#   step 2: the events, only to learn which moves also have an arrival (MOVED_TO)
#   step 3: the events again, to turn them into actions
#
# The columns of events.tsv: time, event, folder, file name, move number
list_actions() {
    local root first
    root=$(cat "$1/monitored_path")
    first=$(list_snapshots "$1" | head -n 1)

    awk -F'\t' -v OFS='\t' -v root="$root" '
        # The actions are printed only at the end, because a later event can change an earlier action.
        function add(action, what) { actions[++count] = $1 OFS action OFS what }

        step == 1 { exists[$1] = 1; next }
        step == 2 { if ($2 ~ /^MOVED_TO/) arrives[$5] = 1; next }

        { path = substr($3 $4, length(root) + 2) }      # the path inside the monitored folder

        $2 ~ /^CREATE/ && !(path in exists) {
            add("created", path)
            exists[path] = 1
            created_line[path] = count
            created_time[path] = $1
            just_created[path] = 1
        }

        # A new file is also written once. That is part of "created", so only later writes count.
        $2 ~ /^CLOSE_WRITE/ {
            if (path in just_created) delete just_created[path]
            else add("modified", path)
        }

        $2 ~ /^DELETE/ && $2 !~ /^DELETE_SELF/ {
            add("deleted", path)
            delete exists[path]
            delete just_created[path]
            delete created_line[path]
        }

        $2 ~ /^MOVED_FROM/ {
            if ($5 in arrives) moved_from[$5] = path        # wait for its MOVED_TO
            else add("moved out", path)
            delete exists[path]
        }

        $2 ~ /^MOVED_TO/ {
            if (path in exists) {
                # Moved over an existing file: this is how many programs save (sed -i, editors).
                # If the moved file was created at most 1 second ago, it was only a temporary file.
                old = moved_from[$5]
                if (old in created_line && $1 - created_time[old] <= 1)
                    actions[created_line[old]] = created_time[old] OFS "temporary" OFS old
                add("modified", path)
            }
            else if ($5 in moved_from) add("renamed", moved_from[$5] OFS path)
            else add("moved in", path)
            exists[path] = 1
        }

        END { for (i = 1; i <= count; i++) print actions[i] }
    ' step=1 "$first" step=2 "$1/events.tsv" step=3 "$1/events.tsv"
}
