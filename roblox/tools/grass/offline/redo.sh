cd /tmp/q; rm -rf lk; cp -r flash_final lk; python3 look.py lk || exit 1
d(){ NEWDIR=/tmp/q/lk python3 dump.py new $2 $3 p_$1_new.json; python3 scene.py $1 new >/dev/null; }
d brew -7600 -3000 & d edge -3078 2666 & d town -6924 5028 & d ves -6214 2200 & wait
timeout 100 node draw.js brew_new edge_new town_new ves_new
python3 -c "
from PIL import Image
im=Image.new('RGB',(1600,1800))
for i,s in enumerate(('brew','edge')): im.paste(Image.open(f'i_{s}_new.jpg'),(0,i*900))
im.resize((1200,1350)).save('q.jpg')"
