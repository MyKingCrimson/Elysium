from k import *
which=sys.argv[1]
S=lambda n:col({'deep':'#1A476B','sea':'#3D8AAD','pale':'#9ED6E6','foam':'#F0F7F5'}[n])
def sea():
    im=base*np.array([.84,.92,1.0],np.float32)
    def band(im,pts,wd,seed,curl):
        c=curve(pts); u,v=along(c); w=np.interp(u,[k[0] for k in wd],[k[1] for k in wd])
        # v>0 = hollow side; q 0 at the back of the wave, 1 at its hollow face
        q=(v+w*.5)/w; n=noise(seed,60,26); st=noise(seed+1,300,20) 
        # lines of water run along it
        L=map_coordinates(np.random.RandomState(seed).rand(24,40).astype(np.float32),[np.clip(q*16,0,23),np.clip(u*24,0,39)],order=1)*.6+map_coordinates(np.random.RandomState(seed+5).rand(70,90).astype(np.float32),[np.clip(q*44,0,69),np.clip(u*60,0,89)],order=1)*.4
        a=sm(-.02,.03,q+.05*(n-.5))*sm(1.03,.97,q+.10*(n-.5)*sm(.5,1,u))*sm(1.0,.985,u)
        t=np.clip(.15+.75*q*sm(.0,.7,u)+.42*(L-.5)+.25*(u-.5),0,1)
        rgb=ramp(t,[(0,S('deep')*.7),(.35,S('deep')),(.6,S('sea')),(.85,S('pale')),(1,S('foam'))])
        im=over(im,rgb,a*(.93-.18*sm(.3,.8,q)))
        fo=sm(.5,.62,noise(seed+9,26,18)+.75*sm(.72,1.0,u)*sm(.1,.8,q)+.55*sm(.86,1.0,q)*sm(.35,.8,u)-.28)
        im=over(im,S('foam'),a*fo*.95)
        rim=np.exp(-(q/.018)**2)*sm(.1,.4,u); im=over(im,S('foam'),rim*.8*a)
        return im,(u,q,a)
    # the wave that comes from behind the striker, over both of them
    im,f=band(im,[(-60,900),(60,640),(230,360),(520,170),(860,130),(1130,220),(1290,400),(1300,560)],[(0,420),(.25,330),(.6,215),(.85,135),(1,40)],3,1)
    im,_=band(im,[(1760,905),(1500,880),(1300,820),(1180,730),(1130,640),(1150,590)],[(0,150),(.4,120),(.8,70),(1,18)],23,1) if False else (im,None)
    # spray torn off the lip, thrown forward and falling
    r=np.random.RandomState(4); ps=[]
    d=np.zeros((H,W),np.float32)
    for i in range(190):
        t=r.rand()**.6; x=1290+r.normal(0,60)+t*120*r.rand(); y=470+t*330+r.normal(0,40); R=(1.5+9*r.rand()**3)*(1.2-.5*t); L=R*(1.2+2.2*r.rand())
        d=np.maximum(d,sm(1.1,.7,np.hypot((X-x)/R,(Y-y)/L)))
    im=over(im,ramp(np.clip((Y-450)/400,0,1),[(0,S('foam')),(1,S('pale'))]),d*.95)
    # water standing on the ground, dragged back towards the wave, with the lower waves of the sign in foam
    g=sm(1.02,.9,np.hypot((X-760)/820,(Y-850)/120)+.16*(noise(8,120,26)-.5)); 
    im=over(im,ramp(noise(12,260,12),[(.25,S('deep')),(.5,S('sea')*.9),(.72,S('pale'))]),g*.8)
    im=over(im,S('foam'),g*sm(.60,.68,noise(14,150,13))*.8)
    im=bodies(im,base*np.array([.72,.86,1],np.float32))
    # over their legs
    gg=g*sm(770,800,Y+14*(noise(20,60,10)-.5)); im=over(im,ramp(noise(12,260,12),[(.25,S('deep')),(.5,S('sea')),(.72,S('pale'))]),gg*.75); im=over(im,S('foam'),gg*sm(.56,.64,noise(21,90,14))*.9)
    # the water sign rides in the hollow of the wave
    c=curve([(250,470),(370,290),(580,165),(840,130),(1060,195),(1195,300)]);
    for i,t in enumerate((.12,.31,.5,.69,.88)):
        p=c[int(t*400)]; q=c[int(t*400)+6]; an=-np.degrees(np.arctan2(q[1]-p[1],q[0]-p[0]))
        a=glyphs(('𒀀','𒆠','𒍪','𒄩','𒀀')[i],p[0],p[1],100,an); im=over(im,S('foam'),G(a,1.2)*.85); 
    save(im,'sea',.25)
