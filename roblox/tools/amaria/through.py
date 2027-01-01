"""python3 through.py : how deep the strands of SEEN go into its own body, arms and head, for each movement"""
import motion2 as M,numpy as np,math
W=[(0,2.15,1.85),(.4,1.80,1.50),(1.0,1.36,1.10),(1.7,1.02,.80),(2.4,.74,.57),(2.95,.56,.43),(3.3,.62,.46),(3.8,.80,.52),(4.15,.90,.51),(4.40,.86,.45),(4.60,.58,.37),(4.76,.38,.31)]
Z=[q[0] for q in W]; S=2.55
def deep(F,i):
    """[(studs inside, where)] for the two outer stretches of strand i and the last third of the first"""
    a,b,c,d=F[f'Pull{i}_1'][0],F[f'Pull{i}_2'][0],F[f'Pull{i}_3'][0],M.tip(F,M.SR,f'Pull{i}_3'); w=(0,'')
    for p,q,us in((a,b,(.7,.85,1)),(b,c,np.linspace(0,1,7)),(c,d,np.linspace(0,1,7))):
        for u in us:
            x=p+(q-p)*u
            for n,lo,hi in(('Hips',.2,3.0),('Chest',3.0,4.7)):
                P,R=F[n]; l=(R.T@(x-P)+M.HS[n])/S
                if lo<l[2]<hi:
                    h,e=np.interp(l[2],Z,[k[1] for k in W]),np.interp(l[2],Z,[k[2] for k in W]); k=math.hypot(l[0]/h,l[1]/e)
                    if k<1: w=max(w,(round((1-k)*min(h,e)*S,2),n))
            P,R=F['Head']; l=R.T@(x-P)-np.array((0,0,.6*S)); r=math.sqrt((l@l)); w=max(w,(round(.62*S-r,2),'Head'))
            for s in 'RL':
                e0,e1,e2=F['Arm'+s][0],F['Fore'+s][0],M.tip(F,M.SR,'Hand'+s)
                for g,h in((e0*.6+e1*.4,e1),(e1,e2)): v=h-g; t=np.clip((x-g)@v/(v@v),0,1); w=max(w,(round(.27*S-np.linalg.norm(x-g-v*t),2),'Arm'+s))
    return w
if __name__=='__main__':
    for nm,(f,T) in M.MOVES['seen'].items():
        o={}
        for k in range(int(T*30)+1):
            F=f(k/30); F.pop('_over')
            for i in range(1,7):
                d=deep(F,i)
                if d[0]>.12: o.setdefault((i,d[1]),[0,0,0]); q=o[i,d[1]]; q[1]+=1; q[0],q[2]=max((q[0],q[2]),(d[0],round(k/30,2)))
        print(nm,{f'{i} {n}':f'{a} studs, {c} of {int(T*30)} frames, worst {t}' for (i,n),(a,c,t) in sorted(o.items())})
