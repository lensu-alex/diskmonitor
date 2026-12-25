# Student A: exactly what to write

Student B's half is finished (`common.sh`, `compare.sh`, `events.sh`, `report.sh`, `ui.sh`) and it calls
your functions by name. If every function below does **exactly** what this page says, the two halves
fit together without changing anything in B's files.

If this page and another guide disagree, **this page is right**. The guides show how to write each step.

## Before you start

```bash
git switch main && git pull
git switch -c branch-a
sudo apt install inotify-tools dialog gawk
```

You write 4 files, in this order: `lib/snapshot.sh`, `lib/disk.sh`, `lib/watcher.sh`, `monitor.sh`.
In `monitor.sh` you replace only the five `cmd_...` lines. The rest of that file stays as it is.

Do not edit B's files. If you think one of them is wrong, tell B.

## Words used here

- **SESSION**: the full path of a session folder, without `/` at the end,
  e.g. `/home/ana/.diskmonitor/2026-12-25_14-00-05_Documents`.
- **FOLDER**: the folder the user wants to monitor.
- **prints**: writes on the normal output. Print only what this page says: B's code reads it.
- **fails**: returns a number different from 0. **Succeeds**: returns 0.

## Functions you already have (from `common.sh`)

| Function | Use it for |
|---|---|
| `die "message"` | every error: it prints `Error: message` and exits |
| `need_command inotifywait inotify-tools` | check that a program is installed |
| `is_running SESSION` | succeeds if the watcher is alive |
| `running_session FOLDER` | prints the SESSION that is recording FOLDER now; fails if there is none |
| `last_session FOLDER` | prints the newest SESSION of FOLDER; fails if there is none |
| `format_time SECONDS` | `1797940800` becomes `14:00` |
| `$DATA_DIR`, `$INTERVAL`, `$IGNORE` | the settings, always filled in |

For `running_session` and `last_session`, FOLDER must be the full path, from `realpath`.

## The files you create in SESSION

The names must be exactly these. "One value" means one line with only that value.

| Name | Content | Written by | When |
|---|---|---|---|
| `monitored_path` | one value: the full path from `realpath`, no `/` at the end | `cmd_start` | before the watcher starts |
| `started` | one value: `date +%s` | `cmd_start` | before the watcher starts |
| `events.tsv` | starts empty (`touch`), then one line per event | `cmd_start`, then `run_watcher` | before the watcher starts |
| `snapshots/` | folder with the snapshots | `cmd_start` | before the watcher starts |
| `pid` | one value: process number of the watcher | `cmd_start` | right after starting the watcher |
| `inotify.pid` | one value: process number of `inotifywait` | `run_watcher` | at the start |
| `watcher.log` | the messages of `inotifywait` | `run_watcher` | at the start |
| `disk.tsv` | one line per measurement | `sample_disk` | first line **before** `ready` |
| `ready` | empty file | `run_watcher` | after the first snapshot and the first disk line |
| `stopped` | one value: `date +%s` | `cmd_stop`, or `run_watcher` if the folder was deleted | **last**, after the final snapshot |

The session folder is named `$(date +%Y-%m-%d_%H-%M-%S)_$(basename "$dir")`. Do not change the order of the
date: B finds the newest session by sorting the names.

The columns of `snapshots/*.tsv`, `events.tsv` and `disk.tsv` are in [00-formats.md](00-formats.md). No header
line, one tab between columns, no spaces added.

## 1. `lib/snapshot.sh` ([guide](02-snapshot.md))

### `take_snapshot SESSION`

- **Does:** saves the list of everything in the monitored folder in `SESSION/snapshots/TIME.tsv`, where TIME
  is `date +%s`.
- **Prints:** one line, the full path of the new file.
- **Must:**
  - never replace an existing snapshot. If the file exists, wait until the next second:
    ```bash
    file="$1/snapshots/$(date +%s).tsv"
    while [ -e "$file" ]; do sleep 0.2; file="$1/snapshots/$(date +%s).tsv"; done
    ```
  - sort with `LC_ALL=C sort`
  - skip the files that match `$IGNORE`
  - if the monitored folder does not exist, save an empty file and show no error
- **B uses it in:** the report and "Compare two moments", while the recording is running.

### `list_snapshots SESSION`

- **Prints:** the full path of every snapshot, one per line, **oldest first**. Nothing else.

## 2. `lib/disk.sh` ([guide](03-disk.md))

### `sample_disk SESSION`

- **Does:** adds exactly one line, with 6 columns, to `SESSION/disk.tsv`. All sizes are in KB.
- **Prints:** nothing.
- **Must:** if the monitored folder does not exist, add nothing and succeed.

### `disk_change SESSION`

- **Prints:** exactly one line with 4 values, with one tab between them:

  | mount point | % full in the first line | % full in the last line | folder change in KB |
  |---|---|---|---|
  | `/` | `61` | `62` | `12288` |

- **Must:** print whole numbers only: no `%`, no `+`, no unit. The last one is negative if the folder got
  smaller (`-500`) and `0` if nothing changed. No value may be empty.
- It must also work when `disk.tsv` has only one line.

