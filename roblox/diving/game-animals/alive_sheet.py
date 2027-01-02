"""python3 alive_sheet.py LUAU KIND PLACE OUTDIR T0 T1 : three stills of one animal: old (five moments of the former swim), new (five moments of the living one), road (the living one at six spots of its own road through PLACE, seen from above)"""
from strobe import *
luau,name,where,out,t0,t1=A[1:7]; t0,t1=float(t0),float(t1); H=os.path.dirname(os.path.abspath(__file__)); l=living.LONG[name]; N=5
S=open(H+'/../DivePlaces.lua').read(); import re,json
A_=re.search(r'id = "%s",.*?\n\t\tanimals = \{(.*?)\n\t\tfilm'%where,S,re.S)[1]; kinds=re.findall(r'kind = "(\w+)"',A_); road=np.array(json.load(open(H+'/../game-places/roads.json'))[where][kinds.index(name)]); pace=float(re.search(r'\t%s = \{\n\t\tpace = ([\d.]+)'%name,open(H+'/../SeaAnimalWill.lua').read())[1])
long=np.linalg.norm(np.diff(np.r_[road,road[:1]],axis=0),axis=1).sum()*1.03; whole=long/pace
rec=living.record(luau,[dict(kind=name,road=road,seconds=max(t1,whole)+1,fps=30,seed=3)])[0]
a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]; W,HH=560,360; SOFT=len(A)>7; back=name=='kraken'
def cell(P,h,path):
    h=unit(V(h[0],h[1],0)); s=V(-h[1],h[0],0); c=(P.min(0)+P.max(0))/2; dr=unit(h*.45-s+V(0,0,1.15 if living_yaw(name) else .5)); shoot(path,tuple(c+dr*l*1.72),tuple(c),50,(W,HH),6); return Image.open(path).convert('RGB')
for kind in ('old','new'):
    R=Image.new('RGB',(W*N,HH))
    for i,t in enumerate(np.linspace(t0,t1,N)):
        f=int(t*30)
        if kind=='new': P=put(o,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]); h=Q@rec['rot'][f]@V(1,0,0)
        else: P=put(o,a,d,a.angles(t),V(0,0,0),np.eye(3)); h=V(1,0,0)
        R.paste(cell(P,h,f'/tmp/ga/_a{os.getpid()}.png'),(W*i,0))
    R.save(f'{out}/{name}_{kind}.jpg',quality=93)
every=[]; n=min(6,int(long/(l*1.2)))
for i in range(n):
    far=np.r_[0,np.cumsum(np.linalg.norm(np.diff(rec['at'],axis=0),axis=1))]; f=int(np.searchsorted(far,long*i/n)); f=min(f,len(far)-1); q=o if i==0 else o.copy()
    if i: q.data=o.data.copy(); bpy.context.collection.objects.link(q)
    every.append(put(q,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]))
c=bpy.data.curves.new('road','CURVE'); c.dimensions='3D'; c.bevel_depth=.3; s=c.splines.new('POLY'); pts=(rec['at'][:int(whole*30)+30:6]@Q.T); s.points.add(len(pts)-1); s.points.foreach_set('co',np.c_[pts,np.ones(len(pts))].ravel()); ob=bpy.data.objects.new('road',c); bpy.context.collection.objects.link(ob)
B=np.concatenate(every); lo,hi=B.min(0),B.max(0); m=(lo+hi)/2; D=max(hi[0]-lo[0],(hi[1]-lo[1])*1.5)*1.22; shoot(f'{out}/{name}_road.png',tuple(m+V(.02,-.5,1)*D),tuple(m),38,(1000,660),6)
