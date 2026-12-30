"""places A to D"""
from places import *
def A(M):
    path=lambda x,y:np.abs(x-3*np.sin(y*.05))<8.5
    def h(x,y): return np.where(path(x,y),.0,.9+1.1*np.sin(x*.13+2)*np.cos(y*.09)+.02*np.maximum(np.abs(x)-10,0))
    G=ramp('#5e5c2a','#8d8a45','#bdb468','#e3da98')
    ground(M,h,pt(G,.22,.10),(-110,110),(-40,190),3.2)
    for y in np.arange(-34,120,2.3):                                                 # cobbles
        for x in np.arange(-8.6,8.7,2.35):
            if y>70 and U_(0,1)<.5: continue
            rock(M,(x+3*math.sin(y*.05)+U_(-.4,.4)+(1.1 if int(y/2.3)%2 else 0),y+U_(-.3,.3),.05),(1.32,1.25,.42),pt(ramp('#5f573c','#8b8260','#b5ab84','#ddd4ac'),.9,.18,U_(-.15,.15)),1.)
    for a in (((-27,20,0),62),((29,14,0),-64),((-28,52,0),75),((29,50,0),-80),((-27,86,0),80),((28,88,0),-75),((3,128,0),0)): house(M,a[0],a[1])
    apple(M,(-17,-4,.6),17); apple(M,(19,32,.6),16); apple(M,(-15,38,.6),14); apple(M,(34,-12,.8),17)
    shoal(M,(6,34,24),42,(9,4,2.4),'#e9b35a','#b06a2a',1.5,2.9); shoal(M,(-22,14,24),20,(5,3,1.6),'#e9b35a','#b06a2a',1.3)
    M.build('m'); beast('cobbleshark',(1,-13,.9),-38); swim((4,-9,13),-160,-14); cols=['#f3e59c','#cdc568','#97a550','#6f8442']; waterize(cols,105,46); picture('A',cols,(8,-56,15),(0,10,8.5),30,('#fff6c4',9,.3),('#fff7cf',90,2.4),('#3c4418',.5),1.0,3.3)
def B(M):
    ground(M,lambda x,y:1.6*np.sin(x*.08)*np.cos(y*.1)+.8,pt(ramp('#38243f','#5a3b58','#83607a','#aa8a98'),.2,.12),(-120,120),(-50,200),3.4)
    Rm=turn(-17,-7,13); W=ramp('#2b1a1c','#553230','#855a42','#b5835c'); q=hull(M,Rm,(8,14,9),78,20,13,W,7,.22,((-.34,-.62,3.4),(.30,-.7,2.6),(-.72,.6,3)))
    GL=['#f0b04a','#7fae5a','#e9dfc0','#4f9b98','#d98a4a','#8c5a92']                 # the cabin with Vessina's coloured window
    block(M,q(22,0,9.5),(17,13,10),pt(W,.5,.2,.05),Rm,.1); block(M,q(22,0,15),(20,16,1.2),pt(WOOD,.5,.2,-.1),Rm,.1)
    for a in range(5):
        for b in range(3): block(M,q(15.6+a*3.15,-6.7,7.2+b*2.6),(2.5,.4,2.1),glowp(GL[(a*2+b)%6],.75),Rm)
    light(q(22,-8,9.5),'#ffc06a',19,.55,2600); mast(M,q,-8,30,4,('#6d5058','#a88c84','#dcc6ae'),.78,-1.5,12)
    for i in range(7): x=-34+i*9.5; y=5.7*(1-(abs(x)/39)**2.6)**.7; a=q(x,-9.4*(1-(abs(x)/39)**2.6)**.75,7+4*(x/39)**2); 
    for (p,s,y,t) in (((-24,-12,2),3.0,20,80),((-14,-16,1.8),2.6,-40,86),((26,-15,2),3.0,65,82),((35,-7,2),2.7,10,88),((14,-21,1.6),2.8,-20,85),((-37,-4,2),2.8,40,86),((-6,-7,2.2),2.6,100,20)): caskat(M,p,s,y,t)
    K=lf('#5a3f5c','#8c6684','#c7a3ac')
    for i in range(16): kelp(M,(-80+i*11+U_(-4,4),38+U_(0,40),0),U_(26,44),K,9)
    shoal(M,(24,6,31),26,(7,3,2),'#f0c890','#a06a6a',1.4,3)
    M.build('m'); beast('kraken',(-15,-3,21),-12,8); swim((9,-12,22),190,-10); cols=['#ecc695','#c0908c','#835a7c','#4a2f57']; waterize(cols,100,56,('#6b3f74',5.2,5.5,.80)); picture('B',cols,(-3,-64,21),(0,8,15),30.5,('#ffe6bd',8,-.25),('#ffe6bd',70,2.2),('#281433',.5),.95,3.0,'#ffe2b8',(40,0,-30))
