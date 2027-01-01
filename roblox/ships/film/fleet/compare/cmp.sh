# cmp.sh out scene@t... : old (left) and new (right)
source /tmp/serve.sh; bash /tmp/sync.sh; cd ~/w/film; export NODE_PATH=$(npm root -g); O=$1; shift; mkdir -p ~/w/film_old
for q in "$@"; do n=${q%@*}; t=${q#*@}; [ -f /tmp/old_${n}_$t.jpg ] || { AT=$t W=1000 H=562 timeout 250 node fleet_shots.js $n 2>&1 | grep -i error; cp v_${n}_$t.jpg /tmp/old_${n}_$t.jpg; }
FLOW=1 AT=$t W=1000 H=562 timeout 250 node fleet_shots.js $n 2>&1 | grep -i error; cp v_${n}_$t.jpg /tmp/new_${n}_$t.jpg; done
python3 - $O "$@" <<'P'
import sys
from PIL import Image
n,*l=sys.argv[1:]
o=Image.new('RGB',(2000,565*len(l)))
for i,q in enumerate(l):
  a,t=q.split('@')
  for k,w in enumerate(('old','new')): o.paste(Image.open('/tmp/%s_%s_%s.jpg'%(w,a,t)).convert('RGB').resize((998,562),Image.LANCZOS),(1000*k,565*i))
o.save('/tmp/c_%s.jpg'%n)
P
