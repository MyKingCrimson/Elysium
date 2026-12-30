"""Nuru for the game: python3 nuru_g.py -> out/nuru. Bound in the approved hunting pose: shell and hood hard, seven arms and two lamp arms as chains of bones, beak in two halves."""
from gm import *; import nuru, time
t0=time.time(); lk.EYEK=.95; lk.WET=1; M=Game('#5b5560',.24,.003,.20,1.2,lambda gl,p:((gl>.99)|(np.abs(gl-.5)<.02),np.where(gl>.99,2.6,.20)),1.2)
B={'Shell':('Root',V(-3,2,17))}; W=dict(w='shell',k={}); fix=lambda n:(lambda P,x:[{n:1.}]*len(P)); G0=Game.grid
def on(b): M.w=fix(b)
def n_(k): W['k'][k]=W['k'].get(k,-1)+1; return W['k'][k]
def bone(n,p,h): B[n]=(p,np.array(h,float))
o={k:getattr(nuru,k) for k in ('limb','put','tooth','plate','eye','sinews','shell','lantern','tentacle','head','wrecks')}
NB=9                                                                        # bones in an arm
def chainw(L,nm,root,n):
    """share along an arm of length L; the first stretch grows out of the head"""
    def f(P,x):
        out=[]
        for s in x[:,0]:
            a=np.clip(s/L,0,1)**.9*n; i=min(int(a),n-1); f=float(ss(0,1,a-i)); d={f'{nm}{i+1}':1-f}; j=min(i+1,n-1); d[f'{nm}{j+1}']=d.get(f'{nm}{j+1}',0)+f; q=float(ss(0,.05,s/L))
            if q<1: d={k:v*q for k,v in d.items()}; d[root]=1-q
            out.append(d)
        return out
    return f
def put(M,C,faces,X,paint,cell=.13):
    w=W['w']; M.share=None; M.den=1.
    if w=='shell': return                                                  # the plug deep inside is never seen
    if w=='eye': faces=420; M.den=1.5
    elif w=='head':
        i=n_('hp'); faces=(3000,260,220,220)[i]; M.den=(1.,.5,.7,.7)[i]; on('Head'); M.piece='Beak' if i else 'Head'
    M.clay(C,faces,X,paint)
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    w=W['w']; M.share=None; M.den=.8
    if w=='shell': M.rc=(3,5); M.share='barn'
    elif w=='wreck': M.rc=(min(n,5),4); M.share=('wood',n); M.den=.6
    elif w=='head': on('Head'); M.rc=(9,6); M.share='spine'
    elif w=='sinew': M.rc=(7,4); M.share='sinew'; M.den=.6
    elif w=='horn': M.rc=(7,5); M.share='horn'
    elif w=='lamp':
        i=n_('lamp'); nm='Lamp'+'RL'[i]; q=np.asarray(ctl)[:,:3]; c=curve(ctl,400)[:,:3]; L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(c,axis=0),axis=1))]; N=7
        for j in range(N): bone(f'{nm}{j+1}',f'{nm}{j}' if j else 'Head',c[int(((j/N)**(1/.9))*399)])
        W['lamp']=f'{nm}{N}'; M.rc=(26,8); M.den=.8; u=chainw(1.,nm,'Head',N); M.w=u; M.piece='Lamps'
    o['limb'](M,ctl,paint,n,sides,cell,flat,up)
def lantern(M,p,r,down=V(0,0,-1)):
    W['w']='horn'; on(W['lamp']); add=M.add; on(W['lamp'])
    def glass(T,paint,X=None,soft=None,cell=.13,both=False):
        q,inv=np.unique(np.round(np.asarray(T).reshape(-1,3),4),axis=0,return_inverse=True); M.share=None; M.den=1.2; M.wrap(q,unit(q-p),inv.reshape(-1,3),M.w,paint)
    M.add=glass; o['lantern'](M,p,r,down); del M.add; W['w']='lamp'
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06): M.piece='Beak'; M.rc=(4,4); M.share='hook'; M.den=.7; on('Head'); o['tooth'](M,b,d,L,r,col,root,bend,cell)
def plate(M,base,d,out,L,Wd,H,paint,shape=(.55,1.,.95,.6,.05),bend=0.,cell=.13):
    if W['w']=='arm':
        i=n_('ap'); M.share=('scute',i%2); M.rc=(4,5); M.den=.8; s=W['s']; W['s']+=3.4; q=W['cw'](None,np.array([[s]]))[0]; b=max(q,key=q.get); M.w=lambda P,x:[q]*len(P)
    else: M.rc=(5,5); M.share='hood'; M.den=1.
    o['plate'](M,base,d,out,L,Wd,H,paint,shape,bend,cell)
def eye(M,c,*a,**k):
    p=W['w']; W['w']='eye'; s='LR'[n_('eye')]; bone('Eye'+s,'Head',c); g=M.grid
    def gr(*q,**w): M.rc=(9,18); M.den=1.8; M.share=None; on('Eye'+s); g(*q,**w); on('Head')
    M.grid=gr; o['eye'](M,c,*a,**k); del M.grid; W['w']=p
