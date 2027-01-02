"""The Vine Wood's 45 shapes as game models: near, middle, far. Reads the style thread's file, keeps places and colours, spends fewer faces."""
import numpy as np,pickle,json,warnings;warnings.filterwarnings('ignore')
from rd import load,comps
import fl;from fl import B,unit,area,pick,tube,along,bpy
G=load('vine-shapes-v1.glb');LV=('near','mid','far')
def weld(m):
    K=np.round(np.c_[m['V'],m['U']],4);_,f,ix=np.unique(K,axis=0,return_index=True,return_inverse=True);o=np.argsort(f);r=np.empty(len(o),int);r[o]=np.arange(len(o));F=r[ix.ravel()][m['F']];k=f[o];return dict(V=m['V'][k],N=m['N'][k],U=m['U'][k],F=F)
# ---- tubes: (rings, sides+1) points in order
def grid(c,sides=6):return [c[k].reshape(-1,sides+1,c[k].shape[1]) for k in('V','N','U')]
def regrid(b,c,sides,rings,old=6,grow=None,caps=False):
    V,N,U=grid(c,old);k=len(V);t=np.linspace(0,k-1,rings+1) if np.isscalar(rings) else np.asarray(rings,float);i=np.floor(t).astype(int).clip(0,k-2);w=(t-i)[:,None,None];f=lambda A:A[i]*(1-w)+A[i+1]*w;V,N,U=map(f,(V,N,U))
    q=np.linspace(0,old,sides+1);j=np.floor(q).astype(int).clip(0,old-1);w=(q-j)[None,:,None];C=V[:,:-1].mean(1,keepdims=True);g=lambda A:A[:,j]*(1-w)+A[:,j+1]*w
    if grow is None:grow=(old*np.sin(2*np.pi/old)/(sides*np.sin(2*np.pi/sides)))**.5
    X=C+(g(V)-C);r0=np.linalg.norm(V[:,:1]-C,axis=2,keepdims=True);X=C+unit(X-C)*r0*grow;N=unit(g(N));U=g(U);n=len(X);m=sides+1
    b.add(X.reshape(-1,3),N.reshape(-1,3),U.reshape(-1,2),[f_ for a in range(n-1) for s in range(sides) for f_ in([a*m+s,a*m+s+1,(a+1)*m+s+1],[a*m+s,(a+1)*m+s+1,(a+1)*m+s])])
def sheet(b,c,cols,nu,nv):                            # an open skin: rows x columns
    V,N,U=[c[k].reshape(-1,cols,c[k].shape[1]) for k in('V','N','U')];R=np.linspace(0,len(V)-1,nv+1).round().astype(int);C=np.linspace(0,cols-1,nu+1)
    i=np.floor(C).astype(int).clip(0,cols-2);w=(C-i)[None,:,None];f=lambda A:A[R][:,i]*(1-w)+A[R][:,i+1]*w;V,N,U=map(f,(V,N,U));m=nu+1;b.add(V.reshape(-1,3),unit(N.reshape(-1,3)),U.reshape(-1,2),[q for a in range(nv) for s in range(nu) for q in([a*m+s,a*m+s+1,(a+1)*m+s+1],[a*m+s,(a+1)*m+s+1,(a+1)*m+s])])
def line(c,sides=6):V=c['V'].reshape(-1,sides+1,3);C=V[:,:-1].mean(1);return C,np.linalg.norm(V[:,0]-C,axis=1)
def follow(c,most,tol,sides=6):                       # the rings that matter for the line
    C,r=line(c,sides);k=[0,len(C)-1]
    while len(k)<most:
        e=(tol,None)
        for a,z in zip(k,k[1:]):
            for i in range(a+1,z):
                d=C[z]-C[a];t=np.clip((C[i]-C[a])@d/(d@d+1e-9),0,1);h=np.linalg.norm(C[i]-C[a]-d*t)
                if h>e[0]:e=(h,i)
        if e[1] is None:break
        k=sorted(k+[e[1]])
    return k
