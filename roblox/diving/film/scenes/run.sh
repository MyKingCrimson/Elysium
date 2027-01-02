# run.sh scene prefix frames : stills in one sheet
rm -f $2_*.jpg; timeout 250 node shoot.cjs $1.js ${W:-960} ${H:-540} /tmp/film/$2_ 0/1 $3 | grep -v ms; python3 - $2 <<'P'
import glob,sys
from PIL import Image
L=sorted(glob.glob(f'/tmp/film/{sys.argv[1]}_0*.jpg'));o=Image.new('RGB',(640*3,360*((len(L)+2)//3)))
for i,f in enumerate(L):o.paste(Image.open(f).resize((640,360)),(i%3*640,i//3*360))
o.save(f'/tmp/film/{sys.argv[1]}.jpg')
P
