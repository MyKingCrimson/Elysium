"""One form of the goddess, built directly on the owner's official drawing of her (art by a friend of the owner).
Every outline below is traced in the drawing's own pixels (1078 wide, 2000 tall); her colours are sampled from the painting itself.
The body is one skin from muzzle to tail, so she stands in the drawing's pose when nothing moves her. Only ever seen far off."""
from kit import *
from PIL import Image
from scipy.ndimage import distance_transform_edt as edt, gaussian_filter as gauss, map_coordinates as mapc
U=.36; ART='/mnt/project-files/leviathans/reference/sea-goddess-official-art.png'
def W3(P,x=0.): P=np.asarray(P,float); return np.stack([np.broadcast_to(x,P.shape[:-1]),(2000-P[...,1])*U,(533-P[...,0])*U],-1)         # drawing -> studs, left is forward
def px(p): return 533-p[...,2]/U,2000-p[...,1]/U
Hd=lambda *P:[(x*.5986+60,y*.5986+40,*r) for x,y,*r in P]                                                                     # points read off the enlarged crops
To=lambda *P:[(x*.6669+200,y*.6669+320,*r) for x,y,*r in P]
Lo=lambda *P:[(x*.64,y*.64+1040,*r) for x,y,*r in P]
# ---- the painting ----------------------------------------------------------------------------------------------------------------
im=Image.open(ART).convert('RGB').resize((1078,2000),Image.LANCZOS); A=(np.clip(np.asarray(im,np.float32)/255/.13,0,1)**.55)**2.2
# front (left, lower) and back (right, upper) edge of the body, from the muzzle down
E_=[(p[0][:2],p[1][:2]) for p in [Hd((378,516),(376,476)),Hd((388,528),(387,455)),Hd((415,547),(412,428)),Hd((455,549),(442,398)),Hd((495,512),(480,362)),Hd((545,494),(530,312)),Hd((592,472),(590,282)),Hd((640,462),(650,267)),Hd((672,441),(705,240)),Hd((703,447),(775,215)),Hd((722,478),(850,285)),Hd((722,512),(905,385)),Hd((690,542),(940,465)),Hd((650,572),(978,530))]]
E_+=[((405,425),(664,400)),((378,480),(652,452)),((368,540),(612,505)),((390,590),(604,552)),((418,640),(618,606)),((437,692),(655,655)),((452,755),(700,718)),((482,832),(738,792)),((502,920),(780,872)),((530,1005),(806,965)),((541,1100),(822,1062)),((540,1200),(828,1170)),((525,1290),(827,1280)),((495,1352),(816,1385)),((432,1400),(797,1480)),((365,1440),(768,1560)),((300,1492),(722,1635)),((262,1545),(668,1705))]
E_+=[((262,1640),(616,1782)),((232,1760),(640,1860)),((222,1860),(800,1905)),((262,1960),(900,1990)),((300,2060),(900,2090))]; E_=np.array(E_,float); F,Bk=E_[:,0],E_[:,1]
Wd=np.array([8,12,17,23,29,36,42,45,46,47,49,54,70,88,106,112,106,88,66,52,54,66,84,100,112,120,124,125,126,126,120,104,84,70,66,66,60],float)*1.0      # half thickness towards the viewer
m0=len(E_); arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff((F+Bk)/2,axis=0),axis=1))]
NR=300; sN=np.linspace(0,arc[-1],NR); from scipy.interpolate import PchipInterpolator as PI
fF,fB,fW=PI(arc,F)(sN),PI(arc,Bk)(sN),PI(arc,Wd)(sN)
from PIL import ImageDraw
def poly(P): q=Image.new('L',(1078,2000)); ImageDraw.Draw(q).polygon([tuple(p) for p in P],fill=1); return np.asarray(q)>0
def stroke(rows,g=5):
    q=Image.new('L',(1078,2000)); d=ImageDraw.Draw(q); c=curve(rows,60)
    for x,y,r in c: r+=g; d.ellipse([x-r,y-r,x+r,y+r],fill=1)
    return np.asarray(q)>0
