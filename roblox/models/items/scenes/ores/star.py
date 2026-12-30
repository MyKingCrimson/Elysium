import sys,json,numpy as np; from PIL import Image; from scipy.ndimage import gaussian_filter as G
f=sys.argv[1]; j=json.load(open(f+'.json')); im=Image.open(f).convert('RGB'); c=(np.asarray(im)/255.)**2.2; h,w=c.shape[:2]; Y,X=np.mgrid[0:h,0:w].astype(float); r=np.random.default_rng(4)
col=np.array([(int(j['hex'][i:i+2],16)/255)**2.2 for i in(0,2,4)]); hot=.45+.55*col; x,y,S=j['x']*w,j['y']*h,j['step']*w*.62
dx,dy=X-x,Y-y; q=np.hypot(dx,dy)/S+1e-4; an=np.arctan2(dy,dx); R=np.zeros((h,w)); n=17
for i in range(n):
    a0=2*np.pi*(i+r.uniform(-.3,.3))/n; L=r.uniform(.35,1); da=np.angle(np.exp(1j*(an-a0))); wd=.018+.016*r.random(); R+=np.exp(-(da/(wd+.0014/(q+.08)))**2)*np.clip(1-q/L,0,1)**1.7
R=R*.75+np.exp(-(q/.07)**2)*2.4+np.exp(-q/.22)*.30; c=c+R[...,None]*hot*.95
L=np.zeros((h,w,3))
for i in range(70):  # sparks: long thin arcs
    a=r.uniform(0,2*np.pi); sp=S*r.uniform(.5,1.35); t0=r.uniform(.2,.6); t1=min(1,t0+r.uniform(.1,.3)); br=r.uniform(.6,2)
    for t in np.linspace(t0,t1,int(sp*(t1-t0)*2)+4):
        u,v=x+np.cos(a)*sp*t,y-np.sin(a)*sp*t*.8+.4*sp*t*t; k=(t-t0)/(t1-t0); xi,yi=int(u),int(v)
        if 2<xi<w-3 and 2<yi<h-3:
            g=np.exp(-((np.arange(-2,3)-(v-yi))**2)/.7)[:,None]*np.exp(-((np.arange(-2,3)-(u-xi))**2)/.7)[None]; L[yi-2:yi+3,xi-2:xi+3]=np.maximum(L[yi-2:yi+3,xi-2:xi+3],g[...,None]*hot*br*k**1.4)
c+=L+.6*np.stack([G(L[...,i],4) for i in range(3)],-1)
b=np.clip(c-.8,0,6); c+=np.stack([G(b[...,i],14) for i in range(3)],-1)*.3; Image.fromarray((np.clip(c,0,1)**(1/2.2)*255).astype('uint8')).save(f)
