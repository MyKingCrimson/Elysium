"""Kishar for the game: python3 kishar_g.py -> out/kishar. Stands as in the approved picture; a crab's shell is hard, so nearly every part hangs on one bone."""
from gm import *; import kishar, kishar_turtle as old, time
t0=time.time(); lk.EYEK=.25; M=Game('#6a6459',.25,.004,.17,1.2,lambda gl,p:(np.abs(gl-.5)<.02,.45),1.3)
B={'Body':('Root',V(0,0,24))}; ST=dict(b='Body',k={}); fix=lambda n:(lambda P,x:[{n:1.}]*len(P))
def on(b): ST['b']=b; M.w=fix(b)
def n_(k): ST['k'][k]=ST['k'].get(k,-1)+1; return ST['k'][k]
def bone(n,p,h): B[n]=(p,np.array(h,float))
o=dict(limb=kishar.limb,put=kishar.put,tooth=kishar.tooth,plate=kishar.plate,eye=kishar.eye,sinews=kishar.sinews,seg=kishar.seg,bead=kishar.bead,leg=kishar.leg,arm=kishar.arm,claw=kishar.claw,face=kishar.face,tail=kishar.tail,shell=kishar.shell,barn=kishar.barn,torso=kishar.torso,ruins=kishar.ruins); W=ST
def put(M,C,faces,X,paint,cell=.13):
    w=W.get('w'); M.share=None; M.den=1.; M.rc=None
    if w=='torso': faces,M.den=6800,1.05
    elif w=='bead': faces=84; M.den=.7
    elif w=='claw':
        faces=2300 if n_('claw')%2==0 else 1250; M.den=1.1
    elif w=='eye': faces=360; M.den=2.4
    M.clay(C,faces,X,paint)
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    w=W.get('w'); M.share=None; M.den=1.
    if w=='barn': M.rc=(3,5); M.share='barn'; M.den=1.; 
    elif w=='leg': on(W['leg']+'D'); M.rc=(8,7); M.den=.9
    elif w=='sinew': M.rc=(7,4); M.share='sinew'; M.den=.6
    elif w=='face':
        i=n_('fl'); q=i%3; s='LR'[i//3] if i<6 else ''
        if i>=6: on('Head_'); M.rc=(4,3); M.share='weed'; M.den=.5
        elif q==0: bone('Stalk'+s,'Body',ctl[0][:3]); on('Stalk'+s); M.rc=(6,7)
        else: m='Mill'+s+'UL'[q-1]; bone(m,'Body',ctl[0][:3]); on(m); M.rc=(9,8); M.share=('mill',q); M.den=1.3
        if s=='' : M.w=fix('Body')
    else:                                                                    # weed under the rim
        if n_('weed')%3==2: return
        M.rc=(4,3); M.share='weed'; M.den=.5
    o['limb'](M,ctl,paint,n,sides,cell,flat,up)
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06):
    M.rc=(4,4); M.den=.6; M.share=('tooth',tuple(np.round(col,2)))
    if W.get('w')=='face': i=n_('ft'); on(('DoorA' if i%14<9 else 'DoorB')+'LR'[i//14]); M.den=1.
    o['tooth'](M,b,d,L,r,col,root,bend,cell)
def plate(M,base,d,out,L,Wd,H,paint,shape=(.55,1.,.95,.6,.05),bend=0.,cell=.13):
    w=W.get('w'); M.rc=(5,5); M.share=None; M.den=1.
    if w=='face': i=n_('fp'); s='LR'[i//2]; m=('DoorA' if i%2==0 else 'DoorB')+s; bone(m,'Body' if i%2==0 else 'DoorA'+s,base); on(m); M.den=1.3
    elif w=='tail':
        i=n_('tp')
        if i<14: on(f'Tail{min(i//2+1,7)}'); M.share=('swim',(i//2)%2,i%2); M.rc=(5,4)
        else: m=f'Fan{i-13}'; bone(m,'Tail8',base); on(m); M.rc=(5,5); M.share=('fan',i%3); M.den=.9
    elif w=='shell': M.share='curtain'; M.rc=(5,3); M.den=.6
    o['plate'](M,base,d,out,L,Wd,H,paint,shape,bend,cell)
def eye(M,c,*a,**k):
    p=W['w']; W['w']='eye'; g=M.grid
    def gr(*q,**w): M.rc=(7,12); M.den=2.4; M.share=None; g(*q,**w)
    M.grid=gr; o['eye'](M,c,*a,**k); del M.grid; W['w']=p
def sinews(M,*a,**k): p=W['w']; W['w']='sinew'; on('Body'); o['sinews'](M,*a,**k); W['w']=p
def seg(M,a,b,r0,r1,up,rows=13,wide=.74,spines=0,seed=0,bow=0.):
    q=W['joint']; m=W['leg']+'ABCD'[q]; bone(m,W['leg']+'ABCD'[q-1] if q else 'Body',a); on(m); W['joint']+=1; p=W['w']; M.rc=(9 if rows>9 else 7,10); M.share=None; M.den=.95; return o['seg'](M,a,b,r0,r1,up,rows,wide,spines,seed,bow)
def bead(M,c,r,k=0):
    m=W['leg']+'ABCD'[W['joint']]; bone(m,W['leg']+'ABCD'[W['joint']-1],c); on(m); p=W['w']; W['w']='bead'; o['bead'](M,c,r,k); W['w']=p
def leg(M,i,s,step,low=0.):
    n='LR'[s<0]; W.update(w='leg',leg=f'Leg{n}{i+1}',joint=0); M.piece=f'Legs{n}{"Front" if i<2 else "Back"}'; return o['leg'](M,i,s,step,low)
def arm(M,s,*a):
    n='LR'[s<0]; W.update(w='arm',leg=f'Arm{n}',joint=0); M.piece='Claw'+n; o['arm'](M,s,*a); W['w']='weed'; on('Body'); M.piece='Town'
def claw(M,X,open_,crush,k):
    W['w']='claw'; m=W['leg']; bone(m+'D',m+'C',X.then((8.5,0,4.4*(1. if crush else .74)),kishar.rot(0,open_),1.).o); on(m+'C'); W['cl']=m; o['claw'](M,X,open_,crush,k)
def barn(M,C,X,spots,rng,n=16,l0=(.35,1.0)):
    p=W.get('w'); W['w']='barn'
    if p=='claw': on(W['cl']+'C')
    else: on('Body')
    o['barn'](M,C,X,spots,rng,n,l0); W['w']=p
    if p=='claw': on(W['cl']+'D')
def torso(M): W['w']='torso'; on('Body'); M.piece=lambda p:np.where(p[:,0]>7,'BodyFront',np.where(p[:,0]>-8,'BodyMid','BodyBack')); return o['torso'](M)
def shell(M,C): W['w']='shell'; M.piece='Town'; M.den=.9; M.share=None; o['shell'](M,C)
def ruins(M,C): W['w']='ruins'; M.den=1.; M.share=None; o['ruins'](M,C)
def face(M,C,g): W['w']='face'; M.piece='Head'; o['face'](M,C,g); W['w']='weed'; on('Body')
def tail(M): W['w']='tail'; M.piece='Tail'; o['tail'](M); W['w']='weed'; on('Body'); M.piece='Head'
TJ=[2.]+[5.4+6.4*i for i in range(8)]
def draw(T,M,paint,cell=.13):
    if W.get('w')=='tail':
        for i,s in enumerate(TJ): s=min(s,T.L-4.5); bone(f'Tail{i}',f'Tail{i-1}' if i else 'Body',T.at(s)[0])
        def w(P,x):
            out=[]
            for s in x[:,0]: a=np.interp(s,TJ,range(9)); i=int(a); f=float(ss(.45,1.,a-i)); i=min(i,8); d={f'Tail{i}':1-f}; j=min(i+1,8); d[f'Tail{j}']=d.get(f'Tail{j}',0)+f; out.append(d)
            return out
        M.half=True; M.rc=(46,18); M.w=w; M.den=1.; M.share=None
    M.grid(T.Q,T.UV,paint,close=True); M.half=False
kishar.Trunk.draw=draw
def tube(M,ctl,paint,n=10,sides=8,flat=1.,cell=.13,up=V(0,0,1)):
    if W.get('w')=='shell':
        i=n_('tree')
        if (i//4)%2: return
        M.rc=(3,3); M.share='tree'; M.den=.5
        if i%4==3: return
    lk0(M,ctl,paint,n,sides,flat,cell,up)
lk0=old.tube; old.tube=tube
for d in (limb,put,tooth,plate,eye,sinews,seg,bead,leg,arm,claw,face,tail,shell,barn,torso,ruins): setattr(kishar,d.__name__,d); setattr(old,d.__name__,d) if hasattr(old,d.__name__) else 0
lk.put=put
import kishar as K
kishar.build(M,(60,-40,0))
print('triangles',M.tris,round(time.time()-t0),flush=True)
B.pop('Head_',0); info=M.finish('out/kishar'); json.dump(dict(bones=[dict(n=n,p=B[n][0],h=(np.asarray(B[n][1],float)*SC).round(2).tolist()) for n in B],spine=[],pieces=info),open('out/kishar/bones.json','w'))
print('bones',len(B),'missing',{b for p in info for b in np.load(f'out/kishar/{p}.npz')['bones']}-set(B),round(time.time()-t0),'s')
