# 7. `lib/events.sh`: turns raw events into clear actions

**In one sentence:** the translator, from Linux language to human language.

**Needs:** nothing. You can start with a handmade log.

## Why we need it

You save one file, and Linux says three things: `CREATE`, `ATTRIB`, `CLOSE_WRITE`. The user wants to
read just "created".

## What goes in it

| Function | Does |
|---|---|
| `list_actions SESSION` | prints one line per action: time, action, path, new path |

## The translation table

| What Linux says | What we say |
|---|---|
| `CREATE`, then `CLOSE_WRITE` | created |
| `CLOSE_WRITE` alone | modified |
| `DELETE` | deleted |
| `MOVED_FROM` + `MOVED_TO` with the same ID | renamed |
| `MOVED_TO`, but the new name already existed | modified |
| created, then at most 1 second later moved over an existing file | temporary |
| only `MOVED_FROM` | moved out |
| only `MOVED_TO` | moved in |
| `ATTRIB`, `DELETE_SELF` | nothing, we skip them |

Why "the new name already existed" means modified: many editors save into a temporary file and then
rename it over the original. For the user, that is just saving.

## Write it step by step

**1. Make a test log.** This small helper writes one event:

```bash
mkdir -p /tmp/s/snapshots; echo /w > /tmp/s/monitored_path
printf 'keep.txt\tf\t664\tana\t3\t1\n' > /tmp/s/snapshots/1.tsv
e() { printf '%s\t%s\t/w/\t%s\t%s\n' "$@" >> /tmp/s/events.tsv; }
e 1 CREATE draft.txt 0
e 1 CLOSE_WRITE,CLOSE draft.txt 0
e 2 MOVED_FROM draft.txt 5
e 2 MOVED_TO final.txt 5
e 3 CLOSE_WRITE,CLOSE keep.txt 0
e 4 MOVED_FROM final.txt 6
```

**2. Read the log twice.** When we see `MOVED_FROM`, we do not know yet if a `MOVED_TO` will follow. So the
first time we only write down the IDs of all `MOVED_TO` events. The second time we do the translation.
We also read the first snapshot, to know which files existed at the start.

```bash
awk -v root="$dir" '
    BEGIN { FS = OFS = "\t" }

    # the first snapshot: files that already exist
    FILENAME == ARGV[1] { known[$1] = 1; next }

    # full path -> path inside the folder
    { path = substr($3 $4, length(root) + 2) }

    # first reading: remember the move IDs
    FNR == 1  { reading++ }
    reading == 1 { if ($2 ~ /^MOVED_TO/) arrives[$5] = 1; next }

    # second reading: translate (step 3)
' "$first_snapshot" "$session/events.tsv" "$session/events.tsv"
```

**3. Add one rule per event**, where the comment is:

```awk
    $2 ~ /^CREATE/ && !(path in known) {
        print $1, "created", path
        known[path] = fresh[path] = 1
    }
    $2 ~ /^CLOSE_WRITE/ {
        if (path in fresh) delete fresh[path]      # still part of "created"
        else print $1, "modified", path
    }
    $2 ~ /^DELETE/ && $2 !~ /^DELETE_SELF/ {
        print $1, "deleted", path
        delete known[path]
    }
```

`known` = files that exist now. `fresh` = files just created, still waiting for their first `CLOSE_WRITE`.
Because of `!(path in known)`, a file recorded twice by the watcher is shown once.

**4. Now the moves:**

```awk
    $2 ~ /^MOVED_FROM/ {
        delete known[path]
        if ($5 in arrives) from[$5] = path         # wait for the other half
        else print $1, "moved out", path
    }
    $2 ~ /^MOVED_TO/ {
        if (path in known)   print $1, "modified", path
        else if ($5 in from) print $1, "renamed", from[$5], path
        else                 print $1, "moved in", path
        known[path] = 1
    }
```

**5. Mark temporary files.** After `sed -i`, you still see "created sedXXXXXX" before "modified". Do not print
immediately: save each line in `out[n]`, the number of each "created" line in `created_at[path]`, and its time in
`created_time[path]`. When a file is moved over an existing one at most 1 second after it was created, change
its "created" line to "temporary". Print all the lines in `END`. It is only a guess, so the report shows these
files separately, as "Probably temporary files".

## Try it

```bash
source lib/events.sh
list_actions /tmp/s
```

```
1	created	draft.txt
2	renamed	draft.txt	final.txt
3	modified	keep.txt
4	moved out	final.txt
```

## Common mistakes

- Writing `$2 == "CREATE"`. For folders the text is `CREATE,ISDIR`, so match the beginning with `~ /^CREATE/`.
- Forgetting that `DELETE_SELF` also begins with `DELETE`.
- An empty snapshot is not a problem here, because we check `FILENAME`. The popular `NR == FNR` trick
  would break.

When a whole folder is renamed, only the folder is reported, not each file inside. That is good for the user.

## Done when

- [ ] the example gives exactly the output above
- [ ] `sed -i` on a file shows one "modified" and one "temporary"
