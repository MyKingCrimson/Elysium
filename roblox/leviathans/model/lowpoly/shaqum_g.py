"""Shaqum for the game: python3 shaqum_g.py -> out/shaqum. Lies straight, head at +X. Head, front, ONE middle length that is laid down again and again (its ends match), and
a tail in two lengths: 1,500 + n x 1,814 + 3,627 studs, so all 22,000 studs of him cost only a few pictures."""
from gm import *; import shaqum as Q_, time
t0=time.time(); lk.EYEK=1.; Q_.DRY=1; M=Game('#7f868c',.34,.005,.36,1.35,None,.25); RG=Q_.RING; ST3=3*RG; NF,NM,NT=30,39,78; LT=(NF+NM+NT)*RG
RAD=lambda s:Q_.R0*np.interp(s,[0,2,6,14,(NF+NM)*RG,(NF+NM+NT*.45)*RG,(NF+NM+NT*.85)*RG,LT],[1.10,1.04,.96,1.,1.,.78,.42,.06])
CUT=[('Front',0,NF),('Middle',NF,NF+NM),('Tail1',NF+NM,NF+NM+NT//2),('Tail2',NF+NM+NT//2,NF+NM+NT)]
B={}; W=dict(w='',k={}); fix=lambda n:(lambda P,x:[{n:1.}]*len(P)); o={k:getattr(Q_,k) for k in ('limb','put','tooth','strands')}
def on(b): M.w=fix(b)
def n_(k): W['k'][k]=W['k'].get(k,-1)+1; return W['k'][k]
def bone(n,p,h): B[n]=(p,np.array(h,float))
NJ=(NF+NM+NT)//3+1
for i in range(NJ): bone(f'S{i:02d}',f'S{i-1:02d}' if i else 'Root',(-i*ST3,0,0))
def bodyw(s): a=np.clip(s/ST3,0,NJ-1); i=int(a+1e-6); f=max(a-i,0.); j=min(i+1,NJ-1); d={f'S{i:02d}':1-f}; d[f'S{j:02d}']=d.get(f'S{j:02d}',0)+f; return d
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    M.share=None; M.den=.8; q=np.asarray(ctl)[:,:3]
    if W['w']=='side':
        s=-q[0][0]; k=min(int(s/ST3),NJ-1); sd='LR'[int(q[0][1]<0)]; m=f'Foot{sd}{k:02d}'
        if m not in B: P=V(-(k+.5)*ST3,(1 if sd=='L' else -1)*float(RAD(s))*.95,0); bone(m,f'S{k:02d}',P)
        if n==6 and sides==6: M.rc=(4,5); M.share='foot'; W['j']=0; on(m)
        elif n==4:
            W['j']+=1; M.rc=(3,3); M.share='bristle'; M.den=.5; on(m)
            if W['j'] in (1,5) and W['far']: return
        else: M.rc=(3,4); M.share='gill'; d=bodyw(s); M.w=lambda P,x:[d]*len(P)
    elif n==38:                                                               # a feeler: five joints
        i=n_('feel'); nm=f'Feel{i+1}_'; js=[0,2,4,6,7]
        for k,j in enumerate(js): bone(f'{nm}{k+1}',f'{nm}{k}' if k else 'Head',q[min(j,len(q)-1)])
        def wt(P,x):
            out=[]
            for u in x[:,0]*(len(q)-1): a=np.interp(u,js,range(5)); c=int(a); f=float(ss(0,1,a-c)); e=min(c+1,4); d={f'{nm}{c+1}':1-f}; d[f'{nm}{e+1}']=d.get(f'{nm}{e+1}',0)+f; out.append(d)
            return out
        M.w=wt; M.rc=(17,6); M.den=1.; W['last']=(nm,q,js)
    elif n==44:                                                               # a sickle: it swings on one joint, its point on a second
        i=n_('sick'); nm='Sickle'+('Big' if i%2==0 else 'Small')+'LR'[i//2]; bone(nm,'Head',q[1]); bone(nm+'Tip',nm,q[3]); W['sick']=(nm,q); M.w=lambda P,x:[{nm:float(1-a),nm+'Tip':float(a)} for a in ss(2.6,3.4,x[:,0]*(len(q)-1))]; M.rc=(20,9); M.den=1.2
    elif n==12 and sides==10: nm=W['sick'][0]; M.w=lambda P,x:[{'Head':float(1-a),nm:float(a)} for a in ss(.1,.5,x[:,0])]; M.rc=(8,8)
    elif n==14: on('Head'); M.rc=(6,4); M.share='wet'; M.den=.5
    else: on('Head'); M.rc=(6,6); M.share='palp'
    o['limb'](M,ctl,paint,n,sides,cell,flat,up)
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06):
    b=np.asarray(b,float); M.den=.8; M.rc=(4,5)
    if n_('feel')>=0: W['k']['feel']-=1
    if W['k'].get('sick',-1)<0:                                               # ice on a feeler
        nm,q,js=W['last']; M.share='ice'; M.rc=(3,3); on(nm+str(1+int(np.argmin([np.linalg.norm(b-q[min(j,len(q)-1)]) for j in js]))))
    else: nm,q=W['sick']; M.share='thorn'; tip=np.linalg.norm(b-q[-1])<np.linalg.norm(q[3]-q[-1]); on(nm+'Tip' if tip else nm)
    o['tooth'](M,b,d,L,r,col,root,bend,cell)
def put(M,C,faces,X,paint,cell=.13): on('Head'); M.share=None; M.den=1.; M.clay(C,420,X,paint)
for d in (limb,put,tooth): setattr(Q_,d.__name__,d)
lk.limb=limb; lk.put=put
if __name__=='__main__':
    ctl=[(-LT*i/8,0,0) for i in range(9)]; T=Q_.Trunk(ctl,int(LT/RG*5)+1,8,RAD,Q_.sec,up=V(0,0,1)); f_=Q_.hide(RAD); an=np.linspace(0,2*np.pi,18,endpoint=False)
    for n,a,b in CUT:
        M.piece=n; us=np.array([.04,.30,.72]); s=np.r_[((np.arange(a,b)[:,None]+us)*RG).ravel(),b*RG]; s[0]=a*RG; A,SS=np.meshgrid(an,s); y,z=Q_.sec(A,SS+1e-4); r=RAD(s)[:,None]; P0=T.at(0); Q=np.stack([-SS,np.zeros_like(SS),np.zeros_like(SS)],-1)+P0[3]*(y*r)[...,None]+P0[2]*(z*r)[...,None]
        M.half=False; M.rc=None; M.share=None; M.den=1.; M.w=lambda P,x:[bodyw(q) for q in x[:,0]]; M.grid(Q,np.stack([SS,A/(2*np.pi)],-1),f_,close=True)
        W['w']='side'; W['far']=n!='Front'; Q_.bristles(M,T,max(a*RG,RG),b*RG-.01 if n!='Tail2' else LT-6); W['w']=''
    M.piece='Head'; bone('Head','S00',(0,0,0)); on('Head')
    g=M.grid
    def gr(q,uv,p,**k):
        if len(q)==9 and np.shape(q)[1]==56: M.rc=(9,26); M.share=None; M.den=1.
        g(q,uv,p,**k)
    M.grid=gr; X=Xf(V(.25,0,0),np.stack([V(1,0,0),V(0,1,0),V(0,0,1)],1),Q_.R0*1.03); Q_.head(M,X); del M.grid
    print('triangles',M.tris,round(time.time()-t0),flush=True)
    info=M.finish('out/shaqum'); json.dump(dict(bones=[dict(n=n,p=B[n][0],h=(np.asarray(B[n][1],float)*SC).round(2).tolist()) for n in B],spine=[i*ST3*SC for i in range(NJ)],cut=[(n,a*RG*SC,b*RG*SC) for n,a,b in CUT],pieces=info),open('out/shaqum/bones.json','w'))
    print('bones',len(B),'missing',{b for p in info for b in np.load(f'out/shaqum/{p}.npz')['bones']}-set(B),round(time.time()-t0),'s')
