"""GoddessStage.lua against the film: every bone of every coil and every eye"""
import json,subprocess,sys,numpy as np
src=open('/home/user/Elysium/roblox/leviathans/GoddessStage.lua').read().replace('--!strict','').replace('export type','type')
T=[1,3,4.75,6,7.25,8,9.5,12]
t='local S=(function()\n'+src+'\nend)()\nfor _,t in {'+','.join(map(str,T))+'} do local o={} for _,c in S.coils(t) do for i=1,24 do local p,a,u=c.places[i],c.aims[i],c.ups[i]; table.insert(o,string.format("%f,%f,%f,%f,%f,%f,%f,%f,%f",p.x,p.y,p.z,a.x,a.y,a.z,u.x,u.y,u.z)) end end print("C",table.concat(o,",")) o={} for _,e in S.eyes(t) do table.insert(o,string.format("%f,%f,%f,%f,%f,%f,%f",e.at.x,e.at.y,e.at.z,e.size,e.yaw,e.pitch,e.open)) end print("E",table.concat(o,",")) end\nlocal c=os.clock() for i=1,200 do S.coils(i*.07) S.eyes(i*.07) end print("ms",(os.clock()-c)*5)'
open('/tmp/st.luau','w').write(t);r=subprocess.run(['/tmp/luau/luau','/tmp/st.luau'],capture_output=True,text=True);L=[l.split('\t') if '\t' in l else l.split(' ',1) for l in r.stdout.splitlines()]
if r.stderr: print(r.stderr[:900])
order=['1','7','3_1','0_1','9_1','5_1','2_1','8_1','0','3','5','2','1_1','6_1','9','6','8','4','7_1','4_1']
z=np.array(json.load(open('/tmp/L/out/deep.json'))['bones'])
for i,tt in enumerate(T):
    d=json.load(open(f'/tmp/L/t1/gd/blessing_{tt:.2f}.json'));deep=[x for x in d if 'deep' in x['name']];A=np.array([float(v) for v in L[2*i][1].split(',')]).reshape(20,24,9);w=[]
    for k,n in enumerate(order):
        c,_,two=n.partition('_');M=np.array(deep[1 if two else 0]['D']).reshape(-1,4,4)[int(c)*24:int(c)*24+24];b=np.c_[z[int(c)*24:int(c)*24+24],np.ones(24)];p=np.einsum('ni,nij->nj',b,M)[:,:3]
        yax=M[:,1,:3]/np.linalg.norm(M[:,1,:3],axis=1,keepdims=True);w.append((np.linalg.norm(p-A[k,:,:3],axis=1).max(),np.degrees(np.arccos(np.clip((yax*A[k,:,6:]).sum(1),-1,1))).max()))
    E=np.array([float(v) for v in L[2*i+1][1].split(',')]).reshape(-1,7);balls=[np.array(x['obj']).reshape(4,4)[3,:3] for x in d if x['name'].startswith('ball')];ed=[min(np.linalg.norm(E[:,:3]-q,axis=1)) for q in balls]
    w=np.array(w);print(tt,'worst place',w[:,0].max().round(1),'on',order[w[:,0].argmax()],'median',np.median(w[:,0]).round(2),'twist',w[:,1].max().round(1),'eyes',np.round(ed,1).max() if ed else '-')
print(L[-1])
