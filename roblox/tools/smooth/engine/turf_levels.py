import numpy as np,pickle
out=pickle.load(open('/tmp/fields.pkl','rb'))
T=np.array([[float(v) for v in l.split()[1:]] for l in open('/tmp/fl/t8/fields.txt') if l.startswith('T') and len(l.split())==8])
C=T[:,:3];U=T[:,3:6]*np.sign(T[:,4:5]);r=T[:,6]/2;top=C+U*.8
h=lambda P,u,x,z:P[1]-(u[0]*(x-P[0])+u[2]*(z-P[2]))/u[1]
bad=0;prs=0;ex=[]
for i in range(len(T)):
    for j in np.nonzero(np.hypot(C[:,0]-C[i,0],C[:,2]-C[i,2])<r+r[i]-1)[0]:
        if j<=i: continue
        prs+=1; w=r[i]/(r[i]+r[j]); m=C[i]+(C[j]-C[i])*w
        d=[h(top[i],U[i],m[0]+a,m[2]+b)-h(top[j],U[j],m[0]+a,m[2]+b) for a,b in((0,0),(2,0),(-2,0),(0,2),(0,-2))]
        if max(map(abs,d))<.03: bad+=1; ex.append(j-i)
print('pairs',prs,'level',bad,np.unique(ex,return_counts=True))
b2=0
for i in range(len(T)):
    for o in out:
        x,R,s=o[1:]; l=(C[i]-x)@R
        if abs(l[0])>s[0]/2+r[i] or abs(l[2])>s[2]/2+r[i]: continue
        p=x+R[:,1]*s[1]/2;u=R[:,1]; q=np.array([np.clip(l[0],-s[0]/2+2,s[0]/2-2),0,np.clip(l[2],-s[2]/2+2,s[2]/2-2)]);m=x+R@q
        if np.hypot(*(m-C[i])[[0,2]])>r[i]-.5: continue
        d=[h(top[i],U[i],m[0]+a,m[2]+b)-h(p,u,m[0]+a,m[2]+b) for a,b in((0,0),(1.5,0),(-1.5,0),(0,1.5),(0,-1.5))]
        b2+=max(map(abs,d))<.03
print('turf level with a strip',b2)
