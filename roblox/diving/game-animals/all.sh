# bash all.sh "PART1" "PART2" .. : bake, test and draw stills of the named animals, one process a part
for g in "$@"; do (for n in $g; do s=.5; [ $n = kraken ] && s=.32; timeout 200 python3 bake.py $n $s 2>&1 | grep "Error\|line"; python3 motion.py $n; timeout 180 python3 film.py $n sheet .6 >/tmp/ga/f_$n.log 2>&1 || tail -3 /tmp/ga/f_$n.log; done) & done; wait
