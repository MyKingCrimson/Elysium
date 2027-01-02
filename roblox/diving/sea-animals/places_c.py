"""the open stretches between the places, J to Q: python3 places_c.py SCALE LETTER.. -> /tmp/sa/place_LETTER.jpg"""
from places import *
from places_a import clump,table,fan,clam
def hexc(M,x,y,z0,h,r,P,a=0.,tilt=(0,0)):
    """one basalt pillar with a worn top"""
    t=a+np.arange(6)/6*6.283; lo=[V(x+r*math.cos(q),y+r*math.sin(q),z0) for q in t]; hi=[V(x+tilt[0]+r*.98*math.cos(q),y+tilt[1]+r*.98*math.sin(q),h+U_(-.25,.25)) for q in t]; c=sum(hi)/6; T=[]
    for i in range(6): j=(i+1)%6; T+=[[lo[i],lo[j],hi[j]],[lo[i],hi[j],hi[i]],[hi[i],hi[j],c]]
    M.add(np.array(T),P,cell=2.2)
def J(M):
    """The Orchard's Sea: vineyard terraces that run on down under the water"""
    st=lambda y:np.floor((np.asarray(y,float)+16)/21).clip(0,7)
    top=lambda y:st(y)*6.4
    ground(M,lambda x,y:top(y)+.6*np.sin(x*.09+y)+.4,pt(ramp('#55582c','#80844a','#adab6c','#d3cd96'),.22,.10),(-110,110),(-44,150),2.4)
    SW_=ramp('#565040','#80775c','#aca07c','#d2c7a2'); B=pt(ramp('#33291c','#594731','#80694a','#a68f69'),.8,.2); LV=[lf('#3c5220','#6f8a38','#b7c670'),lf('#4a5a24','#87994a','#ced28a')]
    for k in range(1,7):
        y=-16+21*k; z=6.4*(k-1)
        for r in range(4):                                                           # dry stone, some of it fallen
            x=-88.
            while x<88:
                w=U_(2.6,4.8); g=abs(x-(-4+k*3))<5.2 or math.sin(x*.21+k*2.1)>.93-.16*(r>1)
                if not g: block(M,(x+w/2,y-.4+U_(-.3,.3),z+.9+r*1.75),(w*.97,2.6,1.68),pt(SW_,.7,.14,U_(-.18,.18)),j=.16,cell=.9)
                x+=w
        for i in range(6): block(M,(-4+k*3,y-5.4+i*1.35,z+.5+i*1.1),(8.6,2.2,1.3),pt(SW_,.7,.2,U_(-.05,.12)),j=.1,cell=.9)      # steps
        for _ in range(9): rock(M,(U_(-70,70),y-3-U_(0,3),z+.5),U_(.7,1.5,3)*V(1.3,1,.8),pt(SW_,.7,.14,U_(-.15,.1)),.8)
    v0=len(M.C); GR=[]
    for k in range(0,6):
        for yy in ((-9.5,1.5) if k<4 else (-6,)):
            y=21*k+yy; z=6.4*k+.4; px=None
            for i in range(-9,10):
                x=i*8.6+2.6*math.sin(k*2+yy); 
                if abs(x-(-4+k*3))<4.4 or U_(0,1)<.10: px=None; continue
                l=U_(-.7,.7); h=U_(5.6,6.8); tube(M,[(x,y,z-1,.34),(x+l*.5,y,z+h*.5,.32),(x+l,y,z+h,.26)],B,4,5,cell=.6); t=V(x+l,y,z+h-.7)
                if px is not None: 
                    m=(px+t)/2-V(0,0,.6); tube(M,[(*px,.10),(*m,.10),(*t,.10)],B,5,3,cell=1.)
                    for _ in range(6 if k<4 else 3): q=U_(0,1); o=px+(t-px)*q-V(0,0,2.4*q*(1-q)); d=V(U_(-.5,.5)+.3,U_(-.3,.3),U_(-1,-.2)); leaf(M,o,d,V(0,-1,.3),U_(1.6,3.0),U_(.8,1.2),LV[int(U_(0,2))],bend=.2,cell=.5)
                    if k<4 and U_(0,1)<.62: q=U_(.2,.8); GR.append(px+(t-px)*q-V(0,.35,2.4*q*(1-q)+.2))
                px=t
        for _ in range(60): x,y=U_(-66,66),21*k-15+U_(0,19); leaf(M,(x,y,6.4*k+.4),V(U_(-.3,.6),U_(-.2,.2),1),V(1,.3,0),U_(1.6,3.6),.36,LV[1],bend=.3,cell=.7)
    calm(M,.62)
    MU=ramp('#0b111c','#1b2a40','#38526e','#a9bfcc')                                 # mussels hang there now, the way the grapes did
    def shell(o,d,l):
        d=unit(d); u=unit(np.cross(d,V(.3,1,.2))); n=np.cross(d,u); a=np.arange(6)/6*6.283; q0,q1=o-d*l*.5,o+d*l*.5; A=[o-d*l*.12+u*math.cos(t)*l*.30+n*math.sin(t)*l*.17 for t in a]; B_=[o+d*l*.26+u*math.cos(t)*l*.27+n*math.sin(t)*l*.13 for t in a]; T=[]
        for i in range(6): j=(i+1)%6; T+=[[q0,A[j],A[i]],[A[i],A[j],B_[j]],[A[i],B_[j],B_[i]],[B_[i],B_[j],q1]]
        def f(p,x,n_,k=U_(-.12,.12)): t=(p-o)@d/l; c=pal(np.clip(.30+k+.30*n_[:,2]+.12*wob(p,2.),0,1),MU); c[(np.abs((t*7)%1-.5)<.10)]*=1.35; c[t>.40]=hx('#8fa6b4'); return c,np.zeros(len(p))
        M.add(np.array(T),f,cell=.5)
    for o in GR:
        for r,(n,w) in enumerate(((6,.80),(6,.95),(5,.85),(5,.62),(3,.42),(2,.15))):
            for i in range(n): a=i*6.283/n+r*.8+U_(-.3,.3); shell(o+V(math.cos(a)*w,math.sin(a)*w*.8,-.4-r*.62+U_(-.15,.15)),V(math.cos(a)*.75,math.sin(a)*.6,-1+U_(-.3,.3)),U_(.95,1.4))
    shoal(M,(24,22,31),60,(12,6,3),'#d9d0a0','#8d9568',1.5,2.9); shoal(M,(-34,40,42),36,(8,5,2.4),'#d9d0a0','#8d9568',1.4,.2)
    M.build('m'); beast('cobbleshark',(8,-17,1.4),158,0,0,.9); swim((-12,-7,18),-20,-12); cols=['#dfe0b4','#a6bf98','#648f7a','#3a6358']; waterize(cols,125,58); picture('J',cols,(-6,-62,19),(3,14,14),30,('#fff6c4',9,.3),('#fff7cf',90,2.4),('#1c332c',.5),.8,2.9)
