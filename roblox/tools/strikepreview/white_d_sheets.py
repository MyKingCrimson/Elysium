exec(open(''+__import__('os').path.dirname(__file__)+'/white_d_core.py').read())
import os
P_OUT='/mnt/project-files/effects-preview/'
SH=(600,280)
def light_arc(): return Arc(SH,TIP,-1.9,phi=-0.35,k=0.62)
def heavy_arc(): return Arc(SH,TIP,-2.0,phi=-0.2,k=0.58,bend=0.08,over=1.06)
def fin_arcs(): return Arc(SH,TIP,-2.6,phi=-0.25,k=0.45,bend=0.05,over=1.08), Arc(SH,TIP,-2.4,phi=-0.9,k=0.4,r0f=0.45,over=0.82)
class Part:  # grow: only the first g of the swing has been swept, head sits where the blade is now
    def __init__(s,B,g): s.B=B; s.g=g
    def pt(s,u,t): return s.B.pt(u*s.g+(1-s.g)*0, t) if False else s.B.pt(1-(1-u)*s.g if False else u*s.g, t)
class Turn:  # the same stroke turned round its middle: the second cut of a cross
    def __init__(s,B,a): s.B=B; s.c=np.array(B.pt(0.62,0.75)); s.m=rot(a)
    def pt(s,u,t): p=s.m@(np.array(s.B.pt(u,t))-s.c)+s.c; return (p[0],p[1])
def layer(fn,op):
    L=Image.new('RGBA',(W*S,H*S),(0,0,0,0)); fn(ImageDraw.Draw(L)); a=L.getchannel('A').point(lambda v:int(v*op)); L.putalpha(a); return L
def comp(ov,L): return Image.alpha_composite(ov,L)
# ---------- magic motifs ----------
def m_fire(d,B,col,rnd):
    for i in range(16):
        u=rnd.uniform(0.3,0.97); t0=1.0; L=rnd.uniform(0.09,0.2); off=rnd.uniform(0.0,0.08) if rnd.random()<0.35 else 0
        base=[B.pt(u-off,0.93),B.pt(u-off+0.03,0.99)]
        tip=B.pt(u-off-L,1.0+rnd.uniform(0.15,0.35)); mid=B.pt(u-off-L*0.5,1.04+rnd.uniform(0.04,0.16))
        d.polygon([base[0],mid,tip,B.pt(u-off-L*0.4,1.0),base[1]],fill=col+(int(rnd.uniform(170,255)),))
def m_sea(d,B,col,rnd):
    for i in range(5):
        u=rnd.uniform(0.4,0.9); cx,cy=B.pt(u,1.1); r=rnd.uniform(12,22)*S
        for k in range(14):
            a0=k*0.42; rr=r*(1-k/16)
            d.line([(cx+math.cos(a0)*rr,cy+math.sin(a0)*rr),(cx+math.cos(a0+0.42)*rr*0.97,cy+math.sin(a0+0.42)*rr*0.97)],fill=col+(255,),width=max(1,int(S*(4-k/5))))
    for i in range(26):
        u=rnd.uniform(0.35,0.98); x,y=B.pt(u-rnd.uniform(0,0.08),1.05+rnd.uniform(0,0.4)); r=rnd.uniform(1.5,4)*S
        d.ellipse([x-r,y-r,x+r,y+r],fill=col+(int(rnd.uniform(140,255)),))
def m_storm(d,B,col,rnd):
    for i in range(5):
        u=rnd.uniform(0.35,0.95); p=np.array(B.pt(u,1.0)); q=np.array(B.pt(u-0.05,1.55)); dv=q-p
        pts=[tuple(p)]; nv=np.array([-dv[1],dv[0]])/np.linalg.norm(dv)
        for s in np.linspace(0.2,1,5): pts.append(tuple(p+dv*s+nv*rnd.uniform(-9,9)*S))
        d.line(pts,fill=col+(255,),width=3*S); d.line(pts,fill=WHITE+(255,),width=S)
        j=pts[2]; d.line([j,tuple(np.array(j)+dv*0.35+nv*14*S)],fill=col+(220,),width=S)
