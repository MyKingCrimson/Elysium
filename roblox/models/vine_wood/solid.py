"""The invisible simple blocks that carry what one walks on, climbs or bumps into; then a check against what one sees."""
import pickle,numpy as np;from rd import load,comps;import fl;from fl import unit;from mathutils import Vector;from mathutils.bvhtree import BVHTree
O=pickle.load(open('out.pkl','rb'));G=load('vine-shapes-v1.glb');S={}
def blk(n,at,size,R=np.eye(3),kind='block'):S.setdefault(n,[]).append(dict(kind=kind,at=[round(float(v),3) for v in at],size=[round(float(v),3) for v in size],rows=[[round(float(v),5) for v in r] for r in R]))
Ry=lambda a:np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]])
def disc(n,c,r,y0,y1,k=4):                             # k turned blocks make a round slab
    for i in range(k):blk(n,(c[0],(y0+y1)/2,c[1]),(2*r,y1-y0,2*r*np.tan(np.pi/2/k)),Ry(i*np.pi/k))
def beam(n,A,Z,w,h,kind='block'):                      # along A to Z: length on z
    z=unit(Z-A);x=unit(np.cross([0,1,0],z)) if abs(z[1])<.98 else np.array([1.,0,0]);y=np.cross(z,x);blk(n,(A+Z)/2,(w,h,np.linalg.norm(Z-A)),np.stack([x,y,z],1),kind)
for n in('TreeHouse1','TreeHouse2'):
    m=O[n]['near'];d=m['boards']['V'];r=abs(d[:,0]).max();disc(n,(0,0),r*.975,-.5,0);w=m['weave']['V'];c=(w.max(0)+w.min(0))/2;rad=lambda a,b:np.linalg.norm((w[(w[:,1]>=a)&(w[:,1]<=b)]-c)[:,[0,2]],axis=1).max() ;top=w[:,1].max()
    W0=next(comps(G[n+'_weave']))['V'];ra=lambda a,b:np.linalg.norm((W0[(W0[:,1]>=a)&(W0[:,1]<=b)]-c)[:,[0,2]],axis=1).mean();disc(n,(c[0],c[2]),ra(0,2.6),0,2.4);disc(n,(c[0],c[2]),ra(2.5,top),2.4,top);p=[q for q in comps(G[n+'_Paint']) if len(q['V'])==18 or len(q['F'])==16][0]['V'];tip,low=p[:,1].max(),p[:,1].min();rr=np.linalg.norm((p-c)[:,[0,2]],axis=1).max();h=tip-low;disc(n,(c[0],c[2]),rr*.8,low,low+h*.3,3);disc(n,(c[0],c[2]),rr*.5,low+h*.3,low+h*.65,3)
    rail=[q for q in comps(m['Paint']) if q['V'][:,1].min()>2 and np.ptp(q['V'],0)[0]>12][0]['V'].reshape(-1,6,3)[:,:5].mean(1)
    for i in range(0,len(rail)-1,2):
        A,Z=rail[i],rail[min(i+2,len(rail)-1)]
        beam(n,np.array([A[0],1.3,A[2]]),np.array([Z[0],1.3,Z[2]]),.3,2.6,'rail')
for n in('Ladder1','Ladder2'):
    q=[c['V'].reshape(-1,7,3)[:,:6].mean(1) for c in comps(G[n+'_Paint']) if len(c['F'])==132];a=(q[0]+q[1])/2;A,Z=a[0]+[0,.3,0],a[-1];y=unit(A-Z);x=np.array([1.,0,0]);z=np.cross(x,y);blk(n,(A+Z)/2-z*.9,(2,np.linalg.norm(A-Z),2),np.stack([x,y,z],1),'climb')
b=G['HangingBridge_boards']['V'];xs=np.linspace(-12.1,12.4,9);Y=[b[abs(b[:,0]-x)<.9][:,1].max() for x in xs]
for i in range(8):
    A,Z=np.array([xs[i],Y[i]-.15,0]),np.array([xs[i+1],Y[i+1]-.15,0]);beam('HangingBridge',A,Z,2.8,.3)
    for s in(-1,1):beam('HangingBridge',A+[0,1.4,1.36*s],Z+[0,1.4,1.36*s],.15,2.5,'rail')
