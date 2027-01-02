# Round 3 overrides on top of round 2 (critic notes Dec 21 22:51 UTC)
import sys; sys.path.insert(0,__import__('os').path.dirname(__file__))
exec(open(''+__import__('os').path.dirname(__file__)+'/white_d_sheets.py').read().split("if __name__")[0])
from white_sword import sword_parts
P_OUT='/mnt/project-files/effects-preview/'
def strokeD(d,B,col=WHITE,W=0.62,age=0.0,seed=3,torn=0.0,ecol=None,tailcol=None,cf=0.27):
    """slim core (cf*W wide), thickest just behind the head, one smooth inner curve, 2-3 long gaps;
    strands on the inner side; last third frays"""
    rnd=random.Random(seed)
    prof=lambda u: 0.18 if u<=0 else max(0.18, math.sin(math.pi*min(1,u*1.05))**0.75*u**0.45) if u<0.97 else 0.18+(1-u)*2
    cu0=0.3+age*0.75+0.04*torn; pk=0.86
    def bump(u):
        if u<=cu0: return 0.0
        if u<=pk: return math.sin(math.pi/2*min(1,(u-cu0)/max(1e-3,pk-cu0)))**1.4
        return 1-(u-pk)/(1-pk)*0.8
    if cu0<0.95:
        d.polygon(poly(B,cu0,1,lambda u:1-cf*W*bump(u),lambda u:1.0,n=120,lag=0.05),fill=col+(255,))
        for k in range(rnd.choice([2,3])):  # long thin gaps through the core, along the sweep
            tt=rnd.uniform(0.3,0.75); a=max(cu0+0.05,rnd.uniform(0.35,0.55)); b=min(0.94,a+rnd.uniform(0.25,0.4))
            if b-a>0.08: taper_line(d,[B.pt(u,1-cf*W*bump(u)*tt) for u in np.linspace(a,b,30)],rnd.choice([1,1.5]),(0,0,0),0)
    for k in range(int(9+6*torn)):
        c=rnd.uniform(0.45,1.0); w=rnd.choice([1,1.5,2,3,4,5])*(1+torn*0.3); op=int(255*rnd.uniform(0.45,1.0))
        u0=rnd.uniform(0.05,0.7)+age*rnd.uniform(0.6,1.0); u1=min(0.97,u0+rnd.uniform(0.15,0.6))
        mode=rnd.choice(['merge','split','keep','keep'])
        if u0>=u1-0.03: continue
        pieces=[(u0,u1)] if rnd.random()<0.5 else [(u0,u0+(u1-u0)*0.45),(u0+(u1-u0)*rnd.uniform(0.55,0.65),u1)]
        for a,b in pieces:
            pts=[]
            for u in np.linspace(a,b,24):
                f=(u-u0)/max(1e-6,u1-u0); depth=c
                if mode=='merge': depth=c*(1-f)+0.35*f
                if mode=='split': depth=c+0.3*(1-f)
                pts.append(B.pt(u,1-W*prof(u)*depth))
            taper_line(d,pts,w,(ecol if ecol and rnd.random()<0.5 else col),op)
    for k in range(int(8+8*torn)):
        t=rnd.uniform(0.55,1.0); w=rnd.choice([1,2,2,3,4])*(1+torn*0.3); op=int(255*rnd.uniform(0.35,0.95))
        u0=rnd.uniform(0.02,0.3)+age*rnd.uniform(0.7,1.1); u1=cu0+rnd.uniform(0.0,0.12)
        if torn: u0=max(0.0,u0-rnd.uniform(0,0.12)*torn)
        if u0>=u1-0.03: continue
        tt=t+rnd.uniform(-0.04,0.04)
        taper_line(d,[B.pt(u,1-(1-tt)*W*prof(u)) for u in np.linspace(u0,u1,20)],w,tailcol or col,op)
    if cu0<0.9: d.line([B.pt(u,1.0) for u in np.linspace(max(cu0+0.08,0.4),0.995,40)],fill=col+(255,),width=S)