def m_blood(d,B,col,rnd):
    for i in range(11):
        u=rnd.uniform(0.08,0.45); x,y=B.pt(u,rnd.uniform(0.6,1.0)); y+=rnd.uniform(10,60)*S; r=rnd.uniform(3,6)*S
        d.line([(x,y-r*3),(x,y)],fill=col+(120,),width=max(1,int(r*0.6)))
        d.ellipse([x-r,y-r,x+r,y+r*1.2],fill=col+(235,))
def m_holy(d,B,col,rnd):
    hx,hy=B.pt(1.0,1.0); bx,by=B.pt(0.97,1.0); a=math.atan2(hy-by,hx-bx)
    for i in range(7):
        aa=a+(i-3)*0.2; L=rnd.uniform(70,140)*S
        taper_line(d,[(hx+math.cos(aa)*L*s,hy+math.sin(aa)*L*s) for s in np.linspace(0,1,10)],3.5,col,240)
def glint(d,c,r,op=255):
    x,y=c
    for a,l in [(0,1),(math.pi/2,1),(math.pi/4,.45),(3*math.pi/4,.45)]:
        for sg in (1,-1):
            d.polygon([(x+sg*math.cos(a)*r*l,y+sg*math.sin(a)*r*l),(x+math.cos(a+math.pi/2)*r*.09,y+math.sin(a+math.pi/2)*r*.09),(x-math.cos(a+math.pi/2)*r*.09,y-math.sin(a+math.pi/2)*r*.09)],fill=WHITE+(op,))
    d.ellipse([x-r*.12,y-r*.12,x+r*.12,y+r*.12],fill=WHITE+(op,))
MAGIC={'fire':(FIRE,m_fire),'sea':(SEA,m_sea),'storm':(STORM,m_storm),'blood':(BLOOD,m_blood),'holy':(HOLY,m_holy)}
def draw_strike(ov,kind='light',g=1.0,age=0.0,magic=None,skill=None,perk=None,glint_u=0.65,seed=3):
    d=ImageDraw.Draw(ov); rnd=random.Random(seed+11)
    col=hexc(MAGIC[magic][0]) if magic else None
    if kind=='light': arcs=[light_arc()]; Wd=0.5; torn=0
    elif kind=='heavy': arcs=[heavy_arc()]; Wd=0.8; torn=1
    else: arcs=list(fin_arcs()); Wd=0.95; torn=1
    if skill=='double':
        Bd=Part(Arc(SH,TIP,-1.9,phi=-0.15,k=0.5,over=0.86,r0f=0.35),g*0.92)
        ov=comp(ov,layer(lambda dd: strokeD(dd,Bd,W=0.42,age=min(1,age+0.15),seed=seed+5),0.55)); d=ImageDraw.Draw(ov)
    if skill=='cross':
        Bc=Turn(Part(light_arc(),g),1.25)
        ov=comp(ov,layer(lambda dd: strokeD(dd,Bc,W=0.5,age=age,seed=seed+8),0.9)); d=ImageDraw.Draw(ov)
    for i,A in enumerate(arcs):
        B=Part(A,g); W_=Wd if i==0 else Wd*0.8
        if col and age<0.9:
            MAGIC[magic][1](d,B,col,rnd) if g>0.5 else None
        strokeD(d,B,W=W_,age=age,seed=seed+i,torn=torn,ecol=col,tailcol=col)
    if perk=='keen' and age<0.6:
        B=Part(arcs[0],g)
        for k,(du,op,r) in enumerate([(-0.2,60,20),(-0.1,120,30),(0,255,52)]):
            u=glint_u+du
            if 0.2<u<1: glint(d,B.pt(u,1.0),r*S,op)
        d.line([B.pt(u,1.0) for u in np.linspace(glint_u-0.18,glint_u,20)],fill=WHITE+(255,),width=2*S)
    if kind=='finisher' and g>0.6: dust(d)
    return ov
def panel(label,note,ground='grass',under=False,**kw):
    im,ov,d=canvas(ground)
    if under:
        kind=kw.get('kind','light'); A=light_arc() if kind=='light' else heavy_arc()
        im=soft_under(im,A,W=0.5 if kind=='light' else 0.8,age=kw.get('age',0))
    ov=draw_strike(ov,**kw); return finish(im,ov,label,note)
