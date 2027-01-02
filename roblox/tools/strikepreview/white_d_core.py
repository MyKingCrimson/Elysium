# Strike "D" preview v2: A's silhouette + irregular strands, head on the real blade (offline, PIL)
import math, random, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
exec(open(''+__import__('os').path.dirname(__file__)+'/white_styles.py').read().split("def halo(")[0])
S=2  # draw at 2x, downsample
INK=(77,70,63); FOG=(160,152,142)
FIRE='#D9934A'; SEA='#8FB0D6'; STORM='#B8B4E8'; BLOOD='#A8514C'; HOLY='#C2A059'
HILT=np.array([730.,350.]); TIP=np.array([505.,100.])
def rot(p): c,s=math.cos(p),math.sin(p); return np.array([[c,-s],[s,c]])
def plane(phi=-0.35, k=0.62): return rot(phi)@np.diag([1,k])@rot(-phi)
class Arc:
    """the blade segment (hilt..tip) rotated back round the shoulder P in a tilted plane.
    u 0 tail..1 head (head = the real blade), t 0 inner..1 outer (outer = tip path)"""
    def __init__(s, P, end, sweep, r0f=0.3, bend=0.0, phi=-0.35, k=0.62, over=1.03, hilt=None):
        s.P=np.array(P,float); s.M=plane(phi,k); s.Mi=np.linalg.inv(s.M); s.sw=sweep; s.bend=bend
        s.tip=np.array(end,float); s.hilt=np.array(HILT if hilt is None else hilt,float); s.r0f=r0f; s.over=over
        s.r0=r0f; s.L=1.0
    def pt(s,u,t):
        q=s.hilt+(s.r0f+(s.over-s.r0f)*t)*(s.tip-s.hilt)
        v=s.Mi@(q-s.P); a=-s.sw*(1-u); c,sn=math.cos(a),math.sin(a)
        v=np.array([c*v[0]-sn*v[1],sn*v[0]+c*v[1]])*(1+s.bend*math.sin(math.pi*u))
        p=s.P+s.M@v; return (p[0]*S,p[1]*S)
def poly(B,u0,u1,lo,hi,n=80,lag=0.0):
    us=np.linspace(u0,u1,n)
    top=[B.pt(u,hi(u)) for u in us]
    bot=[B.pt(min(u, u1-lag*(1-lo(u))),lo(u)) for u in us]
    return top+bot[::-1]
def taper_line(d,pts,w,col,op):
    n=len(pts)
    for i in range(n-1):
        s=(i+0.5)/(n-1); ww=max(1,int(round(w*S*math.sin(math.pi*s)**0.6)))
        d.line([pts[i],pts[i+1]],fill=col+(op,),width=ww)
def strokeD(d,B,col=WHITE,W=0.62,age=0.0,seed=3,torn=0.0,ecol=None,tailcol=None):
    """core = outer 60% of the crescent, solid with razor edge; strands on the inner side and the last third"""
    rnd=random.Random(seed)
    prof=lambda u: 0.18 if u<=0 else max(0.18, math.sin(math.pi*min(1,u*1.05))**0.75*u**0.45) if u<0.97 else 0.18+ (1-u)*2
    cu0=0.33+age*0.75+0.04*torn
    if cu0<0.97:
        # ragged start of the core
        ramp=lambda u: min(1.0,(u-cu0)/0.14)**0.7
        d.polygon(poly(B,cu0,1,lambda u:1-0.6*W*prof(u)*ramp(u),lambda u:1.0,lag=0.05),fill=col+(255,))
        for i in range(6):  # bites into the core start
            u=cu0+rnd.uniform(0,0.06); t=rnd.uniform(1-0.6*W*prof(u),1); x,y=B.pt(u,t); r=rnd.uniform(3,9)*S*0.5
            d.ellipse([x-r,y-r,x+r,y+r],fill=(0,0,0,0))
    # inner strands (random width, gaps, length; some merge into the core, some split off)
    for k in range(int(9+6*torn)):
        c=rnd.uniform(0.62,1.0)   # depth inside the inner 40% (1 = deepest)
        w=rnd.choice([1,1.5,2,3,4,6])*(1+torn*0.5); op=int(255*rnd.uniform(0.45,1.0))
        u0=rnd.uniform(0.05,0.7)+age*rnd.uniform(0.6,1.0); u1=min(0.985,u0+rnd.uniform(0.15,0.6))
        mode=rnd.choice(['merge','split','keep','keep'])
        if u0>=u1-0.03: continue
        pieces=[(u0,u1)] if rnd.random()<0.5 else [(u0,u0+(u1-u0)*0.45),(u0+(u1-u0)*rnd.uniform(0.55,0.65),u1)]
        for a,b in pieces:
            us=np.linspace(a,b,24); pts=[]
            for u in us:
                f=(u-u0)/max(1e-6,u1-u0); depth=c
                if mode=='merge': depth=c*(1-f)+0.6*f
                if mode=='split': depth=c+0.35*(1-f)
                pts.append(B.pt(u,1-W*prof(u)*depth))
            taper_line(d,pts,w,(ecol if ecol and rnd.random()<0.5 else col),op)
    # last third: the stroke frays into strands across the whole width
    for k in range(int(8+8*torn)):
        t=rnd.uniform(0.55,1.0); w=rnd.choice([1,2,2,3,5])*(1+torn*0.4); op=int(255*rnd.uniform(0.35,0.95))
        u0=rnd.uniform(0.02,0.3)+age*rnd.uniform(0.7,1.1); u1=cu0+rnd.uniform(-0.02,0.1)
        if torn: u0=max(0.0,u0-rnd.uniform(0,0.12)*torn)
        if u0>=u1-0.03: continue
        us=np.linspace(u0,u1,20); tt=t+rnd.uniform(-0.04,0.04)
        taper_line(d,[B.pt(u,1-(1-tt)*W*prof(u)/0.6*0.6) for u in us],w,tailcol or col,op)
    # razor edge highlight on the outer rim
    if cu0<0.9: d.line([B.pt(u,1.0) for u in np.linspace(max(cu0,0.4),0.995,40)],fill=col+(255,),width=S)
