# Handoff

**State:** structure, empty functions and one guide per file (`docs/`). Only `compare_snapshots` is implemented.
The code in the guides was assembled and run on Ubuntu 24.04 (inotifywait 3.22.6, bash 5.2, gawk) and works,
except for the menus in `docs/09-ui.md`, which were not run.

`docs/overview.md` explains the formats and the purpose of each file, linked from the README.
`docs/snapshots-and-events.md` explains snapshots, events and the move ID for beginners.

**Done:** `lib/compare.sh` (on branch `branch-lensu`). The session file `dir` was renamed to `monitored_path`
(`docs/00-formats.md`); Student A must write that name too.

**Next:** B (lensu-alex) writes `lib/events.sh`; both write `lib/common.sh`; A follows the order in the README.

**Machine:** needs Linux (inotify). On the Mac, use a VM.

**Not decided:** deadline, language of the interface.
