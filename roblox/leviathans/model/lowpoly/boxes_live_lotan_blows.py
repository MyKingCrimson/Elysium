"""python3 boxes_live_lotan_blows.py [--write]   hitboxes of Lotan's tail and coil, read from LeviathanLiving itself and put beside her ram in LeviathanBoxesLive.lua (run after boxes_live.py).
tail: zero 1,000 studs short of the told place on the line from her to it, -Z towards it. coil: zero on the told place, -Z along the ship."""
import sys,re; from live import *; import math
RATE,REACH=30,1000.
Z=[np.load(f'/tmp/g/out2/lotan/{p}.npz') for p in J['pieces']]; skin={}
for z in Z:
    for k,b in enumerate(z['bones']): skin.setdefault(str(b),[]).append(z['P'][((z['j']==k)*z['w']).sum(1)>.45])
skin={k:np.concatenate(v) for k,v in skin.items()}
def blow(id,wind,first,last,FROM,TILL,along):
    n=int(round((TILL-FROM)*RATE))+1; names=[f'S{i:02d}' for i in range(first,last+1)]; rad=[]
    for a,b in zip(names,names[1:]):
        P=skin.get(a); q,e=H[a],H[b]; u=e-q
        if P is None or len(P)<5: rad.append(rad[-1]); continue
        rad.append(float(np.quantile(abs(P[:,1]-q[1]),.95)))   # half as thick as she is, not the crest
    if along: rad=[(r+12)/.85 for r in rad]                                       # her backs stop a hand's breadth from the planks so nothing passes through; the fins do touch
    X=[]
    for seed,(x,z) in ((3,(300,-900)),(11,(0,-700)),(58,(-250,-1050))):
        yaw=.7; T=20+wind; R=run([T+FROM+i/RATE for i in range(n)],f'if f==0 then a:stage("measure",t) end if f==60*20 then a:windup("{id}",{x},{z},{wind},t,{yaw},24) end',look=f'return vector.create({x},0,{z})',seed=seed)
        d=np.array([x,0,z],float); d/=np.linalg.norm(d); o=np.array([x,0,z],float)
        if along: d=np.array([-math.sin(yaw),0,-math.cos(yaw)])
        else: o=o-d*REACH
        s=np.array([-d[2],0,d[0]]); X.append([[ [w@s,w[1],-(w@d)] for a in names for w in [A@(D[a]@np.r_[H[a],1])[:3]-o]] for _,_,D in R])
    X=np.array(X); print(id,'two animals differ at most',np.abs(X[1:]-X[:1]).max().round(1),'radii',[round(r) for r in rad]); i=int(round(-FROM*RATE)); print(X[0,i].round().tolist())
    G=X[0]; keep=[c for c in range(len(rad)) if (np.maximum(G[:,c,1],G[:,c+1,1])+rad[c]).max()>-20 and np.minimum(G[:,c,1],G[:,c+1,1]).min()-rad[c]<90]
    return '%s = { from = %g, till = %g, %sbones = { %s }, radius = { %s }, reach = %d, frames = {\n'%(id,FROM,TILL,'along = true, ' if along else '',', '.join(f'"{names[c]}"' for c in keep),', '.join('%d'%round(rad[c]) for c in keep),0 if along else REACH)+''.join('\t\t{ '+', '.join('%d'%round(v) for c in keep for v in (*g[c],*g[c+1]))+' },\n' for g in G)+'\t} }'
t=blow('tail',5.2,44,52,-.3,.4,False); c=blow('coil',5.4,35,48,-.35,.6,True)
if '--write' in sys.argv:
    f=R/'LeviathanBoxesLive.lua'; s=f.read_text(); a=s.index('\tLotan = {'); b=s.index('\n\tShaqum = {'); own=s[a:b].split(', also = {')[0].rstrip()
    if own.endswith('} },'): own=own[:-3].rstrip()
    f.write_text(s[:a]+own+', also = { -- her hinder part\n\t'+t+',\n\t'+c+',\n\t} },'+s[b:])
