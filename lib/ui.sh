# The dialog menus. No logic here, only calls to the other files.
# Guide: docs/09-ui.md
#
# In this file:
#   1. small helpers      ask, message, show_text, live_screen, all_sessions, running_sessions
#   2. choosing things    choose_folder, choose_session, choose_snapshot
#   3. the screens        show_live, show_disk, compare_moments, save_report, change_settings, show_help
#   4. the menus          manage_session, main_menu
#   5. the exit           confirm_exit, choose_stop


# ---------- 1. Small helpers ----------

# ask DIALOG_OPTIONS...: shows a dialog window and prints the answer
# dialog writes the answer on the error output, but $( ) reads only the normal output, so we swap them.
# It fails when the user presses Cancel or Esc, so "|| return 1" after it means "go back".
ask() {
    dialog "$@" 3>&1 1>&2 2>&3
}

# message TEXT: shows a short text in a window
# It is drawn on the error output, so it is visible even inside $( ).
message() {
    dialog --title "Disk monitor" --msgbox "$1" 0 0 >&2     # 0 0 = dialog chooses the size
}

# show_text TITLE TEXT: shows a long text that can be scrolled
show_text() {
    local file
    file=$(mktemp)      # --textbox can only show a file
    printf '%s\n' "$2" > "$file"
    dialog --title "$1" --exit-label "Back" --textbox "$file" "$(($(tput lines) - 4))" "$(($(tput cols) - 4))"
    rm "$file"
}

# live_screen TITLE FUNCTION SESSION: shows what FUNCTION prints, again every 2 seconds, until q is pressed
live_screen() {
    local key=""
    while [ "$key" != "q" ]; do
        clear
        printf '%s   (press q to go back)\n\n' "$1"
        "$2" "$3" | tail -n "$(($(tput lines) - 5))"        # only the newest lines, as many as fit
        if ! is_running "$3"; then printf '\nThe recording has stopped.\n'; fi

        read -r -s -n 1 -t 2 key        # waits at most 2 seconds for one key
    done
}

# all_sessions: prints every session, oldest first (their names start with the date)
all_sessions() {
    local session
    for session in "$DATA_DIR"/*/; do
        session="${session%/}"      # without the / at the end
        if [ -f "$session/started" ]; then echo "$session"; fi
    done
}

# running_sessions: prints only the sessions that are recording now
running_sessions() {
    local session
    all_sessions | while IFS= read -r session; do
        if is_running "$session"; then echo "$session"; fi
    done
}

# folder_of SESSION: the folder that is recorded
folder_of() {
    cat "$1/monitored_path"
}

# title_of SESSION: /home/ana/docs, since 14:05
title_of() {
    echo "$(folder_of "$1"), since $(format_time "$(cat "$1/started")")"
}


# ---------- 2. Choosing things ----------

# type_folder START: lets the user type a path and prints it
type_folder() {
    local folder
    folder=$(ask --title "Choose a folder" --inputbox "Path of the folder:" 8 70 "$1") || return 1
    if [ ! -d "$folder" ]; then
        message "This folder does not exist: $folder"
        return 1
    fi
    realpath "$folder"
}

# choose_folder: lets the user walk through the folders and prints the chosen one
choose_folder() {
    local current choice code folder folders options
    current=$(realpath "$HOME")

    while true; do
        folders=()
        options=(1 "[ Monitor this folder ]" 2 "[ Go up ]")
        for folder in "${current%/}"/*/; do
            [ -d "$folder" ] || continue        # no subfolders
            folders+=("$folder")
            options+=("$((${#folders[@]} + 2))" "$(basename "$folder")/")       # numbered from 3
        done

        choice=$(ask --title "Choose a folder" --extra-button --extra-label "Type a path" \
            --menu "You are in: $current" 0 0 0 "${options[@]}")
        code=$?     # 0 = OK, 3 = the extra button, anything else = Cancel or Esc

        if [ "$code" -eq 3 ]; then
            type_folder "$current/" && return
            continue
        fi
        [ "$code" -eq 0 ] || return 1

        case "$choice" in
            1) echo "$current"; return ;;
            2) current=$(dirname "$current") ;;
            *) current=$(realpath "${folders[choice - 3]}") ;;
        esac
    done
}

