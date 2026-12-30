import numpy as np, json, re
from PIL import Image, ImageFilter
from scipy import ndimage as nd
X0,X1,Z0,Z1=-29000,28000,-24000,20600
g=[[c.split(':') for c in l.split()] for l in open('sea/hi.txt')]; S=np.array([[float(c[0]) for c in r] for r in g]); D=np.array([[float(c[1])/99 for c in r] for r in g])
K=3; S=nd.zoom(S,K,order=1); D=nd.zoom(D,K,order=1); H,W=S.shape; sc=(X1-X0+50)/W
S=nd.gaussian_filter(S,1.5); px=lambda x:(x-X0)/sc; py=lambda z:(z-Z0)/sc
yy,xx=np.mgrid[:H,:W]; wx=X0+xx*sc; wz=Z0+yy*sc
rng=np.random.default_rng(3); n=sum(nd.zoom(rng.random((H//k+2,W//k+2)),k,order=3)[:H,:W]*w for k,w in ((240,.5),(80,.3),(24,.2)))
c=lambda h:np.array([int(h[i:i+2],16) for i in (1,3,5)],float)
sea=c('#2c3a3d')*(1-D[...,None])+c('#10181c')*D[...,None]; sea*= (0.86+.28*n)[...,None]
for L,a in ((250,.34),(600,.26),(1100,.20),(1800,.15),(2700,.11),(3900,.08),(5400,.06)):
    gm=np.hypot(*np.gradient(S))+1e-3; ln=np.clip(1.25-np.abs(S-L)/gm/1.4,0,1); sea+=(c('#93a3a4')-sea)*(ln*a*(S>0))[...,None]
R=np.hypot(wx-9560,wz-960); m=np.clip((5300-R)/500,0,1); sea=sea*(1-.82*m[...,None])
land=c('#37322b')*(0.72+.5*n)[...,None]; ins=np.clip(-S/900,0,1); land*=(1.12-.3*ins)[...,None]
isl=(S<=0)&(R<5600); im=np.where((S<=0)[...,None],land,sea)
gm=np.hypot(*np.gradient(S))+1e-3; ed=np.clip(1.6-np.abs(S)/gm/1.5,0,1)*(np.abs(S)<400); im+=(c('#b9b0a0')-im)*(ed*.75)[...,None]
# realms
src=open('/home/user/Elysium/roblox/leviathans/LeviathanRealms.lua').read(); RE={}
for k in ('Kishar','Lotan','Shaqum','Nuru','Labbu'):
    b=src[src.index('\t'+k+' = {'):]; b=b[:b.index('\n\t},')]; f=lambda key:[list(map(float,t)) for t in re.findall(r'\{ (-?\d+), (-?\d+), (-?\d+), (-?\d+), (\d+) \}',re.search(key+r' = \{(.*?)\}, hold',b,re.S).group(1))]
    RE[k]=dict(w=f('waters'),hold=list(map(float,re.search(r'hold = \{ (-?\d+), (-?\d+) \}',b).groups())),name=re.search(r'name = "(.*?)"',b).group(1),line=re.search(r'line = "(.*?)"',b).group(1),sign=re.search(r'sign = "(.*?)"',b).group(1))
SV=src[src.index('Realms.Sovereign = {'):]; SV=SV[:SV.index('\n}')]; import re as _r
RE['Hadar']=dict(w=[list(map(float,t)) for t in _r.findall(r'\{ (-?\d+), (-?\d+), (-?\d+), (-?\d+), (\d+) \}',SV)],hold=[-18893,-4500],name=_r.search(r'name = "(.*?)"',SV).group(1),line='',sign='')
col=dict(Hadar='#8fcdf5',Kishar='#a9a184',Lotan='#9aa3d6',Shaqum='#d3dde2',Nuru='#6fc9ae',Labbu='#d98a5c')
for k,r in RE.items():
    q=np.full((H,W),-1e9)
    for x,z,x2,z2,rr in r['w']:
        ax,az=x2-x,z2-z; L=ax*ax+az*az; t=np.clip(((wx-x)*ax+(wz-z)*az)/L,0,1) if L else 0; q=np.maximum(q,rr-np.hypot(wx-x-ax*t,wz-z-az*t))
    q=nd.gaussian_filter(q,14); q=np.minimum(q,S-40); C=c(col[k]); a=np.where(q>0,.10+.22*np.exp(-np.clip(q,0,None)/420),0); a=a*(.8+.9*np.clip(n+.0*q,0,1)) if k=='Hadar' else a; im+=(C-im)*a[...,None]
    b=np.clip(1.9-np.abs(q)/sc/1.3,0,1); im+=(C-im)*(b*.95)[...,None]
# true sizes, black
sz=np.array(Image.open('/tmp/m/d_size.png').convert('L')).astype(float); mask=(sz<70).astype(np.uint8)*255; STU=5.55
def put(box,x,z,ang=0,flip=False):
    global im
    a,b,c1,d=box; m=mask[b:d,a:c1].copy(); lab,nn=nd.label(m>0); 
    if nn>1:
        s=nd.sum(m>0,lab,range(1,nn+1)); m=np.where(np.isin(lab,1+np.where(s>s.max()*.02)[0]),m,0).astype(np.uint8)
    I=Image.fromarray(m); I=I.transpose(0) if flip else I; I=I.resize((int(I.width*STU/sc),int(I.height*STU/sc)),Image.LANCZOS).rotate(ang,expand=True,resample=Image.BICUBIC)
    A=np.array(I)/255.; y,x_=int(py(z)-A.shape[0]/2),int(px(x)-A.shape[1]/2); v=im[y:y+A.shape[0],x_:x_+A.shape[1]]; v+=(np.array([6,8,10.])-v)*(A*.96)[...,None]
put((165,415,965,820),-17000,1950); put((325,160,1440,392),-25050,10600,ang=88); put((1075,800,1600,1190),7300,18200); put((345,820,950,1275),25450,-2350); HEAD=1
from scipy.interpolate import splprep,splev
P=np.array([(-12600,-17900),(-10000,-19300),(-7000,-18600),(-4000,-20500),(-500,-19000),(3000,-20500),(6300,-18900),(9500,-20000),(12500,-18300)],float)
t,_=splprep(P.T,s=0); u=np.linspace(0,1,6000); q=np.array(splev(u,t)).T; ln=np.r_[0,np.cumsum(np.hypot(*np.diff(q,axis=0).T))]; print('Shaqum drawn',ln[-1]); keep=ln<=22400; q,ln=q[keep],ln[keep]
from scipy.spatial import cKDTree
hw=125*np.interp(ln,[0,300,15000,ln[-1]],[1.2,1,1,.12]); y0,y1=int(py(-21500)),int(py(-17500)); sub=np.stack([wx[y0:y1],wz[y0:y1]],-1); d,i=cKDTree(q).query(sub.reshape(-1,2)); A=np.clip((hw[i]-d)/sc+1,0,1).reshape(sub.shape[:2]); v=im[y0:y1]; v+=(np.array([6,8,10.])-v)*(A*.96)[...,None]
put((60,18,205,145),-12750,-17650,ang=48)
Image.fromarray(np.clip(im,0,255).astype(np.uint8)).save('out/base.png'); json.dump(dict(RE=RE,col=col,W=W,H=H,sc=sc,X0=X0,Z0=Z0),open('out/realms.json','w')); print(W,H,sc)
