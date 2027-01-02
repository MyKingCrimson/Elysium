"""What stands in the Vine Wood as pieces: trees evened out, ten tree houses, the gate, ruins, bows from tree to tree. Writes trees back into wood.pkl (T2), pieces.json, hosts.json."""
import pickle,json,numpy as np,sys,collections
from scipy import ndimage as nd
W=pickle.load(open('/tmp/vp/wood.pkl','rb'));O=pickle.load(open('/tmp/vi/out.pkl','rb'));DE=np.array(json.load(open('/tmp/vp/lay0.json'))['depth']);SZ=json.load(open('/mnt/project-files/world-surfaces/trees-v2/sizes.json'));PL=json.load(open('/tmp/vi/places.json'));Z=json.load(open('/tmp/vi/vine-zones.json'))
H,D,X0,Z0,ST=[W[k] for k in('H','D','X0','Z0','ST')];s2=lambda A,x,z,a=X0,b=Z0,s=ST:float(nd.map_coordinates(A,[[(x-a)/s],[(z-b)/s]],order=1,mode='nearest')[0])
Y=lambda x,z:s2(H,x,z);PD=lambda x,z:s2(D,x,z);DP=lambda x,z:s2(DE,x,z,-9120,2440,10);r=np.random.default_rng(12)
slope=lambda x,z:np.hypot(Y(x+4,z)-Y(x-4,z),Y(x,z+4)-Y(x,z-4))/8
OAK,BIR=1.9,1.22                                      # how far the crowns are lifted: the user asked for taller trees so that vines hang freely
def box(t):
    b='N2_'+t['n'].replace('Red','')+'_L1_Trunk';m,s=np.array(SZ[b]['middle']),np.array(SZ[b]['size']);c,si=np.cos(t['ry']),np.sin(t['ry']);R=np.array([[c,0,si],[0,1,0],[-si,0,c]]);e=np.array([t['k'],t['k']*t['lift'],t['k']]);t['mid']=(np.array(t['foot'])+R@(m*e)).tolist();t['size']=(s*e).tolist();return t
T=[];_A=[]
def onwall(x,z,p=0):
    if x>-7700 or z>4200:return False
    for w in W['WALLS']:
        a,l=w[3],w[4]/2;dx,dz=x-w[0],z-w[2];u=dx*np.cos(a)-dz*np.sin(a);v=dx*np.sin(a)+dz*np.cos(a)
        if np.hypot(max(abs(u)-l,0),max(abs(v)-1.65,0))<p:return True
    return False
sink=lambda x,z,k,f=9:float(np.clip(Y(x,z)-min(Y(x+np.cos(q)*f*k,z+np.sin(q)*f*k) for q in np.arange(12)*.5236),0,3.6))
for t in W['T']:T.append(dict(t,lift=OAK if 'Oak' in t['n'] else BIR if 'Birch' in t['n'] else 1,src='today'))
def newtree(n,x,z,k,lift=OAK,src='even'):t=dict(n=n,k=k,lift=lift,ry=float(r.uniform(0,6.28)),foot=[x,Y(x,z)-.5-sink(x,z,k),z],src=src,new=3);T.append(t);return t
def nt(x,z):
    global _A
    if len(_A)!=len(T):_A=np.array([t['foot'] for t in T])
    a=_A;d=np.hypot(a[:,0]-x,a[:,2]-z);i=int(d.argmin());return T[i],float(d[i])