# choose_session [running]: asks for a recording and prints its session
# With the word "running" it shows only the recordings in progress.
choose_session() {
    local session sessions label choice
    local options=()

    if [ "${1:-}" = "running" ]; then
        mapfile -t sessions < <(running_sessions | tac)     # one line = one element, tac = newest first
    else
        mapfile -t sessions < <(all_sessions | tac)
    fi

    if [ "${#sessions[@]}" -eq 0 ]; then
        message "There is nothing to show. Start monitoring a folder first."
        return 1
    fi

    for session in "${sessions[@]}"; do
        label="$(folder_of "$session"), $(date -d "@$(cat "$session/started")" '+%d %b %H:%M')"
        if is_running "$session"; then label="$label (recording now)"; fi
        options+=("$((${#options[@]} / 2 + 1))" "$label")       # every option is a number and a label
    done

    choice=$(ask --title "Choose a recording" --menu "Newest first:" 0 0 0 "${options[@]}") || return 1
    echo "${sessions[choice - 1]}"      # the menu counts from 1, the array from 0
}

# choose_snapshot SESSION QUESTION: asks for a moment and prints its snapshot file
choose_snapshot() {
    local file files choice
    local options=()
    mapfile -t files < <(list_snapshots "$1")

    for file in "${files[@]}"; do       # the name of the file is the time
        options+=("$((${#options[@]} / 2 + 1))" "$(date -d "@$(basename "$file" .tsv)" '+%d %b %H:%M:%S')")
    done

    choice=$(ask --title "Compare two moments" --menu "$2" 0 0 0 "${options[@]}") || return 1
    echo "${files[choice - 1]}"
}


# ---------- 3. The screens ----------

# show_live SESSION: the timeline, while it is being recorded
show_live() {
    live_screen "Live activity in $(folder_of "$1")" print_timeline "$1"
}

# show_disk SESSION: how full the disk was over time
show_disk() {
    live_screen "How full the disk is" print_disk_bars "$1"
}

# print_disk_bars SESSION: one line with a bar for every disk measurement
# The columns of disk.tsv: time, mount point, total, used, available, folder size (all in KB)
print_disk_bars() {
    awk -F'\t' '{
        percent = $4 * 100 / $3
        bar = ""
        for (i = 0; i < percent / 4; i++) bar = bar "#"     # one # for every 4 percent
        printf "%s  %-25s %3d%%   folder: %.1f MB\n", strftime("%d %b %H:%M", $1), bar, percent, $6 / 1024
    }' "$1/disk.tsv"
}

# compare_moments SESSION: asks for two moments and shows what is different
compare_moments() {
    local first second old new text
    if is_running "$1"; then take_snapshot "$1" > /dev/null; fi     # so that "now" is in the list too

    if [ "$(list_snapshots "$1" | wc -l)" -lt 2 ]; then
        message "This recording has only one snapshot, so there is nothing to compare."
        return 1
    fi

    first=$(choose_snapshot "$1" "From:") || return 1
    second=$(choose_snapshot "$1" "To:") || return 1

    old="$first"; new="$second"
    if [[ "$first" > "$second" ]]; then old="$second"; new="$first"; fi

    # the columns of compare_snapshots: what happened, type, path
    text=$(compare_snapshots "$old" "$new" | awk -F'\t' '
        $1 == "modified" { printf "\"%s\" was modified\n", $3; next }
                         { printf "\"%s\" %s\n", $3, $1 }')
    show_text "Differences" "${text:-Nothing changed.}"
}

# save_report SESSION: asks for a file name and saves the report there
save_report() {
    local file report
    file=$(ask --title "Save the report" --inputbox "File:" 8 70 "$HOME/report_$(basename "$1").txt") || return 1
    file="${file/#\~/$HOME}"        # turns ~ into the home folder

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

# change_settings: asks for the settings and saves them, common.sh loads them next time
change_settings() {
    local interval ignore
    interval=$(ask --title "Settings" --inputbox "Seconds between two disk measurements:" 8 60 "$INTERVAL") || return 1
    if ! [[ "$interval" =~ ^[1-9][0-9]*$ ]]; then
        message "The interval must be a whole number bigger than 0."
        return 1
    fi

    ignore=$(ask --title "Settings" --inputbox "Files to ignore (regular expression):" 8 60 "$IGNORE") || return 1
    # We try the expression on an empty text. grep returns:
    #   0 = it matches, so it would ignore every file    1 = good    2 = the expression is wrong
    grep -qE -- "$ignore" 2>/dev/null <<< ""
    if [ $? -ne 1 ]; then
        message "This expression is wrong or it would ignore every file."
        return 1
    fi

    INTERVAL="$interval"
    IGNORE="$ignore"
    mkdir -p "$DATA_DIR"
    printf '%s\n%s\n' "$INTERVAL" "$IGNORE" > "$DATA_DIR/settings"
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


# ---------- 4. The menus ----------

# running_text: what is being recorded now
running_text() {
    local session sessions
    mapfile -t sessions < <(running_sessions)

    if [ "${#sessions[@]}" -eq 0 ]; then
        echo "Nothing is being recorded now."
        return
    fi

    echo "Recording now (${#sessions[@]}):"
    for session in "${sessions[@]:0:5}"; do     # only the first 5, so the window fits on the screen
        echo "  $(title_of "$session")"
    done
    if [ "${#sessions[@]}" -gt 5 ]; then echo "  and $((${#sessions[@]} - 5)) more"; fi
}

# manage_session SESSION: the menu of one recording in progress
manage_session() {
    local choice folder
    folder=$(folder_of "$1")

    while is_running "$1"; do       # after "Stop" it is not running, so the menu closes
        choice=$(ask --title "Recording in progress" --cancel-label "Back" --menu "$(title_of "$1")" 0 0 0 \
            1 "Live activity" \
            2 "View the report" \
            3 "Disk usage over time" \
            4 "Compare two moments" \
            5 "Take a snapshot now" \
            6 "Stop this recording") || return

        case "$choice" in
            1) show_live "$1" ;;
            2) show_text "Report" "$(print_report "$1")" ;;
            3) show_disk "$1" ;;
            4) compare_moments "$1" ;;
            5) message "$(cmd_snapshot "$folder" 2>&1)" ;;
            6) message "$(cmd_stop "$folder" 2>&1)" ;;
        esac
    done
}

