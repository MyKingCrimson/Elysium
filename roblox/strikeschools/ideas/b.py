from k import *
r=np.random.RandomState(7)
clean=base
def dome(q): return np.sqrt(np.clip(1-(2*q-1)**2,0,1))
def stalk(im,pts,w0,w1,c0,c1,seed=0,light=(-.5)):
    c=curve(pts); u,v=along(c); w=w0+(w1-w0)*u; q=v/w+.5; a=sm(-.02,.06,q)*sm(1.02,.94,q)*sm(1,.99,u)*sm(0,.004,u)
    sh=np.clip(.25+.75*(1-q)+.18*(noise(seed,14,60)-.5),0,1); im=over(im,ramp(sh,[(0,c0*.45),(.55,c0),(1,c1)]),a); return im,c
def leaf(im,p,q,w,c0,c1,g=.0):
    a=poly([wedge(p,q,w,10,.09)],.6); p,q=np.array(p),np.array(q); d=(q-p)/np.linalg.norm(q-p); s=((X-p[0])*-d[1]+(Y-p[1])*d[0])/w; t=((X-p[0])*d[0]+(Y-p[1])*d[1])/np.linalg.norm(q-p)
    c=ramp(np.clip(.55-1.1*s+.25*(np.abs(s)<.05)-.1*t,0,1),[(0,c0),(1,c1)]); return over(im,c,a)
def nature():
    c0,c1,hi=col('#2E5E46'),col('#7FB59B'),col('#D8F0DC'); im=base*.97
    im=pool(im,c1,930,840,300,.35)
    # ground broken open along the cut
    e=poly([wedge((930,850),(930+dx,850+dy),w) for dx,dy,w in((-330,18,60),(330,30,60),(-190,70,50),(210,80,50),(-60,95,40),(90,-30,40))],2); im=over(im,col('#241C14'),e*.9)
    for k,(pts,w) in enumerate((([(900,860),(1010,760),(1130,700),(1250,730),(1320,640)],30),([(960,860),(850,790),(690,770),(560,820),(500,800)],0),([(970,860),(1080,800),(1210,820),(1380,790)],24))):
        if w: im,c=stalk(im,pts,w,4,c0,c1,k)
        if w:
            for t in (.3,.45,.6,.75,.9):
                p=c[int(t*400)]; im=leaf(im,p,(p[0]+r.randint(-14,34),p[1]-58*(1.3-t)-14),30*(1.3-t)+6,c0,c1)
    main=[(930,870),(945,700),(985,520),(1030,350),(1090,190),(1160,60)]
    im,c=stalk(im,main,66,14,c0,c1,9)
    # the sign: a stem with rising branches; heads outward, tails on the stem
    for t,L in ((.24,250),(.38,250),(.52,225),(.65,190),(.77,150),(.88,105)):
        p=c[int(t*400)]
        for s in(-1,1):
            if s<0 and t<.4: L2=L*.55
            else: L2=L
            q=(p[0]+s*L2*.86,p[1]-L2*.62); im=leaf(im,q,(p[0]+s*6,p[1]),175*(1-.5*t),c0*1.1,c1*1.12+.04)
    im=bodies(im)
    # a tendril has them by the arm and the leg
    for k,pts in enumerate(([(960,840),(880,800),(790,812),(720,790),(700,750)],[(960,600),(900,560),(810,590),(735,560),(700,590),(760,625),(860,610)])):
        im,c=stalk(im,pts,24,8,c0,c1,30+k)
        for t in(.2,.4,.6,.8): p=c[int(t*400)]; im=leaf(im,p,(p[0]+r.randint(-10,16),p[1]-40),18,c0,hi)
    # leaves let go at the top where it already withers
    for i in range(26): x,y=r.randint(900,1500),r.randint(60,760); an=r.rand()*6.28; L=r.randint(16,40); im=leaf(im,(x,y),(x+L*np.cos(an),y+L*np.sin(an)),L*.6,c0,c1)
    save(im,'nature',.1)