# ---- tree houses -----------------------------------------------------------------------------------------
HT=[]
def house(t,face):HT.append((t,face))
e=np.array(PL['eye'])
house(newtree('RedForestOak1',-8161.7,3626.7,1.3,2.5,'house'),e);house(nt(-8121,3632)[0],e);house(newtree('RedForestOak3',-8262,3790,1.35,2.5,'house'),np.array([-8225,3770]));house(nt(-8071,3939)[0],np.array([-8100,3960]));house(nt(-7962,3946)[0],np.array([-7985,3905]));house(nt(-8140,3490)[0],np.array([-8100,3500]))
# ---- trees, evenly -------------------------------------------------------------------------------------
KR=['RedForestOak1','RedForestOak2','RedForestOak3','RedForestOak7'];KG=['ForestOak5','ForestOak2','ForestOak3','ForestOak6']
P=np.array([[t['foot'][0],t['foot'][2]] for t in T]);cand=r.uniform([-9110,2450],[-6210,5150],(190000,2));n0=len(T);pts=P.tolist()
mc=lambda A,c,a,b,q:nd.map_coordinates(A,[(c[:,0]-a)/q,(c[:,1]-b)/q],order=1,mode='nearest')
cand=cand[mc(DE,cand,-9120,2440,10)>.02];cd,cp=mc(DE,cand,-9120,2440,10),mc(D,cand,X0,Z0,ST);SL=np.hypot(*[g/ST for g in np.gradient(H)]);cs=mc(SL,cand,X0,Z0,ST);SEA=mc(W['bad'].astype(float),cand,X0,Z0,ST);ok=(cp>8.5)&(cs<1.1)&(SEA<.01);cand,cd=cand[ok],cd[ok]
BUF=np.empty((9000,2));BUF[:len(pts)]=pts;nb=len(pts);HX=np.array([h[0]['foot'] for h in HT])
for gap in(40,33):
    rr=r.random(len(cand))
    for (x,z),d,q in zip(cand,cd,rr):
        if q>min(1,d*1.15+.05):continue
        g=gap/(.35+.65*d)**.8
        if ((BUF[:nb,0]-x)**2+(BUF[:nb,1]-z)**2).min()<g*g or onwall(x,z,5) or np.hypot(x+8157,z-3652)<17 or np.hypot(HX[:,0]-x,HX[:,2]-z).min()<22:continue
        red=r.random()<np.clip(d*1.2-.35,0,.62);n=(KR if red else KG)[int(r.integers(4))] if r.random()<.9 else 'ForestBirch%d'%r.integers(1,4);k=float(r.uniform(1.02,1.38)*(.72+.28*d));newtree(n,float(x),float(z),k,OAK if 'Oak' in n else BIR);BUF[nb]=[x,z];nb+=1
# four more houses where none is near
GOOD=[t for t in T if 'Oak' in t['n'] and t['k']>1.08 and DP(t['foot'][0],t['foot'][2])>.9 and slope(t['foot'][0],t['foot'][2])<.5]
for _ in range(36):
    best=max((t for t in GOOD),key=lambda t:min(np.hypot(t['foot'][0]-h[0]['foot'][0],t['foot'][2]-h[0]['foot'][2]) for h in HT));a=r.uniform(0,6.28);house(best,np.array([best['foot'][0]+30*np.cos(a),best['foot'][2]+30*np.sin(a)]))
for t,_ in HT:t['lift']=2.5;t['house']=1
[box(t) for t in T]
# ---- stems ---------------------------------------------------------------------------------------------
sys.path[:0]=['/tmp/t6','/tmp/t5'];import os;os.chdir('/tmp/t5');import tree,kinds,trunk3;CAP={}
def stem(t,h):                                                        # where the stem is and how thick, h studs over the ground
    b=t['n'].replace('Red','')
    if b not in CAP:CAP[b]=trunk3.trunk(b,1)[0][0]
    V=CAP[b]*[t['k'],t['k']*t['lift'],t['k']];y=h+Y(t['foot'][0],t['foot'][2])-t['foot'][1];i=np.argsort(abs(V[:,1]-y)+.6*np.hypot(V[:,0],V[:,2]))[:12];c=np.median(V[i],0);rr=np.median(np.hypot(*(V[i]-c)[:,[0,2]].T));ca,sa=np.cos(t['ry']),np.sin(t['ry']);return np.array([t['foot'][0]+c[0]*ca+c[2]*sa,t['foot'][1]+y,t['foot'][2]-c[0]*sa+c[2]*ca]),float(np.clip(rr,.5,3.2))
