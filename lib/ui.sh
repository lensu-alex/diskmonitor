# The dialog menus. No logic here, only calls to the other files.
# Guide: docs/09-ui.md

# How dialog gives us the answer:
#
#   answer=$(dialog ... 3>&1 1>&2 2>&3)
#
# dialog draws the window on the normal output and writes the answer on the error output.
# $( ) only catches the normal output, so 3>&1 1>&2 2>&3 swaps the two.
# dialog fails when the user presses Cancel or Esc, so "|| return 1" means "go back".

# message TEXT: shows a short text in a window
message() {
    dialog --title "Disk monitor" --msgbox "$1" 0 0 #0 0 means dialog chooses the height and the width
}

# show_text TITLE TEXT: shows a long text that can be scrolled
show_text() {
    local file
    file=$(mktemp) #textbox can only show a file, so we save the text in a temporary one
    printf '%s\n' "$2" > "$file"
    #almost as big as the terminal, because with 0 0 dialog cuts the title when the text is short
    dialog --title "$1" --exit-label "Back" --textbox "$file" "$(($(tput lines) - 4))" "$(($(tput cols) - 4))"
    rm "$file"
}

# type_folder START: lets the user type a path and prints it
type_folder() {
    local folder
    folder=$(dialog --title "Choose a folder" --inputbox "Path of the folder:" 8 70 "$1" 3>&1 1>&2 2>&3) || return 1
    if [ ! -d "$folder" ]; then
        message "This folder does not exist: $folder" >&2 #our normal output is caught by $( ), so the window is drawn on the error output
        return 1
    fi
    realpath "$folder" #the full path, the same way it is saved in monitored_path
}

# choose_folder: lets the user walk through the folders and prints the path of the chosen one
choose_folder() {
    local current choice code folder
    local folders options
    current=$(realpath "$HOME")

    while true; do
        #1 and 2 are always there, the subfolders start from 3
        options=(1 "[ Monitor this folder ]" 2 "[ Go up ]")
        folders=()
        for folder in "${current%/}"/*/; do
            [ -d "$folder" ] || continue #when there are no subfolders, the * stays as it is
            folders+=("$folder")
            options+=("$((${#folders[@]} + 2))" "$(basename "$folder")/")
        done

        choice=$(dialog --title "Choose a folder" --extra-button --extra-label "Type a path" \
            --menu "You are in: $current" 0 0 0 "${options[@]}" 3>&1 1>&2 2>&3)
        code=$? #0 is OK, 3 is the extra button, anything else is Cancel or Esc

        if [ "$code" -eq 3 ]; then
            type_folder "$current/" && return 0
            continue #wrong path or Cancel: back to the list
        fi
        [ "$code" -eq 0 ] || return 1

        case "$choice" in
            1) echo "$current"; return 0 ;;
            2) current=$(dirname "$current") ;;
            *) current=$(realpath "${folders[choice - 3]}") ;; #the array starts from 0
        esac
    done
}

# choose_session [running]: asks for a recording and prints its session folder
# With the word "running" it only shows the recordings that are still going.
choose_session() {
    local session label choice count=0
    local sessions=() options=()

    for session in "$DATA_DIR"/*/; do
        session="${session%/}" #remove the / at the end
        [ -f "$session/started" ] || continue #not a session, skip it
        if [ "${1:-}" = "running" ] && ! is_running "$session"; then continue; fi

        label="$(cat "$session/monitored_path"), $(date -d "@$(cat "$session/started")" '+%d %b %H:%M')"
        if is_running "$session"; then label="$label (recording now)"; fi

        count=$((count + 1))
        sessions[count]="$session"
        options=("$count" "$label" "${options[@]}") #we add it in front, so the newest is the first in the menu
    done

    if [ "$count" -eq 0 ]; then
        if [ "${1:-}" = "running" ]; then
            message "Nothing is being monitored now." >&2
        else
            message "There are no recordings yet. Start monitoring a folder first." >&2
        fi
        return 1
    fi

    choice=$(dialog --title "Choose a recording" --menu "Newest first:" 0 0 0 "${options[@]}" 3>&1 1>&2 2>&3) || return 1
    echo "${sessions[choice]}"
}

