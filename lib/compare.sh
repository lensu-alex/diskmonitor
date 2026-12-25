# Compares two snapshots.
# Guide: docs/06-compare.md

# compare_snapshots OLD NEW: prints appeared / disappeared / modified lines
compare_snapshots() {
    diff "$1" "$2" | awk -F'\t' -v OFS='\t' '
        /^</ { old[substr($1, 3)] = $2 }
        /^>/ { new[substr($1, 3)] = $2 }
        END {
            for (path in old)
                if (!(path in new)) print "disappeared", old[path], path
            for (path in new)
                if (!(path in old)) print "appeared", new[path], path
                else if (new[path] != "d") print "modified", new[path], path
        }'| LC_ALL=C sort -t $'\t' -k3
}