def K(M):
    """The Western Waters: the storm's own pillars"""
    BS=ramp('#262838','#464a60','#71768c','#a5a9b8'); 
    ground(M,lambda x,y:1.2*np.sin(x*.07)*np.cos(y*.08)-1,pt(BS,.25,.12,-.08),(-130,130),(-46,200),3.2)
    r=3.4; n=0
    for i in range(-20,21):
        for j in range(-7,20):
            x=i*r*1.52; y=j*r*1.76+(r*.88 if i%2 else 0); 
            lane=abs(x-2-10*math.sin(y*.035)); wl=max(0,lane-15-.03*max(y,0))
            h=3+wl*1.25+7*math.sin(x*.11+1.2)*math.cos(y*.07)+U_(-2.6,2.6)
            if y<-8: h-=(-8-y)*1.3
            if wl<=0: h=U_(-2,1.6) if U_(0,1)<.7 else U_(1.5,4)
            h=min(h,58+U_(-6,6)); 
            if h<.2 or (y<-22 and abs(x)<34) or abs(x)>40+max(0,y+20)*.62: continue
            k=U_(-.14,.14); P0=pt(BS,.5,.30,k)
            def f(p,x_,n_,P0=P0,s=U_(0,9)): c,g=P0(p,x_,n_); m=(np.abs((p[:,2]/6.2+s)%1-.5)<.035)&(n_[:,2]<.5); c[m]*=.55; return c,g
            hexc(M,x,y,max(-3,h-22),h,r*.99,f,.0); n+=1
    for _ in range(16): x,y=U_(-13,17),U_(-24,34); R=turn(U_(0,180),U_(-8,8)); l=U_(3,6); block(M,(x,y,1.3),(l*2,3.6,3.2),pt(BS,.5,.25,U_(-.1,.1)),R,.35,cell=.9)        # fallen ones
    W=lf('#23303a','#41566a','#7f95a0')
    for _ in range(46): 
        x,y=U_(-60,60),U_(-20,46); 
        if abs(x-2)<15: leaf(M,(x,y,.2),V(.5,U_(-.2,.2),1),V(1,.3,0),U_(3,7),.6,W,bend=.4,cell=.7)
    calm(M,.72)
    IR=pt(ramp('#14161a','#2b2d31','#54504c','#8d7a68'),.5,.28); RU=pt(ramp('#2a201c','#4a3429','#6d4c38','#94704f'),.6,.25); Rm=turn(-6,-13,-24); q=lambda x,y,z:V(3,34,31)+Rm@V(x,y,z); L_=41      # what the storm left of a ship: her iron, wedged fast
    dk=lambda x:(1-(abs(x)/L_)**2.6)**.6
    tube(M,[(*q(x,0,-8+5.5*(abs(x)/L_)**3),1.15) for x in np.linspace(-L_,L_,15)],IR,30,7,cell=.6)
    for i,x in enumerate(np.linspace(-36,36,19)):
        k=dk(x); 
        for sd in (1,-1):
            n=6 if U_(0,1)<.62 else int(U_(2,5)); jx=U_(-.4,.4); P_=[q(x+jx,sd*(10.5*k)*math.sin(t*1.45),-8+4*(abs(x)/L_)**3+(18+5*(abs(x)/L_)**2)*(1-math.cos(t*1.5))) for t in np.linspace(0,1,7)[:n+1]]; tube(M,[(*p,.72-.05*j) for j,p in enumerate(P_)],IR if i%4 else RU,14,6,cell=.6)
    for sd,z,a,b in ((-1,3,-36,-9),(-1,3.6,4,34),(1,3,-36,20),(-1,8.6,-33,-16),(-1,8.8,12,33),(1,9,-30,33)): tube(M,[(*q(x,sd*(10.6*dk(x))*(.90 if z<5 else .99),z+3*(abs(x)/L_)**2+U_(-.3,.3)),.48) for x in np.linspace(a,b,7)],IR,16,5,cell=.6)
    for x,z_ in ((-26,1),(-21,5),(-22.5,.6),(9,1.5),(14,5.2),(15,1.2),(20,2),(27,6)): block(M,q(x,-10*dk(x)*(.82 if z_<3 else .97)-.3,z_),(U_(5,7),.35,U_(3.4,4.4)),RU,Rm@turn(U_(-6,6),0,U_(-14,14)),.3,cell=.6)      # the last plates
    calm(M,.95); 
    for (x,y,h) in ((-24,14,8),(27,10,7)): pass
    light((30,60,66),'#cfd0f6',46,.45,30000); light((4,16,40),'#cfd0f6',.1,0,9000)
    M.build('m'); beast('thresher',(-9,-6,17),-18,6); beast('thresher',(20,52,49),200,-4,0,.8); swim((12,-14,25),160,6); cols=['#7a819c','#4b5170','#282d48','#121629']; waterize(cols,112,60); picture('K',cols,(3,-66,14),(3,10,20),30,('#c8c6ec',7,-.2),('#e8e6d0',70,2.2),('#070914',.6),.85,2.0,'#d6dcff',(34,0,-20))
