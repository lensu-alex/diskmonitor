# diskmonitor

A shell program that watches a folder on Linux and tells you, in plain words, what changed in it and
how the disk space changed.

```
Monitored Documents from 14:00 to 15:30
Changes: 3 appeared, 1 disappeared, 2 modified
Folder size: +12M. Disk /: 61% -> 62% full

14:05  "draft.txt" was renamed to "final.txt"
```

University project 11, *File&DiskUsageMonitorInotify*, for 2 students.

> **Status:** Student B's files are written (`common`, `compare`, `events`, `report`, `ui`). Student A's files are
> next: [exactly what to write](docs/student-a.md). Empty functions print "Not written yet".

## How it works

Think of a security camera and a person who watches the recordings later.

- **The watcher is the camera.** It runs in the background and writes down everything that happens.
- **The interface is the person.** It reads the recordings and explains them. You can close it and the
  camera keeps recording.

```
  your folder ──> watcher ──> ~/.diskmonitor/ ──> report and menus
                 (records)    (saved data)        (explain)
```

The watcher saves three things:

| What | Like | Answers |
|---|---|---|
| Snapshots | a photo of the folder | What is different between two moments? |
| Event log | a diary | What happened, and when? |
| Disk samples | a thermometer reading | How did the disk space change? |

## Files to write

New here? [The overview](docs/overview.md) explains the formats and what each file is for.
Confused by snapshots, events or the move ID? Read [this simple explanation](docs/snapshots-and-events.md).

Each file has its own guide: what it does, how to write it step by step, how to try it, and the
mistakes to avoid. Write them in this order.

| # | File | Job | Guide | Student |
|---|---|---|---|---|
| 0 | - | What the saved data looks like. **Read this first.** | [formats](docs/00-formats.md) | both |
| 1 | `lib/common.sh` | Settings and small helpers | [guide](docs/01-common.md) | both |
| 2 | `lib/snapshot.sh` | Takes the "photo" of the folder | [guide](docs/02-snapshot.md) | A |
| 3 | `lib/disk.sh` | Measures disk space | [guide](docs/03-disk.md) | A |
| 4 | `lib/watcher.sh` | Listens for changes in the background | [guide](docs/04-watcher.md) | A |
| 5 | `monitor.sh` | The command you type: start, stop, report... | [guide](docs/05-monitor.md) | A |
| 6 | `lib/compare.sh` | Finds the differences between two photos | [guide](docs/06-compare.md) | B |
| 7 | `lib/events.sh` | Turns the raw diary into clear actions | [guide](docs/07-events.md) | B |
| 8 | `lib/report.sh` | Writes the readable text | [guide](docs/08-report.md) | B |
| 9 | `lib/ui.sh` | The menus | [guide](docs/09-ui.md) | B |
| 10 | `tests/run.sh` | Checks that everything works | [guide](docs/10-tests.md) | both |

**Student A: start with [student-a.md](docs/student-a.md).** It says exactly what each of your functions must
receive, print and save, with a checklist at the end.

**First goal:** start, create a file, stop, and see that file in a plain report. Do this before the menus.

## Setup

You need Linux. The program does not work on macOS, because inotify is part of Linux; use a virtual machine there.

```bash
sudo apt install inotify-tools dialog gawk
git clone https://github.com/lensu-alex/diskmonitor.git
cd diskmonitor
./monitor.sh
```

## Commands

These are the commands the finished program will have.

```bash
./monitor.sh start ~/Documents
./monitor.sh status
./monitor.sh snapshot ~/Documents
./monitor.sh stop ~/Documents
./monitor.sh report ~/Documents
./monitor.sh menu
```

## Rules of the assignment

- Only shell scripts. Use the `inotifywait` command, not the inotify C functions.
- Do not record the terminal with `script`.
- Never show raw `diff` output to the user.

The original assignment and the full plan are in [PLAN.md](PLAN.md).
