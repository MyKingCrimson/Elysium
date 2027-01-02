"""Four ideas for the death strike (owner, Dec 30: likes the arm and the door, but no door that follows people, and no plain reaper).
python3 e.py ajar|shadow|porter|gate ; python3 e.py sheet"""
from k import *
r=np.random.RandomState(5)
p0,p1,dk=col('#8FA6C9'),col('#E6EEFA'),col('#0A0E17')
g=base.mean(-1,keepdims=True)
def cold(k=.42,x0=300,x1=900):
    dead=sm(x0,x1,X)[...,None]; return (base*(1-.75*dead)+g*np.array([.86,.93,1.06],np.float32)*.75*dead)*(1-k*dead)
def caps(L,soft=5):
    """round limbs out of (x,y,r) chains, lit from the upper left; returns colour value 0..1 and where they are"""
    h=np.full((H,W),-1.,np.float32)
    for ch in L:
        lift=ch[0]; ps=ch[1]
        for (x0,y0,r0),(x1,y1,r1) in zip(ps,ps[1:]):
            R=max(r0,r1)+3; a,b,c,d=[int(np.clip(v,0,m)) for v,m in((min(x0,x1)-R,W),(max(x0,x1)+R,W),(min(y0,y1)-R,H),(max(y0,y1)+R,H))]
            if b<=a or d<=c: continue
            k=(slice(c,d),slice(a,b)); dx,dy=x1-x0,y1-y0; t=np.clip(((X[k]-x0)*dx+(Y[k]-y0)*dy)/(dx*dx+dy*dy+1e-6),0,1); q=np.hypot(X[k]-x0-dx*t,Y[k]-y0-dy*t); rr=r0+(r1-r0)*t
            z=np.where(q<rr,np.sqrt(np.clip(rr*rr-q*q,0,None))+lift,-1); h[k]=np.maximum(h[k],z)
    a=G((h>-1).astype(np.float32),.9); f=np.where(h>-1,h,0); w=G((h>-1).astype(np.float32),1.6)+1e-3; f=G(f,1.6)/w
    nx,ny=-np.gradient(f,axis=1),-np.gradient(f,axis=0); n=np.sqrt(nx*nx+ny*ny+1); li=(-.55*nx-.62*ny+.45)/n
    return np.clip(.38+.62*li,0,1).astype(np.float32),a
def chain(pts,n=26):
    c=curve([p[:2] for p in pts],n*(len(pts)-1)); rr=np.interp(np.linspace(0,len(pts)-1,len(c)),range(len(pts)),[p[2] for p in pts]); return [(x,y,q) for (x,y),q in zip(c,rr)]
def arm(sh,el,wr,tip,R=30,curl=.5,spread=.55,lift=0,flip=1):
    """shoulder, elbow, wrist, where the middle finger ends; long and thin, knuckles and tendons"""
    sh,el,wr,tip=[np.array(p,float) for p in(sh,el,wr,tip)]; u=tip-wr; L=np.linalg.norm(u); u/=L; v=np.array([-u[1],u[0]])*flip
    out=[(lift,chain([(*sh,R*1.05),(*(sh*.5+el*.5+v*0),R*.95),(*el,R*.78),(*(el*.62+wr*.38),R*.8),(*(el*.25+wr*.75),R*.5),(*wr,R*.44)]))]
    palm=wr+u*L*.36; out.append((lift+3,chain([(*wr,R*.46),(*(wr+u*L*.18),R*.72),(*palm,R*.74)],12)))
    for i,(s,z) in enumerate(((-1.0,.86),(-.36,1.0),(.3,.96),(.95,.78))):
        k=palm+v*s*R*.62; a=k+(u*.34+v*s*spread*.16)*L*z; b=a+(u*.25*(1-.25*curl)-v*curl*.13+v*s*spread*.04)*L*z; c=b+(u*.17*(1-curl)-v*curl*.17)*L*z
        out.append((lift+7,chain([(*(wr+u*L*.2+v*s*R*.36),R*.16),(*k,R*.29),(*((k+a)/2),R*.20),(*a,R*.235),(*((a+b)/2),R*.17),(*b,R*.19),(*c,R*.085)],10)))
    k=wr+u*L*.14+v*R*-.62; a=k+(u*.22-v*.18)*L; b=a+(u*.2+v*-.02)*L; out.append((lift+6,chain([(*(wr+u*L*.05),R*.36),(*k,R*.33),(*a,R*.23),(*b,R*.10)],10)))
    return out
