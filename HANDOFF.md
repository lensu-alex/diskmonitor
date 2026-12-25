# Handoff

**State:** Student B's half is written: `lib/common.sh`, `compare.sh`, `events.sh`, `report.sh`, `ui.sh`. Student A's
half is still empty: `lib/snapshot.sh`, `disk.sh`, `watcher.sh` and the `cmd_...` functions in `monitor.sh`.

`docs/student-a.md` is the exact contract for A's functions, with a checklist at the end. The formats are in
`docs/00-formats.md`. B's files and the menus were tested on Ubuntu 24.04 together with a throwaway version of A's
part that follows that contract. That version is not in the repo, on purpose: A writes it.

**Next:** merge `branch-lensu` into `main`; A works on `branch-a` from `docs/student-a.md`; then both write
`tests/run.sh` (`docs/10-tests.md`) and delete `todo` from `common.sh`.

**Machine:** needs Linux (inotify). On the Mac, use the Multipass VM `lab6`; the repo is mounted there in `~/diskmonitor`.

**Not decided:** deadline, language of the interface.
