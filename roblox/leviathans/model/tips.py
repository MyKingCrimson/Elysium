"""Lotan's back limbs: dark to the tip, with a light that runs inside them and fades (no pale 'icicle' ends). Run once after lotan.py: python3 tips.py out/lotan"""
import json,sys,numpy as np
name=sys.argv[1];j=json.load(open(name+'.json'));n=j['n'];raw=bytearray(open(name+'.bin','rb').read());b=bytes(raw);o=n*16
P=np.frombuffer(b,'<f4',n*3).reshape(n,3);C=np.frombuffer(b,'u1',n*4,o).reshape(n,4).copy();J=np.frombuffer(b,'u1',n*4,o+n*4).reshape(n,4);W=np.frombuffer(b,'u1',n*4,o+n*8).reshape(n,4)
B=np.array(j['bones']);own=J[np.arange(n),W.argmax(1)]
for i in range(6):
    for side in 'LR':
        i0,m=j['chains'][f'rod{i}{side}'];k=np.flatnonzero((own>=i0)&(own<i0+m));Q=P[k];seg=B[i0:i0+m];L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(seg,axis=0),axis=1))]
        best=np.full(len(k),1e9);far=np.zeros(len(k))  # how far along the limb every point lies
        for a in range(m-1):
            d=seg[a+1]-seg[a];u=np.clip((Q-seg[a])@d/(d@d),0,1.6 if a==m-2 else 1);e=np.linalg.norm(Q-seg[a]-u[:,None]*d,axis=1);g=e<best;best[g]=e[g];far[g]=L[a]+u[g]*np.linalg.norm(d)
        s=far/far.max();c=C[k].astype(float);mid=c[(s>.3)&(s<.6),:3].mean(0);t=np.clip((s-.62)/.2,0,1);lum=c[:,:3].mean(1,keepdims=True)
        c[:,:3]=c[:,:3]*(1-t[:,None])+t[:,None]*mid*(.8+.4*np.clip(lum/200,0,1))
        f=np.clip((s-.42)/.58,0,1);c[:,3]=.6*np.maximum(c[:,3]*(1-t),150*f*f*(3-2*f)*(1-.35*np.clip((s-.9)/.1,0,1)));C[k]=np.clip(c,0,255).astype(np.uint8)
raw[o:o+n*4]=C.tobytes();open(name+'.bin','wb').write(raw)
