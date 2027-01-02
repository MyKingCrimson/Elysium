"""lay a cut-out render on painted water: python3 back.py IN OUT top mid bottom"""
import sys,numpy as np
from PIL import Image,ImageFilter
def water(w,h,cols,seed=1):
    c=[np.array([int(q[i:i+2],16) for i in (1,3,5)],float) for q in cols]; y,x=np.mgrid[0:h,0:w]; u,v=x/w,y/h; r=np.random.default_rng(seed); t=v+.035*np.sin(u*7+1)+.02*np.sin(u*17+v*9); t=np.clip(t,0,1)[...,None]; a=np.where(t<.5,c[0]+(c[1]-c[0])*t*2,c[1]+(c[2]-c[1])*(t*2-1))
    for _ in range(7):
        x0,wd,k=r.uniform(-.1,1.1),r.uniform(.03,.10),r.uniform(.05,.13); d=np.abs(u-x0-(v*.35))/wd; a+=(255-a)*(k*np.clip(1-d,0,1)**.5*np.clip(1-v*1.1,0,1))[...,None]
    f=v>.90+.02*np.sin(u*9+seed)+.012*np.sin(u*23); a[f]=a[f]*.80; return Image.fromarray(a.clip(0,255).astype('uint8'))
def lay(src,cols,seed=1):
    o=Image.open(src).convert('RGBA'); w=water(*o.size,cols,seed).convert('RGBA'); w.alpha_composite(o); return w.convert('RGB')
if __name__=='__main__': lay(sys.argv[1],sys.argv[3:6]).save(sys.argv[2],quality=92)
