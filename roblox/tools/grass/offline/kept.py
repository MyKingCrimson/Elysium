import sys,collections
sys.path.insert(0,'/tmp');import rbx,numpy as np,pickle
p=rbx.Place('/mnt/project-files/smooth/backups/Elysium Playtest 24dec.after-safety-net 1jan 2154.rbxl')
P=[("Vessina",-6214,1631,789,628),("Auramvale",-3919,-1299,600,788),("Astorre",-5230,-6915,631,660),("Lumengard",-2634,4925,926,926),("Siren",4028,-3477,529,609),("Arrendell",1557,6439,613,617),("Storm",-17223,-4866,564,564),("Kairos",11954,8022,664,664),("Hearthholm",-6831,4786,330,330),("Brewham",-6566,-3067,300,300),("Riverside",-433,-324,160,160),("Orchard",1534,-2742,160,160),("Watchfort",-2233,1164,150,150)]
rows=[]
for cn in('Part','WedgePart','MeshPart','UnionOperation','CornerWedgePart'):
    R,T=p.arr(cn,'CFrame') if p.arr(cn,'CFrame') else (None,None)
    if R is None: continue
    S=p.arr(cn,'size'); S=S if S is not None else p.arr(cn,'Size')
    refs=p.refs[cn]
    for (n,x,z,hx,hz) in P:
        for i in np.nonzero((abs(T[:,0]-x)<hx+60)&(abs(T[:,2]-z)<hz+60))[0]:
            q=p.path(int(refs[i]))
            if q.startswith('Workspace.ElysiumMap'):
                e=np.abs(R[i])@np.array(S[i])
                rows.append((n,cn,q,*T[i],*e))
pickle.dump(rows,open('/tmp/q/rows.pkl','wb')); print(len(rows))
c=collections.defaultdict(collections.Counter)
for r in rows: c[r[0]]['.'.join(r[2].split('.')[2:4])]+=1
for n in c: print(n,sum(c[n].values()),c[n].most_common(14))
