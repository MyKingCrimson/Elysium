import json,sys,numpy as np
for f in sys.argv[1:]:
    F=json.load(open(f))['frames'];B=np.array([x['b'] for x in F]).reshape(len(F),15,7)
    P=B[:,:,:3]-B[:,:1,:3];d=np.linalg.norm(np.diff(P,axis=0),axis=2);a=np.linalg.norm(np.diff(P,2,axis=0),axis=2)
    Q=B[:,:,3:];q=2*np.degrees(np.arccos(np.clip(np.abs((Q[1:]*Q[:-1]).sum(2)),0,1)))
    n='R W N RS RE RW LS LE LW RH RK RA LH LK LA'.split()
    print(f.split('/')[-1],'move',[(n[i],round(d[:,i].max(),2),round((d[:,i].argmax()+1)/24,2)) for i in(5,8,11,14)],'jerk',[round(a[:,i].max(),2) for i in(5,8,11,14)],'turn',sorted([(int(q[:,i].max()),n[i],round((q[:,i].argmax()+1)/24,2)) for i in range(15)])[-3:])
    print('   over 60:',{n[i]:int((q[:,i]>60).sum()) for i in range(15) if (q[:,i]>60).any()})