def thrust_panel():
    im,ov,d=canvas(); dv=(TIP-HILT)/np.linalg.norm(TIP-HILT); nv=np.array([-dv[1],dv[0]]); e=TIP+dv*45
    for off,start,w,op in [(0,0.15,7,255),(10,0.45,3,170),(-9,0.35,2,150),(5,0.65,1.5,200),(-15,0.7,1,140)]:
        a=HILT+(TIP-HILT)*start+nv*off; b=e+nv*off*0.15
        taper_line(d,[tuple((a+(b-a)*s)*S) for s in np.linspace(0,1,20)],w,WHITE,op)
    d.polygon([tuple((e+dv*22)*S),tuple((e-dv*30+nv*6)*S),tuple((e-dv*30-nv*6)*S)],fill=WHITE+(255,))
    return finish(im,ov,'Thrust','strands converge on the tip and run past it to a point')
TORSO=(318,262)
def hit_arc(): return Arc((560,290),TORSO,-1.7,phi=-0.1,k=0.6,hilt=(520,330),r0f=0.15,over=1.25)
def hit_panel(frame):
    im,ov,d=canvas(); B=hit_arc(); strokeD(d,B,W=0.6,age=0.0 if frame==0 else 0.25,seed=4)
    burstD(d,TORSO,60,frame=frame)
    lab='Hit burst, frame 1' if frame==0 else 'Hit burst, frames 2 to 4'
    note='on the body, a torso wide, 9 uneven spikes, solid white' if frame==0 else 'then thin lines fly out and a ring opens'
    return finish(im,ov,lab,note)
def styles_sheet():
    out=[]
    for name,fn,note in [('A','style_A','clean crescent'),('B','style_B','brush (round 1): even stripes'),('C','style_C','layered wind arcs')]:
        im,ov,d=canvas(); B=light_arc(); globals()[fn](d,B,WHITE,0.8); out.append(finish(im,ov,'Style '+name,note))
    im,ov,d=canvas(); ov=draw_strike(ov,'light'); out.append(finish(im,ov,'Style D (new)',"A's shape, solid razor core, strands only inside and at the tail"))
    sheet(out,P_OUT+'strike-white-v2-1-styles.jpg',2)
def moves_sheet():
    out=[panel('Light','thin, fast, head ends in a point on the blade',kind='light'),
         panel('Heavy','one thick slightly bent stroke, torn tail',kind='heavy'),
         panel('Finisher','thick at contact, two radii crossing, dust rises',kind='finisher'),
         thrust_panel(),hit_panel(0),hit_panel(2)]
    sheet(out,P_OUT+'strike-white-v2-2-moves.jpg',3)
def variants_sheet():
    out=[panel('Magic: fire','licks peel off backwards, white core',kind='light',magic='fire'),
         panel('Magic: sea','curls and spray thrown off the edge',kind='light',magic='sea'),
         panel('Magic: storm','forks leave the stroke (pale violet)',kind='light',magic='storm'),
         panel('Magic: blood','dark beads fall off the tail',kind='light',magic='blood'),
         panel('Magic: holy (earned only)','ends in thin gold rays',kind='light',magic='holy'),
         panel('Skill: double cut','stays white, a second stroke just behind',kind='light',skill='double'),
         panel('Skill: cross cut','stays white, a second stroke crossing',kind='light',skill='cross'),
         panel('Perk: keen edge','a glint runs along the edge (see clip)',kind='light',perk='keen')]
    sheet(out,P_OUT+'strike-white-v2-3-variants.jpg',4)
def grounds_sheet():
    out=[panel('On snow','soft grey strand under the inner side',ground='snow',under=True,kind='light'),
         panel('Bright sky','same soft grey strand',ground='bright',under=True,kind='light'),
         panel('Grass','',kind='light'),panel('Night','',ground='night',kind='light')]
    sheet(out,P_OUT+'strike-white-v2-4-grounds.jpg',4)
if __name__=='__main__':
    which=sys.argv[1:] or ['s','m','v','g']
    if 's' in which: styles_sheet()
    if 'm' in which: moves_sheet()
    if 'v' in which: variants_sheet()
    if 'g' in which: grounds_sheet()
    print('ok')
