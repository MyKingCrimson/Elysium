from k import *
import re
src=lambda f,n:re.search(r"def %s\(.*?(?=\ndef |\nglobals)"%n,open('/tmp/idea/'+f).read(),re.S)[0]
r=np.random.RandomState(11); n_=sys.argv[1]
dome=lambda q:np.sqrt(np.clip(1-(2*q-1)**2,0,1))
def run(f,n,*cut):
    s=src(f,n)
    for a,b in cut:
        assert re.search(a,s,re.S),a; s=re.sub(a,lambda m:b,s,count=1,flags=re.S)
    exec(s,globals()); globals()[n]()
S=lambda n:col({'deep':'#1A476B','sea':'#3D8AAD','pale':'#9ED6E6','foam':'#F0F7F5'}[n])
def ribbon(im,pts,wd,c,core,k=1,glow=14):
    cu=curve(pts); u,v=along(cu); w=np.clip(np.sin(np.pi*np.clip(u,0,1)),0,1)**.8*wd+.4; a=sm(1.1,.7,np.abs(v)/w)*sm(0,.01,u)*sm(1,.99,u)
    im=add(im,c,(G(a,glow*2.5)*.55+G(a,glow*.6)*.5)*k); return over(im,ramp(np.clip(1-np.abs(v)/w,0,1),[(0,c),(.5,core),(1,core)]),a*k)
def leafy(im,p,ang,L,w,c0,c1):
    c=curve([(p[0]+L*t*np.cos(ang+.35*t),p[1]+L*t*np.sin(ang+.35*t)) for t in np.linspace(0,1,5)],80); x0,x1,y0,y1=[int(np.clip(k,0,m)) for k,m in((p[0]-L*1.2,W),(p[0]+L*1.2,W),(p[1]-L*1.2,H),(p[1]+L*1.2,H))]
    if x1-x0<3 or y1-y0<3: return im
    k=(slice(y0,y1),slice(x0,x1)); t=cKDTree(c); q=np.stack([X[k].ravel(),Y[k].ravel()],1); d,i=t.query(q); g=np.gradient(c,axis=0); e=q-c[i]; s=np.sign(e[:,0]*-g[i,1]+e[:,1]*g[i,0]); sh=X[k].shape
    u=(i/(len(c)-1)).reshape(sh); v=(d*s).reshape(sh); W_=w*np.clip(np.sin(np.pi*np.clip(u,.0,1)**.75),0,1)**.85+.3; z=v/W_; a=sm(1.06,.92,np.abs(z))*sm(0,.01,u)*sm(1,.985,u)
    vein=np.exp(-(z/.07)**2)*.8+.35*(np.abs(((u*9-np.abs(z)*1.4)%1)-.5)<.07); im[k]=over(im[k],ramp(np.clip(.45+.35*z+.2*u+.35*vein,0,1).astype(np.float32),[(0,c0*.7),(.5,c0*1.15),(1,c1)]),a.astype(np.float32)); return im
if n_=='sea': run('a.py','sea',(r"    # the water sign rides.*?(?=    save)",""))
if n_=='ash': run('c.py','ash',(r"    # the signs of ash.*?(?=    gr=)",""))
if n_=='corruption': run('c.py','corruption',(r"        if i in\(2,4,6,8\):.*?(?=    h=np)",""),(r"    for i in range\(16\):.*?(?=    save)",'''    for i in range(18):
        x,y=r.randint(480,1650),r.randint(80,900); im=leafy(im,(x,y),r.rand()*6.28,r.randint(24,60),r.randint(7,16),d*1.4,mid*1.2+.05)
'''))
if n_=='holy':
    g,gl,gc=col('#F2C14E'),col('#FFA63D'),col('#FFF0CC'); im=base*np.array([.6,.58,.6],np.float32); cx=860
    # light from straight above, quiet, wide as the two arms of someone kneeling
    fan=(X-cx)/(150+.16*Y); beam=np.exp(-fan**4)*(.55+.45*noise(3,46,3000))*sm(-200,500,Y+300); hem=sm(905,850,Y+40*fan**2)
    im=add(im,g,beam*hem*.55); im=add(im,gc,np.exp(-(fan*2.6)**2)*hem*.22); im=pool(im,gl,cx,865,420,.95,.2); im=pool(im,gc,cx,865,190,.5,.18)
    b0=im
    # the cuts he made: each one stayed in the air as a line of light, and together they close
    P=[[(470,760),(640,840),(880,850),(1110,770),(1260,600)],[(1250,690),(1180,460),(1010,290),(800,230),(610,270)],[(560,330),(700,280),(960,390),(1130,600),(1180,830)]]
    im=ribbon(im,P[1],15,gl,gc,.75); im=ribbon(im,P[2],17,gl,gc,.9)
    lit=over(base*.62,base*np.array([1.5,1.22,.82],np.float32)+.08,sm(560,860,X)); im=bodies(im,lit)
    rim=np.clip(G(BODY,2)-np.roll(G(BODY,2),6,0),0,1)*BODY; im=add(im,g,rim*2.2*sm(500,800,X))
    im=ribbon(im,P[0],21,gl,gc,1.)
    for i in range(110):
        y=r.rand()*830; x=cx+(r.rand()*2-1)*(150+.16*y); s=1.4+3*r.rand()**3; im=add(im,gc,np.exp(-((X-x)**2+(Y-y)**2)/(s*s*1.6))*(.4+.6*r.rand())) if i<110 else im
    save(im,'holy',.45)
