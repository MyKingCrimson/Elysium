from k import *
r=np.random.RandomState(3)
def ash():
    g=base.mean(-1,keepdims=True); im=(base*.45+g*.55)*np.array([.8,.78,.76],np.float32)
    # a mountain of ash stands up behind them, lit from the left like stone
    dens=np.zeros((H,W),np.float32); c=np.zeros((H,W,3),np.float32)+col('#4A4642'); jag=noise(4,46,40,5,.55)-.5; jag2=noise(5,120,110,4)-.5
    puffs=[]
    for i in range(420):
        yy=r.rand()**.62; y=60+yy*860; half=60+yy*640; x=1080+r.uniform(-1,1)*half; R=(46+95*r.rand())*(.62+.55*yy); puffs.append((r.rand()+.55*yy+.3*(1-abs(x-1080)/half),x,y,R))
    for z,x,y,R in sorted(puffs):
        x0,x1,y0,y1=[int(np.clip(k,0,m)) for k,m in((x-R*1.4,W),(x+R*1.4,W),(y-R*1.4,H),(y+R*1.4,H))]
        if x1<=x0 or y1<=y0: continue
        k=(slice(y0,y1),slice(x0,x1)); dx,dy=(X[k]-x)/R,(Y[k]-y)/R; d=np.hypot(dx,dy)+.42*jag[k]+.3*jag2[k]; a=sm(1,.86,d)
        nz=np.sqrt(np.clip(1-d*d,0,1)); li=np.clip(.30-.34*dx-.42*dy+.22*nz+.7*jag[k]*.6+.10*z-.05,0,1); cc=ramp(li,[(0,col('#2A2724')),(.4,col('#645E58')),(.75,col('#A39B90')),(1,col('#D6CFC3'))])
        c[k]=over(c[k],cc,a); dens[k]=np.maximum(dens[k],a)
    # the cut is the only clear air in it
    cu=curve([(690,770),(860,640),(1100,440),(1330,190),(1440,20)]); u,v=along(cu); w=np.sin(np.pi*np.clip(u*.94+.05,0,1))**.7*74+5
    gap=sm(1.0,.72,np.abs(v)/w+.35*(noise(21,40,22)-.5)); im0=im
    im=over(im,c,dens*.97); im=over(im,base*np.array([1.06,1.05,1.02],np.float32)+.04,gap*dens)
    lip=np.exp(-((np.abs(v)/w-.98+.3*(noise(21,40,22)-.5))/.1)**2)*dens*sm(0,.05,u)*sm(1,.95,u); im=over(im,col('#EFE8DC'),lip*.75)
    # the signs of ash, pressed into the slope
    for i,(s,x,y,z) in enumerate((('𒆠',760,330,110),('𒅎',905,210,120),('𒈪',1380,560,120),('𒆳',1530,700,110))):
        a=glyphs(s,x,y,z,(28 if x<1000 else -28)); im=over(im,col('#24211E'),G(a,1.4)*.7*dens); im=over(im,col('#D8D0C4'),np.clip(np.roll(G(a,1.4),(4,4),(0,1))-a,0,1)*.7*dens)
    gr=sm(760,830,Y+60*(noise(30,160,20)-.5))*sm(300,700,X); im=over(im,ramp(noise(31,60,14),[(.2,col('#5E5851')),(.8,col('#B5ADA1'))]),gr*.85)
    b=base*.6+g*.4; greyed=over(b,ramp(np.clip(g[...,0]*1.5,0,1),[(0,col('#3B3733')),(1,col('#C9C1B5'))]),FOE*.92*sm(.25,.4,noise(33,40)+.25)); im=bodies(im,greyed)
    fl=np.zeros((H,W),np.float32)
    for i in range(230):
        x,y=r.rand()*W,r.rand()*H; s=2+7*r.rand()**2.5; a=r.rand()*3; dx,dy=X-x,Y-y; q=np.abs(dx*np.cos(a)+dy*np.sin(a))/s+np.abs(-dx*np.sin(a)+dy*np.cos(a))/(s*.45); fl=np.maximum(fl,sm(1.2,.8,q)*(.5+.5*r.rand()))
    im=over(im,col('#DAD3C8'),fl*.9); save(im,'ash',.0)
