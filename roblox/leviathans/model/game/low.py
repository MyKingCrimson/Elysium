"""Film sculpt -> game mesh: weld, thin out, bones by nearest point (max 4), UV by xatlas, colour + normal baked from the sculpt.
python3 low.py name out triangles texture [first_bone count]  -> out.npz, out_c.png, out_n.png"""
import sys,json,numpy as np,fast_simplification as fs,xatlas,time
from scipy.spatial import cKDTree
from PIL import Image
name,out,tris,tex=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]);t0=time.time()
j=json.load(open(f'/tmp/L/out/{name}.json'));n=j['n'];b=open(f'/tmp/L/out/{name}.bin','rb').read();o=0
def get(t,s):
    global o;a=np.frombuffer(b,t,n*s,o).reshape(n,s);o+=a.nbytes;return a
P=get('<f4',3).astype(float);N=get('i1',4)[:,:3]/127.;C=get('u1',4).astype(float);J=get('u1',4).astype(int);W=get('u1',4)/255.
bones=np.array(j['bones'],float);par=j['parent'];names=j['names']
if len(sys.argv)>5 and sys.argv[5][0]!='-':
    i0,m=int(sys.argv[5]),int(sys.argv[6]);own=J[np.arange(n),W.argmax(1)];k=np.repeat(((own>=i0)&(own<i0+m)).reshape(-1,3).all(1),3);P,N,C,J,W=P[k],N[k],C[k],J[k]-i0,W[k];W=np.where((J>=0)&(J<m),W,0);J=np.clip(J,0,m-1);off=bones[i0].copy();P=P-off;bones=bones[i0:i0+m]-off;par=[-1]+list(range(m-1));names=[f'c{i}' for i in range(m)];n=len(P)
key,inv=np.unique(np.round(P*20).astype(np.int64),axis=0,return_inverse=True);inv=inv.ravel();V=key/20.;F=inv.reshape(-1,3);F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,0]!=F[:,2])]
cnt=np.bincount(inv)[:,None];avg=lambda A:np.stack([np.bincount(inv,A[:,i]) for i in range(A.shape[1])],1)/cnt
VC,VN=avg(C),avg(N);first=np.zeros(len(V),int);first[inv]=np.arange(n);VJ,VW=J[first],W[first]
if '--mesh' in sys.argv: d_=np.load(sys.argv[sys.argv.index('--mesh')+1]);v,f=d_['v'],d_['f']
else: v,f=fs.simplify(V.astype('f4'),F.astype('i4'),target_reduction=max(0,1-tris/len(F)),agg=9)
v=v.astype(float)
own_uv='--mesh' in sys.argv and 'uv' in d_;a=np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1);f=f if own_uv else f[a>1e-6];tree=cKDTree(V)
if own_uv: vm,fi,uv=d_['vm'],d_['fi'],d_['uv'];at=None
else:
    at=xatlas.Atlas();at.add_mesh(v.astype('f4'),f.astype('u4'));co=xatlas.ChartOptions();co.max_iterations=2;co.max_cost=4.;co.max_boundary_length=float(sys.argv[sys.argv.index('--chart')+1]) if '--chart' in sys.argv else 0;po=xatlas.PackOptions();po.resolution=tex;po.padding=3;po.bilinear=True;po.rotate_charts=True;po.bruteForce=True;po.texels_per_unit=0.;at.generate(co,po);vm,fi,uv=at[0];print('atlas',at.width,at.height,at.chart_count,'charts, use',round(at.utilization,2))
if at: uv=uv*np.array([at.width,at.height])/max(at.width,at.height)
v2=v[vm];fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);nr=np.zeros_like(v);[np.add.at(nr,f[:,i],fn) for i in range(3)];nr/=np.maximum(np.linalg.norm(nr,axis=1,keepdims=True),1e-9);n2=nr[vm]
q=tree.query(v,k=6)[1]  # bone weights: mean of the nearest sculpt points, four strongest
A=np.zeros((len(v),len(bones)));
for k in range(6):
    for c in range(4): np.add.at(A,(np.arange(len(v)),VJ[q[:,k],c]),VW[q[:,k],c])
jj=np.argsort(-A,1)[:,:4];ww=np.take_along_axis(A,jj,1);ww/=ww.sum(1,keepdims=True)
if '--mesh' in sys.argv and 'along' in d_:  # feelers: every ring shares its turn between the two nearest joints
    al,i0_=d_['along'],d_['chain'];k=np.flatnonzero(al>=0)
    for x in k:
        q=al[x]-.5;i=int(np.floor(q));u=q-i;m=d_['joints'][x]-1;jj[x]=[i0_[x]+max(i,0),i0_[x]+min(i+1,m),i0_[x],i0_[x]];ww[x]=[1-u,u,0,0]
