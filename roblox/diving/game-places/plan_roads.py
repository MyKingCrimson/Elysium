"""python3 plan_roads.py [letters] : finds for every animal of a place a closed road through free water, near the spot it was placed at, wide enough for its body and never tighter than it can bend
-> roads.json {letter: [[x,y,z]*16 per animal]} in the place's own studs (the game's axes); out_luau.py writes them into DivePlaces.lua"""
import json,os,re,sys,numpy as np; from scipy.ndimage import distance_transform_edt,map_coordinates
from scipy.spatial import cKDTree; from multiprocessing import Pool
H=os.path.dirname(os.path.abspath(__file__)); S=open(os.path.join(H,'../DivePlaces.lua')).read(); OUT=os.path.join(H,'roads.json'); CELL=1.5; N=16
SIZE=dict(cobbleshark=(28.6,13.6,3.5),seal=(29.5,11.5,6.6),ray=(40.3,24.7,8),thresher=(38.7,16.1,9),saltdrake=(41.5,14.4,7.8),viper=(49.6,7.6,13),whale=(65.3,25.3,15.8),kraken=(35.9,20.6,20.7),caskbreaker=(27.3,10.9,7.5))
BEND=dict(cobbleshark=.34,seal=.34,ray=.4,thresher=.42,saltdrake=.36,viper=.3,whale=.4,kraken=.45,caskbreaker=.5)          # tightest circle, in lengths of the body
RISE=dict(cobbleshark=3,seal=14,ray=10,thresher=10,saltdrake=8,viper=7,whale=9,kraken=8,caskbreaker=6)                                                    # studs it likes to rise and sink on its way
def animals(i):
    a=re.search(r'id = "%s",.*?\n\t\tanimals = \{(.*?)\n\t\tfilm'%i,S,re.S)[1]; return [(m[1],np.array([float(v) for v in m[2].split(',')])[:3],float(m[3])) for m in re.finditer(r'kind = "(\w+)", at = CFrame\.new\(([^)]*)\), size = ([\d.]+)',a)]
def points(p): # many candidates at once: (k, 11) -> (k, 96, 3)
    cx,cy,cz,r,el,yaw,tilt,w2,a2,w3,a3=p.T[:,:,None]; t=np.linspace(0,2*np.pi,96,endpoint=False)[None]; q=r*(1+w2*np.sin(2*t+a2)+w3*np.sin(3*t+a3)); x,z=q*np.cos(t)*el,q*np.sin(t)/np.sqrt(el); return np.stack([cx+x*np.cos(yaw)-z*np.sin(yaw),cy+tilt*(np.sin(t+a2)+.4*np.sin(2*t+a3)),cz+x*np.sin(yaw)+z*np.cos(yaw)],-1)
