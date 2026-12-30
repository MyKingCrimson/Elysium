import numpy as np, sys
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from scipy.ndimage import gaussian_filter as G, map_coordinates, zoom
from scipy.spatial import cKDTree
W,H=1760,990; BX=(250,95,1130,590)
Y,X=np.mgrid[0:H,0:W].astype(np.float32)
base=np.asarray(Image.open('/tmp/idea/base.jpg').convert('RGB').crop(BX).resize((W,H),Image.LANCZOS)).astype(np.float32)/255
m=np.asarray(Image.open('/tmp/idea/mask.jpg').convert('RGB').crop(BX).resize((W,H),Image.BICUBIC)).astype(np.float32)/255
sm=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
_f=np.clip(1-np.maximum(np.abs(X-1085)/120,np.abs(Y-745)/62),0,1); _f=np.clip(_f*5,0,1)[...,None]; base=base*(1-_f)+np.roll(base,-125,0)*_f
ME,FOE=sm(.35,.65,m[...,0]),sm(.35,.65,m[...,1]); BODY=np.maximum(ME,FOE)
col=lambda h:np.array([int(h[i:i+2],16) for i in (1,3,5)],np.float32)/255
def noise(seed,sx,sy=None,o=5,p=.5):
    sy=sy or sx; r=np.random.RandomState(seed); out=np.zeros((H,W),np.float32); a=1;t=0
    for k in range(o):
        h,w=max(2,int(H/sy*2**k)+3),max(2,int(W/sx*2**k)+3)
        g=r.rand(h,w).astype(np.float32); yy=Y/sy*2**k; xx=X/sx*2**k
        out+=a*map_coordinates(g,[np.clip(yy,0,h-1),np.clip(xx,0,w-1)],order=1); t+=a; a*=p
        if min(sx,sy)/2**(k+1)<2: break
    return out/t
def poly(ps,blur=.7):
    im=Image.new('L',(W*2,H*2)); d=ImageDraw.Draw(im)
    for p in ps: d.polygon([(x*2,y*2) for x,y in p],fill=255)
    a=np.asarray(im.resize((W,H),Image.LANCZOS)).astype(np.float32)/255
    return G(a,blur) if blur else a
def wedge(p,q,w,n=10,tl=.035):
    """a cuneiform wedge: broad hollow head at p, tail to q"""
    p,q=np.array(p,float),np.array(q,float); L=np.linalg.norm(q-p); u=(q-p)/L; v=np.array([-u[1],u[0]]); h=min(L*.42,w*1.25); pts=[]
    for t in np.linspace(0,1,n): pts.append(p+v*w*(.5-t)+u*w*.13*(1-(2*t-1)**2)+u*0)
    for t in np.linspace(0,1,n)[1:]: pts.append(p-v*w*((.5-tl)*(1-t)**2.2+(tl+(.035 if tl<.05 else .02)*(1-t)))+u*h*t)
    pts.append(q-v*w*tl); pts.append(q+v*w*tl)
    for t in np.linspace(1,0,n)[:-1]: pts.append(p+v*w*((.5-tl)*(1-t)**2.2+(tl+(.035 if tl<.05 else .02)*(1-t)))+u*h*t)
    return pts
def curve(ps,n=400):
    ps=np.array(ps,float); k=len(ps); P=np.vstack([2*ps[0]-ps[1],ps,2*ps[-1]-ps[-2]]); o=[]
    for i in range(k-1):
        a,b,c,d=P[i:i+4]
        for t in np.linspace(0,1,n//(k-1),endpoint=False): o.append(.5*(2*b+(c-a)*t+(2*a-5*b+4*c-d)*t*t+(3*b-a-3*c+d)*t**3))
    o.append(ps[-1]); return np.array(o)
def along(c,dx=0,dy=0):
    """u 0..1 along the curve and signed distance to it, for every pixel"""
    t=cKDTree(c); q=np.stack([(X+dx).ravel()[...],(Y+dy).ravel()],1); d,i=t.query(q,workers=-1); g=np.gradient(c,axis=0); g/=np.linalg.norm(g,axis=1)[:,None]+1e-6
    e=q-c[i]; s=np.sign(e[:,0]*-g[i,1]+e[:,1]*g[i,0]); return (i/(len(c)-1)).reshape(H,W).astype(np.float32),(d*s).reshape(H,W).astype(np.float32)
def over(im,c,a): a=np.clip(a,0,1)[...,None]; return im*(1-a)+np.asarray(c,np.float32)*a
def add(im,c,a): return im+np.asarray(c,np.float32)*a[...,None]
def ramp(v,stops):
    xs=[s[0] for s in stops]; cs=np.array([s[1] for s in stops]); return np.stack([np.interp(v,xs,cs[:,k]) for k in range(3)],-1).astype(np.float32)
def bodies(im,src=None,a=None): return over(im,base if src is None else src,BODY if a is None else a)
def pool(im,c,x,y,r,k,flat=.3): return add(im,c,k*np.exp(-(((X-x)/r)**2+((Y-y)/(r*flat))**2))*(1-.0*BODY))*1
def warp(im,dx,dy): return np.stack([map_coordinates(im[...,k],[np.clip(Y+dy,0,H-1),np.clip(X+dx,0,W-1)],order=1) for k in range(3)],-1)
def glyphs(txt,cx,cy,s,ang=0):
    f=ImageFont.truetype('/tmp/font/c.ttf',int(s)); im=Image.new('L',(int(s*1.8*len(txt))+40,int(s*2.2))); ImageDraw.Draw(im).text((im.width//2,im.height//2),txt,font=f,fill=255,anchor='mm')
    im=im.rotate(ang,expand=True,resample=Image.BICUBIC); o=Image.new('L',(W,H)); o.paste(im,(int(cx-im.width/2),int(cy-im.height/2))); return np.asarray(o).astype(np.float32)/255
def light(im,c,x,y,k,r=260):
    """a glow on the bodies from the side the light is on"""
    g=np.exp(-((X-x)**2+(Y-y)**2)/(2*r*r)); return im*(1+0)+BODY[...,None]*c*(k*g)[...,None]*(.35+im)
def save(im,n,bloom=.0):
    if bloom: b=np.clip(im-.72,0,2); im=im+bloom*np.stack([G(b[...,k],9)+.7*G(b[...,k],32) for k in range(3)],-1)
    Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).save('/tmp/idea/%s.png'%n)
