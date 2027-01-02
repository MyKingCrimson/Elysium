"""python3 motion_fixture.py : writes motion_fixture.luau, the angles of every bone as game-animals/motion.py gives them (needs the _rig.npz files of rig.py in /tmp/ga)"""
import os,sys,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,os.path.join(H,'../game-animals')); import motion as M
q=['return {']
for k in sorted(M.ALL):
    a=M.Animal(k)
    for t,act in ((0,None),(3.37,None),(41.2,None),(5,.4),(7.7,1.25),(12.3,1.9),(20,3.1)):
        w=np.asarray(a.angles(t,act)); q.append(f'	{{ "{k}", {t}, {act if act is not None else "nil"}, {{ '+', '.join('{ '+', '.join(f'{x:.4f}' for x in r)+' }' for r in w)+' } },')
open(H+'/motion_fixture.luau','w').write('\n'.join(q)+'\n}\n'); print(len(q)-1,'poses')