def cards(b,K,share,most=1.9,least=3):
    n=min(len(K),max(least,round(len(K)*share)));s=pick(K,n,lambda c:c['V'].mean(0),[area(c['V'],c['F']).sum() for c in K]);g=min(most,(sum(area(K[i]['V'],K[i]['F']).sum() for i in range(len(K)))/sum(area(K[i]['V'],K[i]['F']).sum() for i in s))**.5)
    for i in s:c=K[i];o=c['V'].mean(0);b.add(o+(c['V']-o)*g,c['N'],c['U'],c['F'])
ICO=fl.ICO[0];OC=(np.array([[1,0,0],[-1,0,0],[0,1,0],[0,-1,0],[0,0,1],[0,0,-1.]]),np.array([[a,b_,c] for a in(0,1) for b_ in(2,3) for c in(4,5)]))
def balls(b,L,I,C,seed=0,back=-.35,grow=1.,hide=.9):           # balls of a bunch, without the faces nobody sees
    V,F=I;ce=np.array([c for c,r,u in L]);ra=np.array([r for c,r,u in L])*grow
    for i,(c,r,u) in enumerate(L):
        a=seed+i*1.9;R=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]);W=V@R.T;f=W[F].mean(1);o=c-C(c);keep=[j for j in range(len(F)) if unit(f[j])@unit(o)>back and not any(np.linalg.norm(c+f[j]*ra[i]-ce[k])<ra[k]*hide for k in range(len(L)) if k!=i)]
        if keep:x,ix=np.unique(F[keep],return_inverse=True);b.add(c+W[x]*ra[i],W[x],u,ix.reshape(-1,3))
def ball(c):o=c['V'].mean(0);return o,np.linalg.norm(c['V']-o,axis=1).max(),c['U'].mean(0)
def bunch(b,X,Q,g,s,pic=None):                       # the bunch as one tapering body; inside the near one it closes the gaps, from afar it wears painted grapes
    r0=Q[0][1];u=np.mean([q[2] for q in Q],0);hi,lo=X[:,1].max(),X[:,1].min();V=[];U=[];uv=lambda a,v:((pic[0]+4+184*a)/1024,(pic[1]+4+248*v)/1024) if pic else u
    for t in(.06,.40,.78):
        y=hi+(lo-hi)*t;q=X[abs(X[:,1]-y)<(hi-lo)*.24];c=q.mean(0);rr=(np.linalg.norm((q-c)[:,[0,2]],axis=1).max()+r0*.75)*g
        for i in range(s):a=(i+t*.9)/s*2*np.pi;V.append([c[0]+rr*np.cos(a),y,c[2]+rr*np.sin(a)]);U.append(uv(abs(2*i/s-1)*.98,.16+t*.72))
    a,z=X[np.argmax(X[:,1])],X[np.argmin(X[:,1])];m=X.mean(0);V=np.array(V+[[m[0],hi+r0*.8*g,m[2]],[z[0],lo-r0*.9*g,z[2]]]);U=np.array(U+[uv(.5,.0),uv(.5,1)]);N=(V-m)*[1,.5,1];k=3*s;b.add(V,N,U,[[k,i,(i+1)%s] for i in range(s)]+[q for w in(0,s) for i in range(s) for q in([w+i,w+s+i,w+s+(i+1)%s],[w+i,w+s+(i+1)%s,w+(i+1)%s])]+[[k+1,2*s+i,2*s+(i+1)%s] for i in range(s)])
