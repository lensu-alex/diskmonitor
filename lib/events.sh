# Turns raw inotify events into actions people understand.
# Guide: docs/07-events.md

# list_actions SESSION: prints one action per line
list_actions() { 
    local session="$1" #$1 is the current session folder where the monitoring takes place and it is defined by running "list_actions blablabla" where blablabla is a folder
    local dir
    local first
    dir=$(cat "$session/monitored_path") #this is the monitored folder's name
    first=$(ls "$session"/snapshots/*.tsv | head -n 1) #here is the oldest snapshot of this session (the start information i.e what files i had)

    awk -F'\t' -v OFS='\t' -v root="$dir" '
        FILENAME == ARGV[1] { known[$1] = 1; next } #checks the files i had before monitoring
        { path = substr($3 $4, length(root) + 2) } # gets the path of the file the event actioned on

        FNR == 1 { reading++ } #this checks whether im on the first line of the current file im checking
        reading == 1 {
            if ($2 ~ /^MOVED_TO/) arrives[$5] = 1  #only on the first reading im checking which files arrive in the monitored folder and are not moved outside
            next
        } 

        #ez logic
        $2 ~ /^CREATE/ && !(path in known){
            print $1, "created", path
            fresh[path] = 1
            known[path] = 1
        }
        $2 ~ /^CLOSE_WRITE/ {
            if (path in fresh) delete fresh[path]
            else print $1, "modified", path
        }

        $2 ~ /^DELETE/ && $2 !~ /^DELETE_SELF/ { #this handles deletion of folder inside the monitored folder as both would flag it and i want to keep only one
            if (path in fresh) delete fresh[path]
            print $1, "deleted", path
            delete known[path]
        }

        $2 ~ /^MOVED_FROM/ {
            if ($5 in arrives) from[$5] = path
            else print $1, "moved out", path
            delete known[path]
        }
        $2 ~ /^MOVED_TO/ {
            if (path in known) print $1, "modified", path # this also handles the case when the file is modified from the outside and it already exists, the file is still only modified and it is the only thing we care about, no need to make another case imo
            else if ($5 in from) print $1, "renamed", from[$5], path
            else print $1, "moved in", path
            known[path] = 1
        }

    ' "$first" "$session/events.tsv" "$session/events.tsv"
}
