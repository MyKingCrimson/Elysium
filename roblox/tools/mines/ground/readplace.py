"""Reads a saved place file without Studio.   python3 readplace.py <place.rbxl> /tmp/place.pkl"""
import struct,sys,re,math,pickle,numpy as np,lz4.block,zstandard
B=open(sys.argv[1],'rb').read(); assert B[:8]==b'<roblox!'
p=32; ch=[]
while p<len(B):
    n=B[p:p+4].rstrip(b'\0').decode(); c,u=struct.unpack('<II',B[p+4:p+12]); d=B[p+16:p+16+(c or u)]; p+=16+(c or u)
    if n in('INST','PRNT') or n=='PROP': ch.append((n,c,u,d))
    if n=='END': break
def de(c,u,d):
    if not c: return d
    if d[:4]==b'\x28\xb5\x2f\xfd': return zstandard.ZstdDecompressor().decompress(d,max_output_size=u)
    return lz4.block.decompress(d,uncompressed_size=u)
def ints(b,n):
    a=np.frombuffer(b[:4*n],np.uint8).reshape(4,n).astype(np.uint32); v=(a[0]<<24)|(a[1]<<16)|(a[2]<<8)|a[3]; return (v>>1).astype(np.int64)^-(v&1).astype(np.int64)
def flo(b,n):
    a=np.frombuffer(b[:4*n],np.uint8).reshape(4,n).astype(np.uint32); v=(a[0]<<24)|(a[1]<<16)|(a[2]<<8)|a[3]; return ((v>>1)|((v&1)<<31)).astype(np.uint32).view(np.float32)
T={}
WANT={'Name','CFrame','size','Size','MeshId','Color3uint8','CanCollide','Transparency','SmoothGrid','Shape','shape'}
P={}
for n,c,u,d in ch:
    if n=='INST':
        x=de(c,u,d); i,l=struct.unpack('<II',x[:8]); nm=x[8:8+l].decode(); q=8+l; svc=x[q]; cnt=struct.unpack('<I',x[q+1:q+5])[0]; T[i]=(nm,np.cumsum(ints(x[q+5:],cnt)))
    elif n=='PRNT':
        x=de(c,u,d); cnt=struct.unpack('<I',x[1:5])[0]; ids=np.cumsum(ints(x[5:],cnt)); par=np.cumsum(ints(x[5+4*cnt:],cnt))
R=[[1,0,0,0,1,0,0,0,1]]
def rot(i):
    i-=1; a=[(1,0,0),(0,1,0),(0,0,1),(-1,0,0),(0,-1,0),(0,0,-1)]; X=np.array(a[i//6]); Y=np.array(a[i%6]); Z=np.cross(X,Y); return np.stack([X,Y,Z],1).ravel()
for n,c,u,d in ch:
    if n!='PROP': continue
    if not c and u>5e7: pass
    x=de(c,u,d); i,l=struct.unpack('<II',x[:8]); nm=x[8:8+l].decode('latin1')
    if nm not in WANT: continue
    q=8+l; ty=x[q]; q+=1; cls,ids_=T[i]; k=len(ids_); D=P.setdefault(cls,{'id':ids_})
    if nm=='SmoothGrid': D[nm]=x[q:]; continue
    if ty==1:
        o=[]
        for _ in range(k): L=struct.unpack('<I',x[q:q+4])[0]; o.append(x[q+4:q+4+L].decode('utf8','replace')); q+=4+L
        D[nm]=o
    elif ty==0x10:
        M=np.zeros((k,9),np.float32)
        for j in range(k):
            r=x[q]; q+=1
            if r==0: M[j]=np.frombuffer(x[q:q+36],'<f4'); q+=36
            else: M[j]=rot(r)
        D['rot']=M; D['pos']=np.stack([flo(x[q+4*k*a:],k) for a in range(3)],1)
    elif ty==0x0e: D['size']=np.stack([flo(x[q+4*k*a:],k) for a in range(3)],1)
    elif ty==2: D[nm]=np.frombuffer(x[q:q+k],np.uint8)
    elif ty==4: D[nm]=flo(x[q:],k)
    elif ty==0x1a: D[nm]=np.frombuffer(x[q:q+3*k],np.uint8).reshape(3,k).T
pickle.dump((P,ids,par,{i:v[0] for i,v in T.items()}),open(sys.argv[2],'wb'))
for c,D in P.items(): print(c,len(D['id']),[k for k in D if k!='id'], len(D.get('SmoothGrid',b'')))