def plan(i):
    import trimesh
    out=[]; A=animals(i)
    if not A: return i,[],''
    sc=trimesh.load(f'/mnt/project-files/diving/game-models/Place_{i}.glb',process=False); g=sc.to_geometry(); P=trimesh.sample.sample_surface(g,900000,seed=1)[0]; lo=np.array([-122,g.bounds[0][1]-2,-122.]); top=-float(re.search(r'id = "%s".*? y = ([-\d.]+)'%i,S)[1])-5; hi=np.array([122,95,122.]); P=P[(P>lo).all(1)&(P<hi).all(1)]; n=np.ceil((hi-lo)/CELL).astype(int); G=np.ones(n,bool); k=((P-lo)/CELL).astype(int); G[tuple(k.T)]=False
    low=np.full((n[0],n[2]),n[1]); np.minimum.at(low,(k[:,0],k[:,2]),k[:,1]); G&=np.arange(n[1])[None,:,None]>=np.where(low<n[1],low,0)[:,None,:]                        # under the ground is not free
    G&=(lo[1]+np.arange(n[1])*CELL)[None,:,None]<top                                                # nor is the swell
    text=''; roads=[]; r=np.random.default_rng(5)
    for kind,at,size in A:
        L,Wd,Ht=np.array(SIZE[kind])*size; need=Wd*.5+1.2; D=distance_transform_edt(G,sampling=(CELL,CELL*Wd/Ht,CELL)); best=None
        def score(p):
            q=points(p); f=map_coordinates(D,((q-lo)/CELL).reshape(-1,3).T,order=1,mode='constant',cval=0).reshape(q.shape[:2]); v=np.roll(q,-1,1)-np.roll(q,1,1); u=np.roll(q,-1,1)+np.roll(q,1,1)-2*q; h=v[...,[0,2]]/2; w=u[...,[0,2]]; side=h[...,0]*w[...,1]-h[...,1]*w[...,0]; both=np.minimum((side>0).mean(1),(side<0).mean(1)); rise=q[...,1].max(1)-q[...,1].min(1); tight=(np.linalg.norm(h,axis=2)**3/np.maximum(np.abs(side),1e-6)).min(1); steep=(np.abs(v[...,1])/np.maximum(np.linalg.norm(v[...,[0,2]],axis=2),1e-6)).max(1); away=np.linalg.norm((q-at)*[1,1.5,1],axis=2).min(1); long=np.linalg.norm(np.diff(q,axis=1),axis=2).sum(1); c=f.min(1)
            for o,nd in roads: d=np.linalg.norm(q[:,::4,None]-o[None,None,::3],axis=3).min((1,2)); c=np.minimum(c,(d-nd)*1.)
            return 6*np.minimum(c/need,1.25)-40*np.maximum(0,1-c/need)+np.minimum(0,tight/(BEND[kind]*L)-1)*12-np.maximum(0,steep-.3)*10-away/9+np.minimum(long/(L*7),1)*1.5+np.minimum(both/.24,1)*3+np.minimum(rise/RISE[kind],1),c,tight,long,away
        def draw(m): return np.c_[at[0]+r.uniform(-1.3,1.3,m)*L,at[1]+r.uniform(-5,16,m),at[2]+r.uniform(-1.3,1.3,m)*L,np.minimum(r.uniform(.5,1.6,m)*L,r.uniform(35,80,m)),r.uniform(1,1.7,m),r.uniform(0,np.pi,m),r.uniform(0,7,m),r.uniform(.05,.5,m),r.uniform(0,6.3,m),r.uniform(.03,.3,m),r.uniform(0,6.3,m)]
        p=draw(24000); s=np.concatenate([score(x)[0] for x in np.array_split(p,24)]); p=p[np.argsort(-s)[:60]]
        for step in (1,.5,.25,.12):
            q=(p[:,None]+r.normal(size=(60,60,11))*step*np.array([6,3,6,4,.15,.25,1.5,.06,.5,.05,.5])).reshape(-1,11); q[:,3]=np.clip(q[:,3],.3*L,82); q[:,4]=np.clip(q[:,4],.8,2); q[:,7]=np.clip(q[:,7],0,.6); q[:,9]=np.clip(q[:,9],0,.4); q=np.r_[p,q]; s=np.concatenate([score(x)[0] for x in np.array_split(q,6)]); p=q[np.argsort(-s)[:60]]
        s,c,t,l,a=[x[0] for x in score(p[:1])]; q=points(p[:1])[0]; roads.append((q,need*.9)); out.append(np.round(q[::6],2).tolist()); text+=f'{i} {kind:12s} top {top:.0f} was {at[1]:.0f} x{size} clear {c:.1f} of {need:.1f}, tightest {t/L:.2f} lengths, {l:.0f} studs round, {a:.1f} from its spot, height {q[:,1].min():.0f}..{q[:,1].max():.0f}\n'
    return i,out,text
if __name__=='__main__':
    R=json.load(open(OUT)) if os.path.exists(OUT) else {}
    with Pool(3) as p:
        for i,o,t in p.imap_unordered(plan,sys.argv[1].strip('-') if len(sys.argv)>1 else 'ABCDEFGHIJKLMNOPQ'): print(t,end='',flush=True); R[i]=o
    json.dump(dict(sorted(R.items())),open(OUT,'w')); f=lambda v:f'{v:.1f}'.rstrip('0').rstrip('.') if abs(v)>=.05 else '0'
    for i,roads in R.items():                                                                                              # and into the places
        a=re.search(r'id = "%s",.*?\n\t\tanimals = \{(.*?)\n\t\tfilm'%i,S,re.S); k=iter(roads); b=re.sub(r'(drift = Vector3\.new\([^)]*\)) \}',lambda m:m[1]+', road = { '+', '.join('Vector3.new(%s)'%', '.join(map(f,p)) for p in next(k))+' } }',re.sub(r', road = \{[^}]*\}','',a[1])); S=S[:a.start(1)]+b+S[a.end(1):]
    open(os.path.join(H,'../DivePlaces.lua'),'w').write(S)