TK=.6669
# ---- limbs: x, y, half width in the drawing ---------------------------------------------------------------------------------------
hipL=[(x*TK+200,y*TK+320,r*TK*.92) for x,y,r in [(531,520,13),(528,570,31),(556,650,30),(590,760,20),(618,880,22),(668,1035,23),(716,1150,20),(780,1260,16),(870,1335,11),(978,1366,1)]]
longL=[(x*TK+200,y*TK+320,r*TK*.92) for x,y,r in [(560,345,26),(640,410,44),(730,445,38),(820,482,35),(893,512,40),(938,585,27),(1010,700,17),(1090,832,14),(1160,960,13),(1222,1090,10),(1256,1220,8),(1264,1335,1)]]
upL=[(x*TK+200,y*TK+320,r*TK*.92) for x,y,r in [(610,130,44),(690,118,42),(765,113,33),(850,118,24),(935,122,22),(1000,150,20),(1070,197,15),(1120,238,10),(1143,262,2)]]
armN=[(x*TK+200,y*TK+320,r*TK*.92) for x,y,r in [(404,628,22),(388,690,36),(330,790,36),(255,890,28),(180,995,26),(152,1065,28),(163,1130,26),(152,1195,15),(135,1285,15)]]
armF=[(x*TK+200,y*TK+320,r*TK*.92) for x,y,r in [(385,668,24),(345,686,20),(295,684,19),(248,668,24),(212,640,20),(175,622,17),(128,598,13)]]
inside=poly(np.r_[fF,fB[::-1]]); hide=stroke(hipL)|(stroke(armN[1:4],3)&(np.arange(2000)[:,None]>735)); ei=edt(inside); yy=np.arange(2000)[:,None]; body=inside&~hide&(ei>4)&~((A.mean(2)>.28)&(ei<26)&(yy<640))
i=edt(~body,return_indices=True,return_distances=False); BODY=A[i[0],i[1]]; bl=np.stack([gauss(BODY[...,k],5) for k in range(3)],-1); BODY=np.where((hide&inside)[...,None],bl,BODY)
LUM=BODY@V(.3,.6,.1); REL=np.clip(gauss(LUM,3)-gauss(LUM,26),-.22,.30)                                                           # light strokes stand proud, dark ones lie deep
def tex(M,x,y,o=1): return np.stack([mapc(M[...,k],[np.clip(y,0,1999),np.clip(x,0,1077)],order=o) for k in range(M.shape[2])],-1)
# ---- body: one loft --------------------------------------------------------------------------------------------------------------------
B=Body(cell=1.35); BLACK=V(.010,.013,.011); GREEN=hx('#1d2b20'); PALE=hx('#9fb6bb'); BONE=hx('#b3ad96')
NK=34; kn=np.round(np.linspace(0,NR-1,NK)).astype(int); B.chain('spine',W3((fF+fB)/2)[kn],np.minimum(np.linalg.norm(fB-fF,axis=1)/2,fW)[kn]*U*.9); KC=((fF+fB)/2)[kn]; sp=lambda y:int(np.argmin(np.abs(KC[:,1]-y)+(sN[kn]<arc[12])*999)); at_=lambda x,y:int(np.argmin(np.hypot(KC[:,0]-x,KC[:,1]-y)))
S=72; a=np.linspace(0,2*np.pi,S,endpoint=False); C_=(fF+fB)/2; H=(fB-fF)/2; ca,sa=np.cos(a),np.sin(a)
def smooth_path(P,n=120): return curve(np.asarray(P,float),n)[:,:2]
def near(P,x,y,w): d=np.min(np.hypot(x[...,None]-P[:,0],y[...,None]-P[:,1]),-1); return np.exp(-(d/w)**2)
band1=smooth_path([(500,860),(540,1000),(562,1120),(562,1230),(535,1320),(460,1390),(370,1450),(320,1490)]); band2=smooth_path([(700,700),(740,800),(765,930),(775,1040),(740,1085),(668,1120),(645,1200),(645,1300),(610,1390),(540,1450),(470,1520),(400,1570)]); flank=smooth_path([(790,1060),(745,1230),(740,1330),(700,1430)]); hollow=smooth_path([(640,760),(680,880),(700,980)]); ch=smooth_path([(480,470),(478,560),(500,680)])
# the shoulder of the long smooth limb: strands of muscle in the skin itself, wide on the ribs, running together into the limb
MUS=[smooth_path([(x,y),((x*1.1+hx_2)/2.1+(x-560)*.10,(y+712)/2-6),(hx_2,752+k*2)],40) for k,(x,y,hx_2) in enumerate(((482,640,571),(496,598,573),(522,566,576),(554,550,579),(588,554,583),(620,580,587),(640,626,590)))]
def strands(x,y):
    d=np.stack([np.min(np.hypot(x[...,None]-m[:,0],y[...,None]-m[:,1]),-1) for m in MUS]); t=np.clip((np.hypot(x-580,(y-752)*.92))/190.,0,1); w=4.5+9*t; return np.exp(-(d.min(0)/w)**2)*sm(1.,.72,t)*(y<770),t,np.exp(-(d.min(0)/(9.+9*t))**4)
