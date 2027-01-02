import sys
from PIL import Image
out,cols,*L=sys.argv[1:];cols=int(cols);W,H=(1280,720)
o=Image.new('RGB',(W*cols,H*-(-len(L)//cols)),(20,20,24))
for i,n in enumerate(L):o.paste(Image.open(f'/tmp/w/x_{n}.jpg').resize((W,H)),(i%cols*W,i//cols*H))
o.save(out,quality=90);o.resize((o.width//3,o.height//3)).save('/tmp/w/s_'+out.split('/')[-1])