if n_=='nature':
    exec(src('b.py','stalk')+'\n'+src('b.py','leaf'),globals())
    c0,c1,hi=col('#2C5B3F'),col('#86BD86'),col('#EAF3DC'); wood=col('#4B4030'); woodl=col('#9B8D6C'); im=base*.95
    im=pool(im,c1,930,850,330,.3)
    e=sm(150,110,np.hypot(X-930,(Y-862)*3)+50*(noise(3,40,14)-.5)); im=over(im,ramp(noise(5,14,8),[(.2,col('#2A2016')),(.8,col('#6B5539'))]),e)
    def briar(im,pts,w,seed,nl,L,front=False):
        im,c=stalk(im,pts,w,max(3,w*.22),wood*.95,woodl,seed); R=np.random.RandomState(seed)
        for t in np.linspace(.08,.93,int(nl*1.3)):
            p=c[min(len(c)-6,int(t*400))]; q=c[min(len(c)-2,int(t*400)+4)]; a=np.arctan2(q[1]-p[1],q[0]-p[0])+R.choice([-1,1])*1.2; l=w*.75*(1-t*.5)+6; o=w*(1-t*.78)*.45; b=(p[0]+o*np.cos(a),p[1]+o*np.sin(a)); n=np.array([-np.sin(a),np.cos(a)])*l*.28
            im=over(im,woodl*1.05,poly([[tuple(np.array(b)-n),tuple(np.array(b)+n),(b[0]+l*np.cos(a-.35),b[1]+l*np.sin(a-.35))]],.6))
        for t in np.linspace(.22,.99,nl):
            p=c[min(len(c)-3,int(t*400))]; q=c[min(len(c)-2,int(t*400)+1)]; a=np.arctan2(q[1]-p[1],q[0]-p[0])+R.choice([-1,1])*R.uniform(.5,1.2); l=L*R.uniform(.65,1.15)*(1-.35*t); im=leafy(im,p,a,l,l*.24,c0*R.uniform(.85,1.2),c1*R.uniform(.9,1.1))
        return im,c
    im,_=briar(im,[(980,870),(1090,760),(1240,700),(1390,600),(1420,440)],40,2,17,105)
    im,_=briar(im,[(900,870),(1010,690),(1200,560),(1240,360),(1130,210)],50,3,20,120)
    im,cm=briar(im,[(940,880),(900,690),(980,480),(1080,280),(1010,90),(860,40)],70,4,26,135)
    for (x,y,s) in((1132,214,46),(858,48,54),(1418,440,38),(1050,420,40)):
        for i in range(7): im=leafy(im,(x,y),i*.9+x,s*1.25,s*.36,col('#C9C1A0'),hi)
        im=over(im,col('#C48A3A')*.9,sm(s*.24,s*.18,np.hypot(X-x,Y-y)))
    im=bodies(im)
    im,_=briar(im,[(1000,640),(930,560),(830,570),(745,545),(705,590),(770,640),(880,628)],30,5,8,62)
    im,_=briar(im,[(960,860),(870,800),(790,820),(715,800),(690,745),(760,720)],30,6,7,62)
    save(im,'nature',.08)
