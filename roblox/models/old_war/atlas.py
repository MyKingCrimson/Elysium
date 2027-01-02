"""The Old War Wood's two pictures: war-atlas.png (everything solid) and war-cloth.png (the banners, with holes)."""
import numpy as np,scipy.ndimage as nd,json
from PIL import Image,ImageDraw
nz=lambda r,sh,s:(lambda q:q/q.std())(nd.gaussian_filter(r.normal(size=sh),s,mode='wrap'))
src=lambda n:np.asarray(Image.open(f'src_{n}.png').convert('RGB'),float)
def fit(a,w,h):return np.asarray(Image.fromarray(a.clip(0,255).astype('uint8')).resize((w,h),Image.LANCZOS),float)
Z=1024;A=np.zeros((Z,Z,3))+110;R={}
def put(n,x,y,a):A[y:y+a.shape[0],x:x+a.shape[1]]=a;R[n]=[x,y,a.shape[1],a.shape[0]]
r=np.random.default_rng(3)
# stone: bare, and grown over (for whatever looks up)
s=src('stone_dry');t=nz(r,(384,384),34);st=fit(s[430:940,20:1000],384,384);st=st*(1.14+.13*np.clip(t,-1.6,1.6))[...,None]*np.array((1.0,1.0,.93));put('stone',0,0,st)
m=src('f_moss')*np.array((1.06,1.02,.76));w=np.clip((nz(r,(384,384),16)+.35*nz(r,(384,384),4)+.35)*2.2,0,1)[...,None]*.93;put('moss',384,0,st*.92*(1-w)+fit(m[200:840,200:840],384,384)*w)
# timber, grain along the picture's height; seven planks side by side
b=src('boards');g=b.mean(-1);col=nd.minimum_filter1d(g,1,axis=0).mean(0);seam=[x for x in range(4,1020) if col[x]<col[max(0,x-9):x+10].mean()*.80 and col[x]==col[max(0,x-9):x+10].min()];print('seams',seam)
wide=sorted(((b_-a,a,b_) for a,b_ in zip(seam,seam[1:]) if b_-a>50),reverse=True)[:6];print(wide);P=[]
for _,a,b_ in wide:P.append(fit(b[:,a+5:b_-4],42,384))
W=np.concatenate(P+[P[0][:,:4]],1);l=W.mean(-1,keepdims=True);sat=(W-l)*.8
gr=l*np.array((.63,.605,.55))+sat*.7;gr*=1+.08*nz(r,gr.shape[:2],(60,6))[...,None];gw=np.clip((nz(r,gr.shape[:2],(26,9))-1.0)*1.3,0,.75)[...,None];gr=gr*(1-gw)+np.array((92,108,58))*l/200*gw;put('wood',768,0,gr)
n=nz(r,W.shape[:2],(30,4))+.55*nz(r,W.shape[:2],(5,1.1));k=np.clip((n+.35)*2.5,0,1)[...,None];L_=l/l.mean();red=np.array((140,131,115))*L_*(1-k)+np.array((156,58,40))*L_*(.92+.08*nz(r,W.shape[:2],(4,2))[...,None])*k;put('red',0,384,red)
# roof tiles: eight by eight
T=320;yy,xx=np.mgrid[0:T,0:T];j,i=xx//40,yy//40;u,v=(xx%40)/40,(yy%40)/40;q=r.normal(0,1,(8,8));a=np.ones((T,T,3))*np.array((92,107,99.));a*=(1+.12*q[i,j])[...,None];a+=np.array((30,-3,-16))*((q[i,(j*7+3)%8]>1.0)[...,None]);a*=(.58+.50*np.sin(np.pi*np.clip(u,.01,.99))**.7)[...,None];a*=(.66+.38*np.clip(v*3.5,0,1))[...,None];a*=(1+.16*(v>.84))[...,None]
n=np.clip((nz(r,(T,T),22)+.25*nz(r,(T,T),2)+.05)*2.2,0,1)[...,None]*.88;n2=nz(r,(T,T),2)[...,None];a=a*(1-n)+np.array((84,104,48))*(1+.15*n2)*n;put('tile',256,384,a*(1+.04*n2))
put('green',768,768,fit(m[100:900,100:900]*np.array((.97,.92,.97)),256,256)*(1+.10*nz(r,(256,256),9))[...,None])
put('bark',576,384,fit(src('oak_bark3')[40:840,60:460]*1.12*np.array((1,1,.94)),192,384))
# strips: foot (below) to tip (above)
def strip(cs,ns=.03):
    t=np.linspace(0,1,128);a=np.stack([np.interp(t,np.linspace(0,1,len(cs)),[c[i] for c in cs]) for i in range(3)],1)[::-1];return a[:,None]*(1+ns*nz(np.random.default_rng(1),(128,32),(4,1))[...,None])
