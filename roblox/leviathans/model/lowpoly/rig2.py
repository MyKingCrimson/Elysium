"""python3 rig2.py   Lotan's finer skeleton: out/lotan -> out2/lotan. Shape and pictures stay as they are, only joints and weights are new.
Spine: a joint every 2.5 units in the neck (was 4), 4 to 5.5 behind (was 6). Feelers 7 joints (was 4). A joint in the belly of every sail, so the skin between two arms fills and falls."""
import json,numpy as np,shutil,glob
ss=lambda a,b,x:(lambda t:t*t*(3-2*t))(np.clip((np.asarray(x,float)-a)/(b-a),0,1)); SC=30.
J=json.load(open('/tmp/g/out/lotan/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; PAR={b['n']:b['p'] for b in J['bones']}
SJ=np.r_[np.arange(0,60,2.5),np.arange(60,100,4.),np.arange(100,160,5.5),np.arange(161,199,5.)]; NS=len(SJ); g_=lambda s,k:(s-SJ[k])/(SJ[k+1]-SJ[k]); near=lambda s:f'S{int(np.abs(SJ-s).argmin()):02d}'
bones=[dict(n=f'S{i:02d}',p=f'S{i-1:02d}' if i else 'Root',h=[float((80-s)*SC),0.,0.]) for i,s in enumerate(SJ)]; new={b['n'] for b in bones}
old_s=lambda n:80-H[n][0]/SC
FE={}                                                                      # feelers: seven joints on the same line
for s in 'RL':
    q=np.array([H[f'Feel{s}{a}'] for a in (1,2,3,4)]); tip=None
    for p in J['pieces']:
        z=np.load(f'/tmp/g/out/lotan/{p}.npz'); nm=list(map(str,z['bones']))
        if f'Feel{s}4' in nm: m=((z['j']==nm.index(f'Feel{s}4'))*z['w']).sum(1)>.9; P=z['P'][m]; tip=P[np.linalg.norm(P-q[3],axis=1).argmax()]
    q=np.r_[q,tip[None]]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]; u=np.linspace(0,.9,7)*L[-1]; FE[s]=(q,L,u); 
    for a in range(7): bones.append(dict(n=f'Feel{s}{a+1}',p=f'Feel{s}{a}' if a else 'Jaw',h=[float(np.interp(u[a],L,q[:,k])) for k in range(3)]))
for b in J['bones']:
    n=b['n']
    if (n[0]=='S' and n[1].isdigit()) or n.startswith('Feel'): continue
    p=b['p']; p=near(old_s(p)) if p[0]=='S' and p[1].isdigit() else p; bones.append(dict(n=n,p=p,h=b['h']))
ARM={n[:4] for n in H if n[0]=='A' and n[1].isdigit()}; W={}; sail={}
def weights(p):
    z=np.load(f'/tmp/g/out/lotan/{p}.npz'); nm=list(map(str,z['bones'])); out=[]
    for P,j,w in zip(z['P'],z['j'],z['w']):
        d={}; spine=0.; arm={}
        for a,b in zip(j,w):
            if b<=0: continue
            n=nm[a]
            if n[0]=='S' and n[1].isdigit(): spine+=b
            elif n.startswith('Feel'): d['F'+n[4]]=d.get('F'+n[4],0)+b
            else: d[n]=d.get(n,0)+b
            if n[:4] in ARM: arm[n[:4]]=arm.get(n[:4],0)+b
        for s in 'RL':
            f=d.pop('F'+s,0)
            if f:
                q,L,u=FE[s]; best=(1e9,0)
                for k in range(len(q)-1): e=q[k+1]-q[k]; t=np.clip((P-q[k])@e/(e@e),0,1); g=np.linalg.norm(P-q[k]-e*t); best=min(best,(g,L[k]+t*(L[k+1]-L[k])))
                a=np.interp(best[1],u,range(7)); i=int(a); g=float(a-i); d[f'Feel{s}{i+1}']=d.get(f'Feel{s}{i+1}',0)+f*(1-g)
                if g>0: d[f'Feel{s}{i+2}']=f*g
        if spine:
            s=np.clip(80-P[0]/SC,0,SJ[-1]); k=min(int(np.searchsorted(SJ,s,'right'))-1,NS-2); g=(s-SJ[k])/(SJ[k+1]-SJ[k])
            # the skin turns over three joints, not two
            if s<60:
                i=int(np.abs(SJ-s).argmin()); g=(s-SJ[i])/2.5
                c={i:.75-g*g,i-1:(.5-g)**2/2,i+1:(.5+g)**2/2} if 0<i<23 else {k:1-g_(s,k),k+1:g_(s,k)}
            else: c={k:1-g,k+1:g}
            for a,b in c.items(): d[f'S{a:02d}']=d.get(f'S{a:02d}',0)+spine*b
        if len(arm)==2:                                                      # between two arms: a sail
            a,b=sorted(arm); v=arm[b]/(arm[a]+arm[b]); q=.62*4*v*(1-v)*ss(.05,.6,arm[a]+arm[b]); key='W'+a[1:]
            if q>.02:
                d={k:x*(1-q) for k,x in d.items()}; d[key]=q; sail.setdefault(key,[]).append((q,P,a))
        out.append(d)
    return z,out
res={p:weights(p) for p in J['pieces']}
for key,l in sail.items():
    w=np.array([a[0] for a in l]); P=np.array([a[1] for a in l]); a=l[0][2]; bones.append(dict(n=key,p=a+'1',h=((P*w[:,None]).sum(0)/w.sum()).round(2).tolist()))
names=[b['n'] for b in bones]
for p,(z,out) in res.items():
    use=sorted({n for d in out for n in sorted(d,key=d.get)[-4:]},key=names.index); ix={n:i for i,n in enumerate(use)}; j=np.zeros((len(out),4),int); w=np.zeros((len(out),4))
    for i,d in enumerate(out):
        for k,n in enumerate(sorted(d,key=d.get)[-4:][::-1]): j[i,k]=ix[n]; w[i,k]=d[n]
    w/=w.sum(1,keepdims=True); np.savez(f'/tmp/g/out2/lotan/{p}.npz',P=z['P'],N=z['N'],UV=z['UV'],F=z['F'],j=j,w=w,bones=np.array(use)); print(p,len(use),'bones')
for f in glob.glob('/tmp/g/out/lotan/*.png')+glob.glob('/tmp/g/out/lotan/*_lin.npy'): shutil.copy(f,'/tmp/g/out2/lotan/')
json.dump(dict(bones=bones,spine=(SJ*SC).tolist(),pieces=J['pieces'],x_of_s0=80*SC,arms_at=J['arms_at']),open('/tmp/g/out2/lotan/bones.json','w')); print(len(bones),'bones, spine',NS,'sails',len(sail)); print([b['n'] for b in bones if b['n'][0]=='W'])
