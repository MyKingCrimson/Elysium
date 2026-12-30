# clip.sh scene from frames parts name : film a stretch in parallel parts
cd ~/w/film; export NODE_PATH=/opt/node22/lib/node_modules SHIPS=/tmp/w/f/wt-elzgmt/roblox/ships SHOTS=shots_p.js
S=$1; A=$2; N=$3; P=$4; O=$5; L=
for i in $(seq 0 $((P-1))); do n=$((N/P)); t=$(python3 -c "print(round(($A*24+$i*$n)/24,5))"); X=${S}__$O$i; rm -rf f_${X}*; L="$L $X"
 AT=$t N=$n node fleet_shots_p.js $X >/tmp/clip_$X.log 2>&1 & done; wait
rm -rf j_$O; mkdir j_$O; k=0; for X in $L; do grep -v leaves /tmp/clip_$X.log; for f in f_${X}*/*.jpg; do cp $f j_$O/$(printf %04d $k).jpg; k=$((k+1)); done; rm -rf f_${X}* $X.w ../dump_$X.luau ../track_$X.luau; done; echo $k frames
ffmpeg -v error -y -framerate 24 -i j_$O/%04d.jpg -pix_fmt yuv420p -crf 18 $O.mp4