def corruption():
    d,mid,hi=col('#5A1838'),col('#B8486E'),col('#F3C6CF'); im=base*np.array([.74,.64,.7],np.float32); cx,cy=880,560
    im=pool(im,mid,cx,850,430,.35)
    L=[]
    for i in range(11):
        a=-np.pi/2+(i-5)*.53+r.normal(0,.05); s=1+.22*np.sin(i*2.3); L.append((abs(i-5),a,s,i))
    ground=[]
    for o,a,s,i in sorted(L,reverse=True):
        R0,R1=70,(430+40*np.cos(i*1.7))*s; bend=.34*(1 if i%2 else .75)
        pts=[(cx+R*np.cos(a+bend*(t**1.5)),cy+R*np.sin(a+bend*(t**1.5))*.93) for t,R in((t,R0+(R1-R0)*t) for t in np.linspace(0,1,6))]
        c=curve(pts); u,v=along(c); w=(16+120*np.clip(np.sin(np.pi*np.clip(u,0,1)**1.35),0,1)**.9)*(1-.12*o/5); q=v/w; n=noise(50+i,40,16)
        a_=sm(1.0,.93,np.abs(q)+.10*(n-.5))*sm(0,.01,u)*sm(1,.985,u)
        vein=np.exp(-(q/.035)**2)+.7*np.exp(-((np.abs(q)-.45-.12*np.sin(u*9))/.03)**2)*sm(.1,.3,u)
        rgb=ramp(np.clip(.2+.62*u+.25*(q*.5+.5)-.09*o+.35*(noise(70+i,18,70)-.5),0,1),[(0,d*.45),(.45,d*1.35),(.8,mid),(1,mid*1.25+.06)])
        im=im*(1-.45*G(a_,16)*(1-a_))[...,None]; im=over(im,rgb,a_*.96); im=over(im,d*.35,a_*np.clip(vein,0,1)*.55)
        ed=sm(.80,.95,np.abs(q)+.10*(n-.5))*a_; im=over(im,hi,ed*(.95-.1*o))
        if i in(2,4,6,8):
            p=c[int(.62*400)]; p2=c[int(.62*400)+5]; an=-np.degrees(np.arctan2(p2[1]-p[1],p2[0]-p[0]))+(0 if abs(a+np.pi/2)<9 else 180)
            g=glyphs(dict(zip((2,4,6,8),'𒈨𒆷𒅗𒈪'))[i],p[0],p[1],96,an if -90<an<90 else an+180); im=over(im,hi,G(g,1)*.9)
    h=np.hypot(X-cx,Y-cy); im=over(im,col('#1C0713'),sm(80,64,h+14*(noise(90,20)-.5))); im=over(im,hi,sm(16,12,h))
    b=over(base,base*np.array([1.0,.7,.8],np.float32),FOE*.6); im=bodies(im,b*.92)
    for i in range(16):
        x,y=r.randint(500,1650),r.randint(80,900); a=r.rand()*6.28; l=r.randint(24,60); p=poly([wedge((x,y),(x+l*np.cos(a),y+l*np.sin(a)),l*.55)],.6); im=over(im,mid if i%3 else hi,p)
    save(im,'corruption',.12)
def plain():
    im=base*.97; c=curve([(330,120),(700,250),(1010,440),(1210,700),(1230,850)]); c=curve([(250,250),(560,190),(900,270),(1170,480),(1270,790)]); u,v=along(c); w=np.clip(np.sin(np.pi*np.clip(u,0,1)**1.5),0,1)**.9*92+.5
    q=v/w; n=noise(3,340,9); a=sm(-.03,.02,q)*sm(1,.1,q+.35*(n-.5)*sm(.1,.6,q))*sm(0,.02,u)*sm(1,.99,u)
    im=add(im,np.ones(3,np.float32),G(a,24)*.22)
    im=im*(1-.0*a)[...,None]; im=over(im,np.array([.86,.9,.95],np.float32)*1.0,a*.75); core=sm(-.03,.01,q)*sm(.42,.12,q+.1*(n-.5))*sm(0,.02,u)*sm(1,.99,u); im=over(im,np.ones(3,np.float32),core)
    im=bodies(im); near=core*sm(.36,.42,u)*sm(.75,.6,u); im=over(im,np.ones(3,np.float32),a*sm(.52,.58,u)*.9)
    d=np.hypot((X-1240)/260,(Y-850)/60); du=sm(1,.2,d+.9*(noise(9,70,34)-.5)); im=over(im,col('#D9CFB8'),du*.45)
    g=np.zeros((H,W),np.float32)
    for i in range(46):
        t=r.rand(); x=1240+r.normal(0,130); y=830-240*r.rand()**2; a_=r.rand()*3; dx,dy=X-x,Y-y; s=5+9*r.rand(); g=np.maximum(g,sm(1.2,.8,np.abs(dx*np.cos(a_)+dy*np.sin(a_))/s+np.abs(-dx*np.sin(a_)+dy*np.cos(a_))/(s*.22)))
    im=over(im,col('#A9A860'),g); save(im,'plain',.15)
globals()[sys.argv[1]]()
