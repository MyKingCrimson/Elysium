import json,pickle,re,numpy as np,collections
from scipy import ndimage as nd
F=json.load(open('/tmp/vp/m4/vine/field.json'));SZ=json.load(open('/mnt/project-files/world-surfaces/trees-v2/sizes.json'))
M=860;G=np.fromfile('/tmp/vp/m4/vine/ground4.bin','<f4').reshape(M,M).T.astype(float);bad=np.isnan(G);H=G[tuple(nd.distance_transform_edt(bad,return_distances=False,return_indices=True))];H=nd.gaussian_filter(H,.6);X0,Z0,ST=F['X0']+2,F['Z0']+2,4.
print('groups',collections.Counter(t['g'] for t in F['trees']));T=[];miss=collections.Counter()
for t in F['trees']:
    k=re.sub('T[0-9a-f]{6}$','',re.sub('^(Elven|Golden|Working|Hollow|Vine)_','',t['k']));b='N2_'+k.replace('Red','')+'_L1_Trunk'
    if b not in SZ or not(-9300<t['p'][0]<-6000):miss[k]+=1;continue
    s,m=np.array(SZ[b]['size']),np.array(SZ[b]['middle']);sz=np.array(t['s']);R=np.array(t['R']).reshape(3,3);f=sz[0]/s[0];l=sz[1]/s[1]/f;foot=np.array(t['p'])-R@(m*[f,f*l,f]);T.append(dict(n=k,foot=foot.tolist(),k=float(f),lift=float(l),ry=float(np.arctan2(R[0,2],R[2,2])),new=0,mid=t['p'],size=t['s'],own='Vine_' in t['k'],g=t['g']))
print('trees',len(T),'left out',miss,'lift',np.percentile([t['lift'] for t in T],[0,10,50,90,100]).round(2),'k',np.percentile([t['k'] for t in T],[0,50,100]).round(2),'own',sum(t['own'] for t in T))
W=[w for w in F['ways'] if re.search(r'WindingWays.Walk|Wood5?\.Walk|HeldWays|Roads|WoodRepair',w[0])]
XX,ZZ=np.meshgrid(X0+np.arange(M)*ST,Z0+np.arange(M)*ST,indexing='ij');D=np.full((M,M),99.);P=[]
for w in W:
    _,x,y,z,sx,sy,sz,a=w[:8];c,s=np.cos(a),np.sin(a);P.append(dict(c=[x,y,z],s=[sx,sy,sz],m=[[c,0,s],[0,1,0],[-s,0,c]]))
    r=np.hypot(sx,sz)/2+70;i0,i1=np.clip([(x-r-X0)/ST,(x+r-X0)/ST+1],0,M).astype(int);j0,j1=np.clip([(z-r-Z0)/ST,(z+r-Z0)/ST+1],0,M).astype(int);dx,dz=XX[i0:i1,j0:j1]-x,ZZ[i0:i1,j0:j1]-z;u=abs(dx*c-dz*s)-sx/2;v=abs(dx*s+dz*c)-sz/2;D[i0:i1,j0:j1]=np.minimum(D[i0:i1,j0:j1],np.hypot(np.maximum(u,0),np.maximum(v,0)))
c=collections.Counter('.'.join(w[0].split('.')[:3]) for w in W);print(c.most_common(12))
c=collections.Counter('.'.join(w[0].split('.')[:3]) for w in F['things']);print([q for q in c.most_common(400) if re.search('Vine?Wood|Vine.*Wood',q[0])][:60])
ST_=[[w[1],w[2],w[3],w[7],w[4],w[5],w[6],w[0].split('.')[-1]] for w in F['things'] if re.search(r'MossWall|WoodWall|Hut|SummerH|MossRock|Boulder|Wagon|Press|Cask|FallenLog|Stump|LaidTable',w[0]) and 'Vine' in w[0]]
print(collections.Counter(q[7] for q in ST_));WALLS=[[float(v) for v in l.strip().split(',')[1:8]] for l in open('/mnt/project-files/world-surfaces/trees-v3/studio/2-vine-wood.lua') if l.startswith('W,')]
pickle.dump(dict(H=H,D=D,X0=X0,Z0=Z0,ST=ST,N=M,T=T,WALLS=WALLS,PATH=P,THING=ST_,bad=bad),open('/tmp/vp/wood.pkl','wb'))
