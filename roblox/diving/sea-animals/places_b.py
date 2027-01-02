"""places E to H and the open water"""
from places import *
def E(M):
    ground(M,lambda x,y:1.0*np.sin(x*.09)*np.cos(y*.1)+.4,pt(ramp('#1b3a26','#36593a','#587a48','#8ba063'),.25,.12),(-110,110),(-44,140),3.0)
    BR=ramp('#5a4420','#92713a','#bf9a55','#e6c884'); P=pt(BR,.9,.12)
    v0=0
    ARCH=((-21,8.5,15),(0,9.5,18),(21,8.5,15)); Y=16
    def inside(x,z,m=0):
        for cx,w,h in ARCH:
            if abs(x-cx)<w-.0+m and (z<h-w+1 or math.hypot(x-cx,(z-(h-w+1))*1.0)<w+m): return True
        return False
    for r in range(17):                                                              # the wine house's front, brick on brick
        z=.8+r*1.65; 
        for k in range(-18,19):
            x=k*2.05+(1.0 if r%2 else 0); lim=19+3.2*math.sin(x*.21+1)+(6 if abs(x)<11 else 0)
            if abs(x)>36 or z>lim or inside(x,z,.9): continue
            block(M,(x,Y+U_(-.25,.25),z),(1.94,4.5,1.52),pt(BR,.9,.12,U_(-.24,.2)),j=.07,cell=.9)
    for cx,w,h in ARCH:
        n=17
        for k in range(n): a=math.pi*k/(n-1); block(M,(cx-math.cos(a)*(w+.6),Y-.6,h-w+1+math.sin(a)*(w+.6)),(2.6,5.6,1.75),pt(BR,.9,.1,U_(.0,.28)),turn(0,0)@turn(0,180-math.degrees(a)),.06,cell=.9)
        for s in (1,-1):
            for z in np.arange(.9,h-w+1,1.8): block(M,(cx+s*(w+.6),Y-.6,z),(2.6,5.6,1.7),pt(BR,.9,.1,U_(.0,.28)),j=.06,cell=.9)
        block(M,(cx,Y+13,h/2),(2*w+4,.6,h+4),pt(ramp('#0a1c14','#0f2a1c','#16382a'),.4,0)); 
        for r in range(7):                                                           # racks of bottles that still catch the light
            z=1.6+r*2.1
            if z>h-2: break
            block(M,(cx,Y+9,z-.85),(2*w-1,2.2,.3),pt(WOOD,.8,.2))
            for k in range(int((w-1)/.95)*2+1):
                x=cx-(w-1.4)+k*.95
                if not inside(x,z,-1.2) or U_(0,1)<.12: continue
                c=['#3fae62','#9bd04a','#1f8f74','#e0d860','#55b07a'][int(U_(0,5))]; o=V(x,Y+7.6,z); lit=U_(0,1); th=np.linspace(0,2*np.pi,7,endpoint=False); 
                tube(M,[(*(o+V(0,1.6,0)),.40),(*(o+V(0,.3,0)),.40),(*(o+V(0,-.25,0)),.17),(*(o+V(0,-1.0,0)),.16)],glowp(c,.85) if lit>.35 else solid(c),5,6,cell=.6)
                if lit>.86: light(o-V(0,1,0),c,3.4,.5)
        light((cx,Y+4,h*.4),'#b6e85a',2.2*w,.34,6500)
    W=pt(ramp('#3a2413','#6f4726','#a06c38','#d09b58'),.6,.2); block(M,(0,Y-.5,28),(20,6,2.2),W,j=.1); tube(M,[(0,Y-.5,27),(0,Y-.5,44)],lambda p,x,n:((lambda c:np.where((np.abs((p[:,2]*.55+np.arctan2(p[:,1]-Y+.5,p[:,0])/6.283)%1-.5)<.16)[:,None],c*.55,c))(W(p,x,n)[0]),np.zeros(len(p))),14,10,cell=.35) if False else tube(M,[(0,Y-.5,27,1.5),(0,Y-.5,33,1.5),(0,Y-.5,39,1.5)],lambda p,x,n:((lambda c:np.where((np.abs((p[:,2]*.55+np.arctan2(p[:,1]-Y+.5,p[:,0])/6.283)%1-.5)<.16)[:,None],c*.5,c))(W(p,x,n)[0]),np.zeros(len(p))),14,10,cell=.35)
    [block(M,(s*8.6,Y-.5,33.5),(2.1,3.4,11.5),W,j=.1) for s in (1,-1)]; block(M,(0,Y-.5,40.2),(22.5,4.6,2.6),W,j=.12); block(M,(0,Y-.5,32.6),(13,3.6,1.5),W,j=.08); tube(M,[(-6.5,Y-6,36.3,.42),(6.5,Y+5,36.3,.42)],W,4,6,cell=.5); 
    K=[lf('#1b3a18','#4c7a2a','#b9cf62'),lf('#16331d','#3a6a34','#8fb552')]
    for x,y,h in ((-40,2,50),(-33,-10,46),(39,-4,52),(33,4,48),(44,-14,50),(-46,-12,52),(-11,9,40),(12,10,36),(-30,30,54),(30,32,56),(-50,20,56),(52,20,58),(-15,44,60),(18,46,60),(-64,44,60),(66,46,62),(0,60,60),(-40,60,60),(42,62,60)): kelp(M,(x,y,0),h,K[int(U_(0,2))],11,1.25)
    for p,s,y,t in (((26,-6,2),3.0,30,86),((-27,2,2),2.8,-30,88),((31,1,2.6),2.6,80,8)): caskat(M,p,s,y,t)
    for _ in range(26): x,y=U_(-34,34),U_(-24,8); tube(M,[(x,y,.8,.38),(x+1.1,y+.3,.9,.38),(x+1.6,y+.4,.95,.16),(x+2.2,y+.5,1.,.15)],glowp(['#3fae62','#9bd04a','#1f8f74'][int(U_(0,3))],.3),5,6,cell=.6)
    shoal(M,(-16,-2,35),36,(8,4,2),'#d6d25a','#7f8f35',1.4)
    calm(M,.55); M.build('m'); beast('caskbreaker',(-9,-17,4.6),-16,0,0,1.25); swim((16,-12,15),165,-8); cols=['#527c60','#254f40','#0f302b','#061a1a']; waterize(cols,92,60); picture('E',cols,(2,-62,16),(1,10,15.5),30,('#d8f58a',7,.2),('#e6ffb0',70,2.2),('#020d0c',.6),.7,1.7,'#d6f0d0')