SC=dict(iron=((108,78,54),(122,108,92),(132,134,130),(150,150,142),(170,168,156)),rust=((70,52,42),(104,76,58),(122,92,70),(128,114,98)),dark=((34,30,26),(52,45,38),(70,60,50)),leather=((62,42,30),(92,64,44),(116,84,58)),felloe=((84,71,54),(120,103,79),(146,131,102)),feather=((206,198,176),(226,220,204)),bell=((70,104,90),(104,150,128),(128,166,132),(150,168,120)),ridge=((68,80,74),(104,118,108)),finial=((104,110,84),(150,142,100)),cord=((74,66,44),(108,96,66)),
 stem=((60,92,60),(98,136,84)),leaf=((40,66,50),(78,122,84),(132,168,112)),red=((96,30,30),(178,58,44),(214,104,72)),redh=((40,34,30),(70,60,40)),rosso=((120,48,32),(196,92,56),(232,148,104)),white=((214,206,170),(244,240,216),(255,252,238)),whiteh=((226,180,70),(244,206,110)),blw=((214,206,170),(244,240,216),(255,252,238)),blr=((150,66,40),(206,104,64),(240,168,116)),blh=((60,40,30),(90,70,40)),vine=((66,58,40),(98,86,58)),shaft=((138,126,104),(176,164,138)),pole=((110,98,78),(150,138,114),(172,162,140)))
