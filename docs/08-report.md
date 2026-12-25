# 8. `lib/report.sh`: writes the readable text

**In one sentence:** the storyteller; it turns the results into sentences anyone can understand.

**Needs:** `common.sh`, `snapshot.sh`, `disk.sh`, `compare.sh`, `events.sh`

## The goal

```
Monitored Documents from 14:00 to 15:30
Changes: 1 appeared, 1 disappeared, 1 modified
Folder size: +12M. Disk /: 61% -> 62% full

FILES
  + notes/plan.txt
  - old.txt
  * budget.csv

TIMELINE
14:02  "notes/plan.txt" was created
14:05  "draft.txt" was renamed to "final.txt"
14:20  "old.txt" was deleted
14:25  "budget.csv" was modified

Probably temporary files: sedUnxBfu
```

`+` appeared, `-` disappeared, `*` modified.

## What goes in it

| Function | Does |
|---|---|
| `print_summary SESSION` | the first three lines |
| `print_files SESSION` | one line per changed file, with `+`, `-` or `*` |
| `print_timeline SESSION` | one sentence per action, then the temporary files |
| `print_report SESSION` | everything, in order |

Every function just prints. To save a report, the caller writes
`print_report "$session" > report.txt`. No special code is needed.

## Write it step by step

**1. The first line.** Read `monitored_path`, `started` and `stopped`. If `stopped` does not exist, monitoring is still
on, so use the time now.

```bash
echo "Monitored $(basename "$dir") from $(format_time "$start") to $(format_time "$end")"
```

**2. The counts.** Compare the first and the last snapshot:

```bash
first=$(list_snapshots "$1" | head -n 1)
last=$(list_snapshots "$1" | tail -n 1)
changes=$(compare_snapshots "$first" "$last")
appeared=$(grep -c '^appeared' <<< "$changes")
```

While monitoring is still on there may be only one snapshot. Take a new one first if `is_running` succeeds.

**3. The disk line.** `disk_change` prints four numbers separated by tabs. None of them is empty, so here
`read` is safe:

```bash
IFS=$'\t' read -r mount before after folder_kb < <(disk_change "$1")
```

Show the folder size with `format_size`, and add a `+` if it grew.

**4. The timeline.** awk can write the sentences and the time:

```bash
list_actions "$1" | awk -F'\t' '
    { time = strftime("%H:%M", $1) }
    $2 == "renamed"   { printf "%s  \"%s\" was renamed to \"%s\"\n", time, $3, $4; next }
    $2 == "moved out" { printf "%s  \"%s\" was moved out of the folder\n", time, $3; next }
    $2 == "moved in"  { printf "%s  \"%s\" was moved into the folder\n", time, $3; next }
                      { printf "%s  \"%s\" was %s\n", time, $3, $2 }'
```

**5. `print_report`** calls the parts, with the list of files in between. If nothing changed, say
"Nothing changed." instead of showing empty titles.

## Try it

```bash
./monitor.sh start /tmp/watched
echo hi > /tmp/watched/new.txt
./monitor.sh stop /tmp/watched
./monitor.sh report /tmp/watched
```

If you see `new.txt` in the report, **the first goal is reached!**

## Common mistakes

- The summary and the timeline can look different, and both can be right: a file that was created and then
  deleted is in the timeline, but not in the summary.
- `strftime` is missing in the `mawk` version of awk on some older systems. If you get an error, run
  `sudo apt install gawk`.

## Done when

- [ ] someone who does not know Linux understands the report
- [ ] it works while monitoring is on, after it stops, and when nothing changed