def L(M):
    """The Beleth Sea: a floor ploughed by the feet of the ice"""
    FL=ramp('#4a5a5e','#74888a','#a3b4b0','#d0dad2'); IC=ramp('#6fa3aa','#a6cecd','#d9efe9','#ffffff')
    fur=lambda x,y,c,w,d:(lambda q:-d*np.clip(1-(q/w)**2,0,1)+d*.55*np.exp(-((np.abs(q)-w*1.25)/(w*.32))**2))(x-c-.32*y-5*np.sin(y*.04+c))
    hf=lambda x,y:2+1.0*np.sin(x*.06)*np.cos(y*.07)+fur(x,y,-6,9,6.5)+fur(x,y,-46,7,4.5)+fur(x,y,36,8,5.5)
    ground(M,hf,pt(FL,.25,.22),(-130,130),(-46,200),2.5)
    for _ in range(46):                                                              # stones the ice carried here and let go
        x,y=U_(-80,80),U_(-34,110); s=U_(.8,2.4) if U_(0,1)<.8 else U_(4,7.5); 
        if y<-20 and s>3: continue
        rock(M,(x,y,float(hf(x,y))+s*.35),U_(.8,1.2,3)*V(1.25,1,.9)*s,pt(ramp('#3b3f46','#5f666c','#8b9292','#bcc2b8'),.35,.2,U_(-.1,.1)),.8)
    def keel(c,r,h,z=50):
        n=9; ph=np.arange(n)/n*6.283+U_(-.15,.15,n); lev=[(1.,z+8),(1.05,z-h*.12),(.80,z-h*.45),(.50,z-h*.78),(.24,z-h)]; Q=[[V(c[0]+r*k*math.cos(t+.12*i)*U_(.85,1.15)+(z-zz)*.10,c[1]+r*k*.8*math.sin(t+.12*i)*U_(.85,1.15),zz+U_(-1.5,1.5)*(i>1)) for t in ph] for i,(k,zz) in enumerate(lev)]; T=[]
        for a,b in zip(Q[:-1],Q[1:]):
            for i in range(n): j=(i+1)%n; T+=[[a[i],b[i],b[j]],[a[i],b[j],a[j]]]
        e=sum(Q[-1])/n; T+=[[Q[-1][i],e-V(0,0,.6),Q[-1][(i+1)%n]] for i in range(n)]; bp=pt(IC,.22,.16,.0)
        def f(p,x,n_): c,g=bp(p,x,n_); m=np.abs(((p[:,2]+2.2*wob(p,.12))/7.5)%1-.5)<.05; c[m]=c[m]*.74+hx('#5f98a2')*.2; d=ss(z-h+15,z-h,p[:,2])[:,None]; return c*(1-.35*d),np.full(len(p),.10)
        M.add(np.array(T),f,cell=.9)
    keel((1,34,0),20,47.5); keel((-62,60,0),22,40); keel((62,72,0),26,46); keel((-22,130,0),26,38); keel((38,8,0),9,15); keel((-34,16,0),10,18)
    def cp(p,x,n): g=wob(p,.11)+.4*wob(p,.33); c=pal(.5+.2*wob(p,.2),IC); m=g>.52; c[m]=hx('#ffffff'); return c,np.where(m,1.,.40)
    ground(M,lambda x,y:51+1.2*np.sin(x*.1)*np.cos(y*.13),cp,(-150,150),(-40,230),4,True); calm(M,.72); roofed(M)
    v=len(M.C)
    for _ in range(24):                                                              # brittle stars in the fresh furrows, where the food is
        y=U_(-36,30); x=-6+.32*y+5*math.sin(y*.04-6)+U_(-13,24); s=U_(.6,1.25); o=V(x,y,float(hf(x,y))+.55); P=solid('#6f5a38','#a08a5c','#cdbd90'); rock(M,o,(.42*s,.42*s,.25*s),P,.5); a0=U_(0,6)
        for i in range(5): a=a0+i*1.257; b=a+U_(-.5,.5); m=o+V(math.cos(a),math.sin(a),.05)*s*.9; tube(M,[(*o,.24*s),(*m,.18*s),(*(m+V(math.cos(b),math.sin(b),0)*s*.9),.05)],P,4,4,cell=.6)
    shoal(M,(24,12,30),70,(9,5,4),'#eef2ea','#8fa6a8',1.3,2.8)
    M.build('m'); beast('seal',(-15,-12,19),-10,10); beast('seal',(4,16,31),-28,-6,0,.75); swim((21,-16,14),165,10); cols=['#d9e6e4','#9db8bd','#5b808a','#2d4f5b']; waterize(cols,120,60); picture('L',cols,(2,-64,15),(1,10,19),29,('#ffffff',6,-.1),('#ffffff',70,2.4),('#132f39',.5),.8,2.3,'#fffdf2',(30,0,18))
def tower(M,x,y,h,r,P,lip=1.):
    """a coral tower: a waist, shelves, a wide head"""
    t=np.array([0,.06,.2,.38,.42,.55,.70,.74,.88,.95,1.]); w=np.array([1.25,1.0,.80,.74,1.02,.78,.86,1.22,1.18,1.0,.2]); ph=np.arange(12)/12*6.283; k=1+U_(-.16,.16,(11,12)); a0=U_(-.1,.1,2)*h*.4; Q=np.stack([x+a0[0]*t[:,None]+r*w[:,None]*k*np.cos(ph),y+a0[1]*t[:,None]+r*w[:,None]*k*np.sin(ph),(t*h)[:,None]*np.ones(12)+U_(-.6,.6,(11,12))],-1); M.grid(Q,np.zeros((11,12,2)),P,close=True,cell=.7); return V(x+a0[0],y+a0[1],h)
