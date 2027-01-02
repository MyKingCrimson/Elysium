import sys,glob,numpy as np
from PIL import Image
for d in sys.argv[1:]:
    f=sorted(glob.glob(d+'/*.jpg')); 
    m=np.array([np.asarray(Image.open(x).convert('L').resize((96,54)),float) for x in f])
    a=m.mean((1,2)); j=np.abs(np.diff(a))
    # flash and return: a frame unlike both neighbours
    r=np.abs(m[1:-1]-(m[:-2]+m[2:])/2).mean((1,2))
    print(d,len(f),'jumps>4:',[(i+1,round(a[i+1]-a[i],1)) for i in np.where(j>4)[0]],'odd frames:',[(i+1,round(x,1)) for i,x in enumerate(r) if x>4])
