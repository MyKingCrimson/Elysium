import re,base64
exec(open('/tmp/rw/plan.py').read().split("if __name__")[0])
t=open('/tmp/rw/n9/ReplicatedStorage.Below.lua').read()
ISL=[(m[0],m[1],[float(v) for v in m[2].split(',')]) for m in re.findall(r'name = "(\w+)", title = "([^"]+)", arrive = Vector3.new\(([^)]*)\)',t)]
M=16; OUT={}; R2={}
def around(n):
    m=d['col']&(np.array([True]*len(d['P'])))
    return m
pre={}
for i in np.nonzero((d['P'][:,1]<-2000)&d['col'])[0]:
    a=name(i).split('.')
    if len(a)>1 and a[1].startswith('Below_'): pre.setdefault(a[1][6:],[]).append(i)
for n,title,at in ISL:
    ids=np.array(pre.get(n,[])); base=-6400 if at[1]<-5000 else -3000
    w=[]
    for i in ids:
        h=np.abs(d['R'][i])@d['size'][i]/2; p=d['P'][i]
        if p[1]-h[1]<base+8 and p[1]+h[1]>base-12: w.append((p-h,p+h))
    lo=np.min([a for a,b in w],0); hi=np.max([b for a,b in w],0)
    c=M if base==-3000 else 64
    x0,x1=np.floor(lo[0]/c)*c-c,np.ceil(hi[0]/c)*c+c; z0,z1=np.floor(lo[2]/c)*c-c,np.ceil(hi[2]/c)*c+c
    X,Z,B,who=solid(x0,x1,z0,z1,[(base-12,base+8)],c)
    OUT[n]=dict(x0=int(x0),z0=int(z0),w=B.shape[2],h=B.shape[1],c=c,base=base,bits=B[0]); print(n,base,B.shape[1:],'%.2f'%B[0].mean(),[int(v) for v in(x0,x1,z0,z1)],sorted(who,key=lambda k:-who[k])[:4])
    # berths
    if base==-6400: continue
    s=S; a,b=at[0]-800,at[2]-800
    a,b=np.floor(a/160)*160,np.floor(b/160)*160; N=180
    _,_,B2,_=solid(a,a+N*s,b,b+N*s,[(base-12,base+60),(base-26,base+110)],s)
    xs=a+(np.arange(N)+.5)*s; zs=b+(np.arange(N)+.5)*s
    # physics depth from the coarse masks of every island
    dep=np.full((N,N),40.0)
    for o in OUT.values():
        if o['base']!=base: continue
        P=np.pad(o['bits'],4); e=nd.distance_transform_edt(~P)*o['c']-o['c']/2; e=np.where(P,-o['c']/2,e)
        u=(xs-o['x0'])/o['c']-.5+4; v=(zs-o['z0'])/o['c']-.5+4; U,V=np.meshgrid(u,v)
        q=nd.map_coordinates(e,[V,U],order=1,cval=99,mode='constant'); dep=np.minimum(dep,np.clip(q*1.5,-10,40))
    OUT[n]['dep']=None
    ok={c2:(dep>HULL[c2][2]+2.5)&~B2[1 if c2!='S' else 0] for c2 in 'SMG'}
    edge=np.zeros((N,N),bool); edge[:3]=edge[-3:]=edge[:,:3]=edge[:,-3:]=True
    R2[n]=plan(n,a,b,ok,edge&(dep>=40),(at[0],at[2]))
json.dump(R2,open('/tmp/rw/below.json','w'))
pickle.dump(OUT,open('/tmp/rw/rocks.pkl','wb'))
print('bytes',sum(o['bits'].size for o in OUT.values())//6)
