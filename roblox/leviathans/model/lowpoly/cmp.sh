export DET=1.35; k=${2:-.6}
python3 met.py $1 hero $k 2>&1 | tail -1 | cut -c1-300;  python3 met.py $1 face $k 2>&1 | tail -1 | cut -c1-300
python3 -c "
from PIL import Image
f=lambda p,s:Image.open(p).convert('RGB').resize(s)
c=Image.new('RGB',(2000,1240)); c.paste(f('/tmp/m/d_$1_hero.png',(1000,563)),(0,0)); c.paste(f('g_$1_hero.png',(1000,563)),(1000,0)); c.paste(f('/tmp/m/d_$1_face.png',(1000,667)),(0,570)); c.paste(f('g_$1_face.png',(1000,667)),(1000,570)); c.save('v.png')"
