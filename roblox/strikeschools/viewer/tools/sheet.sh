# sheet.sh Weapon out.jpg "side times" "foe times" "last side times": one row per school, label left
W=$1; O=$2; A=$3; F=$4; B=$5; cd /home/user/Elysium/roblox/strikeschools/viewer; D=/tmp/sheet_$W; rm -rf $D; mkdir -p $D
S="sea fire storm holy blood nature death force ash plain"
one() { python3 duel.py $1 $D/$1 --weapon ${W}Chain --cam side --t $A,$B >/dev/null 2>&1; python3 duel.py $1 $D/$1f --weapon ${W}Chain --cam foe --t $F >/dev/null 2>&1
 n=$(echo $A | tr , '\n' | wc -l); L=($(ls $D/$1/*.jpg | sort -V)); mkdir $D/$1r; i=10
 for f in "${L[@]:0:$n}"; do convert $f -crop 620x440+310+170 +repage $D/$1r/$i.jpg; i=$((i+1)); done
 for f in $(ls $D/$1f/*.jpg | sort -V); do convert $f -crop 620x440+330+160 +repage -bordercolor '#e0b84a' -shave 4x4 -border 4 $D/$1r/$i.jpg; i=$((i+1)); done
 for f in "${L[@]:$n}"; do convert $f -crop 620x440+310+170 +repage $D/$1r/$i.jpg; i=$((i+1)); done
 convert $D/$1r/1*.jpg -resize 400x +append $D/$1.jpg; convert $D/$1.jpg -gravity NorthWest -pointsize 26 -fill white -undercolor '#000a' -annotate +6+6 " $1 " $D/$1.jpg; }
k=0; for s in $S; do one $s & k=$((k+1)); [ $((k%4)) = 0 ] && wait; done; wait
L=(); for s in $S; do L+=($D/$s.jpg); done; convert "${L[@]}" -append -quality 88 $O
