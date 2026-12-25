# 10. `tests/run.sh`: checks that everything works

**In one sentence:** a robot that does known actions, then checks that the report tells the truth.

**Needs:** everything except `ui.sh`

## Why we need it

We know exactly what the script does, so we know exactly what the report must say. Run it after each
change and you will know at once if you broke something. The same script can be the **live demo** at the
presentation.

## Write it step by step

**1. Use temporary folders,** so the test never touches real data:

```bash
cd "$(dirname "$0")/.."
export DATA_DIR=$(mktemp -d)
watched="$(mktemp -d)/my folder"       # a space, on purpose
mkdir "$watched"
trap './monitor.sh stop "$watched" > /dev/null 2>&1; rm -rf "$DATA_DIR" "$(dirname "$watched")"' EXIT
```

**2. A function that checks one thing:**

```bash
failed=0
check() {       # check DESCRIPTION TEXT: the report must contain TEXT
    if grep -qF -- "$2" <<< "$report"; then
        echo "ok    $1"
    else
        echo "FAIL  $1"
        failed=1
    fi
}
```

**3. Do things, then check:**

```bash
echo old > "$watched/old.txt"
echo draft > "$watched/draft.txt"

./monitor.sh start "$watched"
echo new > "$watched/new file.txt"
mv "$watched/draft.txt" "$watched/final.txt"
rm "$watched/old.txt"
sleep 3
./monitor.sh stop "$watched"

report=$(./monitor.sh report "$watched")
check "created file" '"new file.txt" was created'
check "renamed file" '"draft.txt" was renamed to "final.txt"'
check "deleted file" '"old.txt" was deleted'

exit "$failed"
```

**4. Add the difficult cases,** one at a time:

| Do this | The report must say |
|---|---|
| `sed -i s/new/x/ FILE` | FILE was modified, and the `sed...` file only under "Probably temporary files" |
| move a file out of the folder | moved out |
| move a file in | moved in |
| `mkdir -p a/b/c` | all three were created |
| create a file, then delete it | in the timeline, not in the summary |
| `start` twice | the second one refuses |
| stop | no `inotifywait` of ours is left |
| delete the monitored folder | the watcher ends by itself |

## Try it

```bash
./tests/run.sh
```

## Common mistakes

- Not waiting. The watcher needs a moment to write the last events, so use `sleep` before stopping.
- Testing only simple names. Always include a space.

## Done when

- [ ] every line says `ok`
- [ ] it passes on both of your computers
