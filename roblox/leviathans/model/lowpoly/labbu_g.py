"""Labbu for the game: python3 labbu_g.py -> out/labbu. Stands in her burrow, mouth up: eight stones that tilt, sixteen mouth legs, a long ringed body."""
from gm import *; import labbu, time
t0=time.time(); labbu.BARE=1; labbu.SKIP=(); lk.EYEK=.6; M=Game('#645e57',.24,.003,.19,1.25,lambda gl,p:(((np.abs(gl-.7)<.02)&(p[:,2]>-20))|(np.abs(gl-.5)<.02),np.where(np.abs(gl-.7)<.02,.16,.12)),1.1)
B={}; W=dict(w='',k={}); fix=lambda n:(lambda P,x:[{n:1.}]*len(P)); o={k:getattr(labbu,k) for k in ('limb','put','tooth','plate','eye','body','stone')}
def on(b): M.w=fix(b)
def n_(k): W['k'][k]=W['k'].get(k,-1)+1; return W['k'][k]
def bone(n,p,h): B[n]=(p,np.array(h,float))
STEP=6.; bone('Mouth','Root',(0,0,-3.2))
def bodyw(s):
    a=np.clip(s/STEP,0,W['NJ']-1); i=int(a); f=a-i; j=min(i+1,W['NJ']-1); d={f'S{i:02d}':1-f}; d[f'S{j:02d}']=d.get(f'S{j:02d}',0)+f; return d
CUT=[('Neck',0,26.),('Back',26.,62.),('Tail',62.,999.)]; piece=lambda s:next(n for n,a,b in CUT if s<b)
def put(M,C,faces,X,paint,cell=.13):
    M.share=None; M.den=1.
    if W['w']=='stone': i=W['i']; on(f'Stone{i+1}'); M.piece='Stones'+'AB'[i//4]; q=n_('sp')%2; faces=(520,900)[q]; M.den=(.8,1.)[q]; M.facet=True; k_=.62 if q==0 else 1.; pa=paint; paint=lambda a,b,c:(lambda r:(r[0]*k_,r[1]))(pa(a,b,c))
    elif W['w']=='eye': faces=380; M.den=1.6
    else: faces=6400; on('Mouth'); M.piece=lambda p:np.where((np.hypot(p[:,0],p[:,1])<13.2)&(p[:,2]<.8),'Gullet',np.where(p[:,0]>0,'RimFront','RimBack'))
    M.clay(C,faces,X,paint); M.facet=False
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    w=W['w']; M.share=None; M.den=.9; q=np.asarray(ctl)[:,:3]
    if w=='stone': M.rc=(3,5); M.share=('shell',n_('sh')%3==0)
    elif n==20:                                                               # a mouth leg: hip, elbow, knee
        i=n_('leg'); nm=f'Leg{i+1}'; M.piece='MouthLegs'; js=(0,2,4)
        for k,j in enumerate(js): bone(nm+'ABC'[k],nm+'ABC'[k-1] if k else 'Mouth',q[j])
        def wt(P,x):
            out=[]
            for u in x[:,0]*6: a=float(ss(1.7,2.3,u)); b=float(ss(3.7,4.3,u)); out.append({nm+'A':1-a,nm+'B':a*(1-b),nm+'C':a*b})
            return out
        M.w=wt; M.rc=(13,7); M.share=('leg',i%4)
    else:                                                                    # the hooks that hold her in the burrow
        s=W['sp'](q[0]); M.piece=piece(s); d=bodyw(s); M.w=lambda P,x:[d]*len(P); M.rc=(9,8); M.share=('hook',n_('hk')%3)
    o['limb'](M,ctl,paint,n,sides,cell,flat,up)
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06): M.piece='Gullet'; on('Mouth'); M.rc=(4,5); M.share=('tooth',n_('t')%3); M.den=.8; o['tooth'](M,b,d,L,r,col,root,bend,cell)
def plate(M,base,d,out,L,Wd,H,paint,shape=(.55,1.,.95,.6,.05),bend=0.,cell=.13):
    s=W['sp'](base); M.piece=piece(s); q=bodyw(s); M.w=lambda P,x:[q]*len(P); M.rc=(5,5); M.share=('scute',n_('sc')%3); M.den=.9; o['plate'](M,base,d,out,L,Wd,H,paint,shape,bend,cell)
def eye(M,c,*a,**k):
    W['w']='eye'; s=f'Eye{n_("eye")+1}'; bone(s,'Mouth',c); on('Mouth'); M.piece='RimFront' if c[0]>0 else 'RimBack'; g=M.grid
    def gr(*q,**w): M.rc=(8,14); M.den=1.8; M.share=None; on(s); g(*q,**w); on('Mouth')
    M.grid=gr; o['eye'](M,c,*a,**k); del M.grid; W['w']=''
def stone(M,i,open_=1.):
    a=labbu.ang(i); W.update(w='stone',i=i); bone(f'Stone{i+1}','Mouth',(labbu.RR*math.cos(a),labbu.RR*math.sin(a),-2.)); o['stone'](M,i,open_); W['w']=''
def draw(T,M,paint,cell=.13):
    W['NJ']=int(T.L/STEP)+1; from scipy.spatial import cKDTree; tr=cKDTree(T.P); W['sp']=lambda p:float(T.s[tr.query(np.asarray(p,float))[1]]); W['T']=T
    for i in range(W['NJ']): bone(f'S{i:02d}',f'S{i-1:02d}' if i else 'Mouth',T.at(i*STEP)[0])
    M.half=True; M.w=lambda P,x:[bodyw(s) for s in x[:,0]]; M.share=None; M.den=1.
    for n,a,b in CUT: i=np.where((T.s>=a-1e-6)&(T.s<=b+1e-6))[0]; j0,j1=i[0],min(i[-1]+1,len(T.s)-1); M.piece=n; M.rc=(int((T.s[j1]-T.s[j0])/1.2)+2,24); M.grid(T.Q[j0:j1+1],T.UV[j0:j1+1],paint,close=True)
    M.half=False
labbu.Trunk.draw=draw
for d in (limb,put,tooth,plate,eye,stone): setattr(labbu,d.__name__,d)
lk.put=put; lk.limb=limb
if __name__=='__main__':
    labbu.build(M,(10,-24,8)); print('triangles',M.tris,round(time.time()-t0),flush=True)
    info=M.finish('out/labbu'); json.dump(dict(bones=[dict(n=n,p=B[n][0],h=(np.asarray(B[n][1],float)*SC).round(2).tolist()) for n in B],spine=[],pieces=info),open('out/labbu/bones.json','w'))
    print('bones',len(B),'missing',{b for p in info for b in np.load(f'out/labbu/{p}.npz')['bones']}-set(B),round(time.time()-t0),'s')