def clam(M,o,s,yaw,pearl=True):
    O=V(*o); Z=turn(yaw)*s
    for up in (1,0):
        th=np.linspace(0,1,7); ph=np.linspace(-1.25,1.25,15); T,Ph=np.meshgrid(th,ph,indexing='ij'); r=T*(1+.05*np.cos(Ph*16)); X=r*np.sin(Ph); Y=1-r*np.cos(Ph); d=.34*np.sin(np.pi*T**.8*.9)+.05*np.cos(Ph*16)*T; Q=np.stack([X,Y,-d*.7+.36],-1) if not up else np.stack([X,.92-(r*np.cos(Ph))*.38+d*.95,.30+(r*np.cos(Ph))*.92+d*.2],-1)
        M.grid(O+Q@Z.T,np.stack([T,Ph],-1),lambda p,x,n:(np.where((np.abs((x[:,0]*4)%1-.5)<.1)[:,None],hx('#c9a98c'),mixc(hx('#e8c9a8'),hx('#fffaf0'),x[:,0])),np.full(len(p),.45)),both=True,cell=.35,soft=True)
    if pearl: c=O+Z@V(0,.45,.52); lamp(M,c,.24*s,'#fff2dc','#ffffff'); light(c,'#fff2dc',1.5*s,.55)
def fan(M,o,s,C,n=11):
    P=solid(*C); O=V(*o); yaw=turn(U_(-30,30))
    def br(a,d,l,w,k):
        e=a+d*l; tube(M,[(*a,w),(*((a+e)/2),w*.8),(*e,w*.7)],P,4,5,cell=.5)
        if k:
            for q in (-.45,.45) if k<4 else (-.75,-.25,.25,.75): t=math.atan2(d[2],d@yaw[:,0])+q*U_(.7,1.2); br(e,yaw[:,0]*math.cos(t)+V(0,0,1)*math.sin(t),l*.76,w*.72,k-1)
        else: rock(M,e,(w*1.5,)*3,solid(C[-1]),.5)
    br(O,V(0,0,1),s*.27,s*.05,4)
def table(M,o,s,C):
    P=pt(ramp(*C),.6,.25)
    for k in range(3): z=s*.32*k+.3; r=s*(1-.24*k); a=U_(-.2,.2,2)*s; block(M,V(*o)+V(a[0]*.4,a[1]*.4,z-.1*s),(.3*s,.3*s,.4*s),P,cell=1); rock(M,V(*o)+V(a[0],a[1],z+.12*s),(r,r*.85,.13*s),P,.5)
