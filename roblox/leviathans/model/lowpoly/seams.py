"""python3 seams.py : do two charts that share a place stay together when the bones move?"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; from pose import *; import importlib
for w in sys.argv[1:] or ['lotan','kishar','shaqum','nuru','labbu']:
    mv=importlib.import_module('move_'+w); J=json.load(open(f'out/{w}/bones.json')); worst={}
    for t in np.linspace(.5,mv.DUR-.3,7):
        D=mv.at(t)[0]; D=D[0] if isinstance(D,list) else D
        for p in J['pieces']:
            z=dict(np.load(f'out/{w}/{p}.npz'))
            if not set(str(b) for b in z['bones'])<=set(D): continue
            Q,_=bend(z,D); u,i=np.unique(np.round(z['P'],1),axis=0,return_inverse=True); i=i.ravel(); m=np.zeros((len(u),3)); c=np.bincount(i); np.add.at(m,i,Q); m/=c[:,None]; g=np.linalg.norm(Q-m[i],axis=1); k=g.argmax()
            if g[k]>worst.get(p,(0,))[0]: worst[p]=(g[k].round(1),round(t,1),(g>4).sum(),z['P'][k].round().tolist(),[str(z['bones'][a]) for a in z['j'][k]][:3])
    print(w,worst,flush=True)