SW=smooth_path([(413,291),(447,277),(473,257),(503,257),(537,276),(555,303),(557,340),(549,380),(541,420),(531,455),(524,492),(520,530),(524,572)],160)
BARB=[smooth_path([SW[i],SW[i]+V(-9,9),SW[i]+V(-22,14)],14) for i in range(74,150,9)]
def sweep(x,y,g=1.): t=np.argmin(np.hypot(x[...,None]-SW[:,0],y[...,None]-SW[:,1]),-1)/159.; w=(3.+4.2*np.sin(np.pi*np.clip(t*1.02,0,1))**.7)*g; return np.exp(-(np.min(np.hypot(x[...,None]-SW[:,0],y[...,None]-SW[:,1]),-1)/w)**4)
prof=np.sign(sa)*np.abs(sa)**.82; Q2=C_[:,None]-H[:,None]*ca[None,:,None]; X=fW[:,None]*prof[None]; ed=np.abs(sa)[None]**.7
QX,QY=Q2[...,0],Q2[...,1]; dx=26*near(band1,QX,QY,30)+30*near(band2,QX,QY,30)-36*near(flank,QX,QY,52)-26*near(hollow,QX,QY,46)-18*near(ch,QX,QY,30)+34*np.exp(-(np.hypot((QX-580)/40,(QY-728)/70))**2)+22*strands(QX,QY)[0]+70*mapc(REL,[np.clip(QY,0,1999),np.clip(QX,0,1077)],order=1)
dx=dx+9*np.where(QY<620,sweep(QX,QY,1.2),0)
nz=noise(np.stack([QX,QY,X],-1),.03,3,4)*5; low=sm(1560,1700,QY); dx=dx*(1-.8*low); X=X+np.sign(sa)[None]*(dx+nz)*ed; P=W3(Q2); P[...,0]=X*U
v=np.linspace(0,1,NR); UV=np.stack(np.meshgrid(v,a/(2*np.pi),indexing='ij'),-1)
SOFT=np.stack([gauss(BODY[...,k],(26,9)) for k in range(3)],-1)
def paint(p,x,n):
    X_,Y=px(p); u=x[:,0]*(NR-1); an=(x[:,1]%1)*2*np.pi; cx=np.interp(u,np.arange(NR),C_[:,0]); cy=np.interp(u,np.arange(NR),C_[:,1]); c=tex(BODY,X_,Y); g=c@V(.3,.6,.1); c=lerp(c,g[:,None]*V(.88,1.05,.98),sm(.07,.02,g)[:,None])
    e=1-sm(.22,.62,np.abs(np.sin(an))+noise(p,.06,2,5)*.10); s_=tex(SOFT,X_+(cx-X_)*.13,Y+(cy-Y)*.13); L=np.interp(u,np.arange(NR),sN); front=(np.cos(an)>0); sc=(L/31+.35*np.abs(np.sin(an))+noise(p,.02,2,7)*.5)%1; dark=sm(300,420,Y); s_=s_*(1-(.10+.45*sm(.55,.97,sc)*sm(1.,.985,sc))*dark*np.where(front,1,.7))[:,None]*np.where(front,.70,.85)[:,None]*(.9+.25*noise(p,.09,3,2))[:,None]; c=lerp(c,s_,e[:,None])
    m=(np.abs(np.sin(an))>.25)&(Y<620); q=np.zeros(len(p))
    if m.any(): q[m]=np.maximum(sweep(X_[m],Y[m]),.75*np.max([near(b,X_[m],Y[m],2.6) for b in BARB],0)); c=lerp(c,s_*.55,(sm(.12,.3,c.mean(1))*(np.min(np.hypot(X_[:,None]-SW[::4,0],Y[:,None]-SW[::4,1]),1)<34)*(1-q)*(Y<575))[:,None]); c=lerp(c,hx('#9aa9a4')*(.75+.35*noise(p,.25,2,31))[:,None],(q*.92)[:,None])
    m=(np.abs(np.sin(an))>.3)&(Y>540)&(Y<775)&(np.abs(X_-556)<120)
    if m.any(): g_,t_,e_=strands(X_[m],Y[m]); k_=(sm(.70,.12,t_)*.95+sm(.98,.7,t_)*.55*sm(.6,.2,g_)).clip(0,.96)*e_*sm(790,748,Y[m]); f_=np.sin(np.arctan2(X_[m]-580,752-Y[m])*34+noise(p[m],.1,2,4)*2); c[m]=lerp(c[m]*(1+e_*sm(1.,.8,t_)*(-.35+.6*g_))[:,None],lerp(BLACK,GREEN*.9,(g_*.85*(.7+.3*f_)).clip(0,1)[:,None]),k_[:,None])
    sp_=noise(p,.35,2,3); c=c*(1-.35*sm(.1,.5,sp_)*sm(.35,.1,c.mean(1)))[:,None]+.004; return c*(.86+.20*noise(p,.11,3,8))[:,None],0.
B.grid(P,UV,paint,close=True,flip=True,bones=['spine'],hard=.25,smooth=True)
# the hem of the skin hangs open over a dark hollow.
def tb(rows,x,name,par,col,n=None,sides=9,sq=.8,rf=None,cell=1.3,glow=0.):
    rows=np.asarray(rows,float); x=np.broadcast_to(np.asarray(x,float),len(rows)); P=np.c_[W3(rows[:,:2],0)+np.c_[x*U,x*0,x*0],np.maximum(rows[:,2]*U,.12)]; n=n or len(rows)*5; m=max(2,int(round(len(rows)*.55))); bi=np.round(np.linspace(0,len(rows)-1,m)).astype(int); B.chain(name,P[bi,:3],P[bi,3]*.8,par); tube(B,P,lambda u,v,p,n_:(col(u,v,p),glow),n=n,sides=sides,sq=sq,up=V(1,0,0),bones=[name],hard=.3,cell=cell,rf=rf,smooth=True)