def burstD(d,c,r,col=WHITE,frame=0,seed=5,dirv=(1,0)):
    """frame 0: thin 4-point star stretched along the cut (3:1) + needles thrown to the far side; later: open broken arcs"""
    rnd=random.Random(seed); x,y=c[0]*S,c[1]*S; r*=S; dv=np.array(dirv,float); dv/=np.linalg.norm(dv); nv=np.array([-dv[1],dv[0]])
    def spike(a_dir,L,w,op):
        e=np.array([x,y])+a_dir*L; p=np.array([-a_dir[1],a_dir[0]])
        d.polygon([tuple(e),tuple(np.array([x,y])+p*w),tuple(np.array([x,y])-p*w)],fill=col+(op,))
    if frame==0:
        for sg in (1,-1): spike(dv*sg,r*1.6,r*0.09,255); spike(nv*sg,r*0.53,r*0.08,255)
        for i in range(5):
            a=math.atan2(dv[1],dv[0])+rnd.uniform(-0.6,0.6); u=np.array([math.cos(a),math.sin(a)])
            s0=r*rnd.uniform(0.35,0.6); L=r*rnd.uniform(0.6,1.5)
            taper_line(d,[(x+u[0]*(s0+L*s),y+u[1]*(s0+L*s)) for s in np.linspace(0,1,10)],rnd.uniform(1.5,3),col,255)
    else:
        rr=r*(0.55+0.35*frame); op=int(255*(1-(frame-1)/5))
        for k in range(4):
            a0=math.atan2(dv[1],dv[0])+k*math.pi/2+rnd.uniform(0.2,0.5); span=rnd.uniform(0.6,1.0)
            d.arc([x-rr,y-rr,x+rr,y+rr],math.degrees(a0),math.degrees(a0+span),fill=col+(op,),width=int(S*(5-frame)))
        for i in range(5):
            a=math.atan2(dv[1],dv[0])+rnd.uniform(-0.6,0.6); u=np.array([math.cos(a),math.sin(a)]); s0=r*(0.6+0.45*frame); L=r*rnd.uniform(0.3,0.6)
            taper_line(d,[(x+u[0]*(s0+L*s),y+u[1]*(s0+L*s)) for s in np.linspace(0,1,8)],1.5,col,op)
def m_fire(d,B,col,rnd):
    for i in range(14):
        u=rnd.uniform(0.35,0.97); L=rnd.uniform(0.06,0.13); h=rnd.uniform(0.1,0.2)
        pts=[B.pt(u-L*s*(1+0.6*s),0.985+h*(s**0.7)*(1-0.45*s**2)) for s in np.linspace(0,1,16)]
        taper_line(d,pts,rnd.uniform(3,5.5),col,int(rnd.uniform(200,255)))
def m_sea(d,B,col,rnd):
    for i in range(5):
        u=rnd.uniform(0.42,0.92); e=np.array(B.pt(u,1.0)); o=np.array(B.pt(u,1.2))-e; o/=np.linalg.norm(o)
        r=rnd.uniform(10,17)*S; c=e+o*r; a0=math.atan2(-o[1],-o[0]); pts=[]
        for k in range(30):
            a=a0-k*0.24; rr=r*(1-k/34); pts.append((c[0]+math.cos(a)*rr,c[1]+math.sin(a)*rr))
        for k in range(len(pts)-1): d.line([pts[k],pts[k+1]],fill=col+(255,),width=max(1,int(S*(4-k/9))))
    for i in range(24):
        u=rnd.uniform(0.35,0.98); x,y=B.pt(u-rnd.uniform(0,0.06),1.05+rnd.uniform(0,0.3)); r=rnd.uniform(1.5,3.5)*S
        d.ellipse([x-r,y-r,x+r,y+r],fill=col+(int(rnd.uniform(140,255)),))
def m_storm(d,B,col,rnd):
    for i in range(5):
        u=rnd.uniform(0.35,0.95); p=np.array(B.pt(u,1.0)); q=np.array(B.pt(u-0.05,1.55)); dv=q-p
        pts=[tuple(p)]; nv=np.array([-dv[1],dv[0]])/np.linalg.norm(dv)
        for s in np.linspace(0.2,1,5): pts.append(tuple(p+dv*s+nv*rnd.uniform(-10,10)*S))
        d.line(pts,fill=col+(255,),width=6*S); d.line(pts,fill=WHITE+(255,),width=2*S)
        j=pts[2]; d.line([j,tuple(np.array(j)+dv*0.4+nv*16*S)],fill=col+(235,),width=3*S)
MAGIC={'fire':(FIRE,m_fire),'sea':(SEA,m_sea),'storm':(STORM,m_storm),'blood':(BLOOD,m_blood),'holy':(HOLY,m_holy)}
def light_arc(): return Arc(SH,TIP,-1.9,phi=-0.35,k=0.62)
def heavy_arc(): return Arc(SH,TIP,-2.0,phi=-0.2,k=0.58,bend=0.08,over=1.06)
def fin_arcs(): return Arc(SH,TIP,-2.6,phi=-0.25,k=0.45,bend=0.05,over=1.08), Arc(SH,TIP,-2.0,phi=1.05,k=0.7,r0f=0.4,over=0.9)
MOVE={'light':(0.5,0.36,0),'heavy':(0.8,0.39,1),'finisher':(0.62,0.3,1)}
def erase_under(ov,L,grow=11):
    """leave a clear gap in ov wherever L will be drawn"""
    a=L.getchannel('A').filter(ImageFilter.MaxFilter(grow)); base=ov.getchannel('A')
    ov.putalpha(Image.fromarray(np.minimum(np.asarray(base),255-np.asarray(a)).astype(np.uint8))); return ov
