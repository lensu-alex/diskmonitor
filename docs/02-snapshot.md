# 2. `lib/snapshot.sh`: takes the "photo" of the folder

> **Student A:** the exact rules for these functions are in [student-a.md](student-a.md). If the two pages disagree, that one is right.

**In one sentence:** writes a list of every file in the folder, with its details, at this moment.

**Needs:** `common.sh`

## Why we need it

The watcher only sees changes while it is running. With a photo from the start and one from the end, we
can always tell what is different.

## What goes in it

| Function | Does |
|---|---|
| `take_snapshot SESSION` | saves a new list in `snapshots/` and prints its path |
| `list_snapshots SESSION` | prints all snapshot files, oldest first |

## Write it step by step

**1. Get the list.** `find` can print exactly the parts we want:

```bash
find "$dir" -mindepth 1 -printf '%P\t%y\t%m\t%u\t%s\t%Ts\n'
```

| Part | Meaning |
|---|---|
| `-mindepth 1` | skip the folder itself |
| `%P` | path, starting from the folder |
| `%y` | type |
| `%m` | permissions |
| `%u` | owner |
| `%s` | size |
| `%Ts` | modified time, in seconds |
| `\t` | a tab |

**2. Skip ignored files.** Add this before `-printf`:

```bash
-regextype posix-extended ! -regex ".*$IGNORE"
```

`!` means "not". If `IGNORE` were empty this would skip *everything*, so it must always have a value.

**3. Sort it** by adding `| LC_ALL=C sort`. `LC_ALL=C` makes the order the same on every computer.

**4. Save it** as `"$session/snapshots/$(date +%s).tsv"`, then `echo` that path. If that file already exists,
wait for the next second, so a snapshot is never replaced:

```bash
file="$session/snapshots/$(date +%s).tsv"
while [ -e "$file" ]; do sleep 0.2; file="$session/snapshots/$(date +%s).tsv"; done
```

**5. `list_snapshots`** is one line: `ls "$1"/snapshots/*.tsv`. The names are times, so they are already in order.

## Try it

```bash
source lib/common.sh; source lib/snapshot.sh
mkdir -p /tmp/s/snapshots /tmp/watched
echo /tmp/watched > /tmp/s/monitored_path
echo hello > "/tmp/watched/my file.txt"
cat "$(take_snapshot /tmp/s)"
```

You should see one line, for `my file.txt`.

## Common mistakes

- Using `ls -l` and cutting it into pieces. It breaks with spaces in names.
- Two snapshots in the same second get the same name, and the second would replace the first. Step 4
  prevents this.
- If the folder was deleted, `find` prints an error. Hide it with `2>/dev/null`; an empty snapshot is
  correct then, because everything is gone.

## Done when

- [ ] the snapshot has one line per file and folder, in the [agreed format](00-formats.md)
- [ ] a name with spaces works