# main_menu: shows the menu until the user chooses exit
main_menu() {
    local choice folder session text
    need_command dialog dialog

    while true; do
        text="$(running_text)"$'\n\n'"What do you want to do?"      # $'\n' is a new line
        choice=$(ask --title "Disk monitor" --cancel-label "Exit" --menu "$text" 0 0 0 \
            1 "Start monitoring" \
            2 "Recordings in progress" \
            3 "View the report" \
            4 "Save the report" \
            5 "Compare two moments" \
            6 "Disk usage over time" \
            7 "Settings" \
            8 "Help" \
            0 "Exit") || choice=0       # the Exit button and Esc

        # a && b: b runs only if the user chose something in a
        # 2>&1: the errors of cmd_start are shown in the window too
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
    clear
}


# ---------- 5. The exit ----------

# confirm_exit: asks what to do with the recordings in progress
# Succeeds if the program can close, fails if the user wants to stay in the menu.
confirm_exit() {
    local sessions text stop_label
    while true; do
        mapfile -t sessions < <(running_sessions)
        [ "${#sessions[@]}" -gt 0 ] || return 0

        stop_label="Stop and exit"
        if [ "${#sessions[@]}" -gt 1 ]; then stop_label="Choose what to stop"; fi

        text="$(running_text)"$'\n\n'"Do you want to stop recording before you exit?"
        dialog --title "Exit" --yes-label "$stop_label" --no-label "Keep recording" \
            --extra-button --extra-label "Back" --yesno "$text" 0 0
        case $? in
            0) choose_stop "${sessions[@]}" && return 0 ;;      # if it fails (Back), we ask again
            1) return 0 ;;      # the watchers continue in the background
            *) return 1 ;;      # Back or Esc
        esac
    done
}

# choose_stop SESSION...: asks which recordings to stop and stops them; with only one it does not ask
choose_stop() {
    local sessions=("$@") options=()
    local session number numbers code

    if [ "$#" -eq 1 ]; then
        stop_sessions "$1"
        return 0
    fi

    for session in "${sessions[@]}"; do
        options+=("$((${#options[@]} / 3 + 1))" "$(folder_of "$session")" off)      # off = not selected
    done

    while true; do
        numbers=$(ask --title "Stop recordings" --ok-label "Stop selected" --cancel-label "Back" \
            --extra-button --extra-label "Stop all" \
            --checklist "Select with Space. The others keep recording after you exit." 0 0 0 "${options[@]}")
        code=$?     # 0 = Stop selected, 3 = Stop all, anything else = Back or Esc

        if [ "$code" -eq 3 ]; then
            stop_sessions "${sessions[@]}"
            return 0
        fi
        [ "$code" -eq 0 ] || return 1

        if [ -n "$numbers" ]; then      # for example: 1 3
            for number in $numbers; do stop_sessions "${sessions[number - 1]}"; done
            return 0
        fi
        message "Nothing is selected. Select a recording with Space, or choose \"Stop all\"."
    done
}

# stop_sessions SESSION...: stops all the recordings it gets
stop_sessions() {
    local session
    for session in "$@"; do
        cmd_stop "$(folder_of "$session")" > /dev/null 2>&1
    done
}