def Mm(M):
    """The Eastern Reefs: towers of coral over a blue drop"""
    ST=ramp('#4b5f5c','#758a80','#a3b2a0','#d2d8c0'); hf=lambda x,y:1.4*np.sin(x*.08)*np.cos(y*.09)-34*(1/(1+np.exp(-(y-2-.10*np.abs(x))/3.2)))*(np.abs(x-4)<34+0*y)/(1)
    drop=lambda x,y:1/(1+np.exp(-(y-1)/2.6)); lane=lambda x:np.clip((36-np.abs(x-2))/8,0,1)
    ground(M,lambda x,y:1.3*np.sin(x*.08)*np.cos(y*.09)+.5-40*drop(x,y)*lane(x),pt(ramp('#83795e','#aca07e','#cfc4a0','#ebe2c0'),.25,.12),(-120,120),(-46,190),2.6)
    P=pt(ST,.35,.26); S=[(-34,10,44,9),(-52,30,58,12),(36,14,40,9),(56,34,62,13),(-24,58,34,9),(24,66,50,11),(-4,104,58,14),(-70,70,66,15),(74,84,70,16),(48,-10,16,6),(-46,-14,18,6)]
    tops=[(tower(M,x,y,h,r,P),r,h) for x,y,h,r in S]
    C1=('#9a4a2a','#dc8450','#f6bd8c','#ffe4c4'); Q=[('#4c6f6a','#7ea59a','#b2ccba','#dce6d2'),('#7b7660','#a9a287','#cfc8ab','#ece6cd'),('#5e6a72','#8d9a9c','#b9c2ba','#dfe2d4')]
    sites=[]
    for (o,r,h),(x,y,_,_) in zip(tops,S):
        for k in range(5): a=U_(3.3,6.1); f=[.42,.74][k%2]; c=V(x+math.cos(a)*r*1.05,y+math.sin(a)*r*1.05,h*f+.3); sites.append((c,U_(.30,.44)*r))
        for k in range(3): sites.append((o+V(U_(-.6,.6)*r,U_(-.8,.2)*r,-h*.05),U_(.36,.5)*r))
    for i,(c,s) in enumerate(sites):
        if c[1]>70: continue
        (table if i%3==0 else clump)(M,c,s*(1.2 if i%3==0 else 1),Q[i%3])
    # the arch between two towers
    X=np.linspace(0,1,9); tube(M,[(-30+62*t,14,31+13*math.sin(math.pi*t)+U_(-.8,.8),4.0-1.4*math.sin(math.pi*t)) for t in X],P,24,9,cell=.6)
    for t in np.linspace(.02,.98,17):
        c=V(-30+62*t,14+U_(-1.5,1.5),31+13*math.sin(math.pi*t)+U_(-1.6,.8)); block(M,c,(U_(4,7),U_(6,8.5),U_(5,8)*(1.15-.4*math.sin(math.pi*t))),P,turn(U_(-20,20),U_(-14,14)-math.degrees(math.atan(.66*math.cos(math.pi*t)))),.9,cell=.8)
        if U_(0,1)<.6: block(M,c-V(0,1,U_(3.5,5)),(U_(1.5,3),3,U_(2,5)),P,turn(U_(-20,20)),.7,cell=.8,taper=1.5)
    for t in (.2,.36,.52,.68,.84): o=V(-30+62*t,12.5,31+13*math.sin(math.pi*t)+2.2); clump(M,o,U_(2.0,3.0),Q[int(U_(0,3))])
    for _ in range(20): x=U_(-60,60); y=U_(-34,-6); clump(M,(x,y,.6),U_(1.4,3.4),Q[int(U_(0,3))]) if abs(x-2)>8 else rock(M,(x,y,.8),U_(.8,2,3),P,.6)
    calm(M,.74)
    for x,y,s in ((-30,-16,6),(27,-14,6.6),(-20,-6,4.6)): clump(M,(x,y,.6),s,C1)
    for t in (.3,.62): clump(M,V(-30+62*t,11.5,31+13*math.sin(math.pi*t)+1.8),3.6,C1)
    fan(M,(17,-7,.8),12,C1); fan(M,(-37,0,24),11,C1)
    shoal(M,(4,16,22),80,(14,6,5),'#f3e3a8','#c79a58',1.5,.3); shoal(M,(34,30,56),50,(9,6,3),'#dfeade','#7ea6a4',1.4,3)
    M.build('m'); beast('ray',(-8,2,31),-24,8,24,.9); beast('ray',(17,34,12),-160,-6,-20,.8); swim((9,-10,14),160,-14); cols=['#c6e6da','#78b7b2','#3c7f89','#1a4858']; waterize(cols,130,58); picture('M',cols,(2,-66,17),(1,10,19),29.5,('#ffffff',10,.22),('#ffffff',60,2.2),('#0c313e',.5),.8,2.4,'#fffbe8')
