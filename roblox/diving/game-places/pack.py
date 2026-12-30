"""python3 pack.py OUTDIR : every place and animal as one .glb with its pictures inside, the glow pictures beside them, and list.json (names, sizes, middles) for the installer"""
import sys,os,json,shutil,numpy as np; from PIL import Image; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game-animals'))
from glb import File
O=sys.argv[1]; shutil.rmtree(O+'/glow',ignore_errors=True); os.makedirs(O+'/glow',exist_ok=True); L=dict(places={},animals={})
def shines(folder,n,as_=''):
    g=np.asarray(Image.open(f'{folder}/{n}_glow.png'),float)/255; q=float((g>.3).mean())
    if g.max()<.3: return None
    p=f'{O}/glow/{as_ or n}_glow.png'; Image.fromarray((g*255).astype('uint8')).resize((512,512),Image.LANCZOS).save(p,optimize=True); return round(q,4)
for l in 'ABCDEFGHIJKLMNOPQ':
    d=np.load(f'/tmp/gp/{l}.npz'); J=json.load(open(f'/tmp/gp/{l}.json')); f=File(); rows=[]
    for p in J['pieces']:
        n=p['name']
        if p['kind']=='roof' and l in 'ILP': continue                                 # painted water surfaces: the game has its own sea there
        r=f.mesh(n,d[n+'_P'].reshape(-1,3),d[n+'_N'].reshape(-1,3),d[n+'_UV'].reshape(-1,2),None if p['kind']=='flash' else f'/tmp/gp/{n}.png'); r['kind']=p['kind']; r['glow']=None if p['kind']=='flash' else shines('/tmp/gp',n); rows.append(r)
    f.save(f'{O}/Place_{l}.glb'); L['places'][l]=rows
for n in 'cobbleshark kraken ray saltdrake caskbreaker thresher seal viper whale'.split():
    d=np.load(f'/tmp/ga/{n}.npz'); r=np.load(f'/tmp/ga/{n}_rig.npz'); f=File(); names=[str(q) for q in r['names']]; k=f.skin(names,r['parent'],r['joint']); w=r['weight']; b=r['bone']+1; row=f.mesh('Sea_'+n,d['P'].reshape(-1,3).astype(float),d['N'].reshape(-1,3).astype(float),d['UV'].reshape(-1,2),f'/tmp/ga/{n}.png',b,w,k); row['bones']=len(names); row['glow']=shines('/tmp/ga',n,'Sea_'+n); f.save(f'{O}/Sea_{n}.glb'); L['animals'][n]=row
json.dump(L,open(O+'/list.json','w'),indent=0,default=float); R=[r for v in L['places'].values() for r in v]; print('files',len(os.listdir(O))-2,'meshes',len(R)+9,'most triangles',max(r['tris'] for r in R+list(L['animals'].values())),'glow',len(os.listdir(O+'/glow')),'MB',round(sum(os.path.getsize(f'{O}/{q}') for q in os.listdir(O))/1e6,1)); print({n:(r['tris'],r['verts'],r['bones'],r['glow']) for n,r in L['animals'].items()})