def F(M):
    ground(M,lambda x,y:1.6*np.sin(x*.07)*np.cos(y*.08)+.7,pt(ramp('#25203a','#443c5e','#6d6386','#9c91ae'),.25,.12),(-130,130),(-46,200),3.2)
    CU=ramp('#1c4a45','#2f7a69','#54b094','#a8e6c6'); SA=('#3c4a55','#7f8f8c','#cfd8c4')
    calm(M,.6); q=hull(M,turn(-14,5,-12),(6,16,8.5),74,21,17,CU,8,.3,((-.2,-.66,4.0),(.42,-.55,3.4),(-.6,-.5,2.4)),cell=.3)
    v1=len(M.C)
    for (x,h,l) in ((-20,34,3),(2,40,-3),(22,30,4)): mast(M,q,x,h,4,SA,.72,l,10)
    block(M,q(-30,0,13),(12,15,9),pt(ramp('#1b1622','#40364a','#7d7088'),.5,.2),turn(-14,5,-12),.3)
    for i in range(26): a=U_(-32,32); k=(1-(abs(a)/37)**2.6)**.75; block(M,q(a,-10.4*k**1.0*(.80+.2*U_(0,1)),U_(0,8)+4*(a/37)**2),(U_(2,4),.5,U_(1.4,2.4)),pt(ramp('#4a2a18','#a8653a','#e2a676') if U_(0,1)<.45 else CU,.8,.2),turn(-14,5,-12)@turn(-math.degrees(math.atan2(.35*a/37,1))),.2)
    for (o,yw,rl) in (((-58,70,8),24,10),((62,78,8),-150,-8)):
        q2=hull(M,turn(yw,-4,rl),o,64,18,15,CU,7,.3); [mast(M,q2,x,h,4,SA,.7,2,9) for x,h in ((-14,32),(8,36))]
    GP=solid('#a7a052','#efe79a','#ffffff')
    def tree(a,d,l,w,k):
        e=a+d*l; m=(a+e)/2+U_(-.1,.1,3)*l; tube(M,[(*a,w),(*m,w*.8),(*e,w*.6)],lambda p,x,n:(GP(p,x*0+x,n)[0],np.full(len(p),.32)),4,5,cell=.6)
        if k: [tree(e,unit(d+V(U_(-1,1),U_(-1,1),U_(0,.5))*.95),l*.72,w*.62,k-1) for _ in range(2 if k<3 else 3)]
        else: light(e,'#f4f0a6',1.3,.22)
    for x,y,s in ((-30,-10,1.15),(34,-12,1.),(-12,-22,.6),(42,6,1.2),(-46,14,1.3),(20,-24,.55),(8,-14,.7)): tree(V(x,y,.4),V(U_(-.1,.1),0,1),5.4*s,.5*s,3); light((x,y,8*s),'#f4f0a6',7*s,.14,700)
    for _ in range(90): x,y=U_(-60,60),U_(-34,30); rock(M,(x,y,1.0+1.6*math.sin(x*.07)*math.cos(y*.08)),(.8,.8,.18),pt(CU,.9,.3,.2),1.)
    def bolt(a,b,w,k,fade=0):                                                        # a torn flash: thin, jagged, breaking up as it goes down
        L=np.linalg.norm(b-a); n=int(L/1.5)+3; off=np.zeros(3); P_=[]
        for i,t in enumerate(np.linspace(0,1,n)): off=off*.72+U_(-1,1,3)*V(1.15,.4,.55); P_.append(a+(b-a)*t+off*min(1,t*4))
        for i in range(n-1):
            t=i/(n-1)
            if U_(0,1)<max(0,(t+fade-.42))*1.25: continue
            r=w*(1-.75*t)*U_(.55,1.25); tube(M,[(*P_[i],r),(*P_[i+1],r*.7)],glowp('#fffde6'),3,3,cell=9); light(P_[i],'#d9d8f4',2.6+w*8,.20*(1-t*.6))
        if k:
            for _ in range(5 if k>1 else 3): i=int(U_(1,n*.7)); s_=1 if U_(0,1)<.5 else -1; bolt(P_[i],P_[i]+V(s_*U_(5,15),U_(-3,3),-U_(5,15))*(.6+.4*k/2),w*.5,k-1,fade+i/n*.6)
    bolt(V(23,30,54),V(29,28,14),.20,2); light((23,28,54),'#cfd0f6',34,.55,20000); light((25,28,40),'#cfd0f6',22,.25)
    calm(M,.6,v1); M.build('m'); beast('thresher',(-4,-10,24),-12,4); swim((22,-14,15),170,8); cols=['#5d6484','#393f5f','#1f243e','#0d1023']; waterize(cols,98,62); picture('F',cols,(0,-64,17),(0,10,18),30,('#c8c6ec',6,-.2),('#f7f3c0',70,2.2),('#05060f',.6),.85,1.95,'#d6dcff',(34,0,-20))