def deci(m,n,uvs):                                     # stone: the same block with fewer faces, picture laid on from the side it looks at
    P,ix=np.unique(np.round(m['V'],3),axis=0,return_inverse=True);me=bpy.data.meshes.new('t');F=[f for f in ix.ravel()[m['F']].tolist() if len(set(f))==3];me.from_pydata(P.tolist(),[],F);o=bpy.data.objects.new('t',me);bpy.context.scene.collection.objects.link(o);d=o.modifiers.new('d','DECIMATE');d.ratio=n/len(F);e=o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    V=np.array([v.co[:] for v in e.vertices]);T=[p.vertices[:] for p in e.polygons];b=B();bpy.data.objects.remove(o)
    for f in T:
        f=[f[0],f[1],f[2]];q=V[f];nn=np.cross(q[1]-q[0],q[2]-q[0])
        if np.linalg.norm(nn)>1e-4:b.add(q,unit(nn),plan(q,nn,uvs),[[0,1,2]])
    return b
def plan(q,n,s):z=np.c_[q[:,0],-q[:,2],q[:,1]];nn=np.array([n[0],-n[2],n[1]]);ax=int(np.argmax(abs(nn)));uv=z[:,[i for i in range(3) if i!=ax]]*s;return np.c_[uv[:,0],1-uv[:,1]]
def stub(b,c,sides,old,L):                            # a short thin stem
    V=c['V'].reshape(-1,old+1,3)
    if L<2:regrid(b,c,sides,1,old)
    else:C,r=line(c,old);fl.sliver(b,C[[0,-1]],r[[0,-1]]*1.1,c['U'].mean(0),C[0][0]*9,one=True)
