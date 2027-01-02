cd ~/w/film; export NODE_PATH=/opt/node22/lib/node_modules SHIPS=/tmp/w/f/wt-elzgmt/roblox/ships SHOTS=shots_p.js
S=$1; shift; for t in "$@"; do AT=$t node fleet_shots_p.js $S 2>&1 | grep -v leaves; done
python3 - $S "$@" <<'P'
import sys
from PIL import Image
S=sys.argv[1]; T=sys.argv[2:]; n=len(T); c=3 if n>4 else 2
W,H=640,360; o=Image.new('RGB',(W*c,H*((n+c-1)//c)))
for i,t in enumerate(T): o.paste(Image.open(f'v_{S}'+(f'_{t}' if float(t) else '')+'.jpg').resize((W,H)),(i%c*W,i//c*H))
o.save('sheet.jpg')
P