def N(M):
    """The Southern Deep: the desert runs over the edge"""
    RK=ramp('#152320','#2c3d35','#525f4b','#86876a'); SD=ramp('#6a5a34','#9c8a58','#c9b884','#ece0b4')
    ground(M,lambda x,y:1.3*np.sin(x*.07)*np.cos(y*.09)+.4,pt(ramp('#1c2a26','#37463a','#5f684f','#8d8c6a'),.25,.12),(-130,130),(-46,60),2.8)
    edge=lambda x,k:26+k*15+7*math.sin(x*.05+k*1.9)+3*math.sin(x*.17+k); H=[0,21,40,60,78]
    FX=(-40,-12,17,52)
    for k in range(4):                                                               # broken cliff, step over step
        x=-104.
        while x<104:
            w=U_(5,10); y=edge(x,k); d=U_(-2.2,2.2); h=H[k+1]+U_(-2.2,2.2)-H[k]; near=min(abs(x+w/2-f-k*2.5*math.sin(f)) for f in FX); d+=2.4*(near<5)
            block(M,(x+w/2,y+11+d,H[k]+h/2-1),(w*1.04,22,h+2),pt(RK,.35,.24,U_(-.1,.1)),turn(U_(-5,5)),.8,cell=.9,taper=.96); 
            if U_(0,1)<.5: block(M,(x+w/2,y+4+d,H[k]+h*U_(.3,.7)),(w*.9,14,U_(3,6)),pt(RK,.35,.24,U_(-.05,.12)),turn(U_(-9,9)),.9,cell=.9)
            x+=w
    calm(M,.8)
    def fall(x0,k,w):                                                                # sand pours over in thin streams, frays, and ends in dust
        xk=x0+k*2.5*math.sin(x0); y=edge(xk,k)-1.0; z1=H[k+1]+1.0; z0=H[k]+.6; h=z1-z0
        for g in range(3 if w>5 else 2):
            c=xk+(g-1+.35*math.sin(x0+k))*w*.66*(1 if g!=1 else .4); wd=w*(.34 if g==1 else .17)*U_(.85,1.15); far=1. if g==1 else U_(.72,1.); fog=[1.,.86,.66,.5][k]
            STREAMS.append(([(c+.25*math.sin(t*4+g+x0),y+1.5-3.6*min(1,t*7)-1.2*t,z1+.5-(h+.3)*far*t**1.1) for t in np.linspace(0,1,12)],wd,'#84774f','#cfbf8e',.92*fog))
        r=w*1.7; ph=np.arange(14)/14*6.283; t=np.array([0,.35,.7,1.]); hh=np.array([w*.50,w*.34,w*.12,-.6]); ry,yo=(.75,-2.5) if k==0 else (.32,.6); Q=np.stack([xk+r*(1 if k==0 else .8)*t[:,None]*np.cos(ph)*U_(.9,1.1,(4,14)),y+yo+r*ry*t[:,None]*np.sin(ph),z0-.3+hh[:,None]*np.ones(14)],-1); M.grid(Q,np.zeros((4,14,2)),pt(SD,.35,.16,-.02),close=True,cell=.7)
        for _ in range(9 if k==0 else 5): DUST.append((V(xk+U_(-1.2,1.2)*w,y-r*ry-3.4,z0+w*.30+U_(0,.9)*w*(.9 if k==0 else .6)),U_(.7,1.3)*w*(1.15 if k==0 else .8),(.16 if k==0 else .10)))
    DUST=[]
    for f_,w in zip(FX,(5.0,7.5,4.2,6.4)):
        for k in range(4): fall(f_,k,w*(1-.10*k))
    for p_,r_,s_ in DUST: light(p_,'#b9a676',r_*1.25,s_*1.35)
    JR=ramp('#4a2f1a','#87582f','#b98450','#e3bb84')
    def jar(o,s,y_,p_):
        R=turn(y_,p_); t=np.array([0,.08,.3,.55,.75,.86,.93,1.]); r=np.array([.12,.25,.5,.58,.42,.2,.18,.26]); ph=np.arange(10)/10*6.283; Q=np.stack([r[:,None]*np.cos(ph),r[:,None]*np.sin(ph),(t*2-1)[:,None]*np.ones(10)],-1)*s; M.grid(V(*o)+Q@R.T,np.stack(np.meshgrid(t,ph,indexing='ij'),-1),lambda p,x,n:((lambda c:np.where((np.abs(x[:,0]-.55)<.05)[:,None],hx('#2f6f7c'),c))(pal(.5+.2*wob(p,.8)+.2*n[:,2],JR)),np.zeros(len(p))),both=True,close=True,cell=.4)
    for o,s,a,b in (((-15,9,3.5),3.2,20,70),((-5,6,2.6),2.6,-50,95),((14,13,2.6),2.4,120,60),((-24,-4,1.6),2.6,80,88),((25,-6,1.8),2.8,-20,80),((4,-14,1.4),2.0,40,100),((38,2,1.8),2.6,10,75),((-9,24,30),2.4,30,120),((-13,20,14),2.0,80,200)): jar(o,s,a,b)
    lamp(M,(-9.5,14,24),.9,'#ffb347','#fff1c8'); light((-9.5,13,24),'#ffb347',7,.8,2600)                                 # an offering on its way down
    for x,y in ((-15,-8),(7,2),(30,8),(-34,4)): lamp(M,(x,y,1.6),.55,'#ffb347','#fff1c8'); light((x,y,1.9),'#ffb347',4,.6,500)
    M.build('m'); q=beast('viper',(12,-6,22),160,-4,0,.95); swim((-25,-15,15),14,8); cols=['#2c5b55','#173a38','#0b2324','#041113']; waterize(cols,104,62); picture('N',cols,(0,-62,17),(1,12,21),29.5,('#7fc0ac',6,.15),('#ecdca8',80,2.2),('#010606',.6),.95,1.9,'#d6ecd8',(40,0,22))
