"""python3 view_alive.py LUAU SCALE PLACE KIND OUT.jpg [side: how far off the diver is, in lengths] : a living animal on its road in its own place, a diver near it whom it has seen, in the place's own water and light"""
import sys,os,json,re; A_=sys.argv[:]; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(H,'../game-animals')); sys.argv=['strobe']
import strobe as ST,living; from scipy.spatial import cKDTree
src=open(H+'/view_place.py').read().split('for l in A[2:]:')[0]; sys.argv=['v',A_[2]]; exec(compile(src.replace('__file__',repr(H+'/view_place.py')),'view_place','exec'))
luau,l,kind,out=A_[1],A_[3],A_[4],A_[5]; L=living.LONG[kind]; Q=ST.Q; back=kind=='kraken'
S=open(H+'/../DivePlaces.lua').read(); a_=re.search(r'id = "%s",.*?\n\t\tanimals = \{(.*?)\n\t\tfilm'%l,S,re.S)[1]; kinds=re.findall(r'kind = "(\w+)"',a_); sizes=[float(x) for x in re.findall(r'size = ([\d.]+)',a_)]; roads=json.load(open(H+'/roads.json'))[l]; n=kinds.index(kind); size=sizes[n]; L*=size
W=open(H+'/../SeaAnimalWill.lua').read(); shy=float(re.search(r'\t%s = \{.*?shy = (\d+)'%kind,W,re.S)[1]); off=max(float(A_[6]) if len(A_)>6 else .7,(shy+living.LONG[kind]*.35+3)/L if shy else 0)*L
J=json.load(open(f'/tmp/gp/{l}.json')); d=np.load(f'/tmp/gp/{l}.npz'); T=np.concatenate([d[p['name']+'_P'] for p in J['pieces'] if p['kind']!='roof']).reshape(-1,3,3).astype(float); r=np.random.default_rng(1); ar=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2; k=np.repeat(np.arange(len(T)),np.minimum(300,np.ceil(ar*2)).astype(int)); K_=cKDTree(np.einsum('ij,ijk->ik',r.dirichlet((1,1,1),len(k)),T[k]))
rec=living.record(luau,[dict(kind=kind,road=roads[n],seconds=70,fps=10,seed=3,size=size)])[0]; C0=J['camera']; v0=unit(V(*C0['look'])-V(*C0['cam'])); best=None
free=lambda p:K_.query(p)[0]; clear=lambda a,b:min(free(a+(b-a)*t) for t in np.linspace(0,1,14))
for f in range(60,690,8):
    p=Q@rec['at'][f]; h=Q@rec['rot'][f]@V(-1. if 0 else 1,0,0)
    for side in (1,-1):
        s=unit(V(-h[1],h[0],0))*side
        for ahead in (.35,.7):
            div=p+unit(h*ahead+s+V(0,0,.15))*off
            if free(div)<4: continue
            for el in (-.05,.15,.4):
                for sw in (-.7,-.2,.3,.8):
                    ends=np.array([p-h*L*.5*(1 if not back else 1),p+h*L*.5,div]); m=(ends.min(0)+ends.max(0))/2; dr=unit(s*.75*(-1 if sw<0 else 1)+h*abs(sw)*1.+V(0,0,el)); cam=m+dr*(max(np.linalg.norm(np.cross(ends-m,dr),axis=1))*1.18/.5+5)
                    if free(cam)<4 or cam[2]<2: continue
                    vis=min(clear(cam,p),clear(cam,div),clear(cam,p+h*L*.4),clear(cam,p-h*L*.4))
                    if vis<2: continue
                    vw=unit(m-cam); ap=abs(np.dot(unit(div-p),vw)); sc=np.dot(vw,v0)*1.6+min(vis,6)*.1-ap*1.5-abs(np.dot(h,vw))*1.+min(free(m),14)*-.03
                    if best is None or sc>best[0]: best=(sc,f,div,cam,m)
sc,f,div,cam,m=best; print(l,kind,'score',round(sc,2),'at',f/10,'diver',np.round(div,1),'off',round(off,1),flush=True)
rec=living.record(luau,[dict(kind=kind,road=roads[n],seconds=f/10+.05,fps=60,seed=3,size=size,eye=list(Q.T@div))])[0]
new(); mats=[]; LAMPS[:]=[]; STREAMS[:]=[([V(*p) for p in q[0]],*q[1:]) for q in J['streams']]
for p in J['pieces']: q=p['name']; o=tex(q,'/tmp/gp',d[q+'_P'].reshape(-1,3),d[q+'_N'].reshape(-1,3),d[q+'_UV'].reshape(-1,2),mats); o.visible_shadow=p['kind']!='roof'
a=Animal(kind); q=np.load(f'/tmp/ga/{kind}.npz'); P,N=ST.place(a,rec['turns'][-1],V(0,0,0),rec['rot'][-1]); P=P*size+Q@rec['at'][-1]; P2,N2=ST.double(q['both'],P,N); uv=q['UV'].reshape(-1,2); b=np.repeat(q['both'],3); tex(kind,'/tmp/ga',P2,N2,np.r_[uv,uv[b].reshape(-1,3,2)[:,::-1].reshape(-1,2)],mats)
to=(Q@rec['at'][-1])-div; swim(tuple(div),float(np.degrees(np.arctan2(to[1],to[0])))+35*(1 if np.dot(np.cross(to,cam-div),V(0,0,1))>0 else -1),float(np.degrees(np.arcsin(unit(to)[2])))*.5,J['swim'][0][3] if J['swim'] else None)
LAMPS[:]=[(V(*p),V(*c),rr,qq) for p,c,rr,qq in J['lamps'] if all(np.linalg.norm(V(*p)-V(*s_[0]))>7 for s_ in J['swim'])]; w=J['water']; mats.append(material())
for mm in mats: PL.material=lambda mm=mm:mm; waterize(w['cols'],w['dist'],w['near'],w['mist'])
KEY=chr(945+sorted(living.LONG).index(kind)); c=C0; picture(KEY,c['cols'],tuple(cam),tuple(m),float(A_[7]) if len(A_)>7 else 35,c['shafts'],c['motes'],('#000000',.4),c['amb'],c['sun'],c['suncol'],tuple(c['rot'])); Image.open(f'/tmp/sa/place_{KEY}.jpg').save(out,quality=93)