def ink(k=.8,g=.8):                                                                                                             # black skin with long green strands, as on her limbs
    def f(u,v,p): s=np.sin(v*2*np.pi*7+noise(p,.05,2,6)*3+u*3); c=lerp(BLACK*k,GREEN*g,(sm(.35,.95,s)*.75*(1-.6*sm(.7,1,u)))[:,None]); return lerp(c,PALE*.35,(sm(.55,.9,noise(p,.12,2,9))*.18)[:,None])
    return f
def spur(at,to,x,r,name): q=[(*at,r),(*(np.array(at)*.45+np.array(to)*.55),r*.55),(*to,.15)]; q=np.array(q); P=np.c_[W3(q[:,:2])+V(x*U,0,0),q[:,2]*U]; tube(B,P,lambda u,v,p,n_:(np.tile(BLACK,(len(p),1)),0.),n=7,sides=6,bones=[name],cell=1.5,smooth=True)
T2=lambda x,y:(x*TK+200,y*TK+320)
def thorn(rows,xs,at,to,r,name):                                                                                               # rooted in the middle of the limb, wide where it breaks the skin
    c=curve(np.c_[np.asarray(rows)[:,:2],xs,np.asarray(rows)[:,2]],160); i=int(np.argmin(np.hypot(c[:,0]-at[0],c[:,1]-at[1]))); d=unit(np.array(to)-c[i,:2]); e=c[i,3]; q=np.array([(*c[i,:2],r*1.9),(*(c[i,:2]+d*e*.95),r*1.35),(*(np.array(to)*.6+(c[i,:2]+d*e)*.4),r*.62),(*to,.12)]); P=np.c_[W3(q[:,:2])+V(c[i,2]*U,0,0),q[:,2]*U]
    tube(B,P,lambda u,v,p,n_:(lerp(BLACK,GREEN*.5,sm(.4,0,u)[:,None]),0.),n=10,sides=7,bones=[name],cell=1.3,smooth=True)
for sg,nm in ((1,'L'),(-1,'R')):
    k=1 if sg>0 else .96
    tb(upL,np.array([6,40,74,104,132,152,166,174,176])*sg,'back0'+nm,sp(400),ink())
    for j,h in enumerate(([(672,150,18),(705,192,17),(742,190,13),(771,163,1)],[(650,195,20),(692,240,18),(738,245,14),(776,214,1)],[(622,235,21),(672,292,19),(728,300,14),(765,271,1)],[(596,275,21),(630,335,17),(672,348,12),(713,333,1)])):
        q=[(*T2(x,y),r*TK) for x,y,r in h]; P=W3(np.array(q)[:,:2])+np.c_[np.array([30,36,40,42])*sg*U,np.zeros((4,2))]; tube(B,np.c_[P,np.array(q)[:,2]*U],lambda u,v,p,n_:(lerp(BLACK,BONE*.12,sm(.5,1,u)[:,None]),0.),n=14,sides=8,bones=['spine'],up=V(1,0,0),cell=1.4,smooth=True)