def limb(im,L,k=1,fade=None,tone=((0,'#10151F'),(.38,'#33405A'),(.68,'#8FA6C9'),(1,'#EEF3FB'))):
    v,a=caps(L); n=noise(77,9,60); a=a*k*(1 if fade is None else fade); im=im*(1-.4*np.clip(G(a,14)-a,0,1))[...,None]
    im=over(im,ramp(np.clip(v+.16*(n-.5),0,1),[(s,col(c)) for s,c in tone]),a); e=np.clip(a-G(a,2.4),0,1); return add(im,p0,e*.55)
FULL=np.maximum(FOE*sm(698,704,X),poly([[(702,452),(820,452),(820,790),(760,790),(722,700),(702,600)]],1)); ST=noise(40,420,7,4)
def root(x,y,a=40,b=170): return sm(a,b,np.hypot(X-x,Y-y)) # an arm comes out of the dark
def shade(im,dx,dy,z=.98,k=.62,trail=True):
    at=lambda a,b,c:map_coordinates(FULL,[np.clip((Y-b-600)/c+600,0,H-1),np.clip((X-a-800)/c+800,0,W-1)],order=1)
    if trail:
        s=np.zeros((H,W),np.float32)
        for i in range(90): t=i/89; s=np.maximum(s,at(dx*t,dy*t-20*np.sin(t*3),1-(1-z)*t)*(.30-.12*t))
        im=over(im,p1,s*(.35+1.2*ST))
    q=at(dx,dy,z); im=over(im,ramp(np.clip(.35+.9*(ST-.5)+.35*sm(900,430,Y),0,1),[(0,p0),(1,p1)]),q*k); return add(add(im,p1,np.clip(q-G(q,5),0,1)*1.7),p0,G(q,22)*.28)
def grey(im,front=None):
    b=over(base,g*np.array([.8,.88,1.02],np.float32)*.78,FOE*.85); return bodies(im,b)
def fog(im,x0,k=.7,y=862): f=np.exp(-((Y-y-20*(noise(8,120,20)-.5))/(24+16*noise(9,160,30)))**2)*sm(x0,x0+300,X)*sm(.25,.7,noise(10,150,26)); return over(im,p0,f*k)
def ajar():
    im=cold(.5); cx=1290+8*np.sin(Y/70)+22*(noise(61,900,60)-.5); half=118*np.clip(np.sin(np.pi*np.clip((Y-20)/900,0,1)),0,1)**.55*(1+.10*(noise(62,900,46)-.5)); q=np.abs(X-cx)/(half+1); a=sm(1.02,.97,q)*(half>3)
    im=im*(1-.35*G(a,60)*(1-a))[...,None]; im=add(im,p0,G(a,34)*.5*(1-a)); inn=ramp(np.clip(noise(63,130,90)*.9-.25+.75*q**3,0,1),[(0,col('#020306')),(.5,col('#0D1420')),(1,col('#8FA6C9'))]); im=over(im,inn,a)
    im=add(im,p1,np.exp(-((q-1)/.035)**2)*(half>3)*1.1)
    for y0,s in((250,1),(300,-1),(560,1),(640,-1)): # hands hold the edges apart from inside
        x=1290+s*float(np.interp(y0,(20,470,920),(0,118,0)))**1.0; im=limb(im,arm((1290-s*30,y0+90),(1290+s*20,y0+50),(x-s*34,y0+18),(x+s*62,y0-16),34,.9,.7,0,s),1,root(1290-s*30,y0+90,20,95))
    im=limb(im,arm((1330,430),(1240,360),(1110,470),(950,560),40,.55,.8,0,-1),1,root(1330,430)); im=shade(im,215,-20); im=limb(im,[c for c in arm((1330,430),(1240,360),(1110,470),(950,560),40,.55,.8,0,-1)[2:]],1)
    im=fog(im,900,.6); save(grey(im),'ajar',.18)
