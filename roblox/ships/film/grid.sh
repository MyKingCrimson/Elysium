# grid.sh scene dir frames... -> dir.jpg
cd /tmp/film; sc=$1; d=$2; shift 2; f=$(IFS=,; echo "$*"); node shoot.mjs $sc $d $f; python3 - $d "$@" <<'P'
import sys
from PIL import Image
d,*k=sys.argv[1:]; n=(len(k)+1)//2
o=Image.new('RGB',(1920,540*n))
for i,x in enumerate(k): o.paste(Image.open(f'/tmp/film/{d}/{int(x):05d}.jpg').resize((960,540)),((i%2)*960,(i//2)*540))
o.save(f'/tmp/film/{d}.jpg')
P
