"""The game's own fish, jellyfish, turtle, ray and bass (model/life.py) as plain arrays: python3 life_shapes.py OUT.npz. A process of its own, because model/ and open-sea/ both have a kit.py."""
import os,sys; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../model'))
import numpy as np, life
from kit import join
d={}
for n,f in {**life.LIFE,**life.BEASTS}.items():
    ms=f(); ms=ms if isinstance(ms,list) else [ms]; P=np.concatenate([m.P for m in ms]); C=np.concatenate([np.broadcast_to(m.C if m.C is not None else np.ones(3),m.P.shape) for m in ms]); lo,hi=P.min(0),P.max(0); d[n]=np.stack([P-(lo+hi)/2,C],1); d[n+'_size']=hi-lo
np.savez(sys.argv[1],**d); print({k:v.shape for k,v in d.items() if '_size' not in k})