# save_report SESSION: asks for a file name and saves the report there
save_report() {
    local file report
    file="$HOME/report_$(basename "$1").txt" #the suggested name
    file=$(dialog --title "Save the report" --inputbox "File:" 8 70 "$file" 3>&1 1>&2 2>&3) || return 1
    file="${file/#\~/$HOME}" #the shell does not change ~ inside a variable, so we do it

    if [ -e "$file" ]; then
        dialog --title "Save the report" --yesno "$file already exists. Replace it?" 0 0 || return 1
    fi

    report=$(print_report "$1")
    if printf '%s\n' "$report" 2>/dev/null > "$file"; then
        message "Saved in $file"
    else
        message "Could not write $file"
    fi
}

# show_live SESSION: shows new events as they arrive
show_live() {
    local key
    while true; do
        clear
        echo "Live activity in $(cat "$1/monitored_path")   (press q to go back)"
        echo
        print_timeline "$1" | tail -n "$(($(tput lines) - 5))" #only the end, as much as fits on the screen
        if ! is_running "$1"; then echo; echo "The recording has stopped."; fi

        read -r -s -n 1 -t 2 key #waits at most 2 seconds for one key, then we draw everything again
        if [ "$key" = "q" ]; then break; fi
    done
}

# choose_snapshot SESSION QUESTION: asks for a moment and prints the snapshot file
choose_snapshot() {
    local file choice count=0
    local files=() options=()

    while IFS= read -r file; do
        count=$((count + 1))
        files[count]="$file"
        options+=("$count" "$(date -d "@$(basename "$file" .tsv)" '+%d %b %H:%M:%S')") #the file name is the time
    done < <(list_snapshots "$1")

    choice=$(dialog --title "Compare two moments" --menu "$2" 0 0 0 "${options[@]}" 3>&1 1>&2 2>&3) || return 1
    echo "${files[choice]}"
}

