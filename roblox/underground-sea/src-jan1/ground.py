"""Halfway Rock's ground, new: the same heights on the same grid points (so every way and every piece still fits), four times as fine, one smooth skin,
and stone meets shingle along a drawn line, not along triangles. -> meshes(): [(name, surface, v, F, uv, N)]"""
import sys; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
import numpy as np, math
import halfway as hw; from halfway import Hh,pd,wob,ss
def grid():
    n,m=68,54; xs=np.linspace(-232,236,n); ys=np.linspace(-172,186,m); X,Y=np.meshgrid(xs,ys,indexing='ij'); X=X+1.6*wob(np.stack([X,Y,0*X],-1)*.3,1.); Y=Y+1.6*wob(np.stack([X,Y,0*X],-1)*.3,1.,2)
    def fine(A): B=np.zeros((2*n-1,2*m-1)); B[::2,::2]=A; B[1::2,::2]=(A[1:]+A[:-1])/2; B[::2,1::2]=(A[:,1:]+A[:,:-1])/2; B[1::2,1::2]=(A[1:,1:]+A[:-1,1:]+A[1:,:-1]+A[:-1,:-1])/4; return B
    return n,m,X,Y,fine(X),fine(Y),fine
def meshes():
    n,m,X0,Y0,X,Y,fine=grid(); Z0=Hh(X0,Y0); Z=np.asarray(Hh(X,Y)).copy(); lin=fine(Z0)
    e=1.2; G=lambda x,y,e:((Hh(x+e,y)-Hh(x-e,y))/(2*e),(Hh(x,y+e)-Hh(x,y-e))/(2*e)); gx,gy=G(X,Y,3.); s=np.hypot(gx,gy); b,ph=pd(X,Y)
    Q=np.stack([X,Y,0*X],-1); rough=ss(.7,1.3,s)*ss(9,15,b); bed=5.2; zz=Z/bed+.35*wob(Q*.05,1.,7); st=np.floor(zz)+ss(.25,.8,zz-np.floor(zz)); Z=Z+rough*((st-zz)*bed*.75-.9+.9*wob(Q*.23,1.,9)); Z=np.where(b<11,lin*(1-ss(7,11,b))+Z*ss(7,11,b),Z)
    # the ground under the sea's edge runs out flat, so that the waterline is a curve
    mask=.86-s+.20*wob(Q*.11,1.,4)+.10*wob(Q*.31,1.,6)+ss(13,7,b)*1.2+ss(3.5,-1.,Z)*ss(1.5,.9,s)*.5          # > 0 shingle, < 0 stone
    P=np.stack([X,Y,Z],-1); dx=np.gradient(P,axis=0); dy=np.gradient(P,axis=1); N=np.cross(dx,dy); N/=np.linalg.norm(N,axis=-1)[...,None]; N[N[...,2]<0]*=-1
    out={}
    def put(k,mt,pl):
        V_,F_,U,NN,key=out.setdefault((k,mt),([],[],[],[],{})); q=np.array([a[0] for a in pl]); nn=sum(a[1] for a in pl); ix=[]
        if mt=='shingle': uv=[(a[0][0]/14,a[0][1]/14) for a in pl]; bn=0
        else: bn=int(round(math.degrees(math.atan2(nn[1],nn[0]))/30.))%12; t=math.radians(bn*30); K=28.; uv=[((-math.sin(t)*a[0][0]+math.cos(t)*a[0][1])/K,1-(.40+(7.-a[0][2])/K)) for a in pl]
        for a,u in zip(pl,uv):
            c=(bn,*np.round(a[0],2))
            if c not in key: key[c]=len(V_); V_.append(a[0]); U.append(u); NN.append(a[1]/np.linalg.norm(a[1]))
            ix.append(key[c])
        for j in range(1,len(ix)-1):
            f=[ix[0],ix[j],ix[j+1]]
            if len(set(f))==3:
                w=np.cross(np.array(V_[f[1]])-V_[f[0]],np.array(V_[f[2]])-V_[f[0]]); 
                if np.linalg.norm(w)>1e-4: F_.append(f if w[2]>0 else [f[0],f[2],f[1]])
    for i in range(n-1):
        for j in range(m-1):
            c=[(i,j),(i+1,j),(i+1,j+1),(i,j+1)]; cx=sum(X0[a] for a in c)/4; cy=sum(Y0[a] for a in c)/4
            if max(Z0[a] for a in c)<-13 or abs(cx-20)<9.5 and -54<cy<-36 and sum(Z0[a] for a in c)/4<36 or math.hypot(cx-10,cy-5)<19: continue
            k=1+(i>=n//2)+2*(j>=m//2)
            for u in(0,1):
                for v in(0,1):
                    o=(2*i+u,2*j+v); q=[o,(o[0]+1,o[1]),(o[0]+1,o[1]+1),(o[0],o[1]+1)]; d1,d2=abs(Z[q[0]]-Z[q[2]]),abs(Z[q[1]]-Z[q[3]])
                    for t in (((0,1,2),(0,2,3)) if d1<=d2 else ((0,1,3),(1,2,3))):
                        pt=[(P[q[a]],N[q[a]],mask[q[a]]) for a in t]
                        for sg in(1,-1):
                            pl=[]
                            for a,b_ in zip(pt,pt[1:]+pt[:1]):
                                if a[2]*sg>=0: pl.append(a[:2])
                                if a[2]*sg>0>b_[2]*sg or a[2]*sg<0<b_[2]*sg: f=a[2]/(a[2]-b_[2]); pl.append((a[0]*(1-f)+b_[0]*f,a[1]*(1-f)+b_[1]*f))
                            if len(pl)>2: put(k,'shingle' if sg>0 else('shore' if max(a[0][2] for a in pl)<11 else 'rock'),pl)
    return [(f'Ground{k}',mt,np.array(v),F,np.array(u),np.array(N_)) for (k,mt),(v,F,u,N_,_) in sorted(out.items()) if F]
if __name__=='__main__':
    M=meshes(); print({(a,b):len(F) for a,b,_,F,_,_ in M},sum(len(x[3]) for x in M))
