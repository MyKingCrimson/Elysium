import numpy as np,sys,json
from PIL import Image
from scipy.ndimage import gaussian_filter as G
def noise(h,w,s,seed,sx=2.2):
    r=np.random.default_rng(seed); o=np.zeros((h,w))
    for k in range(4):
        n=(int(h/s*2**k)+3,int(w/s/sx*2**k)+3); im=Image.fromarray(r.random(n).astype(np.float32)).resize((w,h),Image.BICUBIC); o+=np.asarray(im)/2**k
    return (o-o.min())/(o.max()-o.min())
def finish(path,out,haze=(.05,.07,.12),near=22,far=90,most=.8,expo=1.0,dust=160,dustc=(1,.9,.75),floor=.0,seed=1,vign=.35,contrast=1.05,sat=1.0,sparks=()):
    z=np.load(path+'.npz'); c=np.nan_to_num(z['c'].copy()); d=z['d'].copy(); g=z['g']; h,w=d.shape; d[d<=0]=1e3; Y,X=np.mgrid[0:h,0:w].astype(np.float32)
    mist=np.zeros((h,w,3))+np.array(haze); nz=noise(h,w,330,seed); lit=np.zeros_like(c)
    for x,y,dist,px,r,gg,b,p in g:
        q=np.sqrt((X-x)**2+(Y-y)**2)/max(px,1); f=np.exp(-q*1.5)*(.55+.9*nz); seen=np.clip((d-dist+px/w*18)/14+.55,0.12,1); lit+=(f*seen*p)[...,None]*np.array([r,gg,b])
    a=np.clip((d-near)/(far-near),0,1)**.8*most*(.65+.55*nz); a=np.clip(a,0,.95)[...,None]
    if 'm' in z and floor:
        m=z['m'].astype(np.float32); f=float(z['f']); v=np.stack([(X-w/2)/(w*f),-(Y-h/2)/(w*f),-np.ones_like(X)],-1); v/=np.linalg.norm(v,axis=-1,keepdims=True); wz=(v@m[2,:3])*np.minimum(d,90)+m[2,3]; low=np.exp(-np.clip(wz,0,50)/2.1)*np.clip((d-14)/26,0,1)*(.35+1.1*noise(h,w,210,seed+3,4.5)); low=np.clip(low*floor,0,.8)[...,None]
        near_l=np.stack([G(c[...,i],w/34) for i in range(3)],-1); c=c*(1-low)+(near_l*1.05+mist*.8+lit*.7)*low
    c=c*(1-a)+(mist+lit*.55)*a; c+=lit*.42
    c*=expo
    b=np.clip(c-.75,0,8); c=c+.16*np.stack([G(b[...,i],w/260) for i in range(3)],-1)+.22*np.stack([G(b[...,i],w/70) for i in range(3)],-1)+.16*np.stack([G(b[...,i],w/22) for i in range(3)],-1)
    r=np.random.default_rng(seed+7); D=np.zeros((h,w))
    for i in range(dust):
        x,y,s=r.uniform(0,w),r.uniform(0,h),r.choice([.8,1.1,1.7,2.6],p=[.5,.3,.15,.05]); x0,x1,y0,y1=int(max(0,x-9)),int(min(w,x+10)),int(max(0,y-9)),int(min(h,y+10)); D[y0:y1,x0:x1]+=np.exp(-((X[y0:y1,x0:x1]-x)**2+(Y[y0:y1,x0:x1]-y)**2)/(2*s*s))*r.uniform(.2,1)/s**.5
    amb=np.stack([G(c[...,i],w/40) for i in range(3)],-1); c+=D[...,None]*(amb*1.1+.01)*np.array(dustc)
    for (x,y,dx,dy,n,col,spread,length) in sparks:
        for i in range(n):
            t=r.random()**.6; an=np.arctan2(dy,dx)+r.normal()*spread; L=t*length*w; px,py=x*w+np.cos(an)*L,y*h+np.sin(an)*L+ .35*t*t*length*w*.5; ln=r.uniform(2,11)*(1.1-t)
            for k in np.linspace(0,1,8):
                qx,qy=px-np.cos(an)*ln*k,py-np.sin(an)*ln*k
                xi,yi=int(qx),int(qy)
                if 2<xi<w-3 and 2<yi<h-3: c[yi-1:yi+2,xi-1:xi+2]+=np.array(col)*(1-k)*(1.25-t)*np.array([[.12,.35,.12],[.35,1,.35],[.12,.35,.12]])[...,None]
    q=np.hypot((X/w-.5)*1.1,(Y/h-.5))*1.4; c*=(1-vign*np.clip(q,0,1.2)**2.2)[...,None]
    l=c.mean(-1,keepdims=True); c=l+(c-l)*sat
    c=np.clip(c,0,None); c=c*(1+c/9)/(1+c*.62)*1.18  # gentle shoulder
    o=np.clip(c,0,1)**(1/2.2); o=np.clip((o-.5)*contrast+.5,0,1); Image.fromarray((o*255).astype(np.uint8)).save(out,quality=93)
