# part.sh out school args...  : renders a film in parts side by side
o=$1; s=$2; a=$3; b=$4; shift 4; rm -rf /tmp/mv/$o; mkdir -p /tmp/mv/$o; cd /tmp/snap/strikeschools/viewer
m=$(python3 -c "print(round(($a+$b)/2*60)/60)")
(python3 duel.py $s /tmp/mv/$o/p1 --movie --from $a --to $m "$@" & python3 duel.py $s /tmp/mv/$o/p2 --movie --from $m --to $b "$@" & wait) 2>&1 | grep -v '^{' | tail -3 | cut -c1-300
k=0; for d in p1 p2; do for f in $(ls /tmp/mv/$o/$d/*.jpg | sort -V); do mv $f /tmp/mv/$o/$(printf %04d $k).jpg; k=$((k+1)); done; done; echo $k
