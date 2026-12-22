# 6. `lib/compare.sh`: finds the differences

**In one sentence:** "spot the difference" between two photos of the folder.

**Needs:** nothing. You can start with two handmade snapshots.

## What goes in it

| Function | Does |
|---|---|
| `compare_snapshots OLD NEW` | prints one line per difference: what, type, path |

## The idea

`diff` compares two files and marks the lines: `<` is only in the old one, `>` is only in the new one.
For each path:

| `<` | `>` | Meaning |
|---|---|---|
| yes | no | **disappeared** |
| no | yes | **appeared** |
| yes | yes | the details changed: **modified** |

The user never sees the output of `diff`. We only use it inside.

## Write it step by step

**1. Make two test snapshots:**

```bash
printf 'a.txt\tf\t664\tana\t5\t100\nb.txt\tf\t664\tana\t5\t100\n' > /tmp/old.tsv
printf 'b.txt\tf\t664\tana\t9\t200\nc.txt\tf\t664\tana\t5\t200\n' > /tmp/new.tsv
diff /tmp/old.tsv /tmp/new.tsv
```

Look at the output, and find the `<` and `>` lines.

**2. Let awk remember which paths it saw on each side:**

```bash
diff "$1" "$2" | awk -F'\t' -v OFS='\t' '
    /^</ { old[substr($1, 3)] = $2 }
    /^>/ { new[substr($1, 3)] = $2 }
    END {
        for (path in old)
            if (!(path in new))         print "disappeared", old[path], path
            else if (new[path] != "d")  print "modified", new[path], path
        for (path in new)
            if (!(path in old))         print "appeared", new[path], path
    }' | LC_ALL=C sort -t $'\t' -k3
```

- `old[...]` and `new[...]` are lists where we look things up by path. The value is the type.
- `substr($1, 3)` removes the `< ` at the start.
- `sort -k3` sorts by the third part, the path.

**3. Why `!= "d"`?** When you add a file to a folder, the modified time of the folder changes too. Saying
"folder modified" each time would only confuse people.

## Try it

```bash
source lib/compare.sh
compare_snapshots /tmp/old.tsv /tmp/new.tsv
```

```
disappeared	f	a.txt
modified	f	b.txt
appeared	f	c.txt
```

## Common mistakes

- Comparing snapshots that are not sorted. `diff` then finds differences that are not real.
- `diff` returns 1 when there are differences. That is not an error.

A renamed file looks like one that disappeared and one that appeared. Two photos cannot show more than
that; the timeline (`events.sh`) shows the rename.

## Done when

- [ ] the example gives exactly the output above
- [ ] two identical snapshots give no output