HX=np.array([-10,30,84,130,146,158,166,170,166,158.]); 
def onbody(x,y,k=1.,sg=1):                                                                                                     # the skin under a point of the drawing
    D2=(QX[:,1:S//2]-x)**2+(QY[:,1:S//2]-y)**2; i,j=np.unravel_index(np.argmin(D2),D2.shape); return V(sg*P0[i,j+1,0]*k,(2000-y)*U,(533-x)*U)
P0=np.array(W3(Q2)); P0[...,0]=X*U
LX=np.array([4,44,88,128,152,170,184,190,188,180,170,160])
# the far long limb and the near whip are one pair, half a step apart, as she stands in the drawing
tb(longL,-LX,'back1R',sp(560),ink(1,1.1))
for at,to,r in (((895,485),(912,466),9),((868,535),(872,570),8),((945,560),(976,572),8),((965,590),(1016,606),11)): thorn(longL,-LX,T2(*at),T2(*to),r*TK,'back1R')
for sg in (1,-1): tb(hipL if sg>0 else [(x-26,y-14,q) for x,y,q in hipL],HX*sg,'back1L' if sg>0 else 'back2R',sp(690),ink(.7,.5))
# arms
def armc(u,v,p): X_,Y=px(p); c=tex(ARM,X_,Y); return c*(.9+.2*noise(p,.12,2,5))[:,None]+.004
am=stroke(armN,-3); ii=edt(~am,return_indices=True,return_distances=False); ARM=A[ii[0],ii[1]]
AX=[8,46,82,102,108,110,110,110,110]; tb(armN,AX,'armL',sp(700),armc,sides=11); thorn(armN,AX,T2(148,1062),T2(100,1048),12*TK,'armL')
def fing(rows,x,nm,par,far): tb([(*T2(x_,y),r*TK) for x_,y,r in rows],np.asarray(x,float),nm,par,(lambda u,v,p:np.tile(BLACK,(len(p),1))) if far else armc if False else (lambda u,v,p:lerp(BLACK,GREEN*.7,(sm(.2,.8,noise(p,.2,2,3)*.5+.5)*.5)[:,None])),sides=7,n=16)
w=sum(B.chains['armL'])-1
fing([(140,1255,14),(118,1320,13),(126,1365,12),(152,1390,8),(184,1390,1)],[110,116,118,116,112],'fL0',w,0); fing([(142,1262,14),(158,1315,14),(182,1352,12),(212,1362,8),(246,1342,1)],[110,102,96,94,94],'fL1',w,0)
fing([(152,1160,15),(188,1218,13),(222,1236,12),(255,1228,8),(281,1211,1)],[110,112,116,118,118],'fL2',w-1,0); fing([(166,1125,14),(190,1128,12),(212,1100,10),(240,1068,9),(262,1058,8),(267,1027,2)],[110,108,106,102,100,100],'fL3',w-1,0)
FX=-np.array([2,34,72,104,108,110,112]); tb(armF,FX,'armR',sp(720),lambda u,v,p:np.tile(BLACK,(len(p),1))); thorn(armF,FX,T2(245,668),T2(236,712),10*TK,'armR'); w=sum(B.chains['armR'])-1
fing([(140,600,12),(98,588,10),(66,560,9),(56,530,8),(73,507,1)],-np.array([112,120,124,126,124]),'fR0',w,1); fing([(135,598,11),(108,578,10),(94,545,9),(104,515,7),(129,504,1)],-np.array([112,112,112,112,110]),'fR1',w,1)
fing([(186,618,11),(178,585,10),(184,560,9),(200,544,7),(221,539,1)],-np.array([110,100,94,92,90]),'fR2',w-1,1); fing([(205,628,11),(240,626,8),(284,625,7),(300,615,6),(327,623,1)],-np.array([108,116,122,124,124]),'fR3',w-1,1)
# ---- mouth: small, split and ragged. A dark slit between narrow plates and folds that hang past the lip
a_=np.linspace(0,2*np.pi,S,endpoint=False); lip=P0[0]; ctr=lip.mean(0); inn=P0[9].mean(0); fwd=unit(ctr-P0[6].mean(0))
G=np.stack([lip,ctr+(lip-ctr)*.80-fwd*2,ctr*.7+inn*.3+(lip-ctr)*.62,ctr*.35+inn*.65+(lip-ctr)*.4,inn+(lip-ctr)*.05]); B.grid(G,np.stack(np.meshgrid(np.arange(5)/4,a_/(2*np.pi),indexing='ij'),-1),lambda p,x,n:(lerp(hx('#2a2a26'),BLACK*.3,sm(0,.35,x[:,0])[:,None]),0.),close=True,flip=False,bones=['spine'],cell=1.2,smooth=True)
rg=np.random.default_rng(12)
for ring_,(back,over,wide,n_p) in enumerate(((9,3,6.2,9),(5,13,5.4,11),(3,22,4.0,10))):
    for j in range(n_p):
        q=(j+.5*(ring_%2)+rg.uniform(-.18,.18))/n_p*2*np.pi; k=int(round(q/(2*np.pi)*S))%S; o=unit(lip[k]-ctr); low=.62+.75*max(math.cos(q),0); L=over*low*rg.uniform(.6,1.25)*U; r_=wide*U*rg.uniform(.8,1.2)
        a0=P0[back][k]; a1=P0[max(back//2,1)][k]+o*1.0; a2=lip[k]+o*(1.3+.5*(2-ring_))+fwd*L*.15; a3=lip[k]+o*rg.uniform(-.5,1.5)+fwd*L*.7+V(0,-1.4,0); a4=lip[k]-o*rg.uniform(1.,3.)+fwd*L+V(rg.uniform(-1,1),-2.8,0)
        tone=hx('#8d958f')*rg.uniform(.35,1.1) if ring_<2 or math.cos(q)>.2 else GREEN*.5
        tube(B,[[*a0,r_*.5],[*a1,r_],[*a2,r_*1.05],[*a3,r_*.6],[*a4,.08]],lambda u,v,p,n_,tone=tone:(lerp(BLACK,tone,(sm(.25,.8,u)*(.35+.65*sm(-.3,.5,np.sin(v*2*np.pi*5+u*6))))[:,None]),0.),n=11,sides=8,sq=.34,up=unit(np.cross(fwd,o)),bones=['spine'],cell=1.,smooth=True)
for j in range(12):                                                                                                               # a few thin teeth, uneven, inside the slit
    sg=1 if j%2 else -1; k=int(np.clip(6+j*5+rg.integers(-1,2),0,S-1)); k=k if sg>0 else (S-k)%S; b=ctr+(lip[k]-ctr)*.86-fwd*1.0; e=ctr+(lip[k]-ctr)*.35+fwd*rg.uniform(1.,4.5)+V(0,-1,0); tube(B,[[*b,.75],[*(b*.5+e*.5+fwd*.8),.5],[*e,.05]],lambda u,v,p,n_:(lerp(BONE*.35,BONE*.8,u[:,None]),0.),n=5,sides=5,bones=['spine'],cell=1.,smooth=True)
# ---- crest: one webbed blade, traced, thick at the skull and thin at its three points -----------------------------------------------------
cr=np.array(Hd((725,235),(745,213),(790,155),(845,110),(900,90),(980,60),(1047,39),(990,70),(920,111),(870,146),(848,176),(851,195),(900,172),(960,153),(1010,150),(1062,167),(1010,175),(996,190),(1006,216),(1046,256),(1110,285),(1165,303),(1230,285),(1310,273),(1360,275),(1430,293),(1510,318),(1547,342),(1525,342),(1490,325),(1410,315),(1340,325),(1280,345),(1230,368),(1170,376),(1125,380),(1090,426),(1070,422),(1020,440),(985,455),(950,436),(915,408),(850,400),(770,330)),float)
R_=4; lo=np.array([485,50]); q=Image.new('L',(520*R_,270*R_)); ImageDraw.Draw(q).polygon([tuple((p-lo)*R_) for p in cr],fill=1); mk=np.asarray(q)>0; d=(edt(mk)-edt(~mk))/R_; st=3; d=d[::st,::st]; h=st/R_
gx=lo[0]+np.arange(d.shape[1])*h; thick=np.interp(gx,[500,600,700,1000],[44,22,11,5]); xs=np.arange(-48,48.1,1.5); rad=np.where(d>0,np.minimum(1,1-(1-np.clip(d/30,0,1))**2)**.5*thick[None],d*2)
F3=np.abs(xs)[:,None,None]-rad[None]-.35; v_,f_,_,_=marching_cubes(F3,0.); P=np.stack([xs[0]+v_[:,0]*1.5,lo[1]+v_[:,1]*h,lo[0]+v_[:,2]*h],1); P=np.stack([P[:,0]*U,(2000-P[:,1])*U,(533-P[:,2])*U],1); P,f_=fs.simplify(P.astype('f'),f_.astype('i'),target_count=3600); P=P.astype(float)
T_=P[f_]; T_=T_ if np.einsum('ij,ij->i',P[f_[:,0]],np.cross(P[f_[:,1]],P[f_[:,2]])).sum()>0 else T_[:,::-1]
def crest(p,x,n):
    X_,Y=px(p); an=np.arctan2(Y-250,X_-520); ray=np.exp(-((np.abs(((an*7.5+noise(p,.03,2,3)*.25)%1)-.5)*2)/.2)**2); c=tex(A,X_,Y); on=sm(1.5,5,tex(D_,X_,Y)[:,0]); c=lerp(np.tile(BLACK,(len(p),1)),np.where(c.mean(1,keepdims=True)>.05,c,BLACK),on[:,None])+GREEN*(.35*ray*sm(560,640,X_))[:,None]; return c,0.
cm=np.asarray(Image.new('L',(1078,2000))); D_=np.zeros((2000,1078)); q=Image.new('L',(1078,2000)); ImageDraw.Draw(q).polygon([tuple(p) for p in cr],fill=1); D_=edt(np.asarray(q)>0)[...,None]
B.add(T_,crest,bones=['spine'],hard=.6,cell=1.2,smooth=True)
# ---- horns, mouth legs, feelers ---------------------------------------------------------------------------------------------------------
KH=.5986; hx_=lambda rows,g=1.:[(x*KH+60,y*KH+40,r*KH*g) for x,y,r in rows]; nose=B.chains['spine'][0]
blk=lambda u,v,p:lerp(BLACK,GREEN*.5,(sm(.3,.8,noise(p,.3,2,2)*.5+.5)*.4)[:,None])
whip0=[(388,398),(355,370),(300,359),(235,372),(165,420),(133,500),(145,570),(190,612),(250,627),(330,616),(420,590),(500,553),(590,540),(640,520),(664,496)][::-1]; whip1=[(607,535),(560,590),(470,700),(400,810),(340,890),(300,925),(200,958),(130,945),(75,890),(55,830),(65,760),(110,705),(170,665),(214,650)]
legs=[[(470,376,6),(418,385,5),(385,404,4),(368,427,1)],[(440,402,8),(385,424,6),(342,444,6),(325,476,4),(315,512,1)],[(410,435,10),(332,505,9),(290,550,7),(262,590,5),(248,628,1)],[(503,510,12),(458,556,10),(402,600,8),(342,628,5),(282,650,1)],[(496,520,7),(478,560,6),(466,582,6),(412,600,1)],[(532,480,8),(532,514,6),(515,531,5),(470,551,1)],[(618,465,11),(614,512,9),(604,540,3)],[(656,448,7),(664,475,6),(666,505,3)]]
for sg,nm in ((1,'L'),(-1,'R')):
    g=1 if sg>0 else .97
    tb(hx_([(552,330,24),(560,270,16),(582,225,15),(610,195,15),(645,188,13),(676,197,12),(692,212,8),(697,219,2)]),np.array([12,18,25,30,32,33,33,33])*sg,'horn'+nm,at_(395,215),blk,sides=8)
    for j,L in enumerate(legs):
        n=len(L); w0=abs(onbody(L[0][0]*KH+60,L[0][1]*KH+40,1.,1)[0])/U*[.72,.9,1.,1.,.8,1.,1.,1.][j]; out=[16,22,30,14,8,18,10,10][j]; rx=(w0*.72+(out+w0*.2)*np.sin(np.linspace(0,2.0,n)))*sg; c0=W3(np.array(hx_(L))[0,:2])+V(rx[0],0,0)*U; r0=L[0][2]*KH*U; tube(B,[[*(c0-fwd*r0*2.2),r0*.5],[*c0,r0*1.75],[*(c0+(W3(np.array(hx_(L))[1,:2])+V(rx[1],0,0)*U-c0)*.22),r0*1.45],[*(c0+(W3(np.array(hx_(L))[1,:2])+V(rx[1],0,0)*U-c0)*.34),r0*.5]],lambda u,v,p,n_:(blk(u,v,p),0.),n=9,sides=8,bones=['spine'],cell=1.2,smooth=True); tb(hx_(L),rx,f'mouth{nm}{j}',at_(L[0][0]*KH+60,L[0][1]*KH+20),blk,sides=6,n=(n-1)*4+1,rf=lambda u,v,n=n:1+.28*np.cos(u*(n-1)*2*np.pi)*(u>.08)*(u<.92))
    for j,(Wp,par) in enumerate(((whip0,at_(455,290)),(whip1,at_(425,295)))):
        m=len(Wp); Wq=np.array(Wp,float); t=np.linspace(0,1,m)
        if sg<0: ro=[-.30,.24][j]*t**.8; g_=1-[.20,.26][j]*t; d_=Wq-Wq[0]; Wq=Wq[0]+np.c_[d_[:,0]*np.cos(ro)-d_[:,1]*np.sin(ro),d_[:,0]*np.sin(ro)+d_[:,1]*np.cos(ro)]*g_[:,None]+np.c_[14*np.sin(t*7+j*2),11*np.sin(t*5+1+j)]*t[:,None]
        xs_=np.array([[16,46,70,60,30,4],[18,34,66,96,104,84]][j] if sg>0 else [[16,30,62,98,118,112],[18,52,74,66,40,22]][j],float); xs_=np.interp(t,np.linspace(0,1,6),xs_); tb(hx_([(*p,2.9*(1-t[i_])**.8+.45) for i_,p in enumerate(Wq)]),xs_*sg,f'whip{nm}{j}',par,lambda u,v,p:np.tile(BLACK,(len(p),1)),sides=5,n=m*4,cell=3)
# ---- the open flank: rows of plates, the ribbed teeth of the second band ------------------------------------------------------------------------
def plate(c,ang,L,W_,H_,sg,tone):
    d=V(0,-math.sin(ang),-math.cos(ang)); w=V(0,-math.cos(ang),math.sin(ang)); nn=V(sg,0,0); ph=np.linspace(0,2*np.pi,14,endpoint=False); rr=np.array([.02,.5,.85,1.,1.]); hh=np.array([1,.86,.5,.0,-.8])*H_
    G=np.stack([c+nn*hh[i]+(d*np.cos(ph)[:,None]*L*(1-.22*np.sin(ph))[:,None]+w*np.sin(ph)[:,None]*W_)*rr[i] for i in range(5)]); B.grid(G,np.stack(np.meshgrid(np.arange(5)/4,ph/(2*np.pi),indexing='ij'),-1),lambda p,x,n:((tone*(1-.55*sm(.45,.8,x[:,0]))[:,None])*(.80+.45*noise(p,.5,3,3))[:,None],0.),close=True,flip=sg>0,bones=['spine'],hard=.3,cell=.9,smooth=True)
row=Lo((1235,305,20,60),(1240,385,17,20),(1240,435,24,28),(1230,487,28,22),(1222,525,30,48),(1205,580,20,30),(1190,622,38,55),(1180,672,40,55),(1168,730,30,62),(1128,755,42,62),(1090,790,46,66),(1055,830,40,66),(1007,850,44,66),(972,875,24,50),(948,910,28,58),(917,945,36,60),(884,980,36,58),(846,1018,32,58),(835,1050,34,40),(822,1080,28,42),(795,1120,30,55))
for sg in (1,-1):
    for x,y,L,an in row:
        if y>1690: continue
        plate(onbody(x,y,1.,sg),math.radians(an),L*.64*U,13*.64*U*1.15,3.6,sg,hx('#c6c0b4'))
    c=smooth_path(Lo((1050,200),(1062,330),(1060,450),(1030,530),(960,620),(890,690),(800,760)),17)
    for i,(x,y) in enumerate(c[:-1]): t=c[i+1]-c[i]; an=math.atan2(t[1],t[0])-math.pi/2; plate(onbody(x+6,y+4,1.,sg),an*1.,lerp(17,12,i/16)*U*1.1,4.6*U,2.6,sg,hx('#a9b2a0'))
# ---- under the hem: the dark hollow, the ringed stalk, the last plates, the coils of her tail -----------------------------------------------------------
def soft(pal,k): return lambda u,v,p:lerp(lerp(pal[0],pal[1],sm(-.3,.4,noise(p,.022,3,k))[:,None]),pal[2],(sm(.1,.6,noise(p,.05,3,k+4))*.8)[:,None])*(.8+.3*noise(p,.13,3,k+1))[:,None]*(.30+.70*sm(.5,.05,np.abs(v-.5) if False else np.abs(((v+.0)%1)-.0)*.0+.1))[:,None]
sand=(hx('#5a604f'),hx('#8f967f'),hx('#343a30')); blue=(hx('#4c5a55'),hx('#8fa3a4'),hx('#7f866f'))
coil=[(455,1500,30,0),(385,1545,62,0),(300,1572,80,14),(215,1625,92,34),(140,1740,108,46),(112,1870,122,56),(140,2020,138,60),(330,2170,130,30),(640,2190,130,20),(930,2130,130,30),(1055,2010,132,40),(1045,1900,122,40),(960,1812,104,34),(868,1770,72,30),(795,1768,45,34),(715,1792,30,44),(640,1810,24,52),(585,1803,24,58),(588,1772,24,40),(628,1735,14,20),(668,1690,6,0)]
co=np.array(coil,float); tc=np.r_[0:len(co):2]; B.chain('tail',(W3(co[:,:2])+np.c_[co[:,3]*U,np.zeros((len(co),2))])[tc],co[tc,2]*U*.8,sp(1540))
lowm=poly([(0,2000),(8,1880),(50,1775),(95,1685),(180,1598),(232,1590),(252,1610),(258,1655),(222,1790),(222,1870),(290,1975),(300,2000)])|poly([(1078,2000),(1078,1850),(1000,1752),(930,1712),(868,1700),(790,1745),(700,1790),(615,1772),(668,1710),(742,1600),(770,1500),(700,1600),(560,1770),(560,1810),(640,1828),(740,1822),(790,1830),(800,1900),(900,1990)]); ii=edt(~(lowm&(edt(lowm)>3)),return_indices=True,return_distances=False); LOW=A[ii[0],ii[1]]
def coilp(u,v,p): X_,Y=px(p); c=tex(LOW,X_,np.minimum(Y,1990)); return c*(.80+.35*noise(p,.045,4,3)+.12*noise(p,.3,2,5))[:,None]*(1-.55*sm(1960,2080,Y))[:,None]*(.10+.90*sm(.045,.13,u+noise(p,.03,3,8)*.035))[:,None]+.004
q=curve(np.c_[W3(co[:,:2])+np.c_[co[:,3]*U,np.zeros((len(co),2))],co[:,2]*U],170); tube(B,q,lambda u,v,p,n_:(coilp(u,v,p),0.),n=170,sides=30,up=V(1,0,0),bones=['tail'],hard=.3,cell=2.2,smooth=True,rf=lambda u,v:1+.035*np.cos(v*2*np.pi*3+u*5))
stalk=Lo((700,900,34),(620,935,46),(540,965,58),(492,1030,62),(478,1120,62),(480,1210,62),(500,1300,58),(530,1400,60),(560,1520,64)); stalk=[(x,y,r*.64) for x,y,r in stalk]
tb(stalk,[104,108,112,112,112,112,112,112,112],'stalk',sp(1600),lambda u,v,p:lerp(hx('#343a35'),hx('#8d9ca2'),(sm(-.5,.9,np.sin(u*2*np.pi*13+1.6*np.sin(v*2*np.pi)+noise(p,.12,3,4)*1.6))*(1-sm(.74,.86,u)))[:,None])*(.75+.4*noise(p,.2,3,3))[:,None],n=130,sides=16,rf=lambda u,v:1+.10*np.sin(u*2*np.pi*13+1.6*np.sin(v*2*np.pi))*(u<.8),cell=1.6)
for x,y,L,an in row:
    if y>1690: plate(V(104*U,(2000-y)*U,(533-x)*U),math.radians(an),L*.64*U,13*.64*U*1.2,4,1,hx('#cbc5bb'))
rg=np.random.default_rng(4)
for x,y,rx,ry in ((455,1812,76,44),(430,1925,60,70),(560,1950,58,60),(690,1960,70,60)): 
    c=W3(np.array([x,y],float))+V(70*U,0,0); th=np.linspace(0,np.pi,12); ph=np.linspace(0,2*np.pi,20,endpoint=False); Tm,Pm=np.meshgrid(th,ph,indexing='ij'); d=np.stack([np.sin(Tm)*np.cos(Pm)*.6*rx,np.cos(Tm)*ry,np.sin(Tm)*np.sin(Pm)*rx],-1)*U; G=c+d*(1+.10*noise(d+c,.07,3,7))[...,None]; moss=y<1850
    B.grid(G,np.stack([Tm,Pm],-1),lambda p,x,n,m=moss:(tex(A,*[np.minimum(q_,1990) for q_ in px(p)])*(.8+.3*noise(p,.09,3,6))[:,None]*(1-.4*sm(.25,.5,noise(p,.5,2,2)))[:,None],0.),close=True,flip=True,bones=['spine'],cell=1.8,hard=.3,smooth=True)
if __name__=='__main__': print(len(B.bones)); B.save('/tmp/L/out/thalasys')