def eaten(a,c,k,seed):w=np.clip((nz(np.random.default_rng(seed),(128,32),(4,3))-k)*1.6,0,1)[...,None]*.75;return a*(1-w)+np.array(c)*w
for z,(n_,c) in enumerate(SC.items()):
    a=strip(c,.07 if n_ in('iron','rust','bell') else .03)
    if n_=='rust':a=eaten(eaten(a,(150,146,134),.9,5),(142,88,54),.8,6)
    if n_=='iron':a=eaten(a,(128,84,56),.75,7)
    if n_=='felloe':a=eaten(a,(96,106,60),1.1,8)
    put('s_'+n_,768+32*(z%8),384+128*(z//8),a)
# banners: our own signs, no faction of the book
def banner(base,mark,emblem,seed,holes,hem,H_=1024,W_=512):
    r=np.random.default_rng(seed);im=Image.new('RGB',(W_,H_),base);d=ImageDraw.Draw(im);d.rectangle([26,0,44,H_],fill=mark);d.rectangle([W_-44,0,W_-26,H_],fill=mark);d.rectangle([0,40,W_,56],fill=mark);sign(d,256,360,1,mark,emblem);d.rectangle([90,640,W_-90,652],fill=mark);d.rectangle([90,676,W_-90,684],fill=mark);a=np.array(im).astype(float);yy,xx=np.mgrid[0:H_,0:W_];N_=lambda *s:(lambda q:q/q.std())(nd.gaussian_filter(r.normal(size=(H_,W_)),s))
    a*=1+.10*N_(26,9)[...,None]+.05*N_(5,5)[...,None]+.035*N_(.6,4)[...,None]+.035*N_(4,.6)[...,None];g_=a.mean(-1,keepdims=True);a=a*.66+(g_*.7+40)*.34;st=np.clip((yy/H_-.42+.16*N_(50,30))*1.5,0,1)[...,None];a=a*(1-.62*st)+np.array((74,90,46))*.62*st
    al=yy<H_*(hem-(.16 if hem>.7 else .22)*np.abs(N_(90,16))-.06*np.abs(N_(40,4)))
    for _ in range(holes):y_,x_=r.uniform(.14 if hem<.8 else .3,.9)*H_,r.uniform(.1,.9)*W_;al&=~(np.hypot((yy-y_)/r.uniform(30,90),(xx-x_)/r.uniform(10,34))+.17*N_(7,7)<1)
    al&=(xx>6+5*N_(20,3))&(xx<W_-6-5*N_(20,3));lb,nl=nd.label(al);c=np.bincount(lb.ravel());c[0]=0;al=lb==c.argmax();return a.clip(0,255),al*255.   # no loose scraps hanging in the air
def sign(d,x,y,k,mark,emblem):
    if emblem=='tree':
        d.line([x,y+150*k,x,y-40*k],fill=mark,width=int(26*k))
        for q in range(5):
            y_=y+(70-q*42)*k;l=(128-q*20)*k
            for g in(-1,1):d.arc([x-l,y_-l,x+l,y_+l],0 if g>0 else 90,90 if g>0 else 180,fill=mark,width=int(15*k))
        d.ellipse([x-170*k,y-190*k,x+170*k,y+190*k],outline=mark,width=int(14*k))
    else:
        for q in range(8):c=q*.7854;d.polygon([(x+np.cos(c)*170*k,y+np.sin(c)*170*k),(x+np.cos(c+.24)*72*k,y+np.sin(c+.24)*72*k),(x+np.cos(c-.24)*72*k,y+np.sin(c-.24)*72*k)],fill=mark)
        d.ellipse([x-58*k,y-58*k,x+58*k,y+58*k],outline=mark,width=int(18*k))
SG=dict(Sun=((150,74,58),(222,196,140),'sun',5,8),Tree=((66,88,112),(206,204,178),'tree',9,8),Ochre=((178,140,70),(92,62,46),'sun',12,7));C=np.zeros((Z,Z,4))
for z,(n_,(b_,m_,e,sd,ho)) in enumerate(SG.items()):
    for k,(h,hem) in enumerate(((ho,.90),(ho+9,.66))):
        a,al=banner(b_,m_,e,sd+k*(20 if e=='tree' or sd==5 else 31),h,hem);x=z*341+1;y=k*512;C[y:y+512,x:x+340,:3]=fit(a,340,512);C[y:y+512,x:x+340,3]=np.asarray(Image.fromarray(al.astype('uint8')).resize((340,512),Image.LANCZOS));R[f'c_{n_}{k+1}']=[x,y,340,512]
    # the shield's round face: painted boards
    im=Image.new('RGB',(512,512),b_);d=ImageDraw.Draw(im);sign(d,256,256,1.12,m_,e);d.ellipse([22,22,490,490],outline=m_,width=10);a=fit(np.array(im,float),256,256);a=a*.72+a.mean(-1,keepdims=True)*.16;rr=np.random.default_rng(sd+50);pl=nd.zoom(W.mean(-1)/W.mean(),(256/384,1),order=1);a=a*(.35+.65*pl[:,:256][...,None]);ch=np.clip((nz(rr,(256,256),(20,5))+.6*nz(rr,(256,256),(4,1.5))-.75)*2,0,1)[...,None];a=a*(1-ch)+gr[:256,:256]*.9*ch;st=np.clip((nz(rr,(256,256),22)-.5)*.8,0,.55)[...,None];a=a*(1-st)+np.array((84,98,54))*st;put('e_'+n_,z*256,768,a)
Image.fromarray(A.clip(0,255).astype('uint8')).save('war-atlas.png');Image.fromarray(C.clip(0,255).astype('uint8'),'RGBA').save('war-cloth.png');json.dump(R,open('rects.json','w'))
v=Image.new('RGB',(2060,1024),(200,60,200));v.paste(Image.open('war-atlas.png'),(0,0));c=Image.open('war-cloth.png');v.paste(c,(1036,0),c);v.save('v.png')
