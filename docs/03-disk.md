# 3. `lib/disk.sh`: measures disk space

> **Student A:** the exact rules for these functions are in [student-a.md](student-a.md). If the two pages disagree, that one is right.

**In one sentence:** writes down how full the disk is, and how big the folder is, again and again.

**Needs:** `common.sh`

## Two different sizes

- `df` tells you about the **whole disk**. Other programs change it too.
- `du` tells you about **our folder** only.

Save both, and always say which is which when you show them.

## What goes in it

| Function | Does |
|---|---|
| `sample_disk SESSION` | adds one line to `disk.tsv` |
| `disk_change SESSION` | compares the first and last line |

## Write it step by step

**1. Ask for the disk numbers.** `tail` skips the title row:

```bash
df -k --output=target,size,used,avail "$dir" | tail -n 1
```

**2. Ask for the folder size.** `cut -f1` keeps only the number:

```bash
du -sk "$dir" 2>/dev/null | cut -f1
```

**3. `sample_disk`: put them on one line, with tabs, and add it with `>>`:**

```bash
df -k --output=target,size,used,avail "$dir" | tail -n 1 |
    awk -v now="$(date +%s)" -v folder="$folder_kb" -v OFS='\t' \
        '{ print now, $1, $2, $3, $4, folder }' >> "$session/disk.tsv"
```

`-v name=value` gives a shell value to awk. `OFS='\t'` puts tabs between the parts.

**4. If the folder no longer exists**, do nothing: start the function with `[ -d "$dir" ] || return 0`.

**5. `disk_change`** prints, separated by tabs: mount point, percent full at first, percent full at last,
folder change in KB.

```bash
awk -F'\t' -v OFS='\t' '
    NR == 1 { first_percent = $4 * 100 / $3; first_folder = $6 }
    END     { printf "%s\t%.0f\t%.0f\t%d\n", $2, first_percent, $4 * 100 / $3, $6 - first_folder }
' "$session/disk.tsv"
```

`NR == 1` runs on the first line. In `END`, `$2`, `$3`... still hold the last line.

## Try it

```bash
source lib/common.sh; source lib/disk.sh
mkdir -p /tmp/s /tmp/watched; echo /tmp/watched > /tmp/s/monitored_path
sample_disk /tmp/s
dd if=/dev/zero of=/tmp/watched/big bs=1M count=50
sample_disk /tmp/s
cat /tmp/s/disk.tsv
disk_change /tmp/s
```

The folder change should be about 51200 (50 MB in KB).

## Common mistakes

- Mixing bytes and KB. This file uses only KB; snapshots use bytes.
- Our percent can be a little lower than the one `df` prints, because `df` leaves out space reserved
  for the system. That is fine; just know why if someone asks.

## Done when

- [ ] each call adds exactly one line
- [ ] adding a 50 MB file shows up in `disk_change`