# ---- shapes
def make(n,parts,L):
    O={}
    for k,m in parts.items():
        b=O[k]=B();C=list(comps(weld(m) if n.startswith('TreeHouse2') and k=='Paint' else m));key=lambda c:(len(c['F']),len(c['V']));S=lambda *q:[c for c in C if key(c) in q]
        if k in('leaves_plane','leaf_wine'):
            sh=(1,.5,.22)
            if 'House' in n and 'Vines' in n:sh=(.56,.26,.11)
            elif n[:-1]=='TreeHouse':sh=(1,.5,.26)
            elif n=='OldGate':sh=(.85,.42,.2)
            if 'House' in n and 'Vines' in n and L:       # no leaves where the thin rope is left out
                Q=[c for c in comps(weld(parts['Paint']) if n.startswith('TreeHouse2') else parts['Paint']) if len(c['F'])>3];Q=np.concatenate([line(c)[0] for c in ropes(Q)[:KEEP[L]]]);C=[c for c in C if np.linalg.norm(Q-c['V'].mean(0),axis=1).min()<1.5]
            cards(b,C,sh[L],(1.35,1.5,2.3)[L]);continue
        if k=='stone':
            if n=='OldGate':
                P=weld(dict(m,U=m['V'][:,:2]));Q=sorted(comps(P),key=lambda c:len(c['F']));arch=[c for c in Q if abs(c['V'].mean(0)[2])<.8];rub=[c for c in Q if abs(c['V'].mean(0)[2])>=.8]
                if L==0:O[k]=None;O[k]=raw(m);continue
                ang=lambda c:np.arctan2(c['V'].mean(0)[1]-8,-c['V'].mean(0)[0]) ;side=[sorted([c for c in arch if (c['V'].mean(0)[0]<1.5)==s],key=lambda c:(np.arctan2(max(0,c['V'].mean(0)[1]-8),-c['V'].mean(0)[0]),)) for s in(True,False)]
                left=sorted([c for c in arch if c['V'].mean(0)[0]<2.5],key=lambda c:(c['V'].mean(0)[1] if c['V'].mean(0)[1]<9 else 9+10*(c['V'].mean(0)[0]+9)));right=sorted([c for c in arch if c['V'].mean(0)[0]>=2.5],key=lambda c:(c['V'].mean(0)[1] if c['V'].mean(0)[1]<9 else 9+10*(9-c['V'].mean(0)[0])))
                for A in(left,right):sweep(b,A,1 if L==1 else 2)
                for c in rub:
                    V=c['V'];F=c['F'];[b.add(V[f],unit(np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]])) ,plan(V[f],np.cross(V[f[1]]-V[f[0]],V[f[2]]-V[f[0]]),.09),[[0,1,2]]) for f in F]
                fixout(b,rub);continue
            if L==0:
                O[k]=b=raw(m);V=m['V'];q=V[(abs(V[:,0])<1.5)&(abs(V[:,2])<1.5)];prism(b,np.array([0,0,0.]),np.array([0,q[:,1].max()-.6,0]),1.05,1.05,7,(0,0));continue   # closes the slits between the drums
            column(b,m,L);continue
        if k=='f_moss':
            x,_=fl.lumps(m,0) if False else (None,0);O[k]=deci(m,(300,120,40)[L],.08);continue
        if k=='boards' and n=='HangingBridge':
            if L==0:O[k]=raw(m);continue
            Q=[C[i:i+6] for i in range(0,len(C),6)];V=lambda q:np.concatenate([c['V'] for c in q])
            if L==1:
                for q in Q[:]:[b.add(c['V'],c['N'],c['U'],c['F']) for c in q if abs(c['N'].mean(0)[1])>.5]  # top and underside, light between the boards
            else:
                P=[V(q).mean(0) for q in Q];P=[P[i] for i in np.linspace(0,len(P)-1,7).round().astype(int)]
                for a,z in zip(P,P[1:]):
                    for s in(1,-1):q=np.array([a+[0,0,1.37],a-[0,0,1.37],z-[0,0,1.37],z+[0,0,1.37]])+[0,.05*s,0];b.add(q,[0,s,0],np.c_[q[:,2]*.3,q[:,0]*.3],[[0,1,2],[0,2,3]])
            continue
        if k=='boards':                                   # deck: round, top and under
            for c in C:
                V=c['V'];o=V.mean(0);a=np.arctan2(V[:,2]-o[2],V[:,0]-o[0]);R=np.linalg.norm(V-o,axis=1).max();s=(28,16,10)[L];q=np.arange(s)/s*2*np.pi;W=np.c_[R*np.cos(q),q*0+o[1],R*np.sin(q)]+[o[0],0,o[2]];A=np.c_[V[:,0],V[:,2],V[:,0]*0+1];M=np.linalg.lstsq(A,c['U'],rcond=None)[0];b.add(W,c['N'][0],np.c_[W[:,0],W[:,2],W[:,0]*0+1]@M,[[0,i,i+1] for i in range(1,s-1)])
            continue
        if k=='weave':sheet(b,C[0],33,(20,12,8)[L],(4,3,2)[L]);continue
        if k=='Glow':
            for c in C:
                if L==0:b.add(c['V'],c['N'],c['U'],c['F'])
                else:P=c['V'][1:-1] if len(c['V'])==18 else c['V'];i=np.linspace(0,len(P),(8,8,5)[L],endpoint=False).round().astype(int);b.add(P[i],c['N'].mean(0),c['U'][1:-1][i],[[0,j,j+1] for j in range(1,len(i)-1)])
            continue
        if k=='Monstera':
            K=C
            for c in K:sheet(b,c,5,(2,2,1)[L],(4,2,1)[L])
            continue
        # ---- Paint
        if n.startswith('Grapes'):
            PIC=(600,544) if 'Green' in n else (600,256);Q=[ball(c) for c in C];X=np.array([q[0] for q in Q]);ax=lambda c:np.array([X[:,0].mean(),c[1]+.12,X[:,2].mean()])
            if L==0:balls(b,Q,ICO,ax,back=-.4,hide=.72);bunch(b,X,Q,.62,5)
            elif L==1:i=pick(Q,round(len(Q)*.4),lambda q:q[0]);balls(b,[Q[j] for j in i],OC,ax,back=-.2,grow=1.3,hide=.6);bunch(b,X,Q,.9,6,PIC)
            else:bunch(b,X,Q,.94,4,PIC)
            continue
        if n.startswith('Berry'):
            Q=[ball(c) for c in S((80,42))];st=S((16,15));T=[c for c in st];X=np.array([q[0] for q in Q]);far=lambda c:c+np.array([0,.3,0])
            if L==0:balls(b,Q,ICO,far,back=-.9);[b.add(c['V'],c['N'],c['U'],c['F']) for c in S((1,3))];[stub(b,c,3,4,0) for c in st]
            elif L==1:balls(b,Q,OC,far,back=-.75,grow=1.18);[stub(b,c,3,4,2) for c in st]
            else:
                i=pick(Q,4,lambda q:q[0]);tet=(np.array([[0,1,0],[.94,-.33,0],[-.47,-.33,.82],[-.47,-.33,-.82]]),np.array([[0,1,2],[0,2,3],[0,3,1],[1,3,2]]));balls(b,[Q[j] for j in i],OC,far,back=-.6,grow=1.5);stub(b,max(st,key=lambda c:np.ptp(c['V'],0)[1]),3,4,2)
            continue
        if n.startswith('AmberCap'):
            fl.cap(b,S((324,190))[0],([0,2,4,5,7,9],[0,3,5,9],[0,3,5])[L],(12,8,5)[L]);c=S((54,40))[0]
            if L<2:regrid(b,c,(6,4)[L],(2,1)[L],9)
            else:Cc,r=line(c,9);fl.sliver(b,Cc[[0,-1]],r[[0,-1]],c['U'].mean(0),0,True)
            continue
        if n.startswith(('VineBlossom','Strawberry')):
            fs=fl.flowers(S((4,6)));H=S((20,12));st=S((16,15));other=[c for c in C if key(c) in((5,8),(5,7),(2,4),(3,5))]
            if L==0:[b.add(c['V'],c['N'],c['U'],c['F']) for c in S((4,6))+other];balls(b,[ball(c) for c in H],OC,lambda c:c-np.array([0,1,0]),back=-.5)
            elif L==1:[fl.star(b,f,1.1) for f in fs];[fl.heart(b,h,fs) for h in H]
            else:[fl.quad(b,dict(f,E=f['E'][fl.ring(f['E'],f['n'])][:4]),1.2) for f in fs]
            [stub(b,c,3,4,(0,2,2)[L]) for c in st if L<2]
            if L and other:                               # leaf blades: widest place becomes the middle
                whole=[c for c in other if len(c['F'])==5];i=pick(whole,(min(12,len(whole)),5)[L-1],lambda c:c['V'].mean(0))
                for j in i:
                    c=whole[j];V=c['V'];lo=V[np.argsort(V[:,1])[:2]].mean(0);d=np.linalg.norm(V-lo,axis=1);tip=V[np.argmax(d)];ax=unit(tip-lo);w=unit(np.cross(c['N'].mean(0),ax));g=((1.2,1.7)[L-1]*area(V,c['F']).sum()/np.linalg.norm(tip-lo))
                    if L==1:mid=(lo+tip)/2+c['N'].mean(0)*.04;b.add([lo,mid-w*g,mid+w*g,tip],c['N'].mean(0),c['U'].mean(0),[[0,1,2],[1,3,2]])
                    else:b.add([lo,tip-ax*.15-w*g,tip-ax*.15+w*g],c['N'].mean(0),c['U'].mean(0),[[0,1,2]])
            continue
        if n[:-1]=='TreeHouse':
            lx=dict(TreeHouse1=-1.2,TreeHouse2=1.2)[n];post=[c for c in C if key(c)==(12,14) and abs(c['V'][:,1].min())<.02 and abs(np.ptp(c['V'][:,1])-2.5)<.02];gp=int(np.argmin([np.linalg.norm(c['V'].mean(0)[[0,2]]-[lx,8]) for c in post]));C=[c for c in C if c is not post[gp]]      # the rail is open where the ladder comes up
            for c in C:
                q=key(c)
                if c['V'][:,1].min()>2 and np.ptp(c['V'],0)[0]>15:
                    k=len(c['V'])//7;ix=[j for j in list(range(gp+1,k-1))+list(range(0,gp))];c={w:c[w].reshape(k,7,-1)[ix].reshape(len(ix)*7,-1) for w in('V','N','U')};c['F']=[0];GAP[n]=[post[(gp+1)%len(post)]['V'].mean(0),post[gp-1]['V'].mean(0)]
                lo,hi=c['V'].min(0),c['V'].max(0);d=hi-lo
                if q==(12,14):
                    post=abs(lo[1])<.02 and abs(hi[1]-2.5)<.02
                    if post:
                        i=house_posts.setdefault(n,[]);i.append(1);j=len(i)
                        if L==0:regrid(b,c,4,1)
                        elif L==1 and j%2:regrid(b,c,3,1)
                        elif L==2 and j%4==1:regrid(b,c,3,1,grow=1.5)
                    elif L<2:regrid(b,c,(4,3)[L],1)
                elif q==(24,21):regrid(b,c,(6,4,3)[L],(2,1,1)[L])
                elif q==(96,63):regrid(b,c,(5,3,3)[L],(6,4,3)[L])
                elif q==(16,18):b.add(c['V'],c['N'],c['U'],c['F']) if L==0 else cone(b,dict(c,U=np.array([[.234,.05]])),(0,11,8)[L])
                elif q in((1,3),):pass
                elif max(d)<4.8:regrid(b,c,(4,3,3)[L],(12,8,5)[L])          # window and door frames
                elif max(d)>12:regrid(b,c,(5,3,3)[L],(24,16,10)[L])         # rim and rail of the deck
                elif L<2 or d[0]>8:regrid(b,c,(4,3,3)[L],(20,12,8)[L])       # hoops round the house
            continue
        if n=='HangingBridge' or n.startswith('Ladder'):
            for i,c in enumerate(C):
                q=key(c)
                if q==(12,14):
                    if n=='HangingBridge':
                        if L==0:regrid(b,c,4,1)
                        elif L==1:regrid(b,c,3,1)
                        elif i%3==1:regrid(b,c,3,1,grow=1.6)
                    elif L==0:regrid(b,c,4,1)
                    elif L==1 or i%2==0:regrid(b,c,3,1,grow=(0,1.2,1.5)[L])
                else:k_=(follow(c,12,.01),follow(c,7,.03),follow(c,4,.08))[L];regrid(b,c,(5,3,3)[L],k_,grow=(None,None,1.5)[L])
            continue
        if n.startswith('RedMonstera'):
            for c in C:
                if L==0:regrid(b,c,3,2,5)
                else:Cc,r=line(c,5);fl.sliver(b,Cc[[0,-1]],r[[0,-1]],c['U'].mean(0),Cc[-1][0]*5,one=L==2)
            continue
        # ropes of every kind: round, in bark, thinner at the ends; the thick ones twisted from strands
        C=[c for c in C if len(c['F'])>3];big=ropes(C)
        if 'TreeHouse' in n and L:big=big[:KEEP[L]]
        for w_,c in enumerate(big):
            s=len(c['V'])//7-1;a=dict(near=(min(s,max(9,round(s*.62))),.03),mid=(max(6,round(s*.34)),.10),far=(max(4,round(s*.2)),.25))[LV[L]]
            if 'TreeHouse' in n:a=((11,.08),(7,.2),(5,.45))[L]
            Q,r=line(c);r=r*1.;bow=n.startswith('VineBow')
            if bow:r=np.full(len(r),r.max())
            if bow and L==0:twist(b,Q,r,3 if n.endswith('3') else 2,26);continue
            if L==0 and n[:-1]=='VineHang' and n[-1] in '4567' and w_==0:twist(b,Q,r*1.05,2,14,sides=4,ends=(1,.35));continue
            i=follow(c,a[0]+1,a[1]);rope(b,Q[i],r[i]*(1,1.05,1.35)[L],(6 if bow else 5,5 if bow else 3,3)[L],(.55,.55) if bow else (1,.5),arc(Q)[i])
    return {k:(b.out() if isinstance(b,B) else b) for k,b in O.items() if b is not None and (not isinstance(b,B) or b.V)}