def death():
    p0,p1=col('#8FA6C9'),col('#E6EEFA'); g=base.mean(-1,keepdims=True); dead=sm(300,900,X)[...,None]
    im=(base*(1-.75*dead)+g*np.array([.86,.93,1.06],np.float32)*.75*dead)*(1-.42*dead)
    gx0,gx1,gy0,gy1=1090,1470,120,850
    ins=sm(gx0,gx0+20,X)*sm(gx1,gx1-20,X)*sm(gy0+20,gy0+60,Y)*sm(gy1+4,gy1-4,Y)
    mist=noise(3,120,70); im=over(im,ramp(np.clip(mist*1.1-.2+.35*sm(500,880,Y),0,1),[(0,col('#07090F')),(.55,col('#141B2B')),(1,col('#5C7195'))]),ins)
    P=[wedge((gx0-8,gy0+10),(gx0+6,gy1+10),120,10,.12),wedge((gx1+8,gy0+10),(gx1-6,gy1+10),120,10,.12),wedge((gx0-90,gy0-30),(gx1+110,gy0-34),130,10,.2)]
    # three bars, the last one already pulled back
    bars=[wedge((gx0+20,270),(gx1-20,272),92,10,.13),wedge((gx1-20,455),(gx0+190,440),92,10,.13),wedge((gx0+230,680),(gx1+10,640),92,10,.13)]
    a=poly(P+bars,.7); st=np.clip(.5+.9*(noise(5,40)-.5)+.25*sm(900,100,Y),0,1)
    im=add(im,p0,G(a,28)*.5); im=over(im,ramp(st,[(0,p0*.42),(.6,p0*.95),(1,p1)]),a); ed=np.clip(a-np.roll(G(a,1.5),(4,4),(0,1)),0,1); im=add(im,p1,ed*.45)
    # their shade, torn out of them backwards, drawn thin towards the gate
    sh=np.zeros((H,W),np.float32); T=np.zeros_like(sh)
    str_=noise(40,420,7,4)
    FULL=np.maximum(FOE*sm(698,704,X),poly([[(702,452),(820,452),(820,790),(760,790),(722,700),(702,600)]],1))
    def at(dx,dy,z): return map_coordinates(FULL,[np.clip((Y-dy-600)/z+600,0,H-1),np.clip((X-dx-800)/z+800,0,W-1)],order=1)
    for k in range(120):
        t=k/119; sh=np.maximum(sh,at(300*t,-26*np.sin(t*3),1-.02*t)*(.30-.12*t))
    im=over(im,p1,sh*(.35+1.3*str_)); q=at(285,-22,.98); rim=np.clip(q-G(q,5),0,1)*2
    im=over(im,ramp(np.clip(.35+.9*(str_-.5)+.35*sm(900,430,Y),0,1),[(0,p0),(1,p1)]),q*.6*sm(900,620,Y)); im=add(im,p1,rim*.9*sm(900,640,Y)); im=add(im,p0,G(q,22)*.3)
    b2=over(base,g*np.array([.8,.88,1.02],np.float32)*.75,FOE*.85); im=bodies(im,b2); rim=np.clip(G(BODY,2)-np.roll(G(BODY,2),-7,1),0,1)*FOE; im=add(im,p1,rim*.9)
    for i,(s,x) in enumerate(zip('𒁁𒈪𒈨𒆠',(1130,1235,1340,1440))): a=glyphs(s,x-20,gy0-34+8,58); im=over(im,col('#1B2436'),G(a,.8)*.85)
    save(im,'death',.2)
def force():
    bone=col('#EDE6DA'); cx,cy=850,850
    d=np.hypot(X-cx,(Y-cy)*3.1)
    # the ground gives way: everything is pressed outward and down
    push=70*np.exp(-((d-230)/190)**2); im=warp(base,-(X-cx)/(d+30)*push*(Y>560),(-26*np.exp(-(d/330)**2))*(Y>640))
    im=im*(1-.0*d[...,None])
    bowl=np.exp(-(d/300)**4); im=im*(1-.45*bowl*sm(700,800,Y))[...,None]
    im=over(im,ramp(.5*noise(3,30,12)+.5*np.round(noise(33,44,16,2)*7)/7,[(.2,col('#33281C')),(.8,col('#7A6448'))]),sm(330,270,d+50*(noise(5,50,20)-.5))*sm(720,760,Y))
    rim=np.exp(-((d-345+40*(noise(6,46,18)-.5))/26)**2)*sm(700,740,Y); im=over(im,ramp(noise(8,16,9),[(.2,col('#4C3C29')),(.8,col('#A08763'))]),rim)
    # four wedges split the ground, as in the sign
    ws=[wedge((cx+sx*a,cy+b),(cx+sx*c,cy+e),w,10,.12) for sx in(-1,1) for a,b,c,e,w in((560,14,120,2,96),(400,96,80,30,80))]
    k=poly(ws,1); im=over(im,col('#120E0A'),k*.95); im=over(im,bone,np.clip(k-np.roll(G(k,1.2),(-5,0),(0,1)),0,1)*.6)
    # the weight itself: nothing but bent air, a wedge standing on their back
    wd=poly([wedge((cx+60,40),(cx+10,560),300,14,.09)],0); s=G(wd,10); gx=np.gradient(s,axis=1)*1100; gy=np.gradient(s,axis=0)*1100
    im=warp(im,gx*1.5,gy*1.5-26*s); ln=np.abs(np.gradient(G(wd,3),axis=1))*8; im=im*(1-.10*s)[...,None]; im=add(im,bone,np.clip(ln,0,1)*.7+wd*.13+wd*.3*sm(.35,.75,noise(44,200,60))*sm(500,60,Y))
    fall=sm(.62,.8,noise(10,7,420))*s*sm(0,300,Y); im=add(im,bone,fall*.28)
    # rings of pressed air low over the ground
    for R,a in((560,.5),): q=np.exp(-((d-R)/(9+R*.012))**2)*sm(600,700,Y)*(.4+noise(12,90,30)); im=over(im,col('#CDBE9F'),q*a)
    # the victim is on their knees: pushed down
    im=bodies(im)
    # clods and stones hang for a moment
    from PIL import Image as I
    for i in range(38):
        a=r.rand()*6.28; R=330+260*r.rand(); x,y=cx+R*np.cos(a),cy+R*np.sin(a)*.3-30-190*r.rand()**2; s=6+20*r.rand()**2; ps=[(x+s*(.7+.5*r.rand())*np.cos(t),y+s*(.6+.4*r.rand())*np.sin(t)) for t in np.sort(r.rand(6)*6.28)]
        a=poly([ps],.5); im=over(im,ramp(np.clip(.6-(Y-y)/(2.2*s),0,1),[(0,col('#3A2D20')),(1,col('#A8906C'))]),a)
    save(im,'force',.1)
globals()[sys.argv[1]]()