def O(M):
    """The Cradle: every anchor that was ever cut loose before Siren's End"""
    ground(M,lambda x,y:.9*np.sin(x*.32+.25*y+1.2*np.sin(y*.06))+1.2*np.sin(x*.05)*np.cos(y*.06)+.6,pt(ramp('#5a4a34','#84704f','#ad9872','#d2c19a'),.25,.14),(-120,120),(-46,190),1.9)
    IR=ramp('#241c18','#4a3a2e','#785e46','#a88a66'); BN=ramp('#6f5c40','#a58d66','#d0bc92','#ece0bc')
    def anchor(o,s,yaw,lean,kind=0,roll=0):
        R=turn(yaw,lean,roll); q=lambda x,y,z:V(*o)+R@(V(x,y,z)*s); P=pt([IR,BN,ramp('#23413a','#3c6e60','#6ba48c','#b4d8bf')][kind],.5,.2); tube(M,[(*q(0,0,0),.60*s),(*q(0,0,6),.50*s),(*q(0,0,12),.40*s)],P,8,7,cell=.6)
        for e in (1,-1):
            tube(M,[(*q(0,0,-.1),.66*s),(*q(e*2.0,0,.4),.62*s),(*q(e*3.9,0,1.8),.5*s),(*q(e*5.0,0,4.0),.24*s)],P,9,7,cell=.6); a=[q(e*5.4,0,5.0),q(e*4.6,1.5,2.6),q(e*4.6,-1.5,2.6),q(e*3.6,0,3.0)]; T=[[a[0],a[1],a[3]],[a[0],a[3],a[2]],[a[0],a[2],a[1]],[a[1],a[2],a[3]]]; T=[t[::d] for t in T for d in (1,-1)]; M.add(np.array(T),P,cell=.8)
        tube(M,[(*q(0,-4.6,10.4),.34*s),(*q(0,0,10.6),.52*s),(*q(0,4.6,10.4),.34*s)],pt(WOOD if kind!=1 else BN,.6,.2),6,6,cell=.6); th=np.linspace(0,6.283,11); C=[q(1.1*math.cos(t),0,13.0+1.1*math.sin(t)) for t in th]; [tube(M,[(*C[i],.2*s),(*C[i+1],.2*s)],P,2,5,cell=.8) for i in range(10)]
        for _ in range(8): z=U_(2,11); leaf(M,q(U_(-.4,.4),-.5,z),V(.35,U_(-.2,.2),-1),V(1,.2,0),U_(2,4.5),.5,lf('#3a3c22','#66683a','#a09c62'),bend=.2,cell=.5)
        return q(0,0,14)
    def chain(a,b,sag,s=1.,P=None):
        P=P or pt(IR,.6,.2); a,b=V(*a),V(*b); n=int(np.linalg.norm(b-a)/(1.7*s)*1.06); p=[a+(b-a)*t-V(0,0,4*sag*t*(1-t)) for t in np.linspace(0,1,n+1)]
        for i in range(n):
            d=unit(p[i+1]-p[i]); u=unit(np.cross(d,V(.2,1,.3))); w=np.cross(d,u); u=u if i%2 else w; c=(p[i]+p[i+1])/2; th=np.linspace(0,6.283,9); C=[c+d*1.15*s*math.cos(t)+u*.62*s*math.sin(t) for t in th]; [tube(M,[(*C[j],.19*s),(*C[j+1],.19*s)],P,2,4,cell=1.) for j in range(8)]
    tp=[anchor(*a) for a in (((-24,2,1.4),1.5,20,14,0,0),((31,8,2),1.75,-35,-16,1,0),((4,30,1.5),1.9,10,10,0,0),((-52,26,1),1.7,50,-20,0,0),((58,40,1),2.0,-10,18,0,0),((-30,56,1),2.1,30,-10,1,0),((26,62,1),2.0,60,14,0,0),((-6,90,1),2.4,0,-12,0,0),((-70,74,1),2.3,20,12,0,0),((74,86,1),2.4,-30,-10,0,0),((12,-18,1.2),.8,60,78,0,0),((-9,8,1.2),1.0,-60,70,0,0),((50,-8,1),1.1,30,66,0,0),((-46,-14,1),1.0,140,72,0,0))]
    def loose(a,w,n=4,s_=1.,P=None):                                                 # falls from the ring and lies where it fell, its last link torn
        a=V(*a); d=unit(V(w[0],w[1],0)); g=a+d*3.2; g=V(g[0],g[1],1.5); chain(a,g,1.2,s_,P)
        for i in range(n): b=g+unit(d+V(-d[1],d[0],0)*(.9 if i%2 else -.9))*U_(6,9); b[2]=1.4; chain(g,b,.25,s_,P); g=b
    loose(tp[2],(1,.1),3,1.15); loose(tp[0],(.8,-1),3); loose(tp[3],(-.4,-1),3,1.1); loose(tp[6],(1,-.5),3,1.2); loose(tp[1],(-.5,-1),3); loose(tp[4],(-1,-.4),2,1.2); loose(tp[5],(1,-.4),3,1.2)
    for _ in range(26): x,y=U_(-60,60),U_(-30,70); s=U_(.8,2.4); th=np.arange(14)/14*6.283; rock(M,(x,y,.9),(1.5*s,1.4*s,.7*s),pt(ramp('#4a4438','#6f6754','#989078','#c2b99c'),.5,.2,U_(-.1,.1)),.7)
    G=lf('#45491f','#7d7d3c','#c0b878')
    for _ in range(240): x,y=U_(-64,64),U_(-34,60); leaf(M,(x,y,.6),V(U_(-.2,.5),U_(-.2,.2),1),V(1,.3,0),U_(1.4,3.6),.34,G,bend=.3,cell=.7)
    calm(M,.68)
    k=[anchor((-2,4,2.4),1.55,-8,8,2)]                                              # one of them is bronze gone green: a Titan's
    calm(M,1.); loose(k[0],(-.75,-1),3,1.0,pt(ramp('#23413a','#3c6e60','#6ba48c','#b4d8bf'),.6,.2))
    shoal(M,(24,14,30),46,(10,4,3),'#ecd9a6','#a08a5a',1.5,3)
    M.build('m'); beast('saltdrake',(12,-13,6.0),168,-4,0,.85); swim((-21,-12,22),-10,-12); cols=['#cfc09a','#968a68','#585a48','#2c352f']; waterize(cols,116,60); picture('O',cols,(-2,-64,17),(0,10,15.5),30,('#fff0c8',7,.2),('#f4e6c0',90,2.4),('#141a16',.5),.78,2.7,'#ffedc8')