def blank(): return Image.new('RGBA',(W*S,H*S),(0,0,0,0))
def draw_strike(ov,kind='light',g=1.0,age=0.0,magic=None,skill=None,perk=None,glint_u=0.65,seed=3,g2=None):
    rnd=random.Random(seed+11); col=hexc(MAGIC[magic][0]) if magic else None
    Wd,cf,torn=MOVE[kind]
    arcs=[light_arc()] if kind=='light' else [heavy_arc()] if kind=='heavy' else list(fin_arcs())
    if skill=='double':
        gg=g2 if g2 is not None else max(0,g-0.12)
        if gg>0.15:
            Bd=Part(Arc(SH,TIP,-1.9,phi=-0.35,k=0.62,r0f=0.22,over=0.8),gg)
            ov=comp(ov,layer(lambda dd: strokeD(dd,Bd,W=0.36,cf=0.32,age=min(1,age+0.1),seed=seed+5),0.8))
    d=ImageDraw.Draw(ov)
    if col and age<0.9 and g>0.5: MAGIC[magic][1](d,Part(arcs[0],g),col,rnd)
    strokeD(d,Part(arcs[0],g),W=Wd,cf=cf,age=age,seed=seed,torn=torn,ecol=col,tailcol=col)
    if len(arcs)>1:
        gg=g2 if g2 is not None else g
        if gg>0.1:
            L=blank(); strokeD(ImageDraw.Draw(L),Part(arcs[1],gg),W=Wd*0.8,cf=cf,age=age,seed=seed+1,torn=torn)
            ov=comp(erase_under(ov,L),L); d=ImageDraw.Draw(ov)
    if skill=='cross':
        L=blank(); strokeD(ImageDraw.Draw(L),Turn(Part(light_arc(),g),1.25),W=0.5,cf=0.27,age=age,seed=seed+8)
        ov=comp(erase_under(ov,L,9),L); d=ImageDraw.Draw(ov)
    if perk=='keen' and age<0.6:
        B=Part(arcs[0],g)
        for du,op,r in [(-0.2,60,20),(-0.1,120,30),(0,255,52)]:
            u=glint_u+du
            if 0.2<u<1: glint(d,B.pt(u,1.0),r*S,op)
        d.line([B.pt(u,1.0) for u in np.linspace(glint_u-0.18,glint_u,20)],fill=WHITE+(255,),width=2*S)
    if kind=='finisher' and g>0.6: dust(d)
    return ov
# ---- moving sword (the still one is painted out) ----
CLEAN={}
def scene(ground='grass'):
    if ground not in CLEAN: CLEAN[ground]=sword_parts(bg(ground))
    return CLEAN[ground]
def sword_at(spr,A,u):
    """similarity map of the real sword (pommel..tip) onto the stroke's blade line at sweep u"""
    s0=np.array(HILT); s1=np.array(TIP)
    q0=np.array(A.pt(u,(0-A.r0f)/(A.over-A.r0f)))/S; q1=np.array(A.pt(u,(1-A.r0f)/(A.over-A.r0f)))/S
    vs=s1-s0; vd=q1-q0; k=np.linalg.norm(vd)/np.linalg.norm(vs); a=math.atan2(vd[1],vd[0])-math.atan2(vs[1],vs[0])
    F=k*np.array([[math.cos(a),-math.sin(a)],[math.sin(a),math.cos(a)]]); t=q0-F@s0; Fi=np.linalg.inv(F); ti=-Fi@t
    return spr.transform(spr.size,Image.AFFINE,(Fi[0,0],Fi[0,1],ti[0],Fi[1,0],Fi[1,1],ti[1]),resample=Image.BICUBIC)
class PartU:  # Part exposing the full Arc attributes for sword_at
    pass
def shot(ov,label,note,A=None,u=1.0,ground='grass',still=False):
    if still: im=bg(ground).convert('RGBA')
    else:
        clean,spr=scene(ground); im=clean.convert('RGBA')
        if A is not None: im=Image.alpha_composite(im,sword_at(spr,A,u))
    return finish(im,ov,label,note)
