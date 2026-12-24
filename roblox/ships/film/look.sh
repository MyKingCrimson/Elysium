cd /tmp/film; NODE_PATH=$(npm root -g) node look.mjs | grep -v Driver; python3 -c "
from PIL import Image
im=[Image.open(f'/tmp/film/look_{k}.jpg').resize((800,450)) for k in 'abcdef']
o=Image.new('RGB',(1600,1350))
for i,x in enumerate(im): o.paste(x,((i%2)*800,(i//2)*450))
o.save('/tmp/film/look.jpg')"