def soft_under(im,B,W=0.62,age=0.0):
    """snow/bright sky: a soft grey strand under the core's inner side instead of a hard offset"""
    L=Image.new('RGBA',(im.width//2,im.height//2),(0,0,0,0)); d=ImageDraw.Draw(L)
    cu0=0.33+age*0.75
    if cu0<0.97:
        pts=poly(B,cu0,1,lambda u:1-0.62*W*math.sin(math.pi*min(1,u))**0.75,lambda u:1-0.48*W*math.sin(math.pi*min(1,u))**0.75)
        d.polygon([(x/4,y/4) for x,y in pts],fill=FOG+(150,))
    L=L.filter(ImageFilter.GaussianBlur(2)).resize(im.size,Image.BILINEAR)
    return Image.alpha_composite(im,L)
def burstD(d,c,r,col=WHITE,frame=0,seed=5):
    """hit burst on the body: 9 uneven spikes + solid core (frame 0), then thin lines flying out"""
    rnd=random.Random(seed); x,y=c[0]*S,c[1]*S; r*=S
    if frame==0:
        n=9
        for i in range(n):
            a=i*2*math.pi/n+rnd.uniform(-.2,.2); L=r*rnd.uniform(0.6,1.25); wd=rnd.uniform(.12,.22)
            d.polygon([(x+math.cos(a)*L,y+math.sin(a)*L),(x+math.cos(a+wd)*r*.3,y+math.sin(a+wd)*r*.3),(x+math.cos(a-wd)*r*.3,y+math.sin(a-wd)*r*.3)],fill=col+(255,))
        d.ellipse([x-r*.36,y-r*.36,x+r*.36,y+r*.36],fill=col+(255,))
    else:
        for i in range(12):
            a=rnd.uniform(0,2*math.pi); r0=r*(0.5+0.35*frame)*rnd.uniform(.8,1.2); ln=r*rnd.uniform(.25,.5)/frame
            d.line([(x+math.cos(a)*r0,y+math.sin(a)*r0),(x+math.cos(a)*(r0+ln),y+math.sin(a)*(r0+ln))],fill=col+(int(255/frame),),width=max(1,int(S*1.5)))
        rr=r*0.25*frame; d.ellipse([x-rr,y-rr,x+rr,y+rr],outline=col+(int(200/frame),),width=S)
def dust(d,seed=9):
    rnd=random.Random(seed)
    for i in range(9):
        x0=rnd.uniform(420,860); y0=rnd.uniform(405,432); h=rnd.uniform(80,180); sway=rnd.uniform(-25,25)
        pts=[((x0+sway*math.sin(s*2.2)+s*sway*0.4)*S,(y0-h*s)*S) for s in np.linspace(0,1,18)]
        taper_line(d,pts,rnd.uniform(2.5,5),(206,198,188),int(rnd.uniform(110,170)))
def stand_in_blade(d,B,u):
    a=np.array(B.pt(u,B.r0/B.L*0+0.0)); b=np.array(B.pt(u,1/1.04))
    d.line([tuple(a),tuple(b)],fill=(90,86,84,255),width=4*S)
def finish(im,ov,label='',note='',bar=True):
    ov=ov.resize(im.size,Image.LANCZOS); out=Image.alpha_composite(im,ov).convert('RGB')
    if bar:
        dd=ImageDraw.Draw(out); dd.rectangle([0,H-62,W,H],fill=(20,17,15)); dd.text((14,H-58),label,fill=(233,227,217),font=font(24,True)); dd.text((14,H-28),note,fill=(167,159,148),font=font(18))
    return out
def canvas(ground='grass'):
    im=bg(ground).convert('RGBA'); ov=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); return im,ov,ImageDraw.Draw(ov)
MOVES={
 'light':dict(sweep=1.9,W=0.5,bend=0.0,torn=0.0,phi=-0.35),
 'heavy':dict(sweep=2.4,W=0.78,bend=0.07,torn=1.0,phi=-0.15),
 'finisher':dict(sweep=3.9,W=0.9,bend=0.05,torn=1.0,phi=-0.5),
}
def arc(kind,end=TIP,P=HILT,sweep=None):
    m=MOVES[kind]; return Arc(P,end,sweep or m['sweep'],bend=m['bend'],phi=m['phi'])