house_posts={};GAP={};KEEP=(99,21,16);ropes=lambda C:sorted(C,key=lambda c:-line(c)[1].mean()*np.ptp(c['V'],0).max())
arc=lambda Q:np.r_[0,np.cumsum(np.linalg.norm(np.diff(Q,axis=0),axis=1))]
def rope(b,C,r,sides,ends=(1,1),at=None,step=2.6,turn=0.):
    C=np.asarray(C,float);at=arc(C) if at is None else at;t=at/at[-1];f=np.minimum(1,np.minimum(ends[0]+(1-ends[0])*t/.3,ends[1]+(1-ends[1])*(1-t)/.3));T=unit(np.gradient(C,axis=0));e=unit(np.cross(T[0],[.3,.2,1]));V=[];N=[];U=[];q=np.linspace(0,2*np.pi,sides+1);g=(2*np.pi/(sides*np.sin(2*np.pi/sides)))**.5
    for i in range(len(C)):
        e=unit(e-T[i]*(e@T[i]));d=np.cos(q+turn*at[i])[:,None]*e+np.sin(q+turn*at[i])[:,None]*np.cross(T[i],e);V.append(C[i]+d*r[i]*f[i]*g);N.append(d);p=abs((at[i]/step)%2-1);U.append(np.c_[(12+280*q/(2*np.pi))/1024,np.full(sides+1,(844+168*p)/1024)])
    m=sides+1;b.add(np.concatenate(V),np.concatenate(N),np.concatenate(U),[x for i in range(len(C)-1) for s in range(sides) for x in([i*m+s,i*m+s+1,(i+1)*m+s+1],[i*m+s,(i+1)*m+s+1,(i+1)*m+s])])
