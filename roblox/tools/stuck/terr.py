import sys; sys.path.insert(0,__import__('os').path.join(__import__('os').path.dirname(__import__('os').path.abspath(__file__)),'..','smooth'))
import rbx, struct, numpy as np, collections, pickle
p=rbx.Place(sys.argv[1])
cid,d,off=p._raw[('Terrain','SmoothGrid')]; b,_=rbx._str(d,off+1)
open('smooth.bin','wb').write(b); print(len(b),b[:2])
pos=2; c=np.zeros(3,np.int64); out={}; mats=collections.Counter(); bad=0
while pos<len(b):
    raw=np.frombuffer(b,np.uint8,12,pos).reshape(4,3).astype(np.int64); pos+=12
    v=(raw[0]<<24)|(raw[1]<<16)|(raw[2]<<8)|raw[3]; v=np.where(v>=2**31,v-2**32,v); c=c+v
    n=0; M=np.zeros(32768,np.uint8); O=np.zeros(32768,np.uint8)
    while n<32768:
        f=b[pos]; pos+=1; m=f&63; o=255 if m else 0; k=1
        if f&64: o=b[pos]; pos+=1
        if f&128: k=b[pos]+1; pos+=1
        M[n:n+k]=m; O[n:n+k]=o; n+=k
    if n!=32768: bad+=1
    for a,q in zip(*np.unique(M,return_counts=True)): mats[int(a)]+=int(q)
    if M.any(): out[tuple(c.tolist())]=(M,O)
print(len(out),bad,mats); k=np.array(list(out)); print(k.min(0),k.max(0)); print(k[:10])
pickle.dump(out,open('terr.pkl','wb'),protocol=4)
