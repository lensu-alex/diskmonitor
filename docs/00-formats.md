# 0. Formats: what the saved data looks like

Read this first. Every file in the project reads or writes these files, so if both students follow
this page, the two halves will fit together. Student A: who writes each file, and when, is in
[student-a.md](student-a.md).

## Where the data is saved

Each time you start monitoring, the program makes a new folder called a **session**:

```
~/.diskmonitor/
├── settings                           optional, written by the menu (a file, not a session)
└── 2026-12-22_14-00-05_Documents/     one session
    ├── monitored_path   the monitored folder, e.g. /home/ana/Documents
    ├── started          start time
    ├── stopped          stop time (missing while it is running)
    ├── pid              process number of the watcher
    ├── inotify.pid      process number of inotifywait
    ├── ready            empty file: the watcher is ready
    ├── watcher.log      messages from inotifywait
    ├── snapshots/
    │   ├── 1797940805.tsv
    │   └── 1797946200.tsv
    ├── events.tsv
    └── disk.tsv
```

The small files (`monitored_path`, `started`...) hold one value each, so reading one is just `cat "$session/monitored_path"`.

**Never save data inside the monitored folder.** The watcher would see its own writing, write about
that, see it again, and never stop.

In the guides, `SESSION` always means the full path of a session folder, without `/` at the end.

`monitored_path` holds the **full path** (from `realpath`), not only the name, and has no `/` at the end.

`settings` has two lines: the interval in seconds, then the regular expression of the files to ignore.
`common.sh` reads it, so the other files only use `$INTERVAL` and `$IGNORE`.

## Two rules for all files

- **One record per line**, with a **tab** between the parts.
- **Times are seconds since 1970**, e.g. `1797940805`. They are easy to compare and subtract. We turn
  them into `14:05` only when we show them. `date +%s` prints the current one.

## Snapshot: `snapshots/TIME.tsv`

| path | type | permissions | owner | size (bytes) | modified time |
|---|---|---|---|---|---|
| `notes/draft.txt` | `f` | `664` | `ana` | `2048` | `1797940700` |

- The path starts from the monitored folder: `notes/draft.txt`, not `/home/ana/Documents/notes/draft.txt`.
- Type: `f` is a file, `d` is a directory, `l` is a link.
- Lines are sorted by path, with `LC_ALL=C sort`.
- An existing snapshot is never replaced: if the name is taken, wait for the next second.

## Event: `events.tsv`

| time | event | directory | file name | move ID |
|---|---|---|---|---|
| `1797940805` | `CREATE` | `/home/ana/Documents/` | `draft.txt` | `0` |

- Here the directory is the full path and ends with `/`, because `inotifywait` prints it that way.
- The file name can be empty (for `DELETE_SELF`).
- The move ID connects the two halves of a rename. Otherwise it is `0`.
- The event is written exactly as `inotifywait` prints it, e.g. `CLOSE_WRITE,CLOSE` or `CREATE,ISDIR`.
- The same `CREATE` may appear twice (see `scan_new_folder`). `events.sh` ignores the second one.

## Disk sample: `disk.tsv`

| time | mount point | total | used | available | folder size |
|---|---|---|---|---|---|
| `1797940805` | `/` | `7034376` | `2437392` | `4580600` | `1204` |

All sizes here are in **KB**. The last column was added to the original plan, so that the size of the
folder is saved together with the size of the disk.

## Not saved, but passed between files

**Difference** (printed by `compare.sh`, read by `report.sh`):

| what | type | path |
|---|---|---|
| `appeared`, `disappeared` or `modified` | `f` | `notes/draft.txt` |

**Disk change** (printed by `disk.sh`, read by `report.sh`), one line, whole numbers only:

| mount point | % full before | % full after | folder change in KB |
|---|---|---|---|
| `/` | `61` | `62` | `12288` |

**Action** (printed by `events.sh`, read by `report.sh`):

| time | action | path | new path (only for `renamed`) |
|---|---|---|---|
| `1797940805` | `renamed` | `draft.txt` | `final.txt` |

Actions: `created`, `modified`, `deleted`, `renamed`, `moved out`, `moved in`, `temporary`.

`temporary` is a guess: a file that was created and, at most 1 second later, moved over an existing file.
Many programs save this way. The report shows these files separately.

## Reading these files correctly

Use `awk -F'\t'`. It is safe with spaces in file names and with empty parts:

```bash
awk -F'\t' '{ print $4 }' events.tsv      # all file names
```

Do **not** use `IFS=$'\t' read -r a b c d e`: bash treats two tabs in a row as one, so an empty file
name disappears and everything after it moves one place to the left.

File names that contain a tab or a new line are not supported.
