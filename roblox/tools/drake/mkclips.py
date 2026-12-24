"""The film's moves and the approved walk -> clips for the game: CreatureClips data (base64) in DrakeClips1..n.lua, and clips.json for the offline checks."""
import numpy as np,json,struct,base64,sys,re
import bake,key
from scipy.ndimage import gaussian_filter1d as gf
import fight2 as F
n=bake.n; NM=bake.NM; FPS=60; CC=bake.C; SC=bake.SC
TAIL=[i for i,m in enumerate(NM) if re.fullmatch(r'[TOBRPQS]\d+|Tail\d|[OP]C\d|[BRQ]F[lr]',m)]; BODY=[i for i in range(n) if i not in TAIL]
kids=np.zeros(n); 
for i in range(n):
    a=bake.PA[i]
    while a>=0: kids[a]+=1; a=bake.PA[a]
def tol(i): return .22 if kids[i]>25 else .35 if kids[i]>6 else .55 if kids[i]>1 else .9
def rooted(M,x,y,psi):
    M=M.reshape(-1,n,4,4).astype(float).copy(); c,s=np.cos(psi),np.sin(psi); Z=np.zeros((len(M),3,3)); Z[:,0,0]=c;Z[:,0,1]=-s;Z[:,1,0]=s;Z[:,1,1]=c;Z[:,2,2]=1      # v world = Z v own
    t=M[:,:,3,:3]-np.stack([x,y,0*x],1)[:,None]; M[:,:,3,:3]=np.einsum('fnj,fjk->fnk',t,Z); M[:,:,:3,:3]=np.einsum('fnij,fjk->fnik',M[:,:,:3,:3],Z); return M
def seg(M,a,b): return M[a:b+1]
fight=np.fromfile(bake.RIG+'ff2.bin','f4').reshape(-1,n,16); P=int(F.PRE*FPS); X,Y,S=(np.asarray(F.C[k][P:P+len(fight)],float) for k in('x','y','psi'))
# the second film (his bite, the sweep to his left, his death) comes right behind the first: L seconds later
L=len(fight)/FPS; w3=np.load(bake.RIG+'way3.npz'); fight=np.concatenate([fight,np.fromfile(bake.RIG+'ff3.bin','f4').reshape(-1,n,16)]); X,Y,S=(np.concatenate([a,w3[k]]) for a,k in((X,'x'),(Y,'y'),(S,'psi')))
FR=rooted(fight,X,Y,S); R,d=bake.local(FR); Q=key.quats(R)
wk=np.fromfile(bake.RIG+'wk.bin','f4').reshape(-1,n,16); xw=np.arange(len(wk))/FPS*12.8/2.7; WR=rooted(wk,xw,0*xw,0*xw); Rw,dw=bake.local(WR); Qw=key.quats(Rw)
def loop(q,d,a,m,h):
    """pictures a..a+m, the last h of them eased into those before a, so that it closes"""
    u=np.linspace(0,1,h+1)[1:]; u=(u*u*(3-2*u))[:,None,None]; q=q.copy(); d=d.copy(); A=q[a:a+m+1].copy(); D=d[a:a+m+1].copy(); B=q[a-h+1:a+1]; s=np.sign((A[-h:]*B).sum(-1,keepdims=True)); A[-h:]=A[-h:]*(1-u)+B*s*u; A/=np.linalg.norm(A,axis=-1,keepdims=True); D[-h:]=D[-h:]*(1-u)+d[a-h+1:a+1]*u; return A,D
CL={}
def add(name,q,d,bones,lp=False,root=None,**k): CL[name]=dict(q=q,d=d,bones=bones,loop=lp,root=root,**k)
q,dd=loop(Qw,dw,324,162,24); add('Walk',q,dd,BODY,True)
q,dd=loop(Qw,dw,150,972,84); add('Tails',q,dd,TAIL,True)
W=dict(Roar=(5.2,9.25),Charge=(9.3,13.45),Sweep=(13.35,17.2),Flinch=(17.6,19.55),Fire=(19.6,24.1),Shift=(23.9,25.7),Cold=(25.5,29.3),Bite=(L+1.35,L+4.4),SweepLeft=(L+5.6,L+9.45),Death=(L+11.5,L+26.1))
for m,(a,b) in W.items():
    a,b=round(a*FPS),round(b*FPS); c,s=np.cos(S[a]),np.sin(S[a]); ex,ey=X[a:b+1]-X[a],Y[a:b+1]-Y[a]; add(m,Q[a:b+1],d[a:b+1],list(range(n)),False,np.stack([(ex*c+ey*s)*SC,(-ex*s+ey*c)*SC,S[a:b+1]-S[a]],1))
i=round(29.25*FPS); add('Stand',Q[i:i+1],d[i:i+1],BODY)
def pack(c):
    """u16 pictures, u16 bones; per bone u8 index, u8 how many turns, u8 how many shifts (0: none), then the pictures (u16) and values (3 x i16)"""
    q,dd=c['q'],c['d']; o=bytearray(struct.pack('<HH',len(q),len(c['bones']))); keys=0
    for i in c['bones']:
        a=q[:,i].copy()
        for f in range(1,len(a)): a[f]*=np.sign((a[f]*a[f-1]).sum()+1e-12)
        k=key.keep(a,np.radians(tol(i))/2,True,120) if len(a)>1 else np.array([0]); e=dd[:,i]; kd=[]
        if np.abs(e).max()>.03: kd=key.keep(e.copy(),.035,False,120) if len(e)>1 else np.array([0])
        if len(k)==2 and np.abs(a[k[0]]-a[k[1]]).max()<.0015: k=k[:1]
        v=a[k]*np.sign(a[k][:,3:]+1e-12) if 0 else a[k]
        # x y z w: the largest of the four is always w or it is told by the sign: we keep all but w and its sign in the picture number
        v=np.concatenate([v[:,1:],v[:,:1]],1); assert len(k)<4096 and len(kd)<4096
        o+=struct.pack('<HHH',i,len(k),len(kd))
        for f,x in zip(k,v): o+=struct.pack('<Hhhh',int(f)|(0x8000 if x[3]<0 else 0),*[int(round(z*32767)) for z in x[:3]])
        for f in kd: o+=struct.pack('<Hhhh',int(f),*[int(np.clip(round(z*256),-32768,32767)) for z in e[f]])
        keys+=len(k)+len(kd)
    return bytes(o),keys
if __name__=='__main__':
    out={}; tot=0
    for m,c in CL.items(): b,k=pack(c); out[m]=b; tot+=len(b); print(m,len(c['q']),'pictures',k,'keys',len(b)//1024,'KB','moves',None if c['root'] is None else c['root'][-1].round(2),'far',None if c['root'] is None else np.abs(c['root']).max(0).round(1))
    print('all',tot//1024,'KB, as text',tot*4//3//1024)
    json.dump({m:base64.b64encode(b).decode() for m,b in out.items()},open(bake.OUT+'clips.json','w')); np.savez(bake.OUT+'clips_ref.npz',**{m+'_'+k:c[k] for m,c in CL.items() for k in('q','d') },**{m+'_root':c['root'] for m,c in CL.items() if c['root'] is not None})
