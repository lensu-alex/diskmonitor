# File&DiskUsageMonitorInotify

The assignment, the full plan and the `inotifywait` behaviour already tested.
For how to write each file, start with the [README](README.md).

## Assignment (original text)

> **11. File&DiskUsageMonitorInotify (2 students)** – Write a shell program (script) that implements
> the File&DiskUsageMonitor functionality above without using typescript logging, but the Linux
> inotify interface to monitor file and directory changes and display the differences recorded over
> time, respectively the variation in disk space usage.
> N.B. Use the commands that implement the functionality of the inotify interface, not the
> programming API (ie, write a shell program, not a C program).

Requirements inherited from project 10 (File&DiskUsageMonitor):

- Report files/directories that appeared or disappeared over time. `diff` may be used, but the
  differences must be shown in a form accessible to a non-professional user.
- Analyze disk space usage as reported by `df`.
- Provide a graphical interface (e.g. ncurses-based, or `dialog` / `whiptail`).

## Hard constraints

- Shell script only. Use `inotifywait` (package `inotify-tools`), never the inotify C API.
- Do not use `script` / typescript recordings.
- Never show raw `diff` output to the user.

## Architecture

Two independent parts that communicate only through files:

- **Watcher**: background process that records file events and disk usage.
- **Interface**: reads the records and displays them. Monitoring continues after it closes.

Three kinds of recorded data:

| Data | Answers |
|---|---|
| Snapshots (full file list at one moment) | What differs between A and B? |
| Event log | What happened in between, and when? |
| Disk history (`df` samples) | How did disk space change? |

Both snapshots and events are needed: a file created and then deleted appears only in the log, and
changes made while the watcher is off appear only when comparing snapshots.

Store recorded data outside the monitored directory (e.g. `~/.diskmonitor/`, one folder per
session). Otherwise the watcher logs its own writes in an endless loop.

## Planned structure

```
diskmonitor/
├── monitor.sh       entry point: start | stop | status | report | menu
├── lib/
│   ├── common.sh    settings, error messages, size and time formatting
│   ├── snapshot.sh  records the full state of a directory
│   ├── watcher.sh   runs inotifywait, writes the event log
│   ├── disk.sh      samples df, calculates changes
│   ├── events.sh    turns raw events into meaningful actions
│   ├── compare.sh   compares two snapshots
│   ├── report.sh    writes readable text
│   └── ui.sh        dialog menus (no logic here, only calls to the other files)
├── tests/           test scenarios and expected results
└── README.md
```

## Data formats (to be finalized first)

One record per line, tab-separated:

- Snapshot: path, type, permissions, owner, size, modified time
- Event: time, event type, directory, file name, move ID
- Disk sample: time, mount point, total, used, available (KB)

## Steps

1. **Formats**: finalize the formats above and the `monitor.sh` commands.
2. **Snapshots**: use `find` or `stat` with a chosen output format rather than parsing `ls -l`.
   Take one at start, one at stop, and one on request.
3. **Watcher**: `inotifywait` with `-m -r` and a custom format. Events: `create`, `delete`,
   `close_write`, `moved_from`, `moved_to`, `attrib`, `delete_self`.
   Wait for "Watches established" *before* taking the first snapshot, so no change is lost.
4. **Start / stop / status**: save the PID, detect stale PID files, refuse to monitor the same
   directory twice. Stop also takes a final snapshot and a final `df` sample.
5. **Disk usage**: sample `df` at start, at stop, every N seconds, and once after a burst of events
   ends. `df` covers the whole filesystem, so also show the directory's own size (`du`) and label
   the two clearly.
6. **Events into actions**:
   - `create` + `close_write` → created
   - `moved_from` + `moved_to` with the same ID → renamed or moved
   - only `moved_from` → moved out of the folder
   - only `moved_to` → moved into the folder
   - temporary file renamed over an existing file → modified
7. **Compare and report**: sort by path, use `diff`, classify as appeared / disappeared / modified.
   Put a summary first, then the timeline, with an option to save.
8. **Interface** (`dialog`): start/stop, live activity, compare two moments, disk usage over time
   (text bars), view/save report, settings (directory, interval, ignored files), help, exit.
9. **Tests, README, demo**: a script performs known actions and the report must match. The same
   script can be the live demo.

**First milestone:** start, create a file, stop, and see it in a plain text report. Get this working
before building the interface.

Example of the report style:

```
Monitored Documents from 14:00 to 15:30
3 files appeared, 1 disappeared, 2 were modified
Folder size: +12 MB. Disk /: 61% -> 62% full

14:05  "draft.txt" was renamed to "final.txt"
```

## Tested inotifywait behaviour (version 3.22.6.0)

Check the installed version with `inotifywait --help`; other versions may differ.

- `--format` with `%c` prints a move ID. Both halves of a rename had the same value; events that were
  not moves printed `0`.
- A file moved out of the tree gives only `MOVED_FROM`; one moved in gives only `MOVED_TO`.
- Directory events carry `ISDIR`, e.g. `CREATE,ISDIR`.
- `close_write` is printed as `CLOSE_WRITE,CLOSE`, so match on part of the event field.
- `modify` fired 3 times for a single 5 MB write; `close_write` fired once.
- **Race:** `mkdir -p a/b/c` reported only `a`. When a directory appears, scan its contents and add
  what is missing, without duplicating entries that were also reported as events.
- `sed -i` creates a temporary file (`sedXXXXXX`) and renames it over the original.
- **Orphan process:** killing a script that pipes `inotifywait` into a loop left `inotifywait`
  running. Stop must end `inotifywait` itself too.
- **Deleted root:** after the monitored directory was deleted, `inotifywait` printed `DELETE_SELF`
  and kept running silently instead of exiting.
- **Started from inside the monitored directory:** if that directory is then deleted, `DELETE_SELF`
  never arrives. The watcher must `cd /` first.
- For a directory that does not exist, it prints an error and exits with code 1.

## Other problems to handle

- Watch limit: compare `/proc/sys/fs/inotify/max_user_watches` with the number of directories before
  starting, and show a clear message.
- Event queue overflow: take a new snapshot to recover the correct state.
- File names with spaces: quote variables everywhere.
- Missing `inotifywait` or `dialog`: check at launch and show the install command.

## Proposed work split

| Phase | Student A: recording | Student B: presenting |
|---|---|---|
| 1 | Formats (together) | Formats (together) |
| 2 | Snapshots | Compare, using handmade snapshots |
| 3 | Watcher, start/stop | Events into actions, using a handmade log |
| 4 | Disk sampling | Report |
| 5 | Problems listed above | Interface |
| 6 | Tests, README, rehearsal (together) | Tests, README, rehearsal (together) |

## Not decided yet

- Who is Student A and who is Student B
- Deadline and submission format
- Linux distribution used for development and for the presentation
- Language of the interface and README (English or Romanian)