def welded(m):P,ix=np.unique(np.round(m['V'],3),axis=0,return_inverse=True);return dict(V=P,N=P,U=P[:,:2],F=ix.ravel()[m['F']])
C=list(comps(welded(G['OldGate_stone'])));X=[c['V'].mean(0) for c in C];arch=[i for i in range(len(C)) if abs(X[i][2])<.8]
key=lambda i:X[i][1] if X[i][1]<9 else 9+10*(9-abs(X[i][0]))
for side in(-1,1):
    L=sorted([i for i in arch if (X[i][0]<2.5)==(side<0)],key=lambda i:X[i][1] if X[i][1]<9 else 9+10*((X[i][0]+9) if side<0 else 9-X[i][0]));leg=[i for i in L if X[i][1]<9];up=[i for i in L if X[i][1]>=9];V=np.concatenate([C[i]['V'] for i in leg]);lo,hi=V.min(0),V.max(0);lo[0],hi[0]=np.percentile(V[:,0],[8,92]);blk('OldGate',(lo+hi)/2,(hi-lo)*[1,1,.97])
    P=[np.array([(lo[0]+hi[0])/2,hi[1]-.6,0])]+[X[i] for i in up];T=P[1::2] if (len(P)-1)%2==0 else P[::2];T=[P[0]]+P[2:-1:2]+[P[-1]];
    for i in range(len(T)-1):
        e=unit(T[i+1]-T[i])*.5;beam('OldGate',T[i]-e*(i>0),T[i+1]+e*(1+(i==len(T)-2)),2.6,2.5)
for i in range(len(C)):
    if i not in arch:v=C[i]['V'];blk('OldGate',(v.max(0)+v.min(0))/2,np.ptp(v,0)*.85)
for n in('BrokenColumn1','BrokenColumn2','BrokenColumn3'):
    D=[c for c in comps(welded(G[n+'_stone'])) if len(c['F']) in(26,27,28) and len(c['V'])>20];up=[]
    for c in D:
        Q,r=fl.longtube(c);ax=unit(Q[-1]-Q[0])
        if abs(ax[1])>.8:up.append(c['V'])
        else:beam(n,Q[0],Q[-1],r.mean()*1.8,r.mean()*1.8)
    v=np.concatenate(up);c=(v.max(0)+v.min(0))/2;top=G[n+'_stone']['V'][:,1].max();disc(n,(c[0],c[2]),1.2,-.4,top-.2,2);b=[q for q in comps(welded(G[n+'_stone'])) if len(q['F'])==16][0]['V'];blk(n,(b.max(0)+b.min(0))/2,np.ptp(b,0)*[.9,1,.9])
pickle.dump(S,open('solid.pkl','wb'));print({n:len(v) for n,v in S.items()})
def tree(L,skip=()):
    V=[];F=[]
    for q in L:
        if q['kind'] in skip:continue
        K=np.array([[i,j,k] for i in(-1,1) for j in(-1,1) for k in(-1,1)])*.5*q['size'];n=len(V)*8;V.append(K@np.array(q['rows']).T+q['at']);F+=[[a+n for a in f] for f in((0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3))]
    return BVHTree.FromPolygons([Vector(v) for v in np.concatenate(V)],F)
def seen(n,ks):
    V=[];F=[];k_=0
    for k,m in O[n]['near'].items():
        if k in ks:V.append(m['V']);F.append(m['F']+k_);k_+=len(m['V'])
    return BVHTree.FromPolygons([Vector(v) for v in np.concatenate(V)],np.concatenate(F).tolist())
top=lambda t,x,z,h=40:(lambda q:q[0][1] if q[0] else -99)(t.ray_cast(Vector((x,h,z)),Vector((0,-1,0))))
if __name__=='__main__':
    for n,ks,lim in(('TreeHouse1',('boards','weave'),8),('TreeHouse2',('boards','weave'),8),('HangingBridge',('boards',),12),('OldGate',('stone',),14),('BrokenColumn1',('stone',),6),('BrokenColumn2',('stone',),6),('BrokenColumn3',('stone',),6)):
        a=seen(n,ks);b=tree(S[n],('rail',));E=[];miss=extra=0
        for x in np.arange(-lim,lim,.45):
            for z in np.arange(-min(lim,8),min(lim,8),.45):
                h=1.2 if 'House' in n else 40;p,q=top(a,x,z,h),top(b,x,z,h)
                if p>-50 and q>-50:E.append(q-p)
                else:miss+=p>-50 and q<-50;extra+=p<-50 and q>-50
        print(n,'solid minus seen',np.percentile(E,[2,50,98]).round(2),'seen only',miss,'solid only',extra,'of',len(E))
    for n,lx in(('TreeHouse1',-1.2),('TreeHouse2',1.2)):
        t=tree(S[n]);print(n,'free from the ladder onto the deck:',all(t.ray_cast(Vector((lx+d,y,9.5)),Vector((0,0,-1)),3.2)[0] is None for d in(-1,-.5,0,.5,1) for y in(.3,1.3,2.4,4,5)),'rail holds elsewhere:',t.ray_cast(Vector((0,1.5,-6)),Vector((0,0,-1)),4)[0] is not None)
    t=tree(S['OldGate']);print('gate open for x in',[x for x in range(-9,9) if all(t.ray_cast(Vector((x+d,y,-4)),Vector((0,0,1)),6)[0] is None for d in(-1,0,1) for y in(.3,2,4,5.5,8))])