# compare_moments SESSION: asks for two moments and shows what is different
compare_moments() {
    local first second swap text
    if is_running "$1"; then take_snapshot "$1" > /dev/null; fi #so that "now" is in the list too

    if [ "$(list_snapshots "$1" | wc -l)" -lt 2 ]; then
        message "This recording has only one snapshot, so there is nothing to compare."
        return 1
    fi

    first=$(choose_snapshot "$1" "From:") || return 1
    second=$(choose_snapshot "$1" "To:") || return 1
    if [[ "$first" > "$second" ]]; then swap="$first"; first="$second"; second="$swap"; fi #always from old to new

    # $1 is what happened and $3 is the path (see compare.sh)
    text=$(compare_snapshots "$first" "$second" | awk -F'\t' '
        $1 == "modified" { printf "\"%s\" was modified\n", $3; next }
                         { printf "\"%s\" %s\n", $3, $1 }')
    show_text "Differences" "${text:-Nothing changed.}" #if text is empty, show "Nothing changed."
}

# show_disk SESSION: disk usage over time, as text bars, drawn again every 2 seconds like show_live
show_disk() {
    local key
    while true; do
        clear
        echo "How full the disk is   (press q to go back)"
        echo
        # the columns of disk.tsv: time, mount point, total, used, available, folder size (all in KB)
        awk -F'\t' '
            {
                percent = $4 * 100 / $3
                bar = ""
                for (i = 0; i < percent / 4; i++) bar = bar "#" # one # for every 4 percent, so at most 25
                printf "%s  %-25s %3d%%   folder: %.1f MB\n", strftime("%d %b %H:%M", $1), bar, percent, $6 / 1024
            }' "$1/disk.tsv" | tail -n "$(($(tput lines) - 5))" #only the newest, as much as fits on the screen
        if ! is_running "$1"; then echo; echo "The recording has stopped."; fi

        read -r -s -n 1 -t 2 key
        if [ "$key" = "q" ]; then break; fi
    done
}

# change_settings: asks for the settings and saves them, common.sh loads them next time
change_settings() {
    local interval ignore
    interval=$(dialog --title "Settings" --inputbox "Seconds between two disk measurements:" 8 60 "$INTERVAL" 3>&1 1>&2 2>&3) || return 1
    if ! [[ "$interval" =~ ^[1-9][0-9]*$ ]]; then
        message "The interval must be a whole number bigger than 0."
        return 1
    fi

    ignore=$(dialog --title "Settings" --inputbox "Files to ignore (regular expression):" 8 60 "$IGNORE" 3>&1 1>&2 2>&3) || return 1
    # grep answers 0 if it matches, 1 if it does not and 2 if the expression is wrong.
    # An expression that matches an empty text would ignore every file, so only 1 is good.
    grep -qE -- "$ignore" 2>/dev/null <<< ""
    if [ $? -ne 1 ]; then
        message "This expression is wrong or it would ignore every file."
        return 1
    fi

    INTERVAL="$interval"
    IGNORE="$ignore"
    mkdir -p "$DATA_DIR"
    printf '%s\n%s\n' "$INTERVAL" "$IGNORE" > "$DATA_DIR/settings" #line 1 is the interval, line 2 is what to ignore
    message "Saved. The new settings are used from the next recording."
}

# show_help: explains the menu
show_help() {
    show_text "Help" "This program watches a folder and tells you what changed in it.

1. Choose \"Start monitoring\" and pick a folder.
2. Work as usual. You can close this menu, the recording continues.
3. Choose \"View the report\" to see what changed.
4. Choose \"Recordings in progress\" to follow a recording live or to stop it.

In the report:
  +  the file appeared
  -  the file disappeared
  *  the file was modified

Keys: arrows to move, Tab to change the button, Enter to choose, Esc to go back."
}

# running_sessions: prints the session folder of every recording that is still going
running_sessions() {
    local session
    for session in "$DATA_DIR"/*/; do
        session="${session%/}"
        if is_running "$session"; then echo "$session"; fi
    done
}

# running_text: what is being recorded now, for the top of the menu and the question at the exit
# After it we use $'\n' (a real new line): if dialog finds "\n" in a text, it joins all the real lines.
running_text() {
    local session shown=0
    local sessions=()
    mapfile -t sessions < <(running_sessions) #one line = one element of the array

    if [ "${#sessions[@]}" -eq 0 ]; then
        echo "Nothing is being recorded now."
        return
    fi

    echo "Recording now (${#sessions[@]}):"
    for session in "${sessions[@]}"; do
        if [ "$shown" -eq 5 ]; then #a long list would not fit on the screen
            echo "  and $((${#sessions[@]} - 5)) more"
            break
        fi
        echo "  $(cat "$session/monitored_path"), since $(format_time "$(cat "$session/started")")"
        shown=$((shown + 1))
    done
}

# manage_session SESSION: the menu of one recording that is still going
manage_session() {
    local choice
    while is_running "$1"; do
        choice=$(dialog --title "Recording in progress" --cancel-label "Back" \
            --menu "$(cat "$1/monitored_path"), since $(format_time "$(cat "$1/started")")" 0 0 0 \
            1 "Live activity" \
            2 "View the report" \
            3 "Disk usage over time" \
            4 "Compare two moments" \
            5 "Take a snapshot now" \
            6 "Stop this recording" 3>&1 1>&2 2>&3) || return

        case "$choice" in
            1) show_live "$1" ;;
            2) show_text "Report" "$(print_report "$1")" ;;
            3) show_disk "$1" ;;
            4) compare_moments "$1" ;;
            5) message "$(cmd_snapshot "$(cat "$1/monitored_path")" 2>&1)" ;;
            6) message "$(cmd_stop "$(cat "$1/monitored_path")" 2>&1)" ;; #now it is not running, so the loop ends
        esac
    done
}

# stop_sessions SESSION...: stops all the recordings it gets
stop_sessions() {
    local session
    for session in "$@"; do
        cmd_stop "$(cat "$session/monitored_path")" > /dev/null 2>&1
    done
}

# choose_stop SESSION...: asks which of these recordings to stop and stops them; fails for Back or Esc
choose_stop() {
    local sessions=("$@") options=() chosen=()
    local i choice code

    for i in "${!sessions[@]}"; do #the positions: 0 1 2 ...
        options+=("$((i + 1))" "$(cat "${sessions[i]}/monitored_path")" off) #off = not selected at the start
    done

    while true; do
        choice=$(dialog --title "Stop recordings" --ok-label "Stop selected" --cancel-label "Back" \
            --extra-button --extra-label "Stop all" \
            --checklist "Select with Space. The others keep recording after you exit." 0 0 0 "${options[@]}" 3>&1 1>&2 2>&3)
        code=$?
        if [ "$code" -eq 3 ]; then stop_sessions "${sessions[@]}"; return 0; fi
        [ "$code" -eq 0 ] || return 1

        if [ -z "$choice" ]; then
            message "Nothing is selected. Select a recording with Space, or choose \"Stop all\"."
            continue
        fi
        for i in $choice; do chosen+=("${sessions[i - 1]}"); done #choice looks like: 1 3
        stop_sessions "${chosen[@]}"
        return 0
    done
}

# confirm_exit: asks what to do with the recordings in progress; fails if the user wants to stay in the menu
confirm_exit() {
    local sessions label
    while true; do
        mapfile -t sessions < <(running_sessions)
        [ "${#sessions[@]}" -gt 0 ] || return 0 #nothing to ask

        label="Stop and exit"
        if [ "${#sessions[@]}" -gt 1 ]; then label="Choose what to stop"; fi

        dialog --title "Exit" --yes-label "$label" --no-label "Keep recording" \
            --extra-button --extra-label "Back" \
            --yesno "$(running_text)"$'\n\n'"Do you want to stop recording before you exit?" 0 0
        case $? in
            0) if [ "${#sessions[@]}" -eq 1 ]; then
                   stop_sessions "${sessions[@]}"
                   return 0
               fi
               choose_stop "${sessions[@]}" && return 0 ;; #Back: the loop asks the first question again
            1) return 0 ;; #the watchers work in the background, so they continue without the menu
            *) return 1 ;; #Back or Esc
        esac
    done
}

# main_menu: shows the menu until the user chooses exit
main_menu() {
    local choice folder session
    need_command dialog dialog

    while true; do
        # Cancel and Esc count as Exit
        choice=$(dialog --title "Disk monitor" --cancel-label "Exit" --menu "$(running_text)"$'\n\n'"What do you want to do?" 0 0 0 \
            1 "Start monitoring" \
            2 "Recordings in progress" \
            3 "View the report" \
            4 "Save the report" \
            5 "Compare two moments" \
            6 "Disk usage over time" \
            7 "Settings" \
            8 "Help" \
            0 "Exit" 3>&1 1>&2 2>&3) || choice=0

        # && means "only if the user chose something", so Cancel always comes back to the menu
        # cmd_start and cmd_stop are in monitor.sh, 2>&1 shows their errors in the window too
        case "$choice" in
            1) folder=$(choose_folder) && message "$(cmd_start "$folder" 2>&1)" ;;
            2) session=$(choose_session running) && manage_session "$session" ;;
            3) session=$(choose_session) && show_text "Report" "$(print_report "$session")" ;;
            4) session=$(choose_session) && save_report "$session" ;;
            5) session=$(choose_session) && compare_moments "$session" ;;
            6) session=$(choose_session) && show_disk "$session" ;;
            7) change_settings ;;
            8) show_help ;;
            0) confirm_exit && break ;;
        esac
    done
    clear #so no pieces of the menu are left on the screen
}