def sinews(M,*a,**k): p=W['w']; W['w']='sinew'; M.piece='Beak'; M.w=lambda P,x:[{'Head':float(1-a),'BeakLow':float(a)} for a in x[:,0]]; o['sinews'](M,*a,**k); W['w']=p
def shell(M,X):
    W['w']='shell'; on('Shell'); M.piece='Shell'
    def gr(Q,UV,f,**k):
        if len(Q)>100: M.rc=(100,24); M.share=None; M.den=1.
        else: M.rc=(3,5)
        G0(M,Q,UV,f,**k)
    M.grid=gr; r=o['shell'](M,X); del M.grid; return r
def wrecks(M,*a):
    W['w']='wreck'; on('Shell'); M.piece='Wrecks'
    def gr(Q,UV,f,**k):
        q=np.shape(Q)
        if q[0]==6 and q[1]==6:                                               # a sail: its torn hem is cut into the shape
            t=lambda p,u,v:u>.72+.24*np.sin((v*2-1)*9); A=np.asarray(Q); M.share='sail'; M.den=1.; fp=lambda p,u,v,uu:(f(p,np.stack([u,v*2-1],1),None)[0],np.zeros(len(p))); M.skin_(A,fp,t); return
        G0(M,Q,UV,f,**k)
    M.grid=gr; o['wrecks'](M,*a); del M.grid
def head(M,X,g):
    W['w']='head'; bone('Head','Shell',X((-3.5,0,0))); bone('BeakUp','Head',X((1.6,0,-1.6))); bone('BeakLow','Head',X((1.4,0,-3.4))); on('Head'); M.piece='Head'
    def gr(Q,UV,f,**k):
        if np.shape(Q)[:2]==(34,23): i=n_('beak'); M.piece='Beak'; M.rc=(20,13); M.share=None; M.den=1.6; on(('BeakUp','BeakLow')[i]); G0(M,Q,UV,f,**k); on('Head'); return
        G0(M,Q,UV,f,**k)
    M.grid=gr; W['hg']=gr; o['head'](M,X,g); 
    if 'grid' in M.__dict__: del M.grid
def tentacle(M,ctl,r0,k,club=False):
    W['w']='arm'; W['s']=3.; M.piece=f'Arm{k+1}'; P,s=lk.spine(ctl,300); L=s[-1]; nm=f'Arm{k+1}_'
    for j in range(NB): bone(f'{nm}{j+1}',f'{nm}{j}' if j else 'Head',P[int((j/NB)**(1/.9)*299)])
    W['cw']=chainw(L,nm,'Head',NB); W['n']=0
    def gr(Q,UV,f,**kk):
        if np.shape(Q)[1]==16: M.rc=(44,12); M.share=None; M.den=1.; M.w=W['cw']; G0(M,Q,UV,f,**kk); return
        i=W['n']; W['n']+=1                                                    # the suckers, as shallow cups
        q=W['cw'](None,np.array([[2.5+1.15*(i//2)]]))[0]; M.w=lambda P,x:[q]*len(P); M.rc=(3,5); M.share='sucker'; M.den=1.; G0(M,Q,UV,f,**kk)
    M.grid=gr
    def pl(*a,**kk): del M.__dict__['grid']; plate(*a,**kk); M.grid=gr
    nuru.plate=pl; r=o['tentacle'](M,ctl,r0,k,club); nuru.plate=plate; del M.grid; W['w']='lamp'; return r
for d in (limb,put,tooth,plate,eye,sinews,shell,lantern,tentacle,head,wrecks): setattr(nuru,d.__name__,d)
lk.put=put; lk.limb=limb
A=[(a,r*1.12) for a,r in nuru.ARMS]; A[0]=([(27,-13,3),(34,-22,14),(35,-27,27),(29,-28,36),(23,-24,35)],2.7); A[4]=([(34,-8,-2),(47,-12,1),(56,-19,12),(57,-25,25),(51,-27,33)],2.7); A[6]=([(34,3,-3),(48,3,-3),(60.5,-2,2),(68,-10,8),(66,-17,12)],A[6][1]); nuru.LAMPS[0]=([(12,-9,28),(15,-20,39),(24,-26,40),(31,-28,31)],1.7)
if __name__=='__main__':
    nuru.build(M,(-3,2,17),-31,0,A,nuru.LAMPS,(44,-50,2))
    print('triangles',M.tris,round(time.time()-t0),flush=True)
    info=M.finish('out/nuru'); json.dump(dict(bones=[dict(n=n,p=B[n][0],h=(np.asarray(B[n][1],float)*SC).round(2).tolist()) for n in B],spine=[],pieces=info),open('out/nuru/bones.json','w'))
    print('bones',len(B),'missing',{b for p in info for b in np.load(f'out/nuru/{p}.npz')['bones']}-set(B),round(time.time()-t0),'s')
