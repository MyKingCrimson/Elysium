"""Bones of the sea animals. A chain is a row of joints in the drawing's own space (before prop()); bone i turns about joint i and carries what lies between i and i+1. All bones rest unturned, so a pose is only turns about the animal's own axes.
chain = name: (parent chain, or None for the root; joints; radius the chain fills; stretch of the measuring stick along x, y, z, small = that direction hardly counts; softness of the seam to its neighbours)"""
import numpy as np
V=lambda *a:np.array(a,float)
def two(f): return {k+('L' if s>0 else 'R'):(p,[(x,s*y,z) for x,y,z in J],r,q,so) for s in (1,-1) for k,(p,J,r,q,so) in f.items()}
def seal():
    import seal as m; j=lambda x,z:tuple(m.jaw(x,0,z)); return {'fore':(None,[(1.5,0,.1),(3.8,0,.6),(5.6,0,1.1),(7.2,0,1.5),(11.4,0,1.5)],1.5,(1,1,1),.35),'back':(None,[(-1,0,0),(-3.6,0,0),(-6,.1,.1),(-8.4,.35,.27),(-10.6,.65,.4),(-13.6,.9,.5)],1.7,(1,.7,.7),.5),'jaw':('fore',[j(.2,-.3),j(4.2,-.25)],.62,(1,1,1),.12),**two({'fin':('fore0',[(.9,2.0,-1.3),(-.9,4.0,-2.7),(-2.6,5.4,-4.0)],.5,(.45,1,1),.4)})}
def thresher(): return {'fore':(None,[(.6,0,.1),(3,0,.1),(5.2,0,.05),(8.6,0,0)],1.9,(1,1,1),.4),'back':(None,[(-1,0,.1),(-3.4,.1,.15),(-6,.35,.35),(-8.6,.8,.75),(-11.2,1.4,1.7),(-13.8,1.9,2.6),(-16.6,2.4,4.2),(-19.4,2.35,5.9),(-22.2,1.7,7.6),(-25,.4,9.0),(-28,-1.7,10.1)],1.4,(1,.7,.7),.5),'jaw':('fore',[(5.4,0,-1.45),(7.7,0,-1.45)],.42,(1,.5,1),.10),**two({'fin':('fore0',[(1.9,1.6,-1.2),(.2,4.4,-2.0),(-1.5,7.6,-3.3)],.45,(.4,1,1),.4)})}
def cobbleshark(): return {'fore':(None,[(1.0,0,.8),(3.2,0,.9),(5.2,0,1.2),(8.4,0,1.2)],2.0,(1,.55,1),.4),'back':(None,[(-.6,-.1,.8),(-2.5,-.4,.8),(-4.6,-.42,.85),(-6.6,-.15,.85),(-8.8,.6,.9),(-11,1.7,.95),(-13.6,3.2,1.1)],1.4,(1,.7,.7),.5),'jaw':('fore',[(4.9,0,.25),(8.4,0,.30)],.42,(1,.14,1),.08),**two({'fin':('fore0',[(1.6,2.7,.5),(1.0,4.8,.5),(.4,7.0,.12)],.45,(.3,1,1),.4)})}
def whale(): return {'fore':(None,[(1,0,.4),(5,0,.5),(9,0,.7),(20,0,.6)],4.8,(1,1,1),.8),'back':(None,[(-2,0,.4),(-6,0,.6),(-10,0,.9),(-14,0,1.4),(-18,0,2.0),(-21.5,0,2.6),(-24,0,3.4),(-27,0,4.6)],3.2,(1,.35,.7),.9),'jaw':('fore',[(8.4,0,-2.4),(19.5,0,-.6)],2.1,(1,.45,1),.18),
 **two({'fin':('fore0',[(3.4,4.5,-2.7),(2.6,7.6,-4.6),(1.2,11.4,-7.4)],.9,(.45,1,1),.5),'threadA':('finX',[(3,12,-7.6),(-1,12.6,-6.8),(-4.7,11.7,-7.5),(-8,12.5,-6.4)],.14,(1,1,1),.1),'threadB':('finX',[(-.4,11.4,-7.6),(-3.2,12,-6.7),(-6,11.1,-7.5),(-8.4,11.9,-6.4)],.12,(1,1,1),.1),'threadC':('back',[(-27.8,11.3,6.6),(-32,11.9,7.5),(-36.2,11.0,6.7),(-39.8,11.8,7.8)],.14,(1,1,1),.1),'threadD':('back',[(-27.6,8,5),(-30.4,8.6,5.9),(-33.2,7.7,5.1),(-35.6,8.5,6.2)],.12,(1,1,1),.1)})}
