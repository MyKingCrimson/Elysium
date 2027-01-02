"""A small .glb writer: meshes with one picture each, and one skinned mesh with its bones. Drawing space (x right, y away, z up) becomes the file's (x, z, -y); 1 unit = 1 stud."""
import json,struct,numpy as np
Y=lambda P:np.stack([P[...,0],P[...,2],-P[...,1]],-1)
class File:
    def __init__(s): s.b=bytearray(); s.v=[]; s.a=[]; s.j=dict(asset=dict(version='2.0',generator='elysium'),scene=0,scenes=[dict(nodes=[])],nodes=[],meshes=[],materials=[],textures=[],images=[],samplers=[dict(magFilter=9729,minFilter=9987)])
    def view(s,data,target=None):
        while len(s.b)%4: s.b.append(0)
        s.v.append(dict(buffer=0,byteOffset=len(s.b),byteLength=len(data),**({'target':target} if target else {}))); s.b+=data; return len(s.v)-1
    def acc(s,A,kind,ct,target=None,mm=False): A=np.ascontiguousarray(A); s.a.append(dict(bufferView=s.view(A.tobytes(),target),componentType=ct,count=len(A),type=kind,**(dict(min=A.min(0).tolist(),max=A.max(0).tolist()) if mm else {}))); return len(s.a)-1
    def mesh(s,name,P,N,UV,png,bone=None,weight=None,skin=None):
        """corners (3n,3): the same corner is written once"""
        P,N=Y(P).astype('f'),Y(N).astype('f'); cols=[np.round(P*2000),np.round(N*200),np.round(UV*8192)]+([bone,np.round(weight*200)] if bone is not None else []); _,f,inv=np.unique(np.concatenate([np.asarray(c,np.int64) for c in cols],1),axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1); T=inv.reshape(-1,3); T=T[(T[:,0]!=T[:,1])&(T[:,1]!=T[:,2])&(T[:,0]!=T[:,2])]
        at=dict(POSITION=s.acc(P[f],'VEC3',5126,34962,True),NORMAL=s.acc(N[f]/np.maximum(np.linalg.norm(N[f],axis=1,keepdims=True),1e-9),'VEC3',5126,34962),TEXCOORD_0=s.acc(UV[f].astype('f'),'VEC2',5126,34962))
        if bone is not None: w=weight[f].astype('f'); at.update(JOINTS_0=s.acc(np.where(w>0,bone[f],0).astype('<u2'),'VEC4',5123,34962),WEIGHTS_0=s.acc(w/w.sum(1,keepdims=True),'VEC4',5126,34962))
        ix=s.acc(T.reshape(-1).astype('<u4'),'SCALAR',5125,34963); m=dict(metallicFactor=0,roughnessFactor=1)
        if png: s.j['images'].append(dict(bufferView=s.view(open(png,'rb').read()),mimeType='image/png',name=name)); s.j['textures'].append(dict(source=len(s.j['images'])-1,sampler=0)); m['baseColorTexture']=dict(index=len(s.j['textures'])-1)
        s.j['materials'].append(dict(name=name,doubleSided=True,pbrMetallicRoughness=m))
        s.j['meshes'].append(dict(name=name,primitives=[dict(attributes=at,indices=ix,material=len(s.j['materials'])-1)])); s.j['nodes'].append(dict(name=name,mesh=len(s.j['meshes'])-1,**({'skin':skin} if skin is not None else {}))); s.j['scenes'][0]['nodes'].append(len(s.j['nodes'])-1); lo,hi=P.min(0),P.max(0); return dict(name=name,tris=len(T),verts=len(f),middle=((lo+hi)/2).tolist(),size=(hi-lo).tolist())
    def skin(s,names,parent,joint):
        """joints rest unturned; one bone above them all carries nothing, as Studio wants it"""
        J=Y(np.asarray(joint)); k=len(s.j['nodes']); s.j['nodes'].append(dict(name='Rig',children=[k+1])); n=len(names)
        for i in range(n): t=J[i]-(J[parent[i]] if parent[i]>=0 else 0); c=[k+1+q for q in range(n) if parent[q]==i]; s.j['nodes'].append(dict(name=names[i],translation=t.tolist(),**({'children':c} if c else {})))
        s.j['scenes'][0]['nodes'].append(k); I=np.tile(np.eye(4,dtype='f'),(n+1,1,1)); I[1:,3,:3]=-J; ib=s.acc(I.reshape(-1,16),'MAT4',5126); s.j['skins']=[dict(joints=list(range(k,k+n+1)),inverseBindMatrices=ib,skeleton=k)]; return 0
    def save(s,path):
        s.j.update(bufferViews=s.v,accessors=s.a,buffers=[dict(byteLength=len(s.b))]); j=json.dumps(s.j,separators=(',',':')).encode(); j+=b' '*(-len(j)%4); b=bytes(s.b)+b'\0'*(-len(s.b)%4); open(path,'wb').write(struct.pack('<III',0x46546C67,2,28+len(j)+len(b))+struct.pack('<II',len(j),0x4E4F534A)+j+struct.pack('<II',len(b),0x004E4942)+b)
