# 4. `lib/watcher.sh`: listens for changes

> **Student A:** the exact rules for these functions are in [student-a.md](student-a.md). If the two pages disagree, that one is right.

**In one sentence:** the camera; it stays in the background and writes down every change.

**Needs:** `common.sh`, `snapshot.sh`, `disk.sh`

This is the hardest file. Go slowly, and test after each step.

## First, play with inotifywait

Open two terminals. In the first one:

```bash
mkdir -p /tmp/watched
inotifywait -m -r /tmp/watched
```

In the second, create, rename and delete files in `/tmp/watched`, and look at what the first one prints.
`-m` means "keep going", `-r` means "subfolders too". Five minutes of this explains more than any text.

## What goes in it

| Function | Does |
|---|---|
| `run_watcher SESSION` | runs until someone stops it |
| `scan_new_folder SESSION FOLDER` | catches files that inotifywait missed (step 6) |

## Write it step by step

**1. The command.** Only the events we need, in [our format](00-formats.md):

```bash
inotifywait -m -r \
    -e create,delete,close_write,moved_from,moved_to,attrib,delete_self \
    --exclude "$IGNORE" --timefmt '%s' \
    --format $'%T\t%e\t%w\t%f\t%c' "$dir"
```

`%T` time, `%e` event, `%w` directory, `%f` file name, `%c` move ID. The `$'...'` turns `\t` into real tabs.

We use `close_write` and not `modify`: saving one big file gives many `modify` events but one `close_write`.

**2. Connect it with a pipe that has a name.** We need the process number of `inotifywait` so we can stop
it later. A normal `|` hides it, so we use `mkfifo`, which makes a pipe that looks like a file:

```bash
mkfifo "$session/pipe"
inotifywait ... > "$session/pipe" 2> "$session/watcher.log" &
inotify_pid=$!
echo "$inotify_pid" > "$session/inotify.pid"
exec 3< "$session/pipe"       # open the pipe for reading, as number 3
```

`&` runs it in the background. `$!` is the process number of the last background command.

**3. Clean up at the end.** If we only stop our script, `inotifywait` stays alive forever. `trap` runs a
command when the script ends:

```bash
trap 'kill "$inotify_pid" 2>/dev/null; rm -f "$session/pipe" "$session/ready"' EXIT
trap 'exit 0' TERM
trap '' HUP                   # keep going when the terminal is closed
```

Do not make `session` and `inotify_pid` `local` here: the trap needs them after the function has ended.

**4. Wait until it is ready, and only then take the first snapshot.** Otherwise a change could happen
between the two and be lost.

```bash
until grep -q 'Watches established' "$session/watcher.log"; do
    kill -0 "$inotify_pid" 2>/dev/null || exit 1     # inotifywait failed
    sleep 0.1
done
take_snapshot "$session" > /dev/null
sample_disk "$session"
touch "$session/ready"
```

**5. The main loop.** Wait for a line, but at most 2 seconds. If 2 quiet seconds pass after some changes,
the burst is over, so it is a good moment to measure the disk.

```bash
busy=0
last_sample=$(date +%s)
while true; do
    IFS= read -r -t 2 line <&3
    code=$?
    if [ "$code" -eq 0 ]; then              # a new event
        printf '%s\n' "$line" >> "$session/events.tsv"
        busy=1
    elif [ "$code" -gt 128 ]; then          # 2 seconds with no events
        now=$(date +%s)
        if [ "$busy" -eq 1 ] || [ $((now - last_sample)) -ge "$INTERVAL" ]; then
            sample_disk "$session"
            busy=0
            last_sample=$now
        fi
    else                                    # inotifywait has ended
        break
    fi
done
```

Get steps 1-5 working before you continue. This is enough for the first goal.

**6. New folders.** With `mkdir -p a/b/c`, `inotifywait` can report only `a`, because `b` and `c` were
made before it started watching `a`. So when a line contains `CREATE,ISDIR`, call `scan_new_folder`.
It runs `find` in that folder and adds a `CREATE` line (`CREATE,ISDIR` for folders) for everything inside:

```bash
find "$folder" -mindepth 1 \
    \( -type d -printf "$now\tCREATE,ISDIR\t%h/\t%f\t0\n" \) -o \
    -printf "$now\tCREATE\t%h/\t%f\t0\n" >> "$session/events.tsv"
```

Some files will be written twice. That is fine: `events.sh` ignores the second one.

**7. The folder itself is deleted.** `inotifywait` does not exit; it stays there, silent. If the event is
`DELETE_SELF` and its directory is `"$dir/"`, finish the session and leave the loop:

```bash
take_snapshot "$session" > /dev/null     # empty: everything is gone
date +%s > "$session/stopped"
break
```

Without this last snapshot, the report would say that nothing changed. Subfolders send `DELETE_SELF` too,
so check the directory.

## Try it

```bash
export INTERVAL=5
for f in common snapshot disk watcher; do source lib/$f.sh; done
mkdir -p /tmp/s/snapshots /tmp/watched; echo /tmp/watched > /tmp/s/monitored_path
( cd / && run_watcher /tmp/s ) &
sleep 1
echo hi > /tmp/watched/a.txt; mv /tmp/watched/a.txt /tmp/watched/b.txt
sleep 1
cat /tmp/s/events.tsv
kill $!
sleep 1; pgrep -a inotifywait     # should print nothing
```

## Common mistakes

- **Starting it from inside the monitored folder.** If that folder is then deleted, `DELETE_SELF` never
  arrives, because Linux keeps the folder alive while a program is standing in it. We tested this. Always
  `cd /` before starting the watcher.
- Matching the event with `=`. The real text is `CLOSE_WRITE,CLOSE`, so check the beginning only.
- Leaving old `inotifywait` processes running during tests. Look for them with `pgrep -a inotifywait`.

## Done when

- [ ] creating, renaming and deleting files adds lines to `events.tsv`
- [ ] after stopping, no `inotifywait` is left
- [ ] `mkdir -p a/b/c` records all three folders
- [ ] deleting the monitored folder ends the watcher