def ray():
    import ray as m; w=[(a,y,float(m.zw(np.array(a),np.array(float(y))))) for a,y in ((.3,1.3),(.3,3.6),(.1,6.0),(-.6,8.6),(-2.4,11.6))]; return {'fore':(None,[(.8,0,.35),(3.8,0,.4),(6.8,0,.3)],1.5,(1,1,1),.4),'back':(None,[(-1.5,0,.2),(-4.4,0,.2),(-7.5,.4,.6),(-11,1.4,1.4),(-15,1.6,2.1),(-19,.6,2.35),(-23,-1.4,2.0),(-27.5,-2.2,.9)],1.0,(1,1,1),.35),**two({'wing':(None,w,.55,(.06,1,1),.5)})}
def viper():
    import viper as m; c=lambda x:(x,float(m.cy(x)),float(m.cz(x))); j=lambda x,z:tuple(m.jaw(x,0,z)); a=m.jaw(3.7,0,-.7); return {'fore':(None,[c(-1),c(1.6),(4.2,0,.95),(9,0,1.5)],1.5,(1,1,.8),.4),'back':(None,[c(-2.6),c(-5.2),c(-7.8),c(-10.4),c(-13),c(-15.6),c(-18.2),c(-20.8),c(-23.4),c(-26),c(-29.6)],1.2,(1,.7,.6),.5),'jaw':('fore',[j(.1,-.4),j(4.5,-.3)],.9,(1,1,1),.12),
 'lure':('jaw',[tuple(a+V(.3,-.08,-.45)),tuple(a+V(1.9,-.3,-2.2)),tuple(a+V(3.8,-.1,-2.4)),tuple(a+V(5.6,.4,-1.3))],.10,(1,1,1),.06),'rod':('fore1',[(2.6,0,2.3),(2.2,0,4.6),(3.8,.2,6.9),(6.5,.4,7.6)],.10,(1,1,1),.06),**two({'fin':('fore1',[(3.0,1.1,-.4),(.9,4.2,-2.9)],.3,(.5,1,1),.3)})}
def saltdrake():
    import saltdrake as m; L=m.LEG; d={'fore':(None,[(.6,0,.2),(3.2,0,.3),(5.4,0,.6),(7.0,0,1.0),(11.2,0,1.1)],2.0,(1,1,1),.4),'back':(None,[(-1.4,0,.2),(-4,.05,.3),(-6.8,.4,.45),(-9.4,1.0,.5),(-12,1.7,.5),(-14.8,2.15,.35),(-17.6,2.0,.25),(-20,1.2,.1),(-22.5,-.1,.1)],1.3,(1,.9,.6),.5),'jaw':('fore',[(6.6,0,-.3),(10.7,0,-.4)],.55,(1,.4,1),.10)}
    for i,k in enumerate(('armL','legL','armR','legR')): q=L[i]; e=V(*q[3])+(V(*q[3])-V(*q[2]))/np.linalg.norm(V(*q[3])-V(*q[2]))*2.; d[k]=('fore0' if 'arm' in k else 'back0',[q[0],q[1],q[2],tuple(e)],.62,(1,1,1),.35)
    return d
