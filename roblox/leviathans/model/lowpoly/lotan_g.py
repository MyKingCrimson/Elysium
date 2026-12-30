"""Lotan for the game: python3 lotan_g.py -> out/lotan/*.npz, png, bones.json. Lies straight, head at +X, up +Z, in studs."""
from gm import *; import lotan, time
t0=time.time(); lk.EYEK=.42; keep=lambda gl,p:((np.abs(gl-.5)<.02)|(np.abs(gl-.3)<.02)|((np.abs(gl-.85)<.02)&(wob(p,.35)>.0)),np.where(np.abs(gl-.5)<.02,1.6,np.where(np.abs(gl-.3)<.02,1.,.55)))
class Clay2(lk.Clay):
    def __init__(s,lo,hi,h): super().__init__(lo,V(*hi)+V(0,0,.9) if hi[2]==3.4 else hi,h)
lotan.Clay=Clay2
M=Game('#5d6675',.22,.004,.20,1.15,keep); GAPE=30
# ---- bones: a joint every 4 units in front, 6 behind, then the ribbon
LEN=160.; SJ=np.r_[np.arange(0,100,4.),np.arange(100,160,6.),160+np.arange(0,38,6.4)]; ctl=[(80-10*i,0,0) for i in range(17)]; ctl_L=160.
CUT=[('Body1',0,21.),('Body2',21.,49.),('Body3',49.,88.),('Body4',88.,130.),('Body5',130.,999.)]
piece=lambda s:next(n for n,a,b in CUT if s<b)
B={}                                                                       # name: (parent, place)
for i,s in enumerate(SJ): B[f'S{i:02d}']=(f'S{i-1:02d}' if i else 'Root',V(80-s,0,0))
def body(s):
    s=np.clip(np.atleast_1d(np.asarray(s,float)),0,SJ[-1]); k=np.clip(np.searchsorted(SJ,s,'right')-1,0,len(SJ)-2); f=(s-SJ[k])/(SJ[k+1]-SJ[k]); return [{f'S{a:02d}':1-c,f'S{a+1:02d}':c} for a,c in zip(k,f)]
