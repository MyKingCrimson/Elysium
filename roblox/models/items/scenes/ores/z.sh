cd /tmp/ck2; i=0; for n in $2; do i=$((i+1)); (timeout 100 python3 st.py z$i.png 12 1000 $1 $n >l$i 2>&1)& done; wait; grep -h Error l?; python3 -c "
from PIL import Image
I=[Image.open(f'/tmp/ck2/z{i}.png').convert('RGB') for i in (1,2,3,4)]
o=Image.new('RGB',(2000,2000))
for k,i in enumerate(I): o.paste(i.resize((1000,int(i.height*1000/i.width))).crop((0,0,1000,1000)),(k%2*1000,k//2*1000))
o.resize((1500,1500)).save('/tmp/ck2/z.jpg')"
