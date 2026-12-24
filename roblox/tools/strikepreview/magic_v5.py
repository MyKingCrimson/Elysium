# Magic strikes v5: each school its own silhouette (critic notes Dec 21 23:02 UTC)
exec(open(''+__import__('os').path.dirname(__file__)+'/magic_v4.py').read().rsplit("if __name__",1)[0])
def fin_arcs(): return Arc(SH,TIP,-2.6,phi=-0.25,k=0.45,bend=0.05,over=1.08), Arc(SH,TIP,-2.4,phi=1.05,k=0.7,r0f=0.4,over=0.9)
PAL5={ # deep, body, hot
 'fire': ((150,42,22), (214,104,48), (255,214,150)),
 'sea':  (lerp(hexc(SEA),(24,52,92),0.6), hexc(SEA), lerp(hexc(SEA),WHITE,0.7)),
 'storm':(lerp(hexc(STORM),(52,40,104),0.55), hexc(STORM), lerp(hexc(STORM),WHITE,0.75)),
 'blood':(lerp(hexc(BLOOD),(36,10,14),0.6), lerp(hexc(BLOOD),(60,18,22),0.25), lerp(hexc(BLOOD),(220,170,160),0.35)),
 'holy': (lerp(hexc(HOLY),(150,112,50),0.3), (236,206,140), (255,238,190)),
}
def tight_glow(ov,B,col,inner,u0,u1,op=90,blur=3):
    """glow hugging the core only, gone before the strands end"""
    if u0>=u1-0.02: return ov
    L=Image.new('RGBA',(ov.width//4,ov.height//4),(0,0,0,0)); d=ImageDraw.Draw(L)
    pts=poly(B,u0,u1,lambda u:inner(u),lambda u:1.03)
    d.polygon([(x/4,y/4) for x,y in pts],fill=col+(op,))
    L=L.filter(ImageFilter.GaussianBlur(blur)).resize(ov.size,Image.BILINEAR); return Image.alpha_composite(ov,L)
def layered(d,B,u0,u1,inner,pal,hotw=0.18):
    """deep at the inner side, body in the middle, hot only as a thin line behind the edge, white razor"""
    deep,body,hot=pal
    if u0>=u1-0.02: return
    d.polygon(poly(B,u0,u1,inner,lambda u:1.0,n=120,lag=0.04),fill=deep+(255,))
    d.polygon(poly(B,u0,u1,lambda u:1-(1-inner(u))*0.6,lambda u:1.0,n=120,lag=0.04),fill=body+(255,))
    d.polygon(poly(B,u0+0.05,u1,lambda u:1-(1-inner(u))*hotw,lambda u:0.995,n=120,lag=0.02),fill=hot+(255,))
    d.line([B.pt(u,1.0) for u in np.linspace(u0+0.1,0.995,40)],fill=WHITE+(255,),width=S)
def bumpf(cu,pk=0.86,end=0.2):
    def f(u):
        if u<=cu: return 0.0
        if u<=pk: return math.sin(math.pi/2*min(1,(u-cu)/max(1e-3,pk-cu)))**1.2
        return 1-(u-pk)/(1-pk)*(1-end)
    return f
# ---------- fire: ragged top, tall tongues leaning back along the sweep, die tail-first ----------
def s_fire(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.3+age*0.8; bf=bumpf(cu); inner=lambda u:1-cf*Wd*1.2*bf(u)
    ov=tight_glow(ov,B,(214,90,40),inner,cu+0.05,0.97); d=ImageDraw.Draw(ov)
    strokeD(d,B,col=deep,W=Wd,cf=0.0,age=age,seed=7,torn=1,ecol=deep,tailcol=deep)
    for i in range(18):
        u=rnd.uniform(0.3,0.98); life=1-age*2.6*(1.25-u)
        if life<=0 or u>g*1.0+0.02: continue
        r0=np.array(B.pt(u,0.985)); bk=np.array(B.pt(u-0.08,0.985))-r0; bk/=np.linalg.norm(bk)+1e-6
        Hh=rnd.uniform(60,140)*S*(0.45+u*0.7)*life; rise=age*40*S; base=rnd.uniform(12,24)*S*(0.6+0.4*life); ph=rnd.uniform(0,6)
        c=[r0+np.array([0,-Hh*s*0.75-rise*s])+bk*Hh*0.8*s**1.3+np.array([math.sin(s*8+ph)*5*S*s,0]) for s in np.linspace(0,1,20)]
        lw=[];rw=[]
        for k in range(len(c)):
            s=k/(len(c)-1); tg=c[min(k+1,len(c)-1)]-c[max(k-1,0)]; tg/=np.linalg.norm(tg)+1e-6; nv=np.array([-tg[1],tg[0]])
            w=base*(1-s)**0.8*(1+0.3*math.sin(s*10+ph)); lw.append(c[k]+nv*w/2); rw.append(c[k]-nv*w/2)
        for col_,f,cut in ((deep,1.0,1.0),(body,0.62,0.85),(hot,0.25,0.5)):
            n_=max(2,int(len(c)*cut)); L_=[tuple(c[k]+(lw[k]-c[k])*f) for k in range(n_)]; R_=[tuple(c[k]+(rw[k]-c[k])*f) for k in range(n_)]
            d.polygon(L_+R_[::-1],fill=col_+(int(240*min(1,life*1.3)),))
    # the stroke's own ragged top: cut notches out of the core
    layered(d,B,cu,1,inner,pal)
    for i in range(10):
        u=rnd.uniform(cu+0.05,0.95); x,y=B.pt(u,1.0); r=rnd.uniform(3,7)*S; d.polygon([(x-r,y-r*1.6),(x+r*0.4,y+r*0.4),(x+r,y-r*0.8)],fill=(0,0,0,0)) if rnd.random()<0.0 else None
    for i in range(16):
        u=rnd.uniform(0.15,0.95)
        if u<cu-0.15: continue
        x,y=B.pt(u-rnd.uniform(0,0.1),rnd.uniform(1.0,1.4)); y-=age*60*S; r=rnd.uniform(1,2.4)*S
        d.ellipse([x-r,y-r,x+r,y+r],fill=rnd.choice([hot,body])+(255,))
    return ov
# ---------- sea: a wave, thick behind, crest curls over and breaks at the tail ----------
def s_sea(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.12+age*0.8
    prof=lambda u: 0 if u<=cu else min(1,(u-cu)/0.12)*(0.35+0.65*math.exp(-((u-0.42)/0.28)**2))*(1-max(0,u-0.9)/0.1*0.8)
    inner=lambda u:1-Wd*0.75*prof(u)
    ov=tight_glow(ov,B,body,inner,max(cu,0.3),0.95,op=80); d=ImageDraw.Draw(ov)
    for k in range(5):  # undertow lines inside the wave body
        a=max(cu,0.2)+0.04*k
        if a<0.9: taper_line(d,[B.pt(u,inner(u)+(1-inner(u))*(0.15+0.12*k)+0.015*math.sin(u*20+k)) for u in np.linspace(a,0.95,40)],rnd.uniform(2,4),deep,230)
    layered(d,B,cu,1,inner,pal,hotw=0.12)
    # the crest: the outer edge lifts and curls over forwards like a breaking lip
    for j,(u0,L,hgt) in enumerate([(0.36,0.22,0.12),(0.62,0.15,0.08)]):
        if u0<cu+0.05: continue
        hgt*=(1.25 if Wd>0.6 else 1)*(1-age*0.7)
        lip=[B.pt(u0+L*s, 0.97+hgt*math.sin(math.pi*min(1,s*1.05))**0.8 - 0.06*s**3) for s in np.linspace(0,1,30)]
        taper_line(d,lip,30*(1 if j==0 else 0.7),body,255); taper_line(d,lip,10*(1 if j==0 else 0.7),hot,255); taper_line(d,[(x,y) for x,y in lip],2.5,WHITE,255)
        x,y=lip[-1]
        for k in range(10):
            r=rnd.uniform(1.5,4)*S; xx=x+rnd.uniform(-14,10)*S; yy=y+rnd.uniform(-6,14)*S; d.ellipse([xx-r,yy-r,xx+r,yy+r],fill=WHITE+(int(rnd.uniform(170,255)),))
    for i in range(9):  # broken foam along the crest
        a=rnd.uniform(max(cu,0.3),0.9); d.line([B.pt(u,0.99) for u in np.linspace(a,a+rnd.uniform(0.03,0.08),8)],fill=WHITE+(255,),width=int(2.5*S))
    for i in range(30):  # breaking foam at the tail
        u=rnd.uniform(max(0.02,cu-0.15),cu+0.25); x,y=B.pt(u,rnd.uniform(0.85,1.35)); r=rnd.uniform(1.5,4)*S
        d.ellipse([x-r,y-r,x+r,y+r],fill=rnd.choice([WHITE,hot,body])+(int(rnd.uniform(160,255)),))
    return ov
# ---------- storm: the stroke itself is a jagged bolt with 2-3 backward branches ----------
def s_storm(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.12+age*0.85
    if cu>=0.97: return ov
    n_=int(7+12*(1-cu)); us=np.sort(np.concatenate([[cu,0.995],[rnd.uniform(cu,0.99) for _ in range(n_)]])); pts=[]
    for i,u in enumerate(us):
        t=0.86+(1 if i%2 else -1)*rnd.uniform(0.01,0.13)
        pts.append(B.pt(u,t if u<0.99 else 1.0))
    L=Image.new('RGBA',(ov.width//4,ov.height//4),(0,0,0,0)); dl=ImageDraw.Draw(L); dl.line([(x/4,y/4) for x,y in pts],fill=body+(150,),width=6); L=L.filter(ImageFilter.GaussianBlur(3)).resize(ov.size,Image.BILINEAR); ov=Image.alpha_composite(ov,L); d=ImageDraw.Draw(ov)
    def bolt(p,w):
        d.line(p,fill=deep+(255,),width=int(w*2.6*S)); d.line(p,fill=body+(255,),width=int(w*1.6*S)); d.line(p,fill=WHITE+(255,),width=max(1,int(w*0.6*S)))
    bolt(pts,3.5*(1.2 if Wd>0.6 else 1))
    for b in range(3):  # branches angled backwards, within one stroke width
        k=rnd.randint(2,len(pts)-3); u=us[k]; sg=rnd.choice([1,-1]); br=[pts[k]]
        for j,s in enumerate(np.linspace(0.3,1,4)): br.append(B.pt(u-0.1*s,0.86+sg*0.22*s+(0.04 if j%2 else -0.04)))
        bolt(br,1.6)
    for i in range(10):  # small sparks
        u=rnd.uniform(cu,0.98); x,y=B.pt(u,rnd.uniform(0.7,1.05)); r=rnd.uniform(1,2)*S; d.ellipse([x-r,y-r,x+r,y+r],fill=hot+(255,))
    return ov
# ---------- blood: thin whip with a hooked tail, few small dark beads ----------
def s_blood(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.25+age*0.8; bf=bumpf(cu,pk=0.8,end=0.1); inner=lambda u:1-Wd*0.22*bf(u)
    d=ImageDraw.Draw(ov); layered(d,B,cu,1,inner,pal,hotw=0.25)
    if cu<0.6:  # hook: the tail whips round inwards
        hk=[B.pt(cu+0.12-0.14*s,1.0-0.55*s**1.5) for s in np.linspace(0,1,24)]
        taper_line(d,hk[::-1],5*(1.3 if Wd>0.6 else 1),deep,255); taper_line(d,hk[::-1],2,body,255)
    for i in range(5):
        u=rnd.uniform(max(cu,0.25),0.55); x,y=B.pt(u,rnd.uniform(0.8,1.0)); y+=rnd.uniform(8,30)*S+age*40*S; r=rnd.uniform(2,3.2)*S
        d.ellipse([x-r,y-r,x+r,y+r*1.15],fill=deep+(240,))
    return ov
# ---------- holy: a clean narrow blade of light, the only smooth one ----------
def s_holy(ov,B,Wd,cf,g,age,rnd,pal):
    deep,body,hot=pal; cu=0.3+age*0.8; bf=bumpf(cu,pk=0.8,end=0.25); inner=lambda u:1-Wd*0.26*bf(u)
    ov=tight_glow(ov,B,(255,216,140),inner,cu+0.05,0.98,op=110,blur=2); d=ImageDraw.Draw(ov)
    layered(d,B,cu,1,inner,pal,hotw=0.35)
    if age<0.5:
        m_holy(d,B,hot,rnd)
        for u in (0.6,0.85): glint(d,B.pt(u,1.0),16*S,230)
    return ov
SCHOOL={'fire':s_fire,'sea':s_sea,'storm':s_storm,'blood':s_blood,'holy':s_holy}
def magic_strike(ov,kind,m,g=1.0,age=0.0,seed=3):
    Wd,cf,torn=MOVE[kind]; rnd=random.Random(seed+31); A=light_arc() if kind=='light' else heavy_arc()
    return SCHOOL[m](ov,Part(A,g),Wd,cf,g,age,rnd,PAL5[m])
NOTES={'fire':'ragged top, tall tongues leaning back, deep red shadows','sea':'a wave: thick behind, crest curls over, foam breaks at the tail','storm':'the stroke is a jagged bolt with backward branches',
 'blood':'thin whip, hooked tail, a few small dark beads','holy':'a clean narrow blade of light, rays at the head'}
def hit_ov(frame,age=0.0,g=1.0):
    ov=blank(); d=ImageDraw.Draw(ov); a2={3:0.7,4:0.95}.get(frame,age)
    strokeD(d,Part(hit_arc(),g),W=0.6,cf=0.3,age=a2,seed=4)
    if frame is not None: burstD(d,TORSO,60,frame=frame,dirv=hit_dir())
    return ov
if __name__=='__main__':
    out=[mpanel('light',m,'Magic: '+m+' (light)',NOTES[m]) for m in PAL5]+[mpanel('heavy',m,'Magic: '+m+' (heavy)','') for m in PAL5]
    sheet(out,P_OUT+'strike-magic-v5.jpg',5); print('ok')