def shadow():
    im=cold(.34); # their shadow on the grass is a doorway: arched, with an edge, and it goes down
    d=np.hypot(np.clip(X-1180,0,None)/1.0,(Y-835)*2.9); body=np.where(X<1180,np.abs(Y-835)*2.9,d); q=body/250; a=sm(1.02,.97,q)*sm(740,900,X)
    im=im*(1-.4*G(a,40)*(1-a))[...,None]; im=over(im,ramp(np.clip(noise(63,160,24)*.8-.15+.6*sm(790,740,Y),0,1),[(0,col('#010204')),(.55,col('#0B111C')),(1,col('#5C7195'))]),a); im=add(im,p1,np.exp(-((q-1)/.03)**2)*sm(780,960,X)*1.0); im=add(im,p0,G(a,26)*(1-a)*.4)
    st=np.exp(-((q-1.10)/.06)**2)*sm(780,960,X); im=over(im,ramp(np.clip(.4+.9*(noise(5,34,12)-.5),0,1),[(0,col('#1A2130')),(1,col('#7C8DAA'))]),st*.9)
    back=[((1290,820),(1330,560),(1170,410),(1010,400)),((1180,815),(1230,640),(1100,560),(960,585)),((1390,830),(1470,500),(1330,250),(1150,250))]
    im=shade(im,205,10,.98,.6)
    for i,(s,e,w,t) in enumerate(back): im=limb(im,arm(s,e,w,t,36-3*i,.5,.75,0,-1),1,sm(850,770,Y)*.999+.0)
    im=grey(fog(im,820,.35,880)); 
    for s,e,w,t in (((980,850),(1000,740),(905,700),(815,660)),((900,870),(930,800),(860,770),(775,745))): im=limb(im,arm(s,e,w,t,27,.7,.7,0,-1),1,sm(868,820,Y))
    save(im,'shadow',.16)
def porter():
    im=cold(.55); cx=1290; # tall, veiled; where a face would be there is a doorway, and its mantle hangs like two leaves of a door
    fold=noise(71,34,700,4); n2=noise(72,60,300,4)
    sil=sm(1.01,.985,np.abs(X-cx)/np.interp(Y,(28,60,110,170,235,300,420,640,800,900),(8,46,84,98,104,176,216,238,268,300)).astype(np.float32))*sm(26,34,Y)
    tail=1-sm(640,900,Y+150*(noise(73,60,160)-.5)); 
    im=im*(1-.45*G(sil,70)*(1-sil))[...,None]; im=add(im,p0,G(sil,26)*(1-sil)*.35)
    sh=np.clip(.10+.85*np.clip(fold-.32,0,1)*1.5*np.interp(Y,(0,260,900),(.5,1,.8))+.25*np.exp(-((X-cx+150)/60)**2),0,1); im=over(im,ramp(sh,[(0,col('#05070C')),(.45,col('#1B2433')),(.8,col('#4C5D7C')),(1,col('#A9BCD8'))]),sil*tail)
    im=add(im,p0,np.clip(sil-G(sil,3),0,1)*tail*1.1)
    # the opening down its front, and the doorway of its face
    gap=sm(1.02,.96,np.abs(X-cx-6)/np.interp(Y,(250,330,560,800,900),(2,46,92,128,150)).astype(np.float32))*sm(250,290,Y)*tail; im=over(im,ramp(np.clip(noise(74,90,120)*.8-.3+.35*sm(500,900,Y),0,1),[(0,col('#010204')),(1,col('#3A4A66'))]),gap); im=add(im,p1,np.clip(gap-G(gap,3),0,1)*1.5)
    ar=lambda gr:sm(30+gr+1,30+gr-1,np.where(Y<118,np.hypot(X-cx,Y-118),np.abs(X-cx)))*sm(206+gr,204+gr,Y); f=ar(0); fr=np.clip(ar(9)-f,0,1); im=over(im,ramp(noise(5,14,20),[(.2,col('#39465E')),(.8,col('#B7C6DE'))]),fr); im=over(im,p1,f*sm(230,80,Y)); im=over(im,p0*.8,f*.6*sm(90,210,Y)); im=add(im,p1,G(f,20)*.75+G(f,6)*.4)
    im=limb(im,arm((1420,330),(1510,560),(1390,690),(1290,650),34,.7,.6,0,-1),1,root(1420,330,60,200)); A=arm((1190,330),(1090,250),(980,400),(880,520),44,.55,.8,0,-1); im=limb(im,A,1,root(1190,330,30,130)); im=shade(im,170,-16,.98,.6); im=limb(im,A[2:],1)
    im=fog(im,900,.75,868); save(grey(im),'porter',.2)
