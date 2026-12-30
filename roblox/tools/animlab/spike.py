#!/usr/bin/env python3
"""Joints that turn one way and straight back within two frames, by more than 15 degrees:  python3 spike.py a.json ..."""
import sys,json,numpy as np
O=["R","W","N","RS","RE","RW","LS","LE","LW","RH","RK","RA","LH","LK","LA"]; PAR=dict(W="R",N="W",RS="W",RE="RS",RW="RE",LS="W",LE="LS",LW="LE",RH="R",RK="RH",RA="RK",LH="R",LK="LH",LA="LK")
def mul(a,b):
    w,x,y,z=np.moveaxis(a,-1,0);W,X,Y,Z=np.moveaxis(b,-1,0)
    return np.stack([w*W-x*X-y*Y-z*Z,w*X+x*W+y*Z-z*Y,w*Y-x*Z+y*W+z*X,w*Z+x*Y-y*X+z*W],-1)
inv=lambda q:q*np.array([1,-1,-1,-1])
for f in sys.argv[1:]:
    d=json.load(open(f));q=np.array(d['frames']).reshape(len(d['frames']),17,7)[:,:15,3:]; out=[]
    ms=[m for m in d['marks'] if m[0]>0]
    for k,p in PAR.items():
        r=mul(inv(q[:,O.index(p)]),q[:,O.index(k)]); s=mul(inv(r[:-1]),r[1:]); s=s*np.where(s[...,:1]<0,-1,1); v=2*np.degrees(s[...,1:])
        # two steps on: how much of the way is undone
        s2=mul(inv(r[:-2]),r[2:]); back=2*np.degrees(np.arccos(np.clip(abs(s2[...,0]),0,1))); a=np.linalg.norm(v[:-1],axis=-1);b=np.linalg.norm(v[1:],axis=-1)
        for i in np.where((np.minimum(a,b)>15)&(back<0.6*np.maximum(a,b)))[0]: out.append((round(float(min(a[i],b[i]))),k,[f"{m[1]}+{i+1-m[0]}" for m in ms if m[0]<=i+1][-1:]))
    out.sort(reverse=True,key=lambda x:x[0]); print(f,len(out),out[:6])
