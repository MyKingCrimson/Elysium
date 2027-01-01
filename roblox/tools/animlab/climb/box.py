import json,itertools,numpy as np
def box(n):
    M=json.load(open('/tmp/w/models.json'))
    if n not in M: return '{0,1.5,0,.8,4.4,.16}'
    P=[]
    for q in M[n]:
        a=np.radians(q['r']);c,s=np.cos(a),np.sin(a)
        R=np.array([[1,0,0],[0,c[0],-s[0]],[0,s[0],c[0]]])@np.array([[c[1],0,s[1]],[0,1,0],[-s[1],0,c[1]]])@np.array([[c[2],-s[2],0],[s[2],c[2],0],[0,0,1]])
        for k in itertools.product((-.5,.5),repeat=3):P.append(R@(np.array(q['s'])*k)+q['p'])
    P=np.array(P);return '{%s}'%','.join('%.3f'%v for v in [*(P.max(0)+P.min(0))/2,*(P.max(0)-P.min(0))])
