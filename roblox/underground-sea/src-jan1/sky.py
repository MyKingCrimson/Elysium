import numpy as np, json, math
from PIL import Image, ImageDraw, ImageFilter
def project(L,eye,yaw,pitch,f,W,H):
    """the game's rule: true direction, drawn at 700, size*700/dist but never under 1.15 studs"""
    P=np.array([l['p'] for l in L])-np.array(eye); d=np.linalg.norm(P,axis=1); u=P/d[:,None]
    cy,sy=math.cos(yaw),math.sin(yaw); fw=np.array([sy*math.cos(pitch),math.sin(pitch),-cy*math.cos(pitch)]); rt=np.array([cy,0,sy]); up=np.cross(rt,fw)
    z=u@fw; x=u@rt; y=u@up; S=np.array([l['s'] for l in L]); flat=np.hypot(P[:,0],P[:,2]); far=np.array([l['far'] for l in L])
    fade=np.clip((far*1.05-flat)/(far*.2),0,1); s=np.maximum(np.minimum(S/d,.0085)*700,1.15*np.clip(fade*2,0,1))*fade
    ok=(z>.05)&(u[:,1]>.085)&(s>0); return W/2+f*x/np.maximum(z,.05),H/2-f*y/np.maximum(z,.05),s*f/700/np.maximum(z,.05),ok,d
def paint(base,L,k,eye,yaw,pitch,f,mask=None,flares=120,mist=(9,15,19),seed=0,occl=None,cap=1500,clouds=None,dep=None):
    """base: HxWx3 float 0..1. mask: 1 where lights may show"""
    H,W=base.shape[:2]; q=3; X,Y,S,ok,d=project(L,eye,yaw,pitch,f,W,H); im=Image.new('RGB',(W*q,H*q)); D=ImageDraw.Draw(im,'RGB')
    o=np.argsort(-np.array([l['s'] for l in L])/d); rank=np.empty(len(L),int); rank[o]=range(len(L))
    vis=[i for i in o if ok[i] and -60<X[i]<W+60 and -60<Y[i]<H+60][:cap]; print('in view',len(vis)); fl=set(vis[:flares]); walls=[]
    for i in vis:
        if L[i]['k']=='end':                                   # the fine thread itself
            t=(L[i]['p'][0],L[i]['p'][1]+L[i]['hang'],L[i]['p'][2]); X2,Y2,_,_,_=project([dict(L[i],p=t)],eye,yaw,pitch,f,W,H); D.line([(X2[0]*q,Y2[0]*q),(X[i]*q,Y[i]*q)],fill=(16,30,36),width=max(1,int(.9*q*W/1920)))
        x,y,s=X[i]*q,Y[i]*q,S[i]*q
        if not(-50<x<W*q+50 and -50<y<H*q+50): continue
        g=L[i]['g'][k]
        if g<.02: continue
        if L[i]['k']=='wall':
            if dep is None: continue
            xi,yi=int(X[i]),int(Y[i])
            if not(2<=xi<W-2 and 2<=yi<H-2): continue
            w_=dep[yi-2:yi+3,xi-2:xi+3]; w_=w_[w_>0]
            if not len(w_) or abs(w_*10-d[i]).min()>14+.02*d[i]: continue
            walls.append((x,y,s*q if False else s,g,i)); continue
        r=s*(.55+.45*g); c=np.array(L[i]['c'])/255; c=(c*.77*min(1,.12+g*1.05)+np.array(mist)/255*.23); col=tuple(int(255*min(v,1)) for v in c)
        D.polygon([(x-r,y),(x,y-r),(x+r,y),(x,y+r)] if i not in fl else [(x+r*.9*math.cos(a*math.pi/3+.3),y+r*.9*math.sin(a*math.pi/3+.3)) for a in range(6)],fill=col)
        if i in fl and g>.6 and L[i]['hang']==0:
            e=r*(1+2.6*(g-.6)/.4); w=r*.13; D.polygon([(x-e,y),(x,y-w),(x+e,y),(x,y+w)],fill=col); D.polygon([(x,y-e),(x-w,y),(x,y+e),(x+w,y)],fill=col)
    jm=Image.new('RGB',(W*q,H*q)); E=ImageDraw.Draw(jm)
    for x,y,s,g,i in walls: r=s*(.55+.45*g); c=np.array(L[i]['c'])/255*.9*min(1,.12+g*1.05); E.polygon([(x-r,y),(x,y-r),(x+r,y),(x,y+r)],fill=tuple(int(255*v) for v in c))
    jm=jm.resize((W,H),Image.BOX); wa=sum(np.asarray(jm.filter(ImageFilter.GaussianBlur(b)) if b else jm).astype(float)/255*k for b,k in((0,1.),(W/260,1.1),(W/60,1.3)))
    im=im.resize((W,H),Image.BOX); a=np.asarray(im).astype(float)/255; h=np.asarray(im.filter(ImageFilter.GaussianBlur(W/260))).astype(float)/255; h2=np.asarray(im.filter(ImageFilter.GaussianBlur(W/70))).astype(float)/255
    s=a+h*.9+h2*.7
    if clouds is not None: s=s+clouds
    if mask is not None: s*=mask[...,None]
    return base+s+wa

def haze(W,H,eye,yaw,pitch,f,most=24):
    q=json.load(open('/tmp/r2/patches.json')); L=[dict(p=(a,-1545,b),s=w,far=99999,c=(0,0,0)) for a,b,w,t in q]; X,Y,S,ok,d=project(L,eye,yaw,pitch,f,W,H); o=np.zeros((H,W)); yy,xx=np.mgrid[:H,:W]; n=0
    for i in np.argsort(-S*np.array([v[3] for v in q])):
        if not ok[i] or not(-S[i]<X[i]<W+S[i] and -S[i]<Y[i]<H+S[i]) or n>=most: continue
        n+=1; el=(eye[1]*0+1440)/d[i]; rx=S[i]*.62; ry=max(rx*el*1.3,8); o+=.16*q[i][3]*np.exp(-(((xx-X[i])/rx)**2+((yy-Y[i])/ry)**2)*1.6)
    return o[...,None]*np.array([.36,.72,.80])