def holy():
    g,gl,gc=col('#F2C14E'),col('#FFA63D'),col('#FFF0CC'); im=base*np.array([.62,.6,.62],np.float32)
    cx,cy,R=840,560,330
    im=pool(im,gl,cx,850,560,.5,.22)
    ang=[(-1,0),(0,-1),(1,0),(0,1)]
    # drawing lines first, like a scribe's
    r=np.hypot(X-cx,Y-cy); ring=sum(np.exp(-((r-k)/1.6)**2)*a for k,a in((R*1.18,.55),(R*.86,.3))); sweep=(np.arctan2(Y-cy,X-cx)/np.pi+1)/2
    im=add(im,g,ring*sm(1.0,.75,sweep)*.8)
    P=[(cx-R,cy),(cx,cy-R),(cx+R,cy),(cx,cy+R*.8)]
    W4=[((cx-R*1.03,cy+30),(cx-60,cy-R*.98)),((cx+30,cy-R*1.03),(cx+R*.98,cy-60)),((cx+R*1.03,cy-20),(cx+70,cy+R*.86)),((cx-20,cy+R*.88),(cx-R*.9,cy+80))]
    done=poly([wedge(*w,128) for w in W4[:3]],.8); last=poly([wedge(*W4[3],128)],.8)
    # the fourth is still being written: bright at the head, thin towards where the blade is
    prog=sm(-R*.42,-R*.15,X-cx)
    for a,k in((done,1.),(last*(.12+.88*prog),1.)):
        im=add(im,gl,(G(a,30)*.75+G(a,8)*.5)*k); im=over(im,ramp(np.clip(G(a,7)*1.35-.25,0,1),[(0,g),(.55,col('#FFD98A')),(1,gc)]),a*k)
    st=np.zeros((H,W),np.float32); th=np.arctan2(Y-cy+110,X-cx-40); rr=np.hypot(X-cx-40,Y-cy+110)
    star=sm(0,1,(np.abs(np.cos(4*th))**14*150+np.abs(np.cos(2*th))**40*90+16-rr)/6); im=add(im,gl,G(star,26)*1.1); im=over(im,gc,star)
    # light falls from it, straight and quiet
    sh=sum(np.exp(-((X-x-(Y-300)*.02)/w)**2)*a for x,w,a in((700,26,.3),(880,60,.34),(1010,18,.25)))*sm(0,200,Y)*sm(880,820,Y); im=add(im,g,sh*.45)
    lit=over(base*.62,base*np.array([1.35,1.1,.75],np.float32)+.05,sm(560,900,X)); im=bodies(im,lit)
    rim=np.clip(G(BODY,2)-np.roll(G(BODY,2),-7,1),0,1)*BODY; im=add(im,g,rim*1.6)
    # small signs run along the finished wedges, still being cut
    im=add(im,gl,.0*X); 
    b=curve([(420,275),(520,560),(700,800),(cx-20,cy+R*.88)]); 
    save(im,'holy',.4)
def blood():
    from glob import glob
    b=np.asarray(Image.open([p for p in glob('/tmp/sh/bl/*3.60.jpg')][0]).convert('RGB').crop(BX).resize((W,H),Image.LANCZOS)).astype(np.float32)/255
    save(b,'blood')
globals()[which]()
