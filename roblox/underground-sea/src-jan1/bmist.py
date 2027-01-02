"""bmist.py VIEW LIFT [WATER FLOOR FAR]: lifts the light a little and lays the low mist over floor, rift and sea, by true position. In the game: drifting mist cards near the player"""
import sys,numpy as np; from PIL import Image,ImageFilter
v=sys.argv[1]; g=float(sys.argv[2]); kw,kf,far=[float(x) for x in (sys.argv[3:6] or (1,1,1))]
a=np.asarray(Image.open(f'/tmp/r2/b_{v}w.png').convert('RGBA')).astype(float)/255; P=np.load(f'/tmp/r2/P_{v}.npy').astype(float); E=np.load(f'/tmp/r2/b_{v}.npz')['pos']*10; hit=~np.isnan(P[...,0]); P=np.where(hit[...,None],P,E); L=np.linalg.norm(P-E,axis=-1)
a[...,:3]=1-(1-a[...,:3])**g
def n(x,y,f,s):
    r=np.random.default_rng(s); o=0
    for i in range(3):
        for _ in range(5): d=r.normal(0,1,2); d/=np.hypot(*d); k=f*2**i*r.uniform(.7,1.4); o=o+.55**i*np.sin((x*d[0]+y*d[1])*k+r.uniform(0,6.3))
    return o/2.4
def layer(z0,h):
    A,B=np.maximum(E[2]-z0,0)/h,np.maximum(P[...,2]-z0,0)/h; d=B-A; return L*np.where(np.abs(d)<1e-3,np.exp(-A),(np.exp(-A)-np.exp(-B))/np.where(np.abs(d)<1e-3,1,d))
x,y=P[...,0],P[...,1]; wx,wy=x+60*n(x,y,.008,5),y+60*n(y,x,.008,6)
m1=np.clip(.55+.75*n(wx,wy,.013,1),0,2); m2=np.clip(.35+.85*n(wx,wy,.011,2),0,2)
on=(P[...,2]>94.5)&(np.hypot(x,(y+130)/.88)<760); t=np.where(on,layer(96,7)*.011*kf*m1,0)+np.where(P[...,2]<90,layer(0,20)*.0052*kw*m2,0)
dk=np.exp(-np.maximum(L-900,0)/2600*far) if far else 1; f=(1-np.exp(-t))*.8*hit*np.exp(-np.maximum(L-3200,0)/900); C=np.array([38,58,62])/255; o=a[...,:3]*(1-f[...,None])+C*f[...,None]; o=o*dk[...,None]+np.array([9,15,19])/255*(1-dk[...,None]) if far else o
b=Image.fromarray((np.clip(o,0,1)*255*a[...,3:]).astype('u1')); W=b.size[0]; gl=np.asarray(b.filter(ImageFilter.GaussianBlur(W/110))).astype(float)/255; o=o+np.clip(gl-.22,0,1)*.5
al=np.maximum(a[...,3],f*.6*(a[...,3]>0))
if v=='above': sol=Image.fromarray(((hit&(P[...,2]>1.5))*255).astype('u1')).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(1)); al=np.maximum(al*np.asarray(sol)/255.,f*.9*(P[...,2]<1.5))
Image.fromarray((np.clip(np.dstack([o,al]),0,1)*255).astype('u1')).save(f'/tmp/r2/b_{v}f.png')
