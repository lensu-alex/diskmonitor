# 5. `monitor.sh`: the command you type

> **Student A:** the exact rules for these functions are in [student-a.md](student-a.md). If the two pages disagree, that one is right.

**In one sentence:** the front door; it looks at what you asked for and calls the right function.

**Needs:** `common.sh`, `snapshot.sh`, `disk.sh`, `watcher.sh` (`report` needs `report.sh`)

Loading the other files, the help text and the choice of command are already written. You write the
five `cmd_...` functions.

## `cmd_start FOLDER`

1. Check the tools: `need_command inotifywait inotify-tools`.
2. Check that the folder exists, and get its full path: `dir=$(realpath "$1")`.
3. If `running_session "$dir"` prints something, stop with "already monitored".
4. Refuse a folder that contains `$DATA_DIR`, or is inside it (think of the endless loop).
5. Check the limit. Linux allows only a certain number of watched folders:

   ```bash
   limit=$(cat /proc/sys/fs/inotify/max_user_watches)
   folders=$(find "$dir" -type d 2>/dev/null | wc -l)
   ```

6. Make the session folder:

   ```bash
   session="$DATA_DIR/$(date +%Y-%m-%d_%H-%M-%S)_$(basename "$dir")"
   mkdir -p "$session/snapshots"
   echo "$dir" > "$session/monitored_path"
   date +%s > "$session/started"
   touch "$session/events.tsv"
   ```

7. Start the watcher in the background and save its number:

   ```bash
   ( cd / && run_watcher "$session" ) < /dev/null > /dev/null 2>&1 &
   echo $! > "$session/pid"
   ```

8. Wait until `"$session/ready"` exists, then print `Monitoring started: $dir`. If the process dies first, show
   `watcher.log`.

## `cmd_stop FOLDER`

1. Find the session with `running_session`. If there is none, say so.
2. `kill` the number in `pid`, and wait until it is really gone:

   ```bash
   while kill -0 "$pid" 2>/dev/null; do sleep 0.1; done
   ```

3. Take the last snapshot (`take_snapshot "$session" > /dev/null`) and the last disk sample.
4. Save the time: `date +%s > "$session/stopped"`.
5. Print `Monitoring stopped: $dir`.

## The short ones

- `cmd_status`: loop over the sessions; for each one where `is_running` succeeds, print its folder and
  start time. If there is none, print "Nothing is being monitored".
- `cmd_snapshot FOLDER`: find the running session, call `take_snapshot "$session" > /dev/null` and print
  `Snapshot saved`.
- `cmd_report FOLDER`: find the session with `last_session` and call `print_report`.

## Try it

```bash
mkdir -p /tmp/watched
./monitor.sh start /tmp/watched
./monitor.sh start /tmp/watched     # should refuse
./monitor.sh status
echo hi > /tmp/watched/new.txt
./monitor.sh stop /tmp/watched
ls ~/.diskmonitor/*/snapshots       # two snapshots
```

## Common mistakes

- Trusting the `pid` file alone. If the computer restarted, the file is still there but the watcher is
  not. `is_running` handles this, so always use it.
- `realpath` on a folder that does not exist can print nothing. Check `[ -d "$1" ]` before you use it.
- If the folder was deleted, `report` must still work. Use `realpath -m`, which accepts missing folders.
- If the watcher was killed or the computer restarted, there is no `stopped` file. `report` must not break.

## Done when

- [ ] start, status and stop work, also with a folder that has spaces in its name
- [ ] monitoring continues after you close the terminal
- [ ] wrong input (no folder, missing folder) gives a clear message
