# bash all.sh "PART" "PART".. : bake and draw the named places, one process a part
for g in "$@"; do (for l in $g; do timeout 400 python3 bake_place.py $l >/tmp/gp/$l.log 2>&1; tail -1 /tmp/gp/$l.log; timeout 280 python3 view_place.py .6 $l 2>&1 | grep "Error\|line "; done) & done; wait