def twist(b,C,r,k,rings,sides=5,ends=(.5,.5)):
    at=arc(C);s=np.linspace(0,at[-1],rings+1);X=np.stack([np.interp(s,at,C[:,j]) for j in range(3)],1);R=np.interp(s,at,r);T=unit(np.gradient(X,axis=0));e=unit(np.cross(T[0],[.3,.2,1]));t=s/s[-1];f=np.minimum(1,np.minimum(ends[0]+(1-ends[0])*t/.3,ends[1]+(1-ends[1])*(1-t)/.3));E=[]
    for i in range(len(X)):e=unit(e-T[i]*(e@T[i]));E.append(e)
    E=np.array(E);W=np.cross(T,E);w=2*np.pi*s/(R.max()*11)
    for j in range(k):
        p=w+j*2*np.pi/k+.5*np.sin(s*.31+j*2);o=R*f*(.60,.52)[k==2]*(1+.16*np.sin(s*.43+j*3));rope(b,X+(np.cos(p)*o)[:,None]*E+(np.sin(p)*o)[:,None]*W,R*f*((.66,.56,.48) if k==3 else (.74,.5))[j],sides,step=2.2+.3*j)
def raw(m):b=B();b.add(m['V'],m['N'],m['U'],m['F']);return b
def cone(b,c,s):
    V=c['V'];t=V[0];R=V[1:];o=R.mean(0);r=np.linalg.norm(R-o,axis=1).mean();a=np.arange(s)/s*2*np.pi;W=np.r_[[t],np.c_[o[0]+r*np.cos(a),a*0+o[1],o[2]+r*np.sin(a)]];N=unit(W-[o[0],o[1]-3,o[2]]);b.add(W,N,c['U'].mean(0),[[0,1+i,1+(i+1)%s] for i in range(s)])