def G(M):
    IC=ramp('#7fb4b8','#b5dad6','#e2f5ee','#ffffff'); ground(M,lambda x,y:1.3*np.sin(x*.08)*np.cos(y*.07)+.5,pt(IC,.2,.12,.12),(-120,120),(-46,200),3.2)
    ceil=lambda x,y:47-6*np.abs(np.sin(x*.055+1.2))**3*(1+.4*np.sin(y*.06))-3*np.cos(y*.05+x*.02)+16*np.exp(-(((x-24)/9)**2+((y-12)/10)**2))
    hole=(24,12)
    def cp(p,x,n): c=pal(.62+.2*wob(p,.15)-.25*n[:,2],IC); g=np.full(len(p),.42); m=np.hypot((p[:,0]-24)/9,(p[:,1]-12)/10); c=mixc(hx('#ffffff'),c,ss(.55,1.0,m)); g=np.maximum(g,1-ss(.55,1.,m)); return c,g
    ground(M,ceil,cp,(-120,120),(-40,190),3.6,True)
    def berg(c,r,h,up=1):
        n=7; ph=np.arange(n)/n*6.28+U_(-.2,.2,n); a=[V(c[0]+r*math.cos(t)*U_(.8,1.2),c[1]+r*math.sin(t)*.8,c[2]) for t in ph]; m=[V(c[0]+r*.55*math.cos(t+.3),c[1]+r*.45*math.sin(t+.3),c[2]+up*h*U_(.45,.7)) for t in ph]; tip=V(c[0]+U_(-.2,.2)*r,c[1],c[2]+up*h); T=[]
        for i in range(n): j=(i+1)%n; T+=[[a[i],a[j],m[i]],[a[j],m[j],m[i]],[m[i],m[j],tip]]
        M.add(np.array(T)[:,::up],pt(IC,.3,.2,.10),cell=.9)
    for c,r,h in (((-46,40,0),17,30),((52,46,0),19,34),((0,96,0),26,38),((-78,80,0),24,40)): berg(c,r,h)
    for c,r,h in (((-46,22,46),15,19),((48,20,46),12,17),((-6,52,46),15,18),((-70,60,46),20,24),((70,60,46),22,26)): berg(c,r,h,-1)
    roofed(M)
    # the longship hangs upside down in the ice, shields still on her rail
    Rm=turn(8,3,176); q=hull(M,Rm,(-16,22,39.5),50,9.5,7.5,ramp('#4a3a30','#7a604a','#a88a68','#d0b890'),6,.55,(),True); SH=['#c08a3c','#4f8086','#a85c38','#e8dcc0']
    for i in range(11):
        x=-17+i*3.4
        for s in (1,-1): c=q(x,s*4.75*(1-(abs(x)/25)**2.6)**.75+s*.2,4.4+3.2*(abs(x)/25)**2.2); th=np.arange(12)/12*6.283; n=Rm@V(0,s,0); a,b=Rm@V(1,0,0),Rm@V(0,0,1); T=np.array([[c+n*.3,c+(a*math.cos(u)+b*math.sin(u))*1.35,c+(a*math.cos(v)+b*math.sin(v))*1.35] for u,v in zip(th,np.roll(th,-1))]); k=hx(SH[i%3]); M.add(T,lambda p,x_,n_,c=c,k=k,a=a,b=b:((lambda u,r:np.where((r<.32)[:,None],hx('#6b6a60'),np.where((r>1.2)[:,None],hx('#4a4238'),np.where((np.sin(u*4)>0)[:,None],k,hx(SH[3])))))(np.arctan2((p-c)@a,(p-c)@b),np.linalg.norm(p-c,axis=1)),np.zeros(len(p))),cell=.3); M.add(T[:,::-1],pt(WOOD,.5,.1),cell=.6)
    for s in (1,-1): e=[q(s*25.5,0,9.0),q(s*28,0,12),q(s*28.6,0,15),q(s*26.6,0,16.6),q(s*25.2,0,15.4)]; tube(M,[(*b,r) for b,r in zip(e,(.75,.7,.6,.5,.25))],pt(ramp('#4a3a30','#7a604a','#a88a68'),.6,.2),14,6,cell=.5)
    BZ=ramp('#4a2c14','#8a5a28','#c08a3c','#efc878'); bx,by=3.5,2; zt=14
    for i in range(24): z=zt+9.4+i*1.15; R=turn(90*(i%2)); th=np.linspace(0,2*np.pi,9)[:-1]; Pp=[V(bx,by,z)+R@V(.42*math.cos(t),0,.78*math.sin(t)) for t in th]; [tube(M,[(*Pp[k],.15),(*Pp[(k+1)%8],.15)],pt(BZ,.8,.2,-.2),2,4,cell=.6) for k in range(8)]
    t=np.array([0,.04,.3,.6,.85,1.]); r=np.array([4.9,4.7,3.9,3.4,2.9,.6]); ph=np.arange(14)/14*2*np.pi; Qb=np.stack([bx+r[:,None]*np.cos(ph),by+r[:,None]*np.sin(ph),(zt+t*9)[:,None]*np.ones(14)],-1); Tt,Ph=np.meshgrid(t,ph,indexing='ij')
    def bp(p,x,n): c=pal(.5+.16*wob(p,.5)+.18*n[:,2]+.12*n[:,0],BZ); u=(p[:,2]-zt)/9; m=(np.abs(u-.16)<.018)|(np.abs(u-.78)<.02); c[m]=BZ[0]; k=np.arctan2(p[:,1]-by,p[:,0]-bx); m=(np.abs(u-.47)<.13)&(np.abs(((k*4/np.pi)%1)-.5)<np.clip(.42-np.abs(u-.47)*3,0,1)); c[m]=hx('#5fa596'); return c,np.zeros(len(p))
    M.grid(Qb,np.stack([Tt,Ph],-1),bp,both=True,close=True,cell=.3)
    for x,y,a in ((-26,-10,20),(-14,-16,-15),(15,-16,30),(30,-8,-25),(-36,4,10),(6,-22,0)):   # shields and horns on the snow-white floor
        th=np.arange(14)/14*6.283; c=V(x,y,.75); R=turn(a,U_(-20,20),U_(18,38)); k=hx(SH[int(U_(0,3))]); T=np.array([[c+R@V(0,0,.5),c+R@V(math.cos(u),math.sin(u),0)*2.6,c+R@V(math.cos(v),math.sin(v),0)*2.6] for u,v in zip(th,np.roll(th,-1))]); M.add(T,lambda p,x_,n_,c=c,k=k,R=R:((lambda q:(lambda u,r:np.where((r<.6)[:,None],pal(.6+.4*n_[:,2],BZ),np.where((r>2.35)[:,None],hx('#5a4a38'),np.where((np.sin(u*4)>0)[:,None],k,hx(SH[3])))))(np.arctan2(q[:,1],q[:,0]),np.hypot(q[:,0],q[:,1])))((p-c)@R),np.zeros(len(p))),cell=.25)
    for x,y in ((-20,-4),(23,-3),(38,2)): tube(M,[(x,y,0,.9),(x+.6,y,4,.75),(x+2.6,y,7.5,.55),(x+6,y,9.4,.75),(x+7.6,y,9.6,1.5)],pt(BZ,.6,.2),14,8,cell=.4)
    K=lf('#8a6428','#c89a48','#f0d590'); [kelp(M,(U_(-46,46),U_(-14,26),0),U_(6,13),K,9,.7,1.4) for _ in range(18)]
    calm(M,.62); light((24,6,52),'#fff4dc',30,.65,26000)
    M.build('m'); beast('seal',(-17,-14,17),-8,-4); beast('seal',(27,4,31),200,26,0,.92); swim((15,-14,19),150,24); cols=['#e9f2f0','#b9d2d1','#7ba3a8','#456f7b']; waterize(cols,118,60); picture('G',cols,(0,-64,17),(0,10,22),28,('#ffffff',5,-.1),('#ffffff',60,2.4),('#1c4450',.5),.85,2.2,'#fffdf2',(30,0,18))
