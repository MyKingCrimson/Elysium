# rows.sh stage samples px
cd /tmp/ck2; i=0; for g in Coal,Copper,Iron,Lead Silver,ColdIron,Gold,Amethyst Sapphire,Obsidian,Emerald,Ruby Platinum,Diamond,Mithral,Adamante,GlacialObsidian; do i=$((i+1)); timeout 105 python3 st.py /tmp/ck2/s$i.png $2 $3 $1 $g > /tmp/ck2/l$i 2>&1 & done; wait; grep -h Error l?
python3 -c "
from PIL import Image
I=[Image.open(f'/tmp/ck2/s{i}.png').convert('RGB') for i in (1,2,3,4)]
o=Image.new('RGB',(I[0].width,sum(i.height for i in I))); y=0
for i in I: o.paste(i,(0,y)); y+=i.height
o.save('/tmp/ck2/s.jpg')"