def prism(b,A,Z,r0,r1,s,caps=(1,1)):
    T=unit(Z-A);a=unit(np.cross(T,[.31,.2,1]));t=np.cross(T,a);q=np.arange(s)/s*2*np.pi;g=(np.pi/(s*np.sin(2*np.pi/s)/2))**.5;d=np.cos(q)[:,None]*a+np.sin(q)[:,None]*t;P,Q=A+d*r0*g,Z+d*r1*g
    for i in range(s):j=(i+1)%s;w=np.array([P[i],P[j],Q[j],Q[i]]);n=unit(d[i]+d[j]);b.add(w,n,plan(w,n,.09),[[0,1,2],[0,2,3]])
    for on,w,n in((caps[0],P,-T),(caps[1],Q,T)):
        if on:b.add(w,n,plan(w,n,.09),[[0,i,i+1] for i in range(1,s-1)])
def column(b,m,L):                                    # drums again as plain prisms; far the standing ones are one
    P,ix=np.unique(np.round(m['V'],3),axis=0,return_inverse=True);C=list(comps(dict(V=P,N=P,U=P[:,:2],F=ix.ravel()[m['F']])));D=[]
    for c in C:
        if len(c['F']) in(26,27,28) and len(c['V'])>20:Q,r=fl.longtube(c);D.append((Q[0],Q[-1],r[0],r[-1])) if Q[0][1]<Q[-1][1] else D.append((Q[-1],Q[0],r[-1],r[0]))
    up=sorted([d for d in D if abs(unit(d[1]-d[0])[1])>.8],key=lambda d:d[0][1]);ly=[d for d in D if abs(unit(d[1]-d[0])[1])<=.8]
    top=max(c['V'][:,1].max() for c in C);top=max(top,up[-1][1][1]);s=(0,8,6)[L]
    b0=[c for c in C if len(c['F'])==16][0]['V'];o=(b0.max(0)+b0.min(0))/2;prism(b,np.array([o[0],-.4,o[2]]),np.array([o[0],b0[:,1].max(),o[2]]),1.8,1.8,(0,8,6)[L],(0,1))
    if L==2:up=[(up[0][0],up[-1][1],up[0][2],up[-1][3])]
    for i,d in enumerate(up):prism(b,d[0]-[0,.06*(i>0),0],d[1],d[2],d[3],s,(0,i==len(up)-1))
    if top>up[-1][1][1]+.2:d=up[-1];prism(b,d[1],np.array([d[1][0]+.35,top,d[1][2]+.2]),d[3],d[3]*.45,(0,6,4)[L],(0,1))
    for d in ly:prism(b,d[0],d[1],d[2],d[3],(0,7,5)[L])
