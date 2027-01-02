"""Grapes and berries get their light and dark from the ramp in the atlas (light above and outside, dark below and inside), so they stay round in flat shade. Run between build.py and export.py."""
import pickle,numpy as np
O=pickle.load(open('out.pkl','rb'));n_=0
for n,q in O.items():
    for l,p in q.items():
        m=p.get('Paint')
        if m is None:continue
        U=m['U'];k=(abs(U[:,1]-.0625)<1e-4)&np.isclose(U[:,0][:,None],[.015625,.046875,.078125,.140625],atol=1e-4).any(1)
        if not k.any():continue
        N=m['N']/np.maximum(np.linalg.norm(m['N'],axis=1,keepdims=True),1e-9);s=N[:,1]*.95
        if n.startswith(('Grapes','Berry')):
            V=m['V'];c=V[k].mean(0);o=V-[c[0],0,c[2]];o[:,1]=0;o/=np.maximum(np.linalg.norm(o,axis=1,keepdims=True),1e-9);s=.68*N[:,1]+.34*(N*o).sum(1)
        U=U.copy();U[k,1]=np.clip(.060-.054*s[k],.004,.121);m['U']=U.astype(m['U'].dtype);n_+=k.sum()
pickle.dump(O,open('out.pkl','wb'));print('points shaded',n_)