def H(M):
    ground(M,lambda x,y:1.5*np.sin(x*.06)*np.cos(y*.09)+.5,pt(ramp('#0f1d1a','#24372e','#4a5a40','#7d7c50'),.25,.12),(-120,120),(-46,160),3.0)
    OC=ramp('#4a3618','#7d6230','#b08f4c','#dcc07c'); Y=34
    for r in range(6):                                                               # the pyramid of the jungle people, step on step
        s=31-r*4.6; z=r*5.4; n=int(s*2/4.2)
        for f in range(3):
            for i in range(n):
                if U_(0,1)<.07+.05*(r>2): continue
                w=2*s/n; x=-s+(i+.5)*w
                if abs(x)<4.6: continue
                c=[(x,Y-s+1.2,z),(-s+1.2,Y+x,z),(s-1.2,Y+x,z)][f]; R=np.eye(3) if f==0 else turn(90); block(M,V(*c)+V(0,0,2.0),(w*.97,2.6,3.9),pt(OC,.6,.12,U_(-.14,.14)),R,.10,cell=.8); block(M,V(*c)+V(0,0,4.65),(w*.98,3.3,1.3),pt(OC,.6,.12,U_(0,.2)),R,.10,cell=.8)
                if f==0 and i%2: block(M,(x,Y-s-.12,z+2.0),(1.5,.3,1.9),glowp('#e8a040',.75) if U_(0,1)<.30 else pt(ramp('#0a0d0a','#15160f'),.5,0)); 
        block(M,(0,Y,z+2.7),(2*s-3,2*s-3,5.3),pt(OC,.4,.1,-.1),cell=1.2)
    for k in range(26): z=k*1.27; y=Y-31-1.5+k*.95+2.0; block(M,(0,y+2,z),(8.4,5,1.5),pt(OC,.7,.2,U_(-.1,.14)),j=.08,cell=.8); [block(M,(s*4.9,y+2,z+.9),(1.3,5,2.2),pt(OC,.7,.15,-.12),cell=.9) for s in (1,-1)]
    for _ in range(46): r=int(U_(0,5)); s=31-r*4.6; x=U_(-s,s); rock(M,(x,Y-s-U_(-.5,1.4),r*5.4+U_(.0,.3)),(U_(.8,2.3),U_(.8,1.8),U_(.5,1.3)),pt(OC,.6,.2,U_(-.2,.1)),.6)
    for x,r,w in ((-19,0,9),(14,1,8),(-9,2,6),(20,0,7),(3,0,6),(8,3,4)): s=31-r*4.6; rock(M,(x,Y-s+1.5,r*5.4+.6),(w,4.2,1.9),pt(ramp('#24372e','#4a5a40','#7d7c50','#9c9868'),.3,.15),.6)
    for _ in range(30): r=int(U_(0,5)); s=31-r*4.6; leaf(M,(U_(-s,s),Y-s-.6,r*5.4+5),V(U_(-.2,.2),-.15,-1),V(1,0,0),U_(2,5),.9,lf('#1c2c26','#34493f','#6f8068'),cell=.5)
    zt=32.4; [block(M,(x,Y+y_,zt+3.6),(2.2,2.2,7.4),pt(OC,.6,.12),j=.1) for x in (-5,5) for y_ in (-5,5)]; block(M,(0,Y+2,zt+3.6),(9,8,7.2),pt(OC,.6,.1,-.25)); block(M,(0,Y,zt+8.1),(15,14,1.8),pt(OC,.6,.2),j=.15); block(M,(0,Y,zt+10.3),(12.5,11.5,2.9),pt(OC,.6,.2),j=.15,taper=.62)
    block(M,(0,Y-2.4,zt+3.4),(3.4,.6,5.2),glowp('#7fe8c0',1.)); light((0,Y-3,zt+3.5),'#5fe0b0',17,.8,9000)
    ST=pt(ramp('#16211e','#2b3b35','#4b5d50','#75826a'),.5,.15); LF=lf('#1c2c26','#34493f','#6f8068')
    for x,y,h in ((-44,18,46),(44,20,50),(-58,42,56),(60,46,54),(-36,64,60),(38,66,58),(-74,24,50),(76,26,52),(-52,2,38),(54,0,40)):   # trees turned to stone
        lean=U_(-4,4); tube(M,[(x,y,0,2.4),(x+lean*.3,y,h*.4,1.6),(x+lean,y,h,1.0)],lambda p,q,n:((lambda c:np.where((np.abs((p[:,2]/3.1)%1-.5)<.07)[:,None],c*.5,c))(ST(p,q,n)[0]),np.zeros(len(p))),12,8,cell=.6)
        for k in range(9): a=k*.7+x; leaf(M,V(x+lean,y,h),V(math.cos(a),math.sin(a),.35),V(-math.sin(a),math.cos(a),0),h*.28,3.2,LF,bend=-.55,shape=(.5,1,.9,.7,.4,0),cell=.7)
        for k in range(5): a=k*1.26; tube(M,[(x,y,2.5,1.1),(x+math.cos(a)*3,y+math.sin(a)*3,1.2,.8),(x+math.cos(a)*6,y+math.sin(a)*6,-.3,.3)],ST,5,5,cell=.7)
    n=0
    while n<62:                                                                      # every light was given to the sea by someone
        x,y=U_(-46,46),U_(-32,3)
        if abs(x)<4 and y>-8: continue
        z=1.5*math.sin(x*.06)*math.cos(y*.09)+.7; s=U_(.7,1.3); t=np.array([0,.5,1]); ph=np.arange(8)/8*6.283; rr=np.array([.45,.95,1.15])*s; Q=np.stack([x+rr[:,None]*np.cos(ph),y+rr[:,None]*np.sin(ph),(z+t*.75*s)[:,None]*np.ones(8)],-1); M.grid(Q,np.zeros((3,8,2)),pt(OC,.9,.2),both=True,close=True,cell=.5); c=['#ffb347','#ffb347','#ffd07a','#6fe0b4'][int(U_(0,4))]; lamp(M,(x,y,z+.75*s),.5*s,c,'#fff1c8'); light((x,y,z+1.0*s),c,3.6*s,.62,260 if n%3==0 else 0); n+=1
    calm(M,.72); M.build('m'); q=beast('viper',(1,-11,17),-14,-2); light(q((14.8,.3,-5.8)),'#ffc25a',7,.8,2600); light(q((6.4,-.2,8.6)),'#ffc25a',4,.6,700); swim((-22,-16,9.5),12,-4); cols=['#153c3a','#0c2828','#061817','#030c0c']; waterize(cols,96,62); picture('H',cols,(0,-64,17),(0,10,18.5),30,('#4fa08e',5,.15),('#ffe7a0',60,2.2),('#010404',.6),.95,1.25,'#bfe8d8',(36,0,22))