def P(M):
    """The Fishing Bay: nets, traps and the undersides of boats; nothing hunts here"""
    ground(M,lambda x,y:1.0*np.sin(x*.07)*np.cos(y*.08)+.6,pt(ramp('#55583a','#7f8258','#a9a87e','#cfcaa4'),.25,.12),(-120,120),(-46,190),3.0); B=pt(ramp('#3a3020','#5f4e36','#87714f','#ab9671'),.7,.15); ZT=33
    def pole(x,y,l=0,w=.62): tube(M,[(x,y,-1,w),(x+l*.5,y,ZT/2,w*.9),(x+l,y,ZT+3,w*.8)],B,8,6,cell=.6); [leaf(M,(x+l*z/ZT,y-.5,z),V(U_(-.4,.4)+.3,-.1,-1),V(1,.2,0),U_(1.4,3.4),.6,lf('#3d5426','#6e8a40','#b2c274'),bend=.2,cell=.5) for z in U_(3,ZT,7)]
    def net(a,b,zt,zb,sag,torn=0,g=1.5):
        a,b=V(*a,0),V(*b,0); L_=np.linalg.norm(b-a); n=int(L_/g); m=int((zt-zb)/g); N_=pt(ramp('#6a5e44','#978867','#c2b48e','#e4d9b6'),.5,.1); s=np.cross(unit(b-a),V(0,0,1))
        def p(i,j): t=i/n; u=j/m; return a+(b-a)*t+V(0,0,zt-(zt-zb)*u-2.2*math.sin(math.pi*t)*(1-u*.6))+s*sag*math.sin(math.pi*u)*(.6+.4*math.sin(t*7))
        for i in range(n+1):
            for j in range(m):
                for e in (1,-1):
                    if not 0<=i+e*((j%2)*1.)<=n+1 or U_(0,1)<torn: continue
                    q0=p(min(n,max(0,i+(.5 if j%2 else 0))),j); q1=p(min(n,max(0,i+(.5 if j%2 else 0)+e*.5)),j+1); tube(M,[(*q0,.085),(*q1,.085)],N_,2,3,cell=9)
        for i in range(n*2): tube(M,[(*p(i/2,0),.17),(*p((i+1)/2,0),.17)],N_,2,4,cell=2)
        return [p(i,0) for i in range(1,n,3)]
    FL=[]
    for a,b,s,t in (((-46,20),(-14,14),4,.05),((-14,14),(14,20),5,.04),((14,20),(44,12),4,.10)): FL+=net(a,b,30,5,s,t)
    FL+=net((-60,56),(-8,60),31,4,5,.05,2.4); FL+=net((12,62),(64,54),31,4,5,.05,2.4)
    for x,y,l in ((-46,20,-1),(-14,14,.8),(14,20,-.8),(44,12,1),(-60,56,1),(-8,60,0),(12,62,1),(64,54,-1),(-34,-6,1.4),(30,-10,-1.2),(-70,20,0),(72,24,0),(-30,96,0),(6,100,1),(40,98,0)): pole(x,y,l)
    def trap(o,s,y_,p_=90):                                                           # a wicker eel basket
        R=turn(y_,p_); W_=pt(ramp('#4a3820','#7c6038','#ab8a58','#d6b985'),.8,.2); prof=lambda t:(.9 if t<.55 else .9-1.15*(t-.55))*(.8+.2*min(1,t*5))
        for k in range(12): a=k*.5236; P_=[V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s for t in (0,.25,.5,.75,1)]; tube(M,[(*p,.08*s) for p in P_],W_,6,4,cell=.8)
        for t in np.linspace(0,1,9): C=[V(*o)+R@V(prof(t)*math.cos(a),prof(t)*math.sin(a),t*3.4-1.7)*s for a in np.linspace(0,6.283,13)]; [tube(M,[(*C[i],.075*s),(*C[i+1],.075*s)],W_,2,4,cell=.9) for i in range(12)]
    for o,s,y_ in (((-23,-10,2.8),2.6,25),((-15,-16,2.2),2.0,-60),((23,-14,2.6),2.4,140),((8,2,2.4),2.2,70),((34,0,2.4),2.4,20)): trap(o,s,y_); tube(M,[(*o,.1),(o[0]+2,o[1]+3,18,.1),(o[0]+1,o[1]+5,ZT,.1)],pt(ramp('#6a5e44','#978867','#c2b48e'),.5,.1),8,3,cell=2)
    G=lf('#4a5a26','#7d8f48','#bcc684')
    for _ in range(420): x,y=U_(-64,64),U_(-34,60); leaf(M,(x,y,.6),V(U_(-.2,.5),U_(-.2,.2),1),V(1,.3,0),U_(2,6),.42,G,bend=.3,cell=.7)
    for _ in range(18): rock(M,(U_(-50,50),U_(-30,40),1),U_(.7,2,3)*V(1.3,1,.7),pt(ramp('#565844','#7f8068','#aaa88c','#d0ccb0'),.6,.2),.7)
    calm(M,.72)
    for i,p in enumerate(FL): c=['#e0a040','#5fa58a','#e0a040','#d8d2a8'][i%4]; rock(M,p+V(0,0,.7),(.85,.85,.85),lambda q,x,n,c=c:((lambda k:np.where((n[:,2]>.55)[:,None],k*.5+.5,k))(np.tile(hx(c),(len(q),1))),np.full(len(q),.16)),.4)     # glass floats
    shoal(M,(-26,30,18),110,(9,5,5),'#eef0dc','#94a694',1.5,.2); shoal(M,(6,-2,21),44,(7,3,2.4),'#eef0dc','#94a694',1.4,3.0)
    Sf=ramp('#9fbf9c','#c4d6b4','#e8f0cf','#ffffff'); ground(M,lambda x,y:ZT+1.2+.5*np.sin(x*.2+y*.1),lambda p,x,n:(pal(.5+.28*wob(p,.13)+.14*wob(p,.45),Sf),np.full(len(p),.72)),(-160,160),(-34,230),4,True); roofed(M)
    for o,a in (((22,34,33),20),((-30,64,33.3),-30)): hull(M,turn(a),o,26,8.5,6,ramp('#3a2a20','#6a4a30','#94683f','#c49a66'),6,.3,(),False)
    M.build('m'); swim((14,-12,14),165,-10); cols=['#d8e2c2','#a5bf9f','#6b8f7b','#456a5d']; waterize(cols,118,58); picture('P',cols,(0,-62,14),(0,10,14),30,('#fffbd8',11,.25),('#fffbe0',80,2.2),('#203a30',.5),.85,2.7,'#fff8dc')
