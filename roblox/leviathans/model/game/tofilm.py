"""game meshes back into the film engine, to compare: out/g_thalasys, out/g_deep (two coils used ten times, as in the game)"""
import json,numpy as np,shutil
def write(name,parts,j):
    out=[[],[],[],[],[],[],[]]
    for d,mp,sc,tex in parts:
        f=d['f'].ravel();v=mp(d['v']);out[0].append(v[f].astype('<f4'));n=np.zeros((len(f),4),'i1');n[:,:3]=np.round(d['n'][f]*127);out[1].append(n);c=np.zeros((len(f),4),'u1')+128;c[:,3]=d['glow'][f];out[2].append(c);out[3].append((d['j'][f]+sc).astype('u1'));w=np.round(d['w'][f]*255);w[:,0]+=255-w.sum(1);out[4].append(w.astype('u1'));u=d['uv'][f].astype('<f4').copy();out[5].append(np.c_[u,np.full(len(u),tex,'<f4')].astype('<f4'))
    A=[np.concatenate(x) for x in out[:6]];n=len(A[0]);open(f'/tmp/L/out/{name}.bin','wb').write(b''.join(x.tobytes() for x in A));j=dict(j);j['n']=n;j['tris']=n//3;j['uv']=1;json.dump(j,open(f'/tmp/L/out/{name}.json','w'));print(name,n//3)
g=np.load('goddess.npz');jg=json.load(open('/tmp/L/out/thalasys.json'));write('g_thalasys',[(g,lambda v:v,0,0)],jg)
A,B=np.load('coilA.npz'),np.load('coilB.npz');jd=json.load(open('/tmp/L/out/deep.json'));CR=[92,78,66,104,58,72,84,50,62,96];P=[]
for c in range(10):
    d,r,t=(A,104,0) if CR[c]>70 else (B,58,1);k=CR[c]/r;P.append((d,lambda v,k=k,c=c:v*[k,k,1]+[500*c,0,0],24*c,t))
write('g_deep',P,jd)
for a,b in(('goddess','g_thalasys'),('coilA','g_deep'),('coilB','g_deepB')):
    for s in 'cn': shutil.copy(f'{a}_{s}.png',f'/tmp/L/out/{b}_{s}.png')