PC=[];LG=[]                                                          # pieces; large things (x,z,kind)
def put(n,x,y,z,s=1,a=0,R=None):PC.append([n,round(float(x),2),round(float(y),2),round(float(z),2),round(float(s),3),round(float(a),3),None if R is None else np.round(R,4).tolist()])
for i,(t,f) in enumerate(HT):
    v=1+i%2;h=(23,28)[v-1];x,_,z=t['foot'];L=O[f'Ladder{v}']['near']['Paint']['V'];lf=L[L[:,1]<-h+1.5].mean(0);a0=np.arctan2(f[0]-x,f[1]-z)-np.arctan2(lf[0],lf[2]);best=None
    for da in np.r_[0,np.arange(1,13)*.26*np.resize([1,-1],12)]:
        a=a0+da;c,s=np.cos(a),np.sin(a);gx,gz=x+lf[0]*c+lf[2]*s,z-lf[0]*s+lf[2]*c;q=abs(da)+3*slope(gx,gz)+(4 if onwall(gx,gz,2.5) else 0)+(3 if PD(gx,gz)<1 else 0)+8*max(0,Y(x,z)+h*.72-(Y(gx,gz)+h))/h
        if best is None or q<best[0]:best=(q,a,gx,gz)
    _,a,gx,gz=best;y=Y(gx,gz)+h-.1;c,_r=stem(t,y-Y(x,z));[put(n,c[0],y,c[2],1,a) for n in(f'TreeHouse{v}',f'TreeHouse{v}Vines',f'Ladder{v}')];LG.append((x,z,'house'));t['deck']=y
yaw=np.arctan2(-PL['ahead'][0],-PL['ahead'][1]);x,y,z=PL['arch'];put('OldGate',x,Y(x,z)-.2,z,1,yaw);LG.append((x,z,'gate'))
for i,(x,y,z,h) in enumerate(PL['pillars']):put(f'BrokenColumn{1+i%3}',x,Y(x,z)-.1,z,1,i*1.9)
for w in W['WALLS']:
    if w[4]>12:LG.append((w[0],w[2],'wall'))
# ---- one large thing within sixty studs of anywhere ------------------------------------------------------------
gx,gz=np.meshgrid(np.arange(-9120,-6199,10.),np.arange(2440,5161,10.),indexing='ij');IN=DE>.42;Q=np.stack([gx[IN],gz[IN]],1);far=lambda:np.min([np.hypot(Q[:,0]-a,Q[:,1]-b) for a,b,_ in LG],0);f=far();print('before: farthest from a large thing',f.max().round(),'share within 60:',(f<60).mean().round(2))
def spot(x,z,rad=26,clr=6):
    b=None
    for _ in range(300):
        a,q=r.uniform(0,6.28),rad*r.random()**.5;u,v=x+np.cos(a)*q,z+np.sin(a)*q
        if PD(u,v)<clr or onwall(u,v,clr) or nt(u,v)[1]<clr+1 or DP(u,v)<.4:continue
        s=slope(u,v)*12+q*.3
        if b is None or s<b[0]:b=(s,u,v)
    return None if b is None else(b[1],b[2])
n_=0;THK=[]
while f.max()>58 and n_<420:
    x,z=Q[f.argmax()];p=spot(x,z);n_+=1
    if p is None:LG.append((x,z,'none'));f=np.minimum(f,np.hypot(Q[:,0]-x,Q[:,1]-z));continue
    x,z=p;k=('ruin','thicket','ruin')[n_%3]
    if k=='ruin':
        a=r.uniform(0,6.28);m=int(r.integers(2,4))
        for j in range(m):
            u,v=x+np.cos(a)*(j-(m-1)/2)*9.5+r.normal(0,.5),z+np.sin(a)*(j-(m-1)/2)*9.5+r.normal(0,.5)
            if PD(u,v)>3 and nt(u,v)[1]>4.5:put(f'BrokenColumn{1+(j+n_)%3}',u,Y(u,v)-.3-slope(u,v)*2,v,r.uniform(1.15,1.5),r.uniform(0,6.28))
    else:THK.append((x,z))
    LG.append((x,z,k));f=np.minimum(f,np.hypot(Q[:,0]-x,Q[:,1]-z))
