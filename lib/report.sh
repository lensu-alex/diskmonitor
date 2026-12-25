# Writes the readable report.
# Guide: docs/08-report.md


# Reads the lines printed by list_actions (tabs between columns):
#
#   $1    $2         $3         $4 (only for renamed)
#   time  action     path       new path
#   1     created    draft.txt
#   2     renamed    draft.txt  final.txt
#   4     moved out  final.txt
#   6     temporary  a.txt
#
# Prints:  02:00  "draft.txt" was renamed to "final.txt"

# print_summary SESSION: the short part at the top
print_summary() { todo print_summary; }

# print_timeline SESSION: what happened, in order
print_timeline() { 
    list_actions "$1" | awk -F'\t' '
        { time = strftime("%H:%M", $1) }
        $2 == "renamed"   { printf "%s  \"%s\" was renamed to \"%s\"\n", time, $3, $4; next }
        $2 == "moved out" { printf "%s  \"%s\" was moved out of the folder\n", time, $3; next }
        $2 == "moved in"  { printf "%s  \"%s\" was moved into the folder\n", time, $3; next }
        $2 == "temporary" { temp = temp sep $3; sep = ", "; next }. #temp is a list and im adding all the temp files at the end with a comma separator

        #all the nexts inside the commands make sure that if respects any of those then i dont get to printing the basic actions that are all handled the same: create, modified and deleted  
                          
                          { printf "%s  \"%s\" was %s\n", time, $3, $2 }
        END { if (temp != "") printf "\nProbably temporary files: %s\n", temp }' #at the end i print the temporary file list aswell
 }

# print_report SESSION: summary, list of files, timeline
print_report() { todo print_report; }