# texture: every texel's place on the thin mesh, colour and normal from the sculpt there
S=tex;pos=np.zeros((S,S,3));nn=np.zeros((S,S,3));tt=np.zeros((S,S,3));mask=np.zeros((S,S),bool);px=uv*S if uv.max()<=1.01 else uv
for t in fi:
    a,b_,c=px[t];lo=np.floor(np.minimum(np.minimum(a,b_),c)-1).astype(int).clip(0,S-1);hi=np.ceil(np.maximum(np.maximum(a,b_),c)+1).astype(int).clip(0,S-1)
    d=(b_[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b_[1]-a[1])
    if abs(d)<1e-9: continue
    X,Y=np.meshgrid(np.arange(lo[0],hi[0]+1)+.5,np.arange(lo[1],hi[1]+1)+.5);u=((X-a[0])*(c[1]-a[1])-(c[0]-a[0])*(Y-a[1]))/d;w=((b_[0]-a[0])*(Y-a[1])-(X-a[0])*(b_[1]-a[1]))/d;ins=(u>=-.02)&(w>=-.02)&(u+w<=1.02)
    if not ins.any(): continue
    yy,xx=np.nonzero(ins);yy+=lo[1];xx+=lo[0];u,w=u[ins][:,None],w[ins][:,None];p=v2[t];pos[yy,xx]=p[0]*(1-u-w)+p[1]*u+p[2]*w;m=n2[t];nn[yy,xx]=m[0]*(1-u-w)+m[1]*u+m[2]*w
    e1,e2=p[1]-p[0],p[2]-p[0];du1,dv1=(b_-a);du2,dv2=(c-a);T=(e1*dv2-e2*dv1)/d;tt[yy,xx]=T;mask[yy,xx]=True
pp=pos[mask];dd,k=tree.query(pp,k=4);w=1/(dd+.05);w/=w.sum(1,keepdims=True);col=(VC[k]*w[...,None]).sum(1);hn=(VN[k]*w[...,None]).sum(1);hn/=np.maximum(np.linalg.norm(hn,axis=1,keepdims=True),1e-9)
no=nn[mask];no/=np.maximum(np.linalg.norm(no,axis=1,keepdims=True),1e-9);T=tt[mask];T-=no*(T*no).sum(1,keepdims=True);T/=np.maximum(np.linalg.norm(T,axis=1,keepdims=True),1e-9);B=np.cross(no,T);tn=np.stack([(hn*T).sum(1),-(hn*B).sum(1)*-1,(hn*no).sum(1).clip(.05)],1);tn/=np.linalg.norm(tn,axis=1,keepdims=True)
def fill(a,m):
    from scipy.ndimage import distance_transform_edt as edt
    i=edt(~m,return_distances=False,return_indices=True);return a[tuple(i)]
def h3(p):
    p=np.mod(p*np.array([.1031,.1030,.0973]),1);p=p+(p*(p[:,[1,0,2]]+33.33)).sum(1,keepdims=True);return np.mod((p[:,0]+p[:,1])*p[:,2],1)
def v3(p):
    p=p@np.array([[.36,.48,-.8],[-.8,.6,0],[.48,.64,.6]]);i=np.floor(p);f=p-i;f=f**3*(f*(f*6-15)+10);r=0
    for x in(0,1):
        for y in(0,1):
            for z in(0,1): r=r+h3(i+[x,y,z])*(f[:,0] if x else 1-f[:,0])*(f[:,1] if y else 1-f[:,1])*(f[:,2] if z else 1-f[:,2])
    return r
def hide(p): w=v3(p*.11)[:,None]*2;return -(1-abs(v3(p*[.30,.30,.17]+w)*2-1))**7*.6+(v3(p*.2)*.6+v3(p*.47)*.4)*.8-(1-abs(v3(p*[.95,.95,.6]+w*2)*2-1))**4*.28  # the film's creases and brush grain, now painted in
DET=float(sys.argv[sys.argv.index('--det')+1]) if '--det' in sys.argv else .55
rp=pp+off if 'off' in globals() else pp;H=hide(rp);e=.7;gT=(hide(rp+T*e)-H)/e;gB=(hide(rp+B*e)-H)/e;tn=tn-np.stack([gT,gB,gT*0],1)*.55*DET;tn/=np.linalg.norm(tn,axis=1,keepdims=True)
lin=(col[:,:3]/255)**2.2*np.clip(1+.42*DET*(H-.12),.5,1.35)[:,None];col[:,:3]=np.clip(lin,0,1)**(1/2.2)*255
st=np.linalg.norm(tn[:,:2],axis=1);tn[:,:2]*=np.minimum(1,.72/np.maximum(st,1e-9))[:,None];tn[:,2]=np.sqrt(np.clip(1-(tn[:,:2]**2).sum(1),0,1))
from scipy.ndimage import distance_transform_edt as edt_
ed=np.clip((edt_(np.pad(mask,1))[1:-1,1:-1][mask]-1)/3,.15,1)[:,None];tn[:,:2]*=ed;tn/=np.linalg.norm(tn,axis=1,keepdims=True)   # at the rim of a piece the direction of the relief is a guess: flat there, or it shows as coloured specks
IC=np.zeros((S,S,4));IC[mask]=col;IN=np.zeros((S,S,3));IN[mask]=tn*.5+.5;IC=fill(IC,mask);IN=fill(IN,mask)
Image.fromarray(IC[::-1,:,:3].clip(0,255).astype('u1')).save(out+'_c.png');Image.fromarray(IC[::-1,:,3].clip(0,255).astype('u1')).save(out+'_g.png');Image.fromarray((IN[::-1]*255).clip(0,255).astype('u1')).save(out+'_n.png')
np.savez(out+'.npz',v=v2,n=n2,uv=px/S,f=fi,j=jj[vm],w=ww[vm],bones=bones,parent=np.array(par),names=np.array(names),glow=VC[tree.query(v2)[1],3])
print(name,len(F),'->',len(fi),'triangles',len(v2),'points',mask.mean().round(2),'filled',round(time.time()-t0),'s')