if n_=='death':
    s=src('b.py','death'); i=s.index("    # their shade"); j=s.index("    for i,(s,x)")
    exec(src('b.py','death')[:0] or '0')
    p0,p1=col('#8FA6C9'),col('#E6EEFA'); g=base.mean(-1,keepdims=True); dead=sm(300,900,X)[...,None]
    im=(base*(1-.8*dead)+g*np.array([.86,.93,1.06],np.float32)*.8*dead)*(1-.5*dead)
    # a door that was not there: tall, narrow, nothing behind it; its leaves stand open
    cx,hw,top,bot=1270,150,70,862
    arch=lambda gr:sm(hw+gr+1.5,hw+gr-1.5,np.where(Y<top+hw,np.hypot(X-cx,Y-top-hw),np.abs(X-cx)))*sm(bot+gr*.0+1,bot-1,Y)*sm(top-gr-2,top-gr+2,Y)
    ins=arch(0); fr=np.clip(arch(34)-ins,0,1); st=noise(5,34,60)
    im=add(im,p0,G(ins,46)*.55)
    im=over(im,ramp(np.clip(.35+.9*(st-.5)+.3*sm(cx+hw,cx-hw,X)*1.0-.15*sm(300,900,Y),0,1),[(0,col('#0C1018')),(.6,col('#2C3546')),(1,col('#6E7F9C'))]),fr)
    m3=noise(3,150,80); im=over(im,ramp(np.clip(m3*1.1-.35+.55*sm(560,870,Y),0,1),[(0,col('#030408')),(.5,col('#0E1420')),(1,col('#7F95B8'))]),ins)
    e=np.clip(G(ins,1.5)-G(ins,9),0,1)*(1-0)*2; im=add(im,p1,np.clip(e,0,1)*1.1)
    for sx in(-1,1): # leaves of the door, swung towards us
        x0=cx+sx*(hw+30); x1=cx+sx*(hw+138); q=poly([[(x0,top+130),(x1,top+66),(x1,bot+46),(x0,bot)]],.7); u=np.abs(X-x0)/108
        im=over(im,ramp(np.clip(.3+.8*(noise(20,26,130)-.5)+.25*u-.8*(np.abs((u*4)%1-.5)>.46)*1.0,0,1),[(0,col('#07090E')),(.6,col('#242B38')),(1,col('#59667E'))]),q); ed=np.clip(q-np.roll(G(q,1.3),(3,-sx*4),(0,1)),0,1); im=add(im,p0,ed*.6)
    # cold comes out over the ground
    fog=np.exp(-((Y-866-20*(noise(8,120,20)-.5))/(24+16*noise(9,160,30)))**2)*sm(560,1000,X)*sm(.25,.7,noise(10,150,26)); im=over(im,p0,fog*.75)
    s=s[i:j].replace("300*t","330*t").replace("at(285,","at(315,"); exec("if 1:\n"+s,globals())
    save(im,'death',.2)
if n_=='force':
    s=src('b.py','force')
    s=re.sub(r"    # four wedges split.*?(?=    # the weight itself)",'''    k=np.zeros((H,W),np.float32)
    for i in range(13):
        a=i/13*6.283+r.normal(0,.12); R=r.uniform(420,640); pts=[(cx+(60+(R-60)*t)*np.cos(a+.10*r.normal()),cy+(60+(R-60)*t)*np.sin(a+.10*r.normal())*.31) for t in np.linspace(0,1,8)]
        for q0,q1,t in zip(pts,pts[1:],np.linspace(1,.1,7)): w=11*t+1.5; k=np.maximum(k,poly([[(q0[0],q0[1]-w*.5),(q1[0],q1[1]-w*.4),(q1[0],q1[1]+w*.4),(q0[0],q0[1]+w*.5)]],.6))
    im=over(im,col('#120E0A'),k*.95); im=over(im,bone,np.clip(k-np.roll(G(k,1),(-3,0),(0,1)),0,1)*.35)
''',s,flags=re.S)
    s=re.sub(r"    wd=poly.*?(?=    # rings of)",'''    cxx=X-(cx+10); half=150+16*np.sin(Y/90)-40*sm(500,860,Y); q=cxx/half; col_=sm(1.02,.9,np.abs(q))*sm(870,800,Y)
    im=warp(im,(np.sign(q)*np.abs(q)**2.2*120-.0)*col_,-46*col_*(1-q*q)); im=im*(1-.13*col_*(1-q*q))[...,None]
    edge=np.exp(-((np.abs(q)-.95)/.035)**2)*sm(880,780,Y)*sm(-100,260,Y); im=add(im,bone,edge*.30*sm(.38,.62,noise(12,300,60))); fall=sm(.60,.78,noise(10,6,300))*col_*sm(0,300,Y); im=add(im,bone,fall*.34)
    for y0 in(120,290,430,545,640): # it comes down in shocks, closer and closer
        ar=np.exp(-((Y-y0-46*np.sqrt(np.clip(1-q*q,0,1)))/(6+y0*.006))**2)*sm(1.0,.93,np.abs(q)); im=add(im,bone,ar*.0009*y0*(y0>400)*(.4+.9*noise(int(y0),90,20)))
''',s,flags=re.S)
    exec(s,globals()); force()
