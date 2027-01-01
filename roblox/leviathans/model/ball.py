"""The bare eyeball of the eyes between her coils: only the ball of seye. Run in the folder that holds out/."""
import json,numpy as np
j=json.load(open('out/seye.json'));n=j['n'];b=open('out/seye.bin','rb').read()
J=np.frombuffer(b,'u1',n*4,n*20).reshape(n,4);W=np.frombuffer(b,'u1',n*4,n*24).reshape(n,4);own=J[np.arange(n),W.argmax(1)].reshape(-1,3)
u=np.repeat((own==0).all(1),3);m=int(u.sum())
out=b''.join(np.frombuffer(b,'u1',n*s,o).reshape(n,s)[u].tobytes() for s,o in[(12,0),(4,n*12),(4,n*16),(4,n*20),(4,n*24)])
P=np.frombuffer(out,'<f4',m*3).reshape(m,3);print(m,P.min(0),P.max(0))
open('out/ball.bin','wb').write(out);j.update(n=m,tris=m//3,lo=P.min(0).tolist(),hi=P.max(0).tolist());json.dump(j,open('out/ball.json','w'))
