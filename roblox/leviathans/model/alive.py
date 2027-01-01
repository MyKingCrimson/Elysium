# every limb, every moment: has it clearly changed its shape within one bend (5 s)? and is it ever dead still?
import json,sys,glob,re,numpy as np
d,scene,body=sys.argv[1:4]
F=sorted(glob.glob(f'{d}/{scene}_*.json'),key=lambda f:float(re.findall(r'_([\d.]+)\.json',f)[0])); T=[float(re.findall(r'_([\d.]+)\.json',f)[0]) for f in F]
J=json.load(open(f'/tmp/L/out/{re.sub(r"_[0-9]+$","",body)}.json')); B=np.array(J['bones']); par=J['parent']; dt=T[1]-T[0]
M=[np.array(next(b for b in json.load(open(f)) if b['name']==body)['D']).reshape(-1,4,4).transpose(0,2,1) for f in F]
h=np.c_[B,np.ones(len(B))]; bad=0; rows=[]
for k,(i,n) in J['chains'].items():
    if n<3: continue
    L=np.linalg.norm(np.diff(B[i:i+n],axis=0),axis=1).sum(); X=[]
    for m in M:
        w=np.einsum('nij,nj->ni',m[i:i+n],h[i:i+n]); p=par[i]
        X.append((np.linalg.inv(m[p])@w.T).T[:,:3] if p>=0 else w[:,:3]-w[0,:3])
    X=np.array(X)/L; v=np.abs(np.diff(X,axis=0)); sp=np.linalg.norm(np.diff(X,axis=0),axis=2).max(1)/dt
    win=int(round(5/dt)); ch=min(np.linalg.norm(X[a:a+win+1]-X[a],axis=2).max() for a in range(max(1,len(X)-win)))
    still=mx=0
    for s in sp: still=still+dt if s<.006 else 0; mx=max(mx,still)
    acc=np.linalg.norm(np.diff(X,2,axis=0),axis=2).max()/dt/dt
    rows.append((k,L,ch,mx,sp.max(),acc))
for r in rows: print('%-9s length %5.0f  change in 5 s %.3f  longest still %.1f s  fastest %.2f  jolt %.1f %s'%(*r,'<<' if r[2]<.10 or r[3]>1 else ''))