def gate():
    im=cold(.5); cx,cy=1280,440; ins=sm(196,190,np.where(Y<cy,np.hypot(X-cx,Y-cy),np.abs(X-cx)))*sm(880,850,Y); im=im*(1-.4*G(ins,50)*(1-ins))[...,None]
    im=over(im,ramp(np.clip(noise(63,130,90)*.9-.3+.5*sm(560,880,Y),0,1),[(0,col('#020306')),(.5,col('#0D1420')),(1,col('#7F95B8'))]),ins*.96); im=add(im,p0,np.clip(ins-G(ins,16),0,1)*.8)
    # nothing but arms: they grow up out of the grass on both sides and take each other's wrists at the top
    for lay,(off,R) in enumerate(((64,25),(34,28),(4,30))):
        for s in(-1,1):
            for j in range(4-lay):
                a0=-.06+.30*j+.1*lay; pos=lambda t:( (cx+s*(196+off), 940-t*2*500) if t<.5 else (cx+s*(196+off)*np.cos((t-.5)*np.pi*1.02), cy-(196+off)*np.sin((t-.5)*np.pi*1.02)) )
                t0,t1,t2,t3=a0-.04,a0+.17,a0+.32,a0+.47; P=[pos(t) for t in(t0,t1,t2,t3)]; P[1]=(P[1][0]+s*(16-14*(j%2)),P[1][1]); im=limb(im,arm(*P,R*(1-.06*j),.45,.5,0,s),1,sm(900,850,Y))
    im=shade(im,300,-20,.98,.62)
    for S in (((1450,470),(1370,400),(1250,500),(1150,540)),((1110,700),(1210,660),(1190,560),(1120,610))): im=limb(im,arm(*S,28,.7,.7,0,-1),1,root(*S[0],20,110))
    im=fog(im,900,.7,878); save(grey(im),'gate',.18)
def sheet():
    import textwrap; D='/usr/share/fonts/truetype/dejavu/DejaVuSans'; B=ImageFont.truetype(D+'-Bold.ttf',32); T=ImageFont.truetype(D+'.ttf',22)
    I=[('porter','A  The Porter','Something tall and veiled steps out of the air behind them. Where its face should be there is a lit doorway, its mantle opens like a door. Each hit brings it closer, the last one makes it reach over, take their shade inside and shut.'),
    ('ajar','B  The world stands ajar','Your cut leaves a thin crack in the air. First hit: fingers come round its edge. Second: hands push it open. Third: a long arm. The last blow and the arm hauls their shade through, the crack snaps shut.'),
    ('shadow','C  Their shadow opens','Their own shadow on the grass turns into a stairwell. With every hit another arm comes up out of it and lays a hand on them. The last blow and all of them pull the shade down, the shadow closes like a lid.'),
    ('gate','D  A gate made of arms','Every hit makes more arms grow out of the grass behind them. They grip each other until they form an arch. The last blow drives the shade into it, and the arch folds its arms shut.')]
    w,h=1100,619; im=Image.new('RGB',(2*w+30,2*(h+170)+10),(24,22,20)); d=ImageDraw.Draw(im)
    for i,(n,a,t) in enumerate(I):
        x,y=10+i%2*(w+10),10+i//2*(h+170); im.paste(Image.open('/tmp/idea/%s.png'%n).convert('RGB').resize((w,h),Image.LANCZOS),(x,y)); d.text((x+8,y+h+12),a,font=B,fill='white'); d.multiline_text((x+8,y+h+58),'\n'.join(textwrap.wrap(t,92)),font=T,fill=(214,208,198),spacing=6)
    im.save('/tmp/idea/death-ideas.jpg',quality=92)
globals()[sys.argv[1]]()
