import sys,collections,pickle
sys.path.insert(0,'/tmp');import rbx,numpy as np
p=rbx.Place('/tmp/p31.rbxl'); out=[]
for cn in('Part','WedgePart','MeshPart','UnionOperation','CornerWedgePart'):
    a=p.arr(cn,'CFrame')
    if a is None: continue
    R,T=a; S=p.arr(cn,'size'); S=S if S is not None else p.arr(cn,'Size'); refs=p.refs[cn]
    tr=p.prop(cn,'Transparency'); col=None
    for k in('Color3uint8','Color'):
        try: col=p.prop(cn,k)
        except Exception: col=None
        if col: break
    for i,r in enumerate(refs): out.append((cn,int(r),T[i].astype('f4'),R[i].astype('f4'),np.array(S[i],'f4'),(tr or {}).get(r,0),(col or {}).get(r)))
par={o[1]:p.path(o[1]) for o in out}
out=[(o[0],par[o[1]])+o[2:] for o in out if par[o[1]].startswith('Workspace')]
pickle.dump(out,open('/tmp/q/world.pkl','wb')); print(len(out),out[5])
c=collections.Counter('.'.join(o[1].split('.')[1:5]) for o in out if any(k in o[1].lower() for k in('tree','forest','grove','trunk'))); print(c.most_common(50))
