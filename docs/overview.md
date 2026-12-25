# Overview: the formats and what each file is for

The program has two halves, and they communicate only through saved files. **The watcher records** in
the background, and **the report explains** what was recorded. The formats are the agreement between
them: if both students write and read the same columns, the halves will fit together.

This page is the explanation. The exact rules are in [00-formats.md](00-formats.md), and Student A's list of
functions is in [student-a.md](student-a.md).

## The saved data

Each `start` creates a new **session** folder in `~/.diskmonitor/`. The program creates all of this, not you.

| File | What it holds | Why we need it |
|---|---|---|
| `monitored_path` | path of the monitored folder | everything else needs to know which folder this session is about |
| `started`, `stopped` | times | for "from 14:00 to 15:30" in the report |
| `pid` | the watcher's process number | to stop it and check that it is alive |
| `inotify.pid` | the process number of `inotifywait` | it is a separate process, so it must be stopped too |
| `ready` | nothing (empty) | its existence means "the watcher is ready", so `start` can stop waiting |
| `watcher.log` | messages from `inotifywait` | to show the "ready" message or an error |
| `snapshots/` | full file lists | what is different between two moments |
| `events.tsv` | everything that happened | what happened, and when |
| `disk.tsv` | space measurements | how the space changed |

It must sit outside the monitored folder. Otherwise the watcher would record its own writing forever.

## The three main formats

`.tsv` means **tab-separated values**: a text table with one record per line and a tab between columns.
Times are seconds since 1970, because they are easy to compare and subtract.

The examples below have a header line and are lined up with spaces so you can read them. The real files
have no header and use one tab between columns.

### 1. Snapshot: a photo of the folder

One line per file:

```
path             type  perms  owner  bytes  modified
notes/draft.txt  f     664    ana    2048   1797940700
```

Type is `f` for file, `d` for directory and `l` for link.

Comparing two photos:

| The path is in | Meaning |
|---|---|
| only the new photo | appeared |
| only the old photo | disappeared |
| both, but the details differ | modified |

### 2. Event: a diary

One line per thing Linux reports:

```
time        event       directory             name       move ID
1797940805  MOVED_FROM  /home/ana/Documents/  draft.txt  5
1797940805  MOVED_TO    /home/ana/Documents/  final.txt  5
```

Linux reports a rename as two events. The **same move ID** (5) tells us they belong together. For other
events it is `0`.

### 3. Disk sample: a thermometer reading

One line per measurement:

```
time        mount  total    used     available  folder size
1797940805  /      7034376  2437392  4580600    1204
```

`total`, `used` and `available` describe the **whole disk**, while the last column is only your folder.
These sizes are in **KB**, but snapshots use **bytes**.

### Why both snapshots and events?

A file created and then deleted between two photos appears only in the diary. The photos give the
overall difference, but not when each change happened.

## The project files

| File | Job | Reads → produces |
|---|---|---|
| `monitor.sh` | the command you type; calls the others | your command → the right function |
| `lib/common.sh` | settings and small helpers | used by all |
| `lib/snapshot.sh` | takes the photo | folder → `snapshots/` |
| `lib/disk.sh` | measures space and calculates the change | `df`, `du` → `disk.tsv` |
| `lib/watcher.sh` | records in the background | `inotifywait` → `events.tsv` |
| `lib/compare.sh` | compares two photos | 2 snapshots → `appeared f notes/draft.txt` |
| `lib/events.sh` | translates the diary | `events.tsv` + first snapshot → `renamed draft.txt final.txt` |
| `lib/report.sh` | writes the sentences | results from `compare`, `events` and `disk` → readable text |
| `lib/ui.sh` | the `dialog` menus | calls the other files, no logic of its own |
| `tests/run.sh` | makes known changes and checks the report | also useful as a live demo |

`docs/` has one guide for each code file. `PLAN.md` has the original assignment, and `HANDOFF.md` says
where we left off.

## One rename, from start to finish

1. You rename `draft.txt` to `final.txt`.
2. `watcher.sh` saves the two `MOVED` lines in `events.tsv`.
3. `events.sh` matches their IDs and prints `renamed draft.txt final.txt`.
4. `report.sh` writes: `14:05  "draft.txt" was renamed to "final.txt"`.

The photos alone would show this as one file disappearing and another appearing.