def caskbreaker():
    d={'fore':(None,[(1.0,0,.6),(2.4,0,.9),(6.3,0,1.4)],1.5,(1,1,1),.3),'back':(None,[(.4-1.32*i,0,.5-.02*i*i) for i in range(8)]+[(-10.6,0,-.7)],1.6,(1,.8,.8),.12)}
    for s,k in ((1,'L'),(-1,'R')):
        a=[(4.4,s*1.15,.45),(3.2,s*2.0,-.9),(5.4,s*2.05,-1.2),(5.6,s*1.95,.15)] if s>0 else [(4.4,s*1.15,.45),(5.6,s*2.3,-.7),(8.0,s*2.5,.1),(9.9,s*2.2,-.5)]; e=V(*a[3])+(V(*a[3])-V(*a[2]))/np.linalg.norm(V(*a[3])-V(*a[2])); d['club'+k]=('fore',[*a[:3],tuple(e)],.5,(1,1,1),.12); d['eye'+k]=('fore',[(5.5,s*.55,1.75),(6.4,s*1.25,3.4)],.45,(1,1,1),.1)
        for q in range(3): d[f'leg{q}{k}']=(f'back{q}',[(.4-.9*q,s*1.2,-.2),(.6-.9*q,s*2.5,-.5),(-.1-.9*q,s*3.0,-2.8)],.14,(1,1,1),.08)
        for q in range(5): x=-2.6-1.32*q; d[f'oar{q}{k}']=(f'back{q+2}',[(x,s*1.15,-.5),(x-.45,s*1.65,-2.0)],.18,(.7,1,1),.08)
        d['horn'+k]=('fore',[(6.1,s*.5,1.5),(7.8,s*1.6,2.4),(10.5,s*4.4,3.8)],.3,(1,.6,.6),.1)
    return d
def kraken():
    import kraken as m; F,S,U,O=m.F,m.S,m.U,m.O; d={'fore':(None,[(.4,0,-.1),(2.6,.3,-1.0)],1.6,(1,1,1),.35),'back':(None,[(-.7,0,.25),(-3.2,0,1.35),(-6.6,0,2.9),(-10,0,4.45),(-14,0,6.2)],2.3,(1,.45,1),.4)}
    for i in range(8):
        a=2*np.pi*(i+.5)/8; r=U*np.cos(a)+S*np.sin(a); t=S*np.cos(a)-U*np.sin(a); L=[1.0,1.12,.92,1.05,1.1,.95,1.15,.9][i]; sg=1 if i%2 else -1; d[f'arm{i}']=('fore',[tuple(q) for q in (O+F*.6+r*1.1,O+F*2.6*L+r*1.8,O+F*5.2*L+r*3.4,O+F*7.6*L+r*5.6+t*.5*sg,O+F*8.6*L+r*8.0+t*1.6*sg,O+F*7.4*L+r*9.6+t*3.0*sg,O+F*5.9*L+r*9.3+t*4.0*sg)],.45,(1,1,1),.30)
    for s,e,k in ((1,(17.5,3.6,-2.2),'L'),(-1,(15.0,-5.4,-7.6),'R')): e=V(*e); a=O+S*s*.5; d['whip'+k]=('fore',[tuple(q) for q in (a+F*.8+S*s*.3,a+F*5+S*s*1.6,a*.35+e*.65+V(0,0,1.7),e-F*1.0,e+F*3.8+V(0,0,1.3))],.14,(1,1,1),.05)
    return d
def seg(p,J,q):
    """distance to a row of joints and where along it (0 .. bones)"""
    J=np.asarray(J)*q; p=p*q; best=np.full(len(p),1e9); u=np.zeros(len(p))
    for i,(a,b) in enumerate(zip(J[:-1],J[1:])): d=b-a; t=np.clip(((p-a)@d)/(d@d),0,1); e=np.linalg.norm(p-a-t[:,None]*d,axis=1); m=e<best-1e-9; best=np.where(m,e,best); u=np.where(m,i+t,u)
    return best,u
