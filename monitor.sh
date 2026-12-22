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

cmd_start()    { todo cmd_start; }
cmd_stop()     { todo cmd_stop; }
cmd_status()   { todo cmd_status; }
cmd_snapshot() { todo cmd_snapshot; }
cmd_report()   { todo cmd_report; }

case "${1:-}" in
    start)    cmd_start "${2:-}" ;;
    stop)     cmd_stop "${2:-}" ;;
    status)   cmd_status ;;
    snapshot) cmd_snapshot "${2:-}" ;;
    report)   cmd_report "${2:-}" ;;
    menu)     main_menu ;;
    *)        usage ;;
esac
