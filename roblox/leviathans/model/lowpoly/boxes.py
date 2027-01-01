"""python3 boxes.py OUT.lua   the invisible hitboxes of the blows a leviathan gives with its own body, baked from the same movements as the clips:
capsules on the bones that strike, thirty times a second round the moment the blow lands, in the frame of the clips (zero under the head, -Z towards the ship)."""
import sys; WHERE=sys.argv[1]; sys.argv=['bake.py','/tmp/g/clips_new','none']
import importlib,json,re,numpy as np; src=open('/tmp/g/bake.py').read(); exec(src[:src.index('def bake(who):')])
RATE=30; WIN=dict(lotan=(-.30,.40),kishar=(-.30,.20),shaqum=(-.30,.45),nuru=(-.30,.20),labbu=(-.60,.25))
CH=dict(lotan=[('Head',None),('Jaw',None)]+[(f'S{i:02d}',f'S{i+1:02d}') for i in range(0,5)],
 kishar=[('ArmRB','ArmRC'),('ArmRC',None),('ArmRD',None)],
 shaqum=[(f'Sickle{a}{s}',f'Sickle{a}{s}Tip') for a in ('Big','Small') for s in 'LR']+[(f'Sickle{a}{s}Tip',None) for a in ('Big','Small') for s in 'LR']+[('Head',None)],
 nuru=[(f'Arm{i}_{j}',f'Arm{i}_{j+1}' if j<9 else None) for i in range(1,8) for j in range(4,10)],
 labbu=[(f'Stone{i}',None) for i in range(1,9)])
out=[]
for who in CH:
    p=PLAN[who]; mv=importlib.import_module('move_'+who); J=json.load(open(f'out/{who}/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}; Z=[np.load(f'out/{who}/{q}.npz') for q in J['pieces']]
    skin={}
    for z in Z:
        for k,b in enumerate(z['bones']): m=((z['j']==k)*z['w']).sum(1)>.55; skin.setdefault(str(b),[]).append(z['P'][m])
    skin={k:np.concatenate(v) for k,v in skin.items()}
    world=lambda t:(lambda D:D[0] if isinstance(D,list) else D)(mv.at(t)[0]); joint=lambda D,n:(D[n]@np.r_[H[n],1])[:3]
    D0=world(p['stand']); h=joint(D0,p['head']); s=np.r_[np.array(p['spot'],float)*SC,0]; f=(s-h)*(1,1,0); f=unit(f) if np.linalg.norm(f)>60 else V(1,0,0); F=np.eye(4); F[:3,:3]=np.stack([f,V(-f[1],f[0],0),V(0,0,1)]); F[:3,3]=-F[:3,:3]@(h*(1,1,0))
    go=getattr(mv,'go',None); hit=p['clips']['strike']['hit']; caps=[]
    for a,b in CH[who]:
        if a not in skin or a not in D0: print('no skin',who,a); continue
        P=skin[a]; q=H[a]
        if b: e=H[b]
        else: d=np.linalg.norm(P-q,axis=1); e=P[d>=np.quantile(d,.95)].mean(0)                     # out to the tip of what hangs on it
        u=e-q; L=u@u; k=np.clip((P-q)@u/max(L,1),0,1); r=float(np.quantile(np.linalg.norm(P-(q+k[:,None]*u),axis=1),.80)); caps.append((a,q,e,r))
    frames=[]; near=1e9; spot=(A@(F@np.r_[s,1])[:3])
    for i in range(int(round((WIN[who][1]-WIN[who][0])*RATE))+1):
        e_=WIN[who][0]+i/RATE; D=world(hit+e_); G=F.copy()
        if p.get('walk'):
            import kishar as K; S=np.eye(4); S[:3,3]=-(rot(K.YAW,0)@V(1,0,0))*(go(hit+e_)-go(p['stand']))*SC; G=F@S
        row=[]
        for a,q,e,r in caps: row.append(np.r_[A@(G@D[a]@np.r_[q,1])[:3],A@(G@D[a]@np.r_[e,1])[:3]])
        frames.append(np.array(row))
    X=np.array(frames); keep=[c for c in range(len(caps)) if min(X[:,c,1].min(),X[:,c,4].min())-caps[c][3]<90]; X=X[:,keep]; caps=[caps[c] for c in keep]        # a box that never comes down to the water hits nobody
    d=[]
    for c in range(len(caps)):
        for q in np.linspace(0,1,9): pt=X[:,c,:3]*(1-q)+X[:,c,3:]*q; g=pt-(spot+(0,8,0)); m=np.linalg.norm(g,axis=1)-caps[c][3]; d.append((m.min(),caps[c][0],WIN[who][0]+m.argmin()/RATE))
    mid=[min(x[0] for x in d if x[1]==c[0]) for c in caps]; print(who,len(caps),'boxes',len(X),'pictures; r',[round(c[3]) for c in caps][:12],'nearest to the ship',[ (x[1],round(x[0]),round(x[2],2)) for x in sorted(d)[:2]])
    out.append(f'\t{who.title()} = {{ from = {WIN[who][0]:g}, till = {WIN[who][1]:g}, bones = {{ '+', '.join(f'"{c[0]}"' for c in caps)+' }, radius = { '+', '.join('%d'%round(c[3]) for c in caps)+' }, reach = '+'%d'%round(-spot[2])+', frames = {\n'+''.join('\t\t{ '+', '.join('%d'%round(v) for v in fr.ravel())+' },\n' for fr in X)+'\t} },\n')
open(WHERE,'w').write('--!strict\n-- Purpose: hitboxes on the bones that strike, baked by model/lowpoly/boxes.py from the movements (do not edit). Read by LeviathanHitbox.\n-- frames: thirty a second from `from` seconds before the blow lands; six numbers a box: one end x y z, the other end x y z.\nreturn {\n\trate = %d,\n'%RATE+''.join(out)+'}\n')