print('large things',collections.Counter(k for *_,k in LG),'farthest',f.max().round(),'within 60:',(f<60).mean().round(3))
# ---- bows from tree to tree --------------------------------------------------------------------------------
BW={n:O[n]['near']['Paint']['V'] for n in('VineBow1','VineBow2','VineBow3')};EN={n:(V[np.argsort(V[:,0])[:10]].mean(0),V[np.argsort(-V[:,0])[:10]].mean(0)) for n,V in BW.items()};SP={n:np.linalg.norm(b-a) for n,(a,b) in EN.items()};SPAN={n:[float(SP[n]),*((a+b)/2).tolist()] for n,(a,b) in EN.items()};ROPE={n:np.array([V[abs(V[:,0]-x)<1.5].mean(0) for x in np.linspace(V[:,0].min()+1,V[:,0].max()-1,15)]) for n,V in BW.items()};SPANS=[];C=[t for t in T if 'Oak' in t['n'] and DP(t['foot'][0],t['foot'][2])>.3];pr=[]
from scipy.spatial import cKDTree
CX=np.array([[c['foot'][0],c['foot'][2]] for c in C])
for i,j in cKDTree(CX).query_pairs(50):
    d=np.hypot(*(CX[i]-CX[j]))
    if d>20:pr.append((i,j,d))
r.shuffle(pr);grid=collections.Counter();deg=collections.Counter();HO=[]
def bow(A,B,d):
    ha,hb=r.uniform(19,31,2);(ca,ra),(cb,rb)=stem(A,ha),stem(B,hb)
    if abs(ca[1]-cb[1])>.55*d:hb=np.clip(ca[1]-Y(B['foot'][0],B['foot'][2]),14,38);cb,rb=stem(B,hb)
    if abs(ca[1]-cb[1])>.7*d or any('deck' in t and abs(c[1]-t['deck']-5)<9 for t,c in((A,ca),(B,cb))):return False
    u=(cb-ca)*[1,0,1];u/=np.linalg.norm(u);a,b=ca+u*ra*.7,cb-u*rb*.7;l=np.linalg.norm(b-a);n=min(SP,key=lambda n:abs(SP[n]-l)+r.uniform(0,7));s=l/SP[n]
    x_=(b-a)/l;z_=np.cross(x_,[0,1,0]);z_/=np.linalg.norm(z_);y_=np.cross(z_,x_);R=np.stack([x_,y_,z_],1);q=(a+b)/2-R@(np.array(SPAN[n][1:])*s);P_=q+(ROPE[n]*s)@R.T;low=min(p[1]-Y(p[0],p[2]) for p in P_)
    if low<9.2:return False                            # nobody fights with a vine in the face
    LOW.append(low);SPANS.append([*np.round(a,1).tolist(),*np.round(b,1).tolist(),int(n[-1])]);return True
LOW=[]
for i,j,d in pr:
    i,j=int(i),int(j);A,B=C[i],C[j];mx,mz=(A['foot'][0]+B['foot'][0])/2,(A['foot'][2]+B['foot'][2])/2;want=(4.5 if PD(mx,mz)<45 else 2.6)*DP(mx,mz)**1.3;k=(int(mx//70),int(mz//70))
    if grid[k]>=round(want*.49+r.uniform(-.3,.6)) or deg[i]>3 or deg[j]>3:continue
    if bow(A,B,d):grid[k]+=1;deg[i]+=1;deg[j]+=1
for w in W['WALLS']:HO.append(['WoodWall',[w[0],w[1],w[2]],[w[4],w[5],3.3],w[3],None])
W['T2']=T;W['SPANS']=SPANS;W['SPAN']=SPAN;print('vines from tree to tree',len(SPANS),'lowest over the ground',min(LOW),np.median(LOW));W['THK']=THK;W['LG']=LG;pickle.dump(W,open('/tmp/vp/wood2.pkl','wb'));json.dump(PC,open('/tmp/vp/pieces.json','w'));json.dump(HO,open('/tmp/vp/hosts.json','w'))
print('trees',collections.Counter(t['src'] for t in T),'pieces',collections.Counter(p[0] for p in PC));a=np.array([[t['foot'][0],t['foot'][2]] for t in T]);print('from a spot in the wood to the nearest tree: middle %.0f, worst %.0f'%(np.median(q:=cKDTree(a).query(Q)[0]),q.max()))