## 3. `lib/watcher.sh` ([guide](04-watcher.md))

### `run_watcher SESSION`

- **Does:** records until it is stopped. It runs in the background, started by `cmd_start`.
- **Prints:** nothing that matters, `cmd_start` throws it away.
- **Must**, in this order:
  1. start `inotifywait`, with its messages going to `watcher.log`
  2. wait for `Watches established` in `watcher.log`
  3. call `take_snapshot`, then `sample_disk`
  4. create `ready`
  5. add every event to `events.tsv`, in the order it arrives
- **Must**, all the time:
  - call `sample_disk` every `$INTERVAL` seconds, and once when 2 quiet seconds follow some changes
  - call `scan_new_folder` for every `CREATE,ISDIR`
  - write the event name exactly as `inotifywait` gives it (`CLOSE_WRITE,CLOSE`, `CREATE,ISDIR`)
  - write `0` as the move ID for events that are not moves (`%c` already does this)
- **When it receives `kill`:** stops `inotifywait` too and removes `ready`. It does **not** take the last
  snapshot and does **not** write `stopped`: that is the job of `cmd_stop`.
- **When the monitored folder itself is deleted** (`DELETE_SELF` with the directory `monitored_path` + `/`):
  calls `take_snapshot`, writes `stopped`, and ends.

### `scan_new_folder SESSION FOLDER`

- **Does:** adds one line to `events.tsv` for everything that is already inside FOLDER: `CREATE,ISDIR` for folders
  and `CREATE` for the rest, with the move ID `0`.
- The same `CREATE` may appear twice. That is allowed: `events.sh` ignores the second one. A missing `CREATE`
  is **not** allowed.

## 4. `monitor.sh` ([guide](05-monitor.md))

The menu calls `cmd_start FOLDER` and `cmd_stop FOLDER`, and shows whatever they print in a window. So:

- on success, print **one** line, the one from the table
- on error, use `die`
- never ask the user anything and never use `clear`

| Function | On success prints | Errors (with `die`) |
|---|---|---|
| `cmd_start FOLDER` | `Monitoring started: /full/path` | the folder does not exist; it is already monitored; it contains `$DATA_DIR` or is inside it; too many folders for the inotify limit; the watcher did not start (show the last line of `watcher.log`) |
| `cmd_stop FOLDER` | `Monitoring stopped: /full/path` | the folder is not monitored |
| `cmd_status` | one line per running session: `/full/path, since 14:00`, or `Nothing is being monitored` | none |
| `cmd_snapshot FOLDER` | `Snapshot saved` | the folder is not monitored |
| `cmd_report FOLDER` | what `print_report SESSION` prints, nothing added | the folder was never monitored |

### `cmd_start` must

- start the watcher with exactly this line. Without the `> /dev/null 2>&1` part, **the menu freezes**, because it
  waits for the watcher to finish:

  ```bash
  ( cd / && run_watcher "$session" ) < /dev/null > /dev/null 2>&1 &
  echo $! > "$session/pid"
  ```

- return only after `ready` exists. If `is_running "$session"` fails while waiting, use `die`.

### `cmd_stop` must, in this order

1. `kill` the process in `pid`
2. wait until it is really gone
3. `take_snapshot "$session" > /dev/null` (it prints a path, and the user must not see it)
4. `sample_disk "$session"`
5. write `stopped`

### `cmd_stop`, `cmd_snapshot` and `cmd_report` must

- get the full path with `realpath -m "$1"`, which also works when the folder was deleted
- `cmd_report` uses `last_session`; the other two use `running_session`

## Check your work

Do this when everything is written. Every answer must match.

```bash
export DATA_DIR=/tmp/check_data
mkdir -p "/tmp/check me"
echo draft > "/tmp/check me/draft.txt"

./monitor.sh start "/tmp/check me"     # Monitoring started: /tmp/check me
./monitor.sh start "/tmp/check me"     # Error: ... already monitored
./monitor.sh status                    # /tmp/check me, since HH:MM

mv "/tmp/check me/draft.txt" "/tmp/check me/final.txt"
echo new > "/tmp/check me/new file.txt"
mkdir -p "/tmp/check me/a/b/c"
sleep 3

./monitor.sh stop "/tmp/check me"      # Monitoring stopped: /tmp/check me
./monitor.sh status                    # Nothing is being monitored
pgrep -a inotifywait                   # no line with "check me"
./monitor.sh report "/tmp/check me"
```

The report must be this. Only the times, the folder size and the disk numbers can be different:

```
Monitored check me from 14:00 to 14:00
Changes: 5 appeared, 1 disappeared, 0 modified
Folder size: +16K. Disk /: 35% -> 35% full

FILES
  + a
  + a/b
  + a/b/c
  - draft.txt
  + final.txt
  + new file.txt

TIMELINE
14:00  "draft.txt" was renamed to "final.txt"
14:00  "new file.txt" was created
14:00  "a" was created
14:00  "a/b" was created
14:00  "a/b/c" was created
```

Then open `./monitor.sh menu` and try every option. Finish with:

```bash
unset DATA_DIR
rm -r /tmp/check_data "/tmp/check me"
```
