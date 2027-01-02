# Magic strikes v4: the element takes over the stroke; white only as a hot edge
exec(open(''+__import__('os').path.dirname(__file__)+'/white_d3_sheets.py').read().split("if __name__")[0])
def lerp(a,b,f): return tuple(int(a[i]+(b[i]-a[i])*f) for i in range(3))
BG=(28,24,21)
PAL={ # body, deep (tail/outer strands), hot (inner core), glow
 'fire': (hexc(FIRE), lerp(hexc(FIRE),(120,40,20),0.55), lerp(hexc(FIRE),(255,236,190),0.6), hexc(FIRE)),
 'sea':  (hexc(SEA), lerp(hexc(SEA),(30,60,100),0.5), lerp(hexc(SEA),WHITE,0.55), hexc(SEA)),
 'storm':(hexc(STORM), lerp(hexc(STORM),(60,50,110),0.5), lerp(hexc(STORM),WHITE,0.6), hexc(STORM)),
 'blood':(hexc(BLOOD), lerp(hexc(BLOOD),(40,14,18),0.55), lerp(hexc(BLOOD),(230,190,180),0.35), lerp(hexc(BLOOD),BG,0.3)),
 'holy': (hexc(HOLY), lerp(hexc(HOLY),(110,80,30),0.4), (255,226,150), (255,210,117)),
}
def glow(ov,B,col,W,op=110,blur=7,age=0.0):
    L=Image.new('RGBA',(W_*S//4,H*S//4),(0,0,0,0)) if False else Image.new('RGBA',(ov.width//4,ov.height//4),(0,0,0,0))
    d=ImageDraw.Draw(L); cu=0.25+age*0.8
    if cu<0.95:
        pts=poly(B,cu,1,lambda u:1-W*0.9*math.sin(math.pi*min(1,u))**0.7,lambda u:1.06)
        d.polygon([(x/4,y/4) for x,y in pts],fill=col+(op,))
    L=L.filter(ImageFilter.GaussianBlur(blur)).resize(ov.size,Image.BILINEAR); return Image.alpha_composite(ov,L)
def lightning(d,B,col,rnd,u0=0.25,u1=0.99,t=0.9,amp=10,w=3):
    pts=[]
    for u in np.linspace(u0,u1,int(18+40*(u1-u0))):
        x,y=B.pt(u,t+rnd.uniform(-0.05,0.05)); pts.append((x+rnd.uniform(-amp,amp)*S*0.4,y+rnd.uniform(-amp,amp)*S*0.4))
    d.line(pts,fill=col+(255,),width=int(w*2*S)); d.line(pts,fill=WHITE+(255,),width=int(w*0.7*S))
def magic_strike(ov,kind,m,g=1.0,age=0.0,seed=3):
    body,deep,hot,gl=PAL[m]; Wd,cf,torn=MOVE[kind]; rnd=random.Random(seed+31)
    A=light_arc() if kind=='light' else heavy_arc(); B=Part(A,g)
    ov=glow(ov,B,gl,Wd,op=70 if m=='blood' else 120,age=age)
    d=ImageDraw.Draw(ov)
    # element motion behind the body
    if age<0.9 and g>0.4:
        if m=='fire':
            for i in range(16):  # flame tongues: wide root on the edge, wavy, thin tip curling back
                u=rnd.uniform(0.28,0.97); L=rnd.uniform(0.05,0.12); h=rnd.uniform(0.1,0.28); base=rnd.uniform(10,20)*S; ph=rnd.uniform(0,6)
                r0=np.array(B.pt(u,0.97)); bk=np.array(B.pt(u-0.06,0.97))-r0; bk/=np.linalg.norm(bk)+1e-6; Hh=rnd.uniform(25,60)*S*(0.5+u*0.6)
                c=[r0+np.array([0,-Hh*s])+bk*Hh*0.55*s*s+np.array([math.sin(s*7+ph)*4*S*s,0]) for s in np.linspace(0,1,18)]
                left=[];right=[]
                for k in range(len(c)):
                    s=k/(len(c)-1); tg=c[min(k+1,len(c)-1)]-c[max(k-1,0)]; tg/=np.linalg.norm(tg)+1e-6; nv=np.array([-tg[1],tg[0]])
                    w=base*(1-s)**0.9*(1+0.25*math.sin(s*9+ph)); left.append(tuple(c[k]+nv*w/2)); right.append(tuple(c[k]-nv*w/2))
                for col_,f in ((deep,1.0),(body,0.7),(hot,0.35)):
                    if f<1:
                        cc=[c[k]+(np.array(left[k])-c[k])*0 for k in range(len(c))]
                    lw=[tuple(c[k]+(np.array(left[k])-c[k])*f) for k in range(len(c))]; rw=[tuple(c[k]+(np.array(right[k])-c[k])*f) for k in range(len(c))]
                    n_=int(len(c)*(1.0 if f==1 else 0.8 if f==0.7 else 0.55)); d.polygon(lw[:n_]+rw[:n_][::-1],fill=col_+(235,))
            for i in range(22):  # embers
                u=rnd.uniform(0.15,0.9); x,y=B.pt(u-rnd.uniform(0,0.1),rnd.uniform(0.6,1.4)); r=rnd.uniform(1,2.6)*S
                d.ellipse([x-r,y-r,x+r,y+r],fill=rnd.choice([hot,body])+(255,))
        if m=='sea':
            m_sea(d,B,body,rnd)
            for i in range(4):  # a second, darker undertow strand
                a=rnd.uniform(0.2,0.5); taper_line(d,[B.pt(u,0.62+0.07*i+0.04*math.sin(u*14+i)) for u in np.linspace(a,0.95,40)],rnd.uniform(3,6),deep,220)
        if m=='storm':
            m_storm(d,B,body,rnd)
        if m=='blood':
            m_blood(d,B,deep,rnd)
        if m=='holy':
            m_holy(d,B,hot,rnd)
    # the stroke itself in the element's colour: deep strands, body core, hot inner core
    strokeD(d,B,col=body,W=Wd,cf=cf,age=age,seed=seed,torn=torn,ecol=deep,tailcol=deep)
    cu=0.45+age*0.75
    if cu<0.95:
        d.polygon(poly(B,cu,0.995,lambda u:1-cf*Wd*0.45*math.sin(math.pi*min(1,(u-cu)/(1-cu)*0.9+0.1)),lambda u:0.985,n=80,lag=0.03),fill=hot+(255,))
        d.line([B.pt(u,1.0) for u in np.linspace(cu+0.1,0.995,40)],fill=WHITE+(255,),width=int(1.5*S))
    if m=='storm' and age<0.6: lightning(d,B,body,rnd,u0=max(0.25,0.25+age),t=0.88)
    if m=='sea' and age<0.8:  # broken foam crest on the edge
        for i in range(7):
            a=rnd.uniform(0.45,0.92); d.line([B.pt(u,1.02) for u in np.linspace(a,a+rnd.uniform(0.03,0.07),8)],fill=WHITE+(255,),width=int(2*S))
    if m=='holy' and age<0.6:
        for u in (0.55,0.8): glint(d,B.pt(u,1.0),18*S,220)
    return ov
def mpanel(kind,m,lab,note): return shot(magic_strike(blank(),kind,m),lab,note,light_arc() if kind=='light' else heavy_arc())
NOTES={'fire':'a stroke of flame: flames rise off the edge, embers, a hot core','sea':'a stroke of water: foam crest, curls, undertow','storm':'a stroke of lightning: a bolt runs the edge, forks leave',
 'blood':'dark wine, beads drop from the tail','holy':'gold with a hot core, rays at the head (earned only)'}
if __name__=='__main__':
    out=[mpanel('light',m,'Magic: '+m+' (light)',NOTES[m]) for m in PAL]+[mpanel('heavy',m,'Magic: '+m+' (heavy)','') for m in PAL]
    sheet(out,P_OUT+'strike-magic-v4.jpg',5); print('ok')
