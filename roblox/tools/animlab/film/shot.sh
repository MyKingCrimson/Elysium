# shot.sh OUT SCENE SIDE SD TIME... : one still each, in parallel, full size
cd ~/w/film; export NODE_PATH=/opt/node22/lib/node_modules SHIPS=/tmp/w/f/wt-elzgmt/roblox/ships SHOTS=shots_p.js AZ=${AZ:-130} SU=${SU:-1.5}
S=$1; export SIDE=$2 SD=$3; shift 3; for t in "$@"; do AT=$t timeout 100 node fleet_shots_p.js $S >/dev/null 2>&1 & done; wait; for t in "$@"; do cp v_${S}_$t.jpg /tmp/w/x_${S}_${t}_$SIDE.jpg; done