def I(M):
    Sf=ramp('#7fb7ae','#aed8c4','#e0f3d8','#ffffff')
    def cp(p,x,n): return pal(.55+.28*wob(p,.10)+.12*wob(p,.4),Sf),np.full(len(p),.75)
    ground(M,lambda x,y:52+1.6*np.sin(x*.09+y*.05)+1.2*np.cos(y*.11),cp,(-160,160),(-50,260),4,True); roofed(M); ground(M,lambda x,y:-46+9*np.sin(x*.03)*np.cos(y*.04),pt(ramp('#24434c','#3c6a72','#6f9ea0'),.1,.12),(-200,200),(-40,300),7)
    hull(M,turn(24),(24,52,50.5),34,11,9,ramp('#3a2a20','#6a4a30','#94683f','#c49a66'),6,.3,(),False); shoal(M,(-34,10,22),60,(10,5,4),'#e8dca0','#8aa08a',1.5,.2)
    M.build('m'); beast('whale',(-2,2,16),-20,3,-8); beast('whale',(38,62,28),-24,4,0,.95); beast('whale',(-66,96,24),-18,2,0,1.); beast('whale',(-25,-3,3),-16,6,0,.42); swim((25,-20,8),165,14); cols=['#d8ecca','#93bfa6','#4f8a84','#27555c']; waterize(cols,130,56); picture('I',cols,(4,-72,8),(0,10,14),30,('#fbffe0',12,.25),('#ffffff',60,2.2),('#0f3238',.4),1.1,3.2,'#fbffe6',(30,0,20))
if __name__=='__main__': go(E=E,F=F,G=G,H=H,I=I)
