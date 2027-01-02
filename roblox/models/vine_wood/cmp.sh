# cmp.sh out names spacing height width
for l in orig near mid far; do ORIG=1 python3 look.py c_$l.png $l $3 $4 $2 .5 ${5:-1600} >/dev/null 2>/tmp/vi/err || tail -3 /tmp/vi/err; done
python3 -c "
from PIL import Image
I=[Image.open(f'c_{l}.png').convert('RGB') for l in('orig','near','mid','far')];w,h=I[0].size;S=Image.new('RGB',(w,h*4))
[S.paste(i,(0,h*j)) for j,i in enumerate(I)];S.save('$1')"
