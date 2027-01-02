# w.sh weapon times cols school...: sheets from the side, one row block per school
w=$1; t=$2; c=$3; shift 3; cd /home/user/Elysium/roblox/strikeschools/viewer
for s in "$@"; do ( rm -rf /tmp/sh/w_$w$s; timeout 110 python3 duel.py $s /tmp/sh/w_$w$s --weapon ${w}Chain --cam ${CAM:-side} --t $t 2>&1 | grep -v '^{' | tail -2 | cut -c1-300; montage $(ls /tmp/sh/w_$w$s/*.jpg | sort -V) -crop 72%x72%+260+110 +repage -tile ${c}x -geometry 330x+1+1 /tmp/sh/w_$w$s.jpg ) & done; wait
