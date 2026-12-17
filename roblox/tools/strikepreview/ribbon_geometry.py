import numpy as np, math
from PIL import Image, ImageDraw, ImageFont
BG=(24,20,22); INK=(236,226,206); BODY=(40,30,34)
def swing(fps, dur=0.18):
    n=int(dur*fps)+1; out=[]
    piv=np.array([0,4.5,0.]); ax=np.array([0.3,1,0.15]); ax/=np.linalg.norm(ax)
    start=np.array([1,0.2,-0.4]); start-=ax*start.dot(ax); start/=np.linalg.norm(start)
    for i in range(n):
        t=i/(n-1); a=math.radians(-40+170*(t*t*(3-2*t)))
        v=start*math.cos(a)+np.cross(ax,start)*math.sin(a)+ax*ax.dot(start)*(1-math.cos(a))
        out.append((piv+v*1.6, piv+v*5.2))
    return out
def proj(p):
    cam=np.array([0,6,13.]); f=p-cam
    # look at (0,4,0)
    fwd=np.array([0,4,0])-cam; fwd/=np.linalg.norm(fwd); r=np.cross(fwd,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,fwd)
    z=f.dot(fwd); return (480+f.dot(r)/z*700, 300-f.dot(u)/z*700)
def ribbon(samples, keys=8, inner=.25, outer=1.12, taper=(.02,1), tc=.7, rim=.16):
    tips=[s[1] for s in samples]; bases=[s[0] for s in samples]
    if len(tips)>keys:
        L=[0]
        for i in range(1,len(tips)): L.append(L[-1]+np.linalg.norm(tips[i]-tips[i-1]))
        T=[];B=[];j=0
        for k in range(keys):
            w=L[-1]*k/(keys-1)
            while j<len(tips)-2 and L[j+1]<w: j+=1
            sp=L[j+1]-L[j]; t=min(1,max(0,(w-L[j])/sp if sp>1e-6 else 0))
            T.append(tips[j]+(tips[j+1]-tips[j])*t); B.append(bases[j]+(bases[j+1]-bases[j])*t)
        tips,bases=T,B
    n=len(tips); mids=[];bl=[];wd=[]
    for k in range(n):
        b=tips[k]-bases[k]; a=bases[k]+b*inner; c=bases[k]+b*outer; s=k/(n-1)
        tp=taper[0]+(taper[1]-taper[0])*s**tc
        mids.append(c+(a-c)*tp/2); bl.append(b); wd.append(np.linalg.norm(c-a)*tp)
    tang=[(mids[min(n-1,k+1)]-mids[max(0,k-1)])/(1 if k in(0,n-1) else 2) for k in range(n)]
    polys=[];rims=[]
    for k in range(n-1):
        c=np.linalg.norm(mids[k+1]-mids[k])/3
        P0,P3=mids[k],mids[k+1]; P1=P0+tang[k]/np.linalg.norm(tang[k])*c; P2=P3-tang[k+1]/np.linalg.norm(tang[k+1])*c
        def W(i):
            x=tang[i]/np.linalg.norm(tang[i]); w=bl[i]-x*bl[i].dot(x); return w/np.linalg.norm(w)
        L=[];R=[];RL=[];RR=[]
        for s in np.linspace(0,1,7):
            p=(1-s)**3*P0+3*(1-s)**2*s*P1+3*(1-s)*s*s*P2+s**3*P3
            wv=W(k)*(1-s)+W(k+1)*s; wv/=np.linalg.norm(wv); w=wd[k]*(1-s)+wd[k+1]*s
            L.append(proj(p-wv*w/2)); R.append(proj(p+wv*w/2))
            e=p+wv*(w/2-w*rim/2); RL.append(proj(e-wv*w*rim/2)); RR.append(proj(e+wv*w*rim/2))
        polys.append(L+R[::-1]); rims.append(RL+RR[::-1])
    return polys,rims
def panel(fps, mode):
    im=Image.new('RGB',(960,560),(150,140,120)); d=ImageDraw.Draw(im)
    S=swing(fps)
    for b,t in S: d.line([proj(b),proj(t)],fill=(110,100,90),width=1)
    if mode=='old':
        for i in range(len(S)-1):
            d.polygon([proj(S[i][0]),proj(S[i][1]),proj(S[i+1][1]),proj(S[i+1][0])],fill=BODY,outline=INK)
    else:
        P,R=ribbon(S)
        for p in P: d.polygon(p,fill=BODY)
        for r in R: d.polygon(r,fill=INK)
    b,t=S[-1]; d.line([proj(b),proj(t)],fill=(200,200,210),width=6)
    d.text((14,12),f"{'old: weapon trail (straight per frame)' if mode=='old' else 'new: ribbon on the swept path'}  |  {fps} fps, {len(S)} samples",fill=(0,0,0))
    return im
sheet=Image.new('RGB',(1920,1120))
for i,(f,m) in enumerate([(60,'old'),(60,'new'),(30,'old'),(30,'new')]):
    sheet.paste(panel(f,m),((i%2)*960,(i//2)*560))
sheet.save('/mnt/project-files/effects-preview/slash-ribbon-geometry-v1.jpg',quality=88)
