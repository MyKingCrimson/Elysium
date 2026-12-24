"""A coil for the game: an even tube instead of a thinned sculpt, so it bends without spikes. Its plates and ribs come from the baked pictures. python3 coilgrid.py chain around along out.npz"""
import sys,json,numpy as np
c,S,N,out=int(sys.argv[1]),int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]
j=json.load(open('/tmp/L/out/deep.json'));n=j['n'];b=open('/tmp/L/out/deep.bin','rb').read();P=np.frombuffer(b,'<f4',n*3).reshape(n,3);J=np.frombuffer(b,'u1',n*4,n*20).reshape(n,4);W=np.frombuffer(b,'u1',n*4,n*24).reshape(n,4)
k=J[np.arange(n),W.argmax(1)]//24==c;P=P[k]-np.array(j['bones'][24*c]);an=np.arctan2(P[:,0],-P[:,1]/.88);r=np.hypot(P[:,0],P[:,1]/.88)
# radius around, softly averaged along the whole length: its cross-section, without the single plates
a=np.arange(S)*2*np.pi/S-np.pi;prof=np.array([np.average(r,weights=np.exp(-(((an-x+np.pi)%(2*np.pi)-np.pi)/.10)**2)) for x in a])
z=np.linspace(0,2000,N+1);loc=np.array([np.average(r,weights=np.exp(-((P[:,2]-s)/70)**2)) for s in z])/r.mean()
v=np.array([[np.sin(x)*q*l,-np.cos(x)*q*l*.88,s] for s,l in zip(z,loc) for x,q in zip(a,prof)])
# picture: the skin cut open along the back, its two halves above each other
f,vm,uv,fi=[],[],[],[];PAD=.004
for h in (0,1):
    at=len(vm);n0,n1=h*N//2,(h+1)*N//2
    for i in range(n0,n1+1):
        for q in range(S+1): vm.append(i*S+q%S);uv.append([PAD+(1-2*PAD)*(i-n0)/(n1-n0),h*.5+PAD+(.5-2*PAD)*q/S])
    for i in range(n1-n0):
        for q in range(S):
            A,B,C,D=[at+(i+x)*(S+1)+q+y for x,y in ((0,0),(0,1),(1,0),(1,1))];fi+=[[A,D,B],[A,C,D]]
vm,uv,fi=np.array(vm),np.array(uv),np.array(fi);f=vm[fi];vol=(np.cross(v[f[:,0]],v[f[:,1]])*v[f[:,2]]).sum()
if vol>0:f,fi=f[:,::-1],fi[:,::-1]          # the film draws the coils from within
print(len(f),'triangles, radius',prof.min().round(1),prof.max().round(1));np.savez(out,v=v,f=f,vm=vm,uv=uv,fi=fi)
