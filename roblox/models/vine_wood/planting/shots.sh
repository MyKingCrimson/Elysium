cd /tmp/vp
d(){ python3 draw.py "$@" ${S:-960 540 8} 2>&1 | grep -E "triangles|Error|line "; }
d ${O}1-random-spot.jpg -7611 3153 -7546 3178 9
d ${O}2-random-spot.jpg -7054 4491 -7123 4477 9
NIGHT=1 d ${O}3-random-spot-night.jpg -7768 4725 -7759 4656 9
d ${O}4-way-out.jpg -6946 4401 -6895 4463 7
d ${O}5-look-back.jpg -6821 4552 -6870 4493 16
MANAT=19,6 d ${O}6-tree-house.jpg -7456 3826 -7437 3779 17