def bones(name,warp):
    G=globals()[name](); N=['root']; P=[-1]; J=[V(0,0,0)]; at={}; W={}
    for k,(par,js,r,q,so) in G.items(): W[k]=(warp(js),r,np.array(q,float),so)
    order=list(G)
    for k in order:
        par=G[k][0]; par=par and par.replace('X',k[-1]); js=W[k][0]
        if par is None: p=0
        elif par[-1].isdigit() and par[:-1] in at: p=at[par[:-1]]+int(par[-1])
        else: p=at[par]+len(G[par][1])-2
        at[k]=len(N)
        for i in range(len(js)-1): N.append(f'{k}{i}'); P.append(p if i==0 else len(N)-2); J.append(js[i])
    return N,np.array(P),np.array(J),at,W
def weights(name,T,part,N,at,W):
    """four bones a corner at most; small pieces (teeth, eyes, barnacles) stay whole; a limb drawn as its own piece never hangs on another limb"""
    p=T.reshape(-1,3); pc=np.repeat(part,3); q=p.copy(); ks=list(at); body=[k in ('fore','back') for k in ks]; body=np.array(body); w=np.zeros((len(p),len(N))); cnt=np.bincount(pc); main=int(np.argmax(cnt)); small=set()
    for k in range(part.max()+1):
        m=pc==k
        if m.any() and k!=main and np.linalg.norm(np.ptp(p[m],axis=0))<2.6 and m.sum()<1400: q[m]=p[m][:max(3,m.sum()//4)].mean(0); small.add(k)
    D=np.zeros((len(p),len(ks))); G=np.zeros_like(D); Uu={}
    for i,k in enumerate(ks): js,r,s,so=W[k]; d,u=seg(q,js,s); G[:,i]=d-r; D[:,i]=(d-r)/so; Uu[k]=u
    for k in range(part.max()+1):
        m=pc==k
        if not m.any() or k==main: continue
        g=np.maximum(G[m],-.05).mean(0) if k not in small else G[m][0]; o=np.argsort(g); best=o[0]
        if name=='kraken' and k not in small and ks[best][:3] in ('arm','whi') and np.maximum(G[m],0).mean(0)[best]>.25: keep=[i for i in o if ks[i][:3]=='arm'][:2]      # the cloak hangs between two arms
        elif body[best]: keep=np.where(body)[0]
        else: keep=[best]
        z=np.ones(len(ks),bool); z[keep]=False; r=np.where(m)[0]; D[np.ix_(r,np.where(z)[0])]=1e6
    e=D-D.min(1,keepdims=True); e=np.where(e<4,np.exp(-e*1.6),0); e/=e.sum(1,keepdims=True)
    for i,k in enumerate(ks):
        n=len(W[k][0])-1; u=Uu[k]; c=np.clip(u-.5,0,n-1); a=np.floor(c).astype(int); f=c-a; f=f*f*(3-2*f); b=np.minimum(a+1,n-1); r=np.arange(len(p)); np.add.at(w,(r,at[k]+a),e[:,i]*(1-f)); np.add.at(w,(r,at[k]+b),e[:,i]*f)
    top=np.argsort(-w,1)[:,:4]; v=np.take_along_axis(w,top,1); v[v<.02]=0; v/=v.sum(1,keepdims=True); return top,v
def save(name,warp,T,part):
    N,P,J,at,W=bones(name,warp); b,w=weights(name,T,part,N,at,W); np.savez(f'/tmp/ga/{name}_rig.npz',names=np.array(N),parent=P,joint=J,bone=b,weight=w,chain=np.array(list(at)),start=np.array(list(at.values())),count=np.array([len(W[k][0])-1 for k in at])); print(name,'bones',len(N),flush=True)