def C(M):
    S=ramp('#a58c60','#d6bd8a','#f0dcae','#fff6da'); row=lambda y:np.exp(-((y%17-8.5)/3.2)**2)
    ground(M,lambda x,y:2.0*row(y)*(y<75)+.6*np.sin(x*.07),pt(S,.25,.12),(-120,120),(-46,190),2.6)
    CO=[('#a4552f','#ee9358','#ffd3a0'),('#a58a22','#efcf55','#fff3b0'),('#a8a08a','#f2ead2','#ffffff'),('#1d7068','#45b89c','#b8f0d0'),('#b06a4a','#eeb090','#ffe6d0')]
    for r,y in enumerate((-25.5,-8.5,8.5,25.5,42.5)):
        for i,x in enumerate(np.arange(-46-r*10+(r%2)*6,47+r*10,11.5)):
            if r==0 and abs(x)>34: continue
            k=(i*2+r)%5
            if (i+r)%2: clam(M,(x,y-1,1.5),2.9 if r else 2.4,U_(-14,14))
            elif (i//2+r)%2: fan(M,(x,y,1.6),U_(7.5,10.5) if r else 6.0,CO[k])
            else: table(M,(x,y,1.6),3.2 if r else 2.4,CO[k])
    W=ramp('#a9cfc0','#d9ddc4','#f6f2dc','#ffffff')                                  # the merfolk's towers
    for x,y,h in ((-58,104,62),(-34,118,86),(-10,110,48),(34,116,72),(58,104,94),(84,118,58)):
        t=np.linspace(0,1,14); ph=np.linspace(0,2*np.pi,12,endpoint=False); r=np.interp(t,[0,.12,.5,.8,.92,1],[9,6.6,5.2,3.8,2.0,.1]); Q=np.stack([x+r[:,None]*np.cos(ph+t[:,None]*2),y+r[:,None]*np.sin(ph+t[:,None]*2),(t*h)[:,None]*np.ones(12)],-1); T,Ph=np.meshgrid(t,np.arange(12)/12,indexing='ij')
        def f(p,q,n,h=h): c=pal(.62+.2*wob(p,.2)+.1*n[:,0],W); m=(np.abs((q[:,1]*6)%1-.5)<.16)&(np.abs((q[:,0]*h/9)%1-.5)<.22)&(q[:,0]<.85)&(q[:,0]>.1); c[m]=hx('#2f8f88'); c[np.abs((q[:,0]*h/9)%1-.02)<.05]=hx('#eebf8a'); return c,np.zeros(len(p))
        M.grid(Q,np.stack([T,Ph],-1),f,close=True,cell=.8)
    shoal(M,(-24,30,33),46,(10,4,2.6),'#ffd36a','#d98a3a',1.5); shoal(M,(30,36,38),32,(8,4,2.2),'#ff9d62','#c25a30',1.5,3.1)
    M.build('m'); beast('ray',(5,-4,14),-28,4,26); swim((-17,-12,13),20,-10); cols=['#dcfbe8','#84e0cb','#40b3aa','#27898c']; waterize(cols,95,50); picture('C',cols,(0,-60,27),(0,14,11),30,('#ffffff',9,.25),('#ffffff',60,2.2),('#0f4c55',.35),.85,2.35,'#fffbe8')
def D(M):
    G=ramp('#33261c','#5c4835','#86694a','#ae9068'); ground(M,lambda x,y:1.4*np.sin(x*.06+1)*np.cos(y*.08)+.7,pt(G,.22,.12),(-120,120),(-46,190),3.0); BP=pt(BONE,.45,.16)
    ky=lambda x:14; kz=lambda x:1.6+.0016*np.maximum(x-10,0)**2*4
    X=np.linspace(-46,46,30); tube(M,[(x,14,kz(x)+.5,2.0-.012*abs(x)) for x in X],lambda p,x,n:((lambda c:np.where((np.abs((p[:,0]/3.2)%1-.5)<.06)[:,None],c*.55,c))(BP(p,x,n)[0]),np.zeros(len(p))),60,9,cell=.5)
    for i in range(11):                                                              # her ribs are ribs
        x=-40+i*7.2; h=23+7*math.sin(i*.33+.3)
        for s in (1,-1):
            br=(s<0 and i in (4,5,8)) or (s>0 and i==2); k=.42 if br else 1.; q=[(x,14+s*1.2,kz(x)+.8),(x-1,14+s*8,kz(x)+h*.18),(x-1.5,14+s*12.2,kz(x)+h*.48),(x-.8,14+s*10.5,kz(x)+h*.80),(x+1.2,14+s*5.5,kz(x)+h)]; n=len(q) if not br else 3; tube(M,[(*q[j],1.15-.17*j) for j in range(n)],BP,14,7,cell=.5)
    for i in range(6):                                                               # black planks still on the bow
        for s in (1,-1):
            if s<0 and i in (1,4): continue
            tube(M,[(14+U_(-3,3),14+s*(9.5+i*.55),5+i*2.7,.55),(26,14+s*(9.6+i*.45),5.6+i*2.8,.6),(39,14+s*(7.5+i*.3),8+i*2.8,.5)],pt(ramp('#17110e','#2f241d','#51402f'),.5,.15),8,4,cell=.5)
    S=Clay2((38,-1,8),(76,29,36),.55); S.loft([(40,14,24,2.4,2,2),(47,14,25.5,4.2,3.6,3),(54,14,25,6.6,7.2,4.4),(60,14,24,7.4,8.2,5.4),(66,14,23,6.4,6.6,5),(71,14,22,3.6,3.6,3.2)],1.2,2.2)
    for s in (1,-1): S.ball((56.5,14+s*7.4,25.6),(3.5,3.4,3.1),.5,cut=True); S.ball((45.5,14+s*2.4,28.3),(1.7,.9,1.2),.4,cut=True)
    T,N_=S.light(1400); 
    def sk(p,x,n): c=BP(p,x,n)[0]; sh=S.shade(p,n) if hasattr(S,'shade') else 0; c=c*(1-.72*sh**1.1)[:,None]; m=(np.hypot(p[:,0]-56.5,p[:,2]-25.6)<2.9)&(np.abs(p[:,1]-14)<6.6); c[m]*=.25; return c,np.zeros(len(p))
    M.add(T,sk,None,N_,cell=.4)
    for s in (1,-1): tube(M,[(41,14+s*1.4,13,1.0),(48,14+s*3.8,13.6,1.3),(58,14+s*6.2,15,1.5),(65,14+s*6.4,19,1.7)],BP,12,7,cell=.5)
    for i in range(9):
        for s in (1,-1): tooth(M,(41.5+i*1.6,14+s*(2.0+i*.42),21.9),(0,0,-1),2.2,.5,paint=BP); tooth(M,(42.5+i*1.6,14+s*(2.2+i*.38),14.3),(0,0,1),1.8,.45,paint=BP)
    for x,y,s in ((-22,-6,3.0),(16,-9,2.8),(-3,20,3.2),(34,4,2.6),(-44,8,2.8)):       # her spilled oil still burns, in the pots it was tried in
        rock(M,(x,y,1.4),(s,s,s*.75),pt(IRON,.6,.2),.5); lamp(M,(x,y,1.2+s*.62),s*.62,'#ff9a3c','#ffe2a0')
        for k in range(7): a=k*.9; leaf(M,(x+math.cos(a)*s*.35,y+math.sin(a)*s*.35,1.2+s*.75),V(math.cos(a)*.18,math.sin(a)*.1,1),V(math.sin(a),-math.cos(a),0),s*U_(.8,1.7),s*.5,lambda u,v,p:(mixc(hx('#ffe9b0'),hx('#ff8a2a'),ss(.2,.9,u)),np.ones(len(u))),cell=.3)
        light((x,y,2.5+s),'#ff9a3c',s*4.4,.75,5200)
    M.build('m'); beast('saltdrake',(3,-9,13),-16,7); swim((-17,-10,22.5),-8,-6); cols=['#cdb48c','#9a7c5a','#64503c','#382a20']; waterize(cols,100,52); picture('D',cols,(8,-74,17),(15,10,14.5),29,('#f1d9a8',5,.15),('#e8d9bb',230,3.4),('#1c120c',.5),1.0,3.2,'#ffe6bd')
if __name__=='__main__': go(A=A,B=B,C=C,D=D)
