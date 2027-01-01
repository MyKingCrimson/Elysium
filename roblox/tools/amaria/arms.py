"""python3 arms.py : lets SEEN's two arms give way to its own strands: the smoothest way through all pictures that keeps them apart -> motion/seen_arms.json"""
import motion2 as M,numpy as np,json
from motion import rx,ry
S=2.55; AX=np.arange(-45,46,7.5); AY=np.arange(-7.5,45.1,7.5); ST=[(a,b) for a in AX for b in AY]; Z0=ST.index((0.,0.)); CST=np.array([[((a-c)/7.5)**2+((b-d)/7.5)**2 for c,d in ST] for a,b in ST])
M.ASIDE.clear()
def segd(p0,p1,q):   # nearest distance from points q to a stretch
    v=p1-p0; t=np.clip((q-p0)@v/(v@v),0,1); return np.linalg.norm(q-p0-t[:,None]*v,axis=1)
def costs(nm):
    f,T=M.MOVES['seen'][nm]; n=round(T*30)+1; C={k:np.zeros((n,len(ST))) for k in 'RL'}
    for i in range(n):
        F=f(i/30); pts=[]
        for j in range(1,7):
            a,b,c,d=F[f'Pull{j}_1'][0],F[f'Pull{j}_2'][0],F[f'Pull{j}_3'][0],M.tip(F,M.SR,f'Pull{j}_3'); pts+=[a+(b-a)*u for u in(.55,.7,.85)]+[b+(c-b)*u for u in np.linspace(0,1,8)]+[c+(d-c)*u for u in np.linspace(.1,1,7)]
        pts=np.array(pts); Pc,Rc=F['Chest']
        for k,sg in(('R',-1),('L',1)):
            P,A=F['Arm'+k]; E0=F['Fore'+k][0]; H=M.tip(F,M.SR,'Hand'+k); loc=[Rc.T@(x-P) for x in(E0,H)]
            for q,(a,b) in enumerate(ST):
                Q=rx(a)@ry(sg*b); e,h=(P+Rc@Q@x for x in loc); d=min(segd(P*.55+e*.45,e,pts).min(),segd(e,h,pts).min()); C[k][i,q]=60*max(0,.98-d)**2+.012*((a/7.5)**2+(b/7.5)**2)+30*max(0,1.0-h[2])
    return C
def way(C,w=.35,start=None,end=None):
    n=len(C); D=C[0].copy(); B=[]
    if start is not None: D+=1e6; D[start]-=1e6
    for i in range(1,n): G=D[:,None]+w*CST; B.append(G.argmin(0)); D=G.min(0)+C[i]
    q=int(D.argmin()) if end is None else end; o=[q]
    for b in B[::-1]: q=int(b[q]); o.append(q)
    return o[::-1]
def soft(P,loop):
    P=np.array([ST[q] for q in P]); k=np.exp(-.5*(np.arange(-9,10)/3.)**2); k/=k.sum(); X=np.concatenate([P[-10:-1],P,P[1:10]]) if loop else np.concatenate([P[:1]]*9+[P]+[P[-1:]]*9); return np.round(np.stack([np.convolve(X[:,j],k,'valid') for j in(0,1)],1),2)
O={}; i0={}
for nm in('idle','walk','attack','fall'):
    C=costs(nm); O[nm]={}
    for k in 'RL':
        if nm in('idle','walk'): c=np.concatenate([C[k],C[k][1:],C[k][1:]]); n=len(C[k]); p=way(c)[n-1:2*n-1]; p[-1]=p[0]
        else: p=way(C[k],start=i0[k],end=i0[k] if nm=='attack' else None)
        if nm=='idle': i0[k]=p[0]
        O[nm][k]=soft(p,nm in('idle','walk')).tolist()
    for k in 'RL':
        if nm in('attack','fall'): # begin exactly where the rest begins
            for j in range(10): u=1-j/10; O[nm][k][j]=[a*(1-u)+b*u for a,b in zip(O[nm][k][j],O['idle'][k][0])]; O[nm][k][-1-j]=[a*(1-u)+b*u for a,b in zip(O[nm][k][-1-j],O['idle'][k][0])] if nm=='attack' else O[nm][k][-1-j]
json.dump(O,open('motion/seen_arms.json','w'))
