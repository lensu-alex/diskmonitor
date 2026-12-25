# 1. `lib/common.sh`: settings and small helpers

**In one sentence:** the toolbox; little functions that all the other files use.

**Needs:** nothing. Write it first, together.

## What goes in it

| Function | Does |
|---|---|
| `die MESSAGE` | prints an error and exits |
| `need_command COMMAND PACKAGE` | checks that a program is installed |
| `format_size KB` | `12345` becomes `13M` |
| `format_time SECONDS` | `1797940805` becomes a time like `14:05` |
| `is_running SESSION` | is this watcher alive? |
| `running_session FOLDER` | finds the session monitoring this folder now |
| `last_session FOLDER` | finds the newest session of this folder |

The settings (`DATA_DIR`, `INTERVAL`, `IGNORE`) are already there. `INTERVAL` and `IGNORE` can also be saved from the
menu, in `$DATA_DIR/settings`. A value given in the command wins, then the saved one, then the default. `${INTERVAL:-60}` means "use
`INTERVAL` if it is set, otherwise 60", so you can test with `INTERVAL=5 ./monitor.sh start ...`.

## Write it step by step

**1. `die`.** Errors go to `>&2`, the error output:

```bash
die() {
    echo "Error: $1" >&2
    exit 1
}
```

**2. `need_command`.** `command -v NAME` succeeds only if the program exists:

```bash
command -v "$1" >/dev/null || die "$1 is missing. Install it with: sudo apt install $2"
```

**3. Formatting.** Two commands do all the work:

```bash
numfmt --to=iec --from-unit=1024 -- "$1"    # KB to a readable size
date -d "@$1" +%H:%M                         # seconds to a time
```

The `--` lets `numfmt` accept negative numbers, which we need when the disk usage goes down.

**4. `is_running`.** `kill -0 PID` does not kill anything; it only asks "does this process exist?".
After a restart, Linux can give the same number to another program, so also check its name:

```bash
pid=$(cat "$1/pid" 2>/dev/null) || return 1
kill -0 "$pid" 2>/dev/null && grep -q monitor.sh "/proc/$pid/cmdline"
```

**5. `last_session` and `running_session`.** Loop over `"$DATA_DIR"/*/` and compare the `monitored_path` file of
each session with the folder. Session names start with the date, so the last match is the newest.
`running_session` is the same loop, but it also asks `is_running`.

## Try it

```bash
source lib/common.sh
format_size 12345          # 13M
format_time "$(date +%s)"  # the time now
need_command inotifywait inotify-tools
```

`die` closes the terminal if you call it after `source`. Test it inside brackets: `( die "test" )`.

## Common mistakes

- Forgetting quotes. Always write `"$1"`, never `$1`, or names with spaces break.
- Forgetting `local` for variables inside functions. Without it, functions change each other's variables.

## Done when

- [ ] every function above works when you try it by hand
- [ ] a missing program gives a message with the install command