fix=lambda n:(lambda P,x:[{n:1.}]*len(P))
by_x=lambda P,x:body(80-P[:,0])
# ---- which part is being drawn
ST=dict(where='',web=0,arm=-1,limb=0); ARMS=[]; o_limb,o_web,o_put,o_tooth,o_eye,o_sin,o_crook,o_head,o_rib,o_tube=lotan.limb,lotan.web,lotan.put,lotan.tooth,lotan.eye,lotan.sinews,lotan.crook,lotan.head,lotan.ribbon,lk.tube
S_=(7.5,11.5,16,21,26.5,33,40,49,60,72,86,100); AX=lambda i:f'A{i//2:02d}{"RL"[i%2]}'
def armw(i,u):
    """share of the arm (0 root .. 1 wrist) -> bones: body, upper, lower"""
    b=body(S_[i//2])[0]; out=[]
    for q in np.atleast_1d(u):
        a=float(ss(.0,.12,q)); c=float(ss(.46,.62,q)); d={k:v*(1-a) for k,v in b.items() if v*(1-a)>.02}; d[AX(i)+'1']=a*(1-c); d[AX(i)+'2']=a*c; out.append(d)
    return out
def crook(M,b,d,o,L,r,lean=0.):
    ST['arm']+=1; i=ST['arm']; ST['where']='arm'; ST['limb']=0; M.piece=piece(S_[i//2]); d_,o_=unit(d),unit(o); sd=np.cross(d_,o_); e=b+d_*L*.40+o_*L*.10; w=e+unit(d_*.62-o_*.55+sd*lean)*L*.38
    B[AX(i)+'1']=(max(body(S_[i//2])[0].items(),key=lambda a:a[1])[0],b.copy()); B[AX(i)+'2']=(AX(i)+'1',e.copy()); A=o_crook(M,b,d,o,L,r,lean); ST['where']=''; ARMS.append((i,A)); return A
def limb(M,ctl,paint,n=14,sides=9,cell=.13,flat=1.,up=V(0,0,1)):
    w=ST['where']; k=ST['limb']; ST['limb']+=1
    if w=='arm':
        i=ST['arm']; big=i<16; M.den=.75
        if k==0: M.rc=(13 if big else 9,8 if big else 6); M.share=('arm',i%4); M.w=lambda P,x:armw(i,x[:,0]*.96)
        else: M.rc=(8 if big else 5,5 if big else 4); M.share=('claw',k); M.den=.6; M.w=fix(AX(i)+'2')
    elif w=='head':
        M.piece='Jaw'; M.share=None; M.den=1.
        if k==0: M.rc=(6,8); M.w=lambda P,x:[{'Head':float(1-a),'Inner':float(a)} for a in ss(0,.3,x[:,0])]
        elif k<3: M.rc=(6,6); M.share='pharynx'; M.w=fix('InnerUp' if k==1 else 'InnerLow')
        else:
            s='RL'[k-3]; pts=np.asarray(ctl)[:,:3]; js=(0,1,2,4)
            for a,j in enumerate(js): B[f'Feel{s}{a+1}']=(f'Feel{s}{a}' if a else 'Jaw',pts[j].copy())
            M.rc=(16,5); M.share='feeler'; M.w=lambda P,x:chain(x[:,0]*5,js,[f'Feel{s}{a+1}' for a in range(4)],'Jaw')
    elif w=='ribbon':
        M.piece='Body5'
        if k: return
        M.rc=(16,6); M.share=None; M.den=.8; M.w=by_x
    elif w=='sinew': M.piece='Jaw'; M.rc=(8,4); M.den=.5; M.share=('sinew',k%4); M.w=lambda P,x:[{'Head':float(1-a),'Jaw':float(a)} for a in x[:,0]]
    else: return                                                           # rays of the low fin and the sail, weed: painted on the skin instead
    o_limb(M,ctl,paint,n,sides,cell,flat,up)
def chain(u,js,names,root):
    out=[]
    for q in u:
        d={}; a=np.interp(q,js,range(len(js))); i=int(a); f=float(ss(.0,1.,a-i)); i=min(i,len(names)-1); d[names[i]]=1-f; d[names[min(i+1,len(names)-1)]]=d.get(names[min(i+1,len(names)-1)],0)+f
        if q<.35: d={k:v*q/.35 for k,v in d.items()}; d[root]=1-q/.35
        out.append(d)
    return out
def web(M,A,Bq,paint,ru=10,rv=6,lim=.25,belly=.0,cell=.13,torn=None):
    w=ST['where']; c=ST['web']; ST['web']+=1
    if w=='head': M.piece='Jaw'; M.share=('cheek',c%2); M.den=1.; M.w=lambda P,x:[{'Head':float(1-a),'Jaw':float(a)} for a in ss(.1,.9,x[:,1])]; M.skin(A,Bq,paint,lim,belly,torn,(4,5)); return
    s=float(80-(A[0]+Bq[0])[0]/2); M.piece=piece(s); mat=lambda R_: R_
    ribbed=lambda p,u,v,uu:(lambda c_,g:(c_*(1-.55*np.exp(-(np.minimum(v,1-v)/.05)**2))[:,None],np.broadcast_to(g,(len(p),))))(*paint(p,u,v,uu))
    if ST['sails'] and s<101 and np.linalg.norm(A[-1]-A[0])>5 and ST['nsail']<22:
        n=ST['nsail']; ST['nsail']+=1; sd=0 if n<11 else 1; i=(n%11)*2+sd; M.share=('sail',(n%11)%2); M.den=.85
        def wt(P,x):
            out=[]
            for (u,v) in x[:,:2]:
                a,b=armw(i,u)[0],armw(i+2,u)[0]; d={}
                for k,q in a.items(): d[k]=d.get(k,0)+q*(1-v)
                for k,q in b.items(): d[k]=d.get(k,0)+q*v
                out.append(d)
            return out
        M.w=wt; M.skin(A,Bq,paint,lim,belly,torn,(7,4),.009); return
    M.w=by_x; hind=w!='ribbon' and np.linalg.norm(A[-1]-A[0])>4.9 or w=='ribbon'
    M.share=('hind' if hind else 'fin',c%3); M.den=.8 if hind else .7; M.skin(A,Bq,ribbed,lim,belly,torn,(4,2) if hind else (3,1),.013 if hind else .02,(100,50))
class NC: pass
def put(M,C,faces,X,paint,cell=.13):
    k=ST['put']; ST['put']+=1; M.share=None; M.den=1.15
    if ST['where']=='eye': M.den=2.; M.piece='Head'; faces=420; M.w=fix('Head')
    elif k==0: M.piece='Head'; faces=4600; M.w=lambda P,q:[mixd({'Head':1.},b,float(a)) for a,b in zip(ss(-2.6,-4.4,q[:,0]),body(np.maximum(80-P[:,0],0)))]
    else: M.piece='Jaw'; faces=4200; M.w=fix('Jaw')
    M.clay(C,faces,X,paint)
def mixd(a,b,t):
    d={k:v*(1-t) for k,v in a.items()}
    for k,v in b.items(): d[k]=d.get(k,0)+v*t
    return d
def tooth(M,b,d,L,r,col,root,bend=V(0,0,0),cell=.06):
    if ST['where']=='arm': M.rc=(3,4); M.share='knuckle'; M.den=.5; M.w=fix(AX(ST['arm'])+'2'); o_tooth(M,b,d,L,r,col,root,bend,cell); return
    X=ST['X']; q=X.inv(np.asarray(b,float)[None])[0]; up=abs(q[2]+.56)<.02 or abs(q[2]+.50)<.02; M.den=.5
    if up: M.piece,n='Head','Head'
    else:
        J=ST['J'].inv(np.asarray(b,float)[None])[0]; M.piece='Jaw'; n='Jaw' if abs(J[2]+.02)<.03 else ('InnerUp' if (ST['T2'].inv(np.asarray(b,float)[None])[0])[2]>0 else 'InnerLow')
    big=L>1.7; M.rc=(5,5 if big else 4); M.share='tooth'; M.w=fix(n); o_tooth(M,b,d,L,r,col,root,bend,cell)
def eye(M,c,*a,**k):
    s='L' if c[1]>0 else 'R'; B['Eye'+s]=('Head',np.array(c)); ST['where']='eye'; M.piece='Head'; M.rc=(8,14); M.share=None; M.den=3.
    g=M.grid
    def gr(*q,**w): M.den=3.; M.rc=(8,14); M.w=fix('Eye'+s); g(*q,**w)
    M.grid=gr; o_eye(M,c,*a,**k); del M.grid; ST['where']='head'
def sinews(M,*a,**k): n=ST['limb']; ST['where']='sinew'; o_sin(M,*a,**k); ST.update(where='head',limb=n)
def head(M,X,gape=26,gaze=(0,0,0),legs=1.):
    ST.update(where='head',limb=0,put=0,web=0,X=X,J=X.then((-1.5,0,-.75),lotan.rot(0,-gape),1.),T2=Xf(X((.75,0,-1.05)),X.R@lotan.rot(0,-gape*.42),X.k)); B['Head']=('S00',X((-2.4,0,0))); B['Jaw']=('Head',X((-1.5,0,-.75))); B['Inner']=('Head',ST['T2']((-1.,0,0))); B['InnerUp']=('Inner',ST['T2']((1.5,0,.2))); B['InnerLow']=('Inner',ST['T2']((1.5,0,-.2))); o_head(M,X,gape,gaze); ST.update(where='',web=0)
def ribbon(M,T,L=38.): ST.update(where='ribbon',limb=0,web=0); return o_rib(M,T,L)
def hide(T,charge=1.):                                                    # left and right share one picture
    return o_hide(T,charge)
o_hide=lotan.hide; lotan.__dict__.update(crook=crook,limb=limb,web=web,put=put,tooth=tooth,eye=eye,sinews=sinews,head=head,ribbon=ribbon); lk.limb=limb; lk.put=put
def draw(T,M,paint,cell=.13):
    r0=0; s=T.s; M.half=True; M.share=None; M.den=1.
    for n,a,b in CUT:
        i=[k for k in range(len(s)) if a-1e-6<=s[k]<=b+1e-6]; i=([i[0]-1] if a>0 and s[i[0]]>a+1e-6 else [])+i if 0 else i; j1=min(i[-1]+1,len(s)-1); j0=i[0]; M.piece=n; L=s[j1]-s[j0]; M.rc=(int(L/(1.15 if a<49 else 1.9))+2,28 if a<88 else 20); M.w=lambda P,x:body(x[:,0]); M.grid(T.Q[j0:j1+1],T.UV[j0:j1+1],paint,close=True)
    M.half=False
lotan.Trunk.draw=draw; ST.update(sails=True,nsail=0)
T,X=lotan.build(M,ctl,(300,-90,-20),(1,0,-.02),GAPE,pads=1.)
print('triangles',M.tris,'after',round(time.time()-t0),'s',flush=True)
info=M.finish('out/lotan'); names=list(B); json.dump(dict(bones=[dict(n=n,p=B[n][0],h=(np.asarray(B[n][1],float)*SC).round(2).tolist()) for n in names],spine=[float(x*SC) for x in SJ],pieces=info,x_of_s0=80*SC,arms_at=[s*SC for s in S_]),open('out/lotan/bones.json','w'))
missing={b for p in info for b in np.load(f'out/lotan/{p}.npz')['bones']}-set(names); print('bones',len(names),'missing',missing,round(time.time()-t0),'s')
