bash /tmp/sync.sh; cp film/fleet/compare/pics.luau ~/w/; cd ~/w; for n in Lace Web Spray Glass; do ~/w/luau/luau pics.luau -a $n | head -c -1 > film/flow_$n.bin; done; ls -l film/flow_*
python3 - <<'P'
from PIL import Image
import os
h=os.path.expanduser('~/w/film/flow_')
o=Image.new('RGB',(1100,520),(40,80,90))
for n,z,x in (('Lace',256,0),('Spray',128,540)): i=Image.frombytes('RGBA',(z,z),open(h+n+'.bin','rb').read()).resize((512,512)); o.paste(i,(x,0),i)
o.save('/tmp/pics.png')
P