def Q(M):
    """The Black Plain: three fifths of the whole sea, 320 studs down"""
    MD=ramp('#141c28','#26313f','#435060','#6d7a84'); tr=lambda x,y:(lambda q:-8*np.clip(1-(q/13)**2,0,1)+4.5*np.exp(-((np.abs(q)-16.5)/3.6)**2)+1.0*np.sin(y*.55)*np.clip(1-(q/13)**2,0,1))(x-8-.55*(y-10)-8*np.sin(y*.03))
    hf=lambda x,y:2.4+1.0*np.sin(x*.06)*np.cos(y*.07)+tr(x,y); ground(M,hf,pt(MD,.25,.22),(-150,150),(-46,230),2.6)
    for _ in range(60): x,y=U_(-70,70),U_(-34,80); rock(M,(x,y,float(hf(x,y))+.2),U_(.4,1.3,3)*V(1.3,1,.7),pt(MD,.6,.2,U_(-.1,.2)),.8)
    calm(M,.85); ST=solid('#6a5a34','#b09a5c','#e8d79a'); PL=lf('#8a6a2c','#d8b45c','#fff0b8')
    def lily(o,h,s):                                                                 # sea lilies: they stand where a leviathan has turned the mud over
        o=V(*o); b=V(U_(.10,.22),U_(-.06,.06),1); a=U_(0,6); P_=[o+V(b[0]*h*t*t*1.4,b[1]*h*t,h*t) for t in np.linspace(0,1,6)]
        tube(M,[(*p,.26*s*(1.1-.4*i/5)) for i,p in enumerate(P_)],lambda p,x,n:((lambda c:np.where((np.abs((p[:,2]*1.1)%1-.5)<.12)[:,None],c*.6,c))(ST(p,x,n)[0]),np.full(len(p),.10)),12,5,cell=.5); c=P_[-1]; rock(M,c,(.7*s,.7*s,.8*s),ST,.5)
        for i in range(10):
            t=a+i*.628; e=V(math.cos(t),math.sin(t),0); k=U_(.9,1.1)*s; Q_=[c+V(0,0,.4*s),c+(e*1.5+V(.2,0,1.5))*k,c+(e*2.35+V(.5,0,3.6))*k,c+(e*2.1+V(.8,0,5.6))*k,c+(e*1.2+V(1.0,0,6.9))*k]
            tube(M,[(*q,.24*s*(1-.2*j)) for j,q in enumerate(Q_)],lambda p,x,n:(pal(.55+.45*x[:,0],ramp('#8a6a2c','#d8b45c','#fff0b8')),np.full(len(p),.16)),8,4,cell=.5)
            if y<30:
                for j in range(9):
                    u=.8+j*.36; m=min(int(u),3); q=Q_[m]+(Q_[m+1]-Q_[m])*(u-m); w_=np.cross(e,V(0,0,1))
                    for z_ in (1,-1): leaf(M,q,unit(w_*z_+V(0,0,.7)+e*.3),e,1.35*s*(1.1-.09*j),.17*s,PL,bend=.1,cell=.6)
    for x,y,h,s in ((-32,-6,17,1.15),(-25,2,23,1.3),(-39,6,20,1.2),(-20,-14,9,.8),(-46,-10,12,.95),(-15,14,20,1.1),(-31,20,27,1.35),(-52,18,24,1.3),(38,-8,15,1.1),(45,2,21,1.2),(33,-18,8,.75),(54,-6,17,1.1),(-8,34,24,1.2),(52,24,22,1.2),(-60,40,28,1.3),(-36,48,28,1.3),(62,44,26,1.3),(-20,64,28,1.3),(-74,70,30,1.4)): lily((x,y,float(hf(x,y))-.4),h,s)
    # whose road this is: no face, only a back that takes a long time to pass
    BK=ramp('#0b131d','#16222f','#24343f','#364a54'); pts=[(-150,150,30,3),(-100,138,42,9),(-55,126,50,14.5),(-10,120,49,18),(34,118,42,19),(74,122,40,16),(112,132,50,12),(150,150,64,9)]; tube(M,pts,pt(BK,.10,.35),60,14,cell=1.2)
    for i in range(15): t=i/14; j=t*(len(pts)-1); k=min(int(j),len(pts)-2); q=V(*pts[k])*(1-j+k)+V(*pts[k+1])*(j-k) if False else np.array(pts[k])*(1-j+k)+np.array(pts[k+1])*(j-k); h=q[3]*.75; b=V(q[0],q[1],q[2]+q[3]*.86); T=np.array([[b-V(h*.9,0,1),b+V(h*.5,0,-1),b+V(-h*.8,0,h)]]); M.add(np.concatenate([T,T[:,::-1]]),pt(BK,.2,.2),cell=.9)
    light((0,104,74),'#3c6480',130,.55,130000); light((-26,-2,24),'#ffe9a8',12,.22,2600); light((42,-2,20),'#ffe9a8',10,.18,1600)
    M.build('m'); beast('kraken',(21,4,25),-172,10,0,.82); swim((0,-13,16),160,8); cols=['#1c3346','#102132','#081320','#030810']; waterize(cols,170,56); picture('Q',cols,(0,-64,17),(2,10,21),29.5,None,('#fff0c0',90,2.0),('#010308',.6),.9,1.5,'#c2dcf0',(30,0,-24))
if __name__=='__main__': go(J=J,K=K,L=L,M=Mm,N=N,O=O,P=P,Q=Q)