def sweep(b,A,step):                                  # the arch as one square beam through its blocks
    M=np.array([c['V'].mean(0) for c in A]);S=[0]+list(range(step,len(M)-1,step))+[len(M)-1];P=M[S].copy();T=unit(np.gradient(P,axis=0));P[0]-=T[0]*.8;P[-1]+=T[-1]*.9;R=[]
    if P[0][1]<1:P[0][1]=-.4
    for p,t in zip(P,T):n=unit(np.cross(t,[0,0,1]));z=np.array([0,0,1.]);R.append([p+n*1.3+z*1.27,p-n*1.3+z*1.27,p-n*1.3-z*1.27,p+n*1.3-z*1.27])
    R=np.array(R)
    for i in range(len(R)-1):
        for j in range(4):q=np.array([R[i][j],R[i][(j+1)%4],R[i+1][(j+1)%4],R[i+1][j]]);o=unit(q.mean(0)-(R[i].mean(0)+R[i+1].mean(0))/2);b.add(q,o,plan(q,o,.09),[[0,1,2],[0,2,3]])
    b.add(R[-1],T[-1],plan(R[-1],T[-1],.09),[[0,1,2],[0,2,3]])
def fixout(b,L):pass
P={}
for n in G:s,k=n.split('_',1);P.setdefault(s,{})[k]=G[n]
O={};cn={}
for n in P:
    O[n]={}
    for L in range(3):house_posts.clear();O[n][LV[L]]=make(n,P[n],L)
    print(f'{n:16}',sum(len(m['F']) for m in P[n].values()),'->',*[sum(len(m['F']) for m in O[n][l].values()) for l in LV])
pickle.dump(O,open('out.pkl','wb'));print(GAP)
