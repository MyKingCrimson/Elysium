# lids where one leaves the wanted space (sky, mine air, entrance walk) for a place without a way back.  close.py rounds mine...
import sys,os,pickle,struct,json,numpy as np,collections; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import add,spots,mine,fixes
from scipy.spatial import cKDTree
from scipy.ndimage import label
T=np.dtype([('x','i4'),('z','i4'),('y','f4'),('c','f4'),('id','i4'),('f','i4')]); J='/tmp/sc/fix.json'
os.environ['SINK']='1'; SK=int(os.environ.get('SK','3')); RN=int(sys.argv[1])
for n in sys.argv[2:]:
    for rd in range(RN+1):
        d=pickle.load(open('/tmp/sc/mines.pkl','rb')); mine.true_shapes(d)
        # the entrance's own walk counts as air
        W=[]
        ce=[r for r,q in d['name'].items() if q==n and d['name'].get(d['parent'].get(r))=='CaveEntrances']
        if ce:
            pr=d['parent']; ref=np.array(d['ref'])
            for i in np.nonzero(d['col'])[0]:
                r=int(ref[i]); 
                if d['name'].get(r)!='Walk': continue
                q=pr.get(r)
                while q is not None and q!=ce[0]: q=pr.get(q)
                if q==ce[0]: h=np.abs(d['R'][i])@d['size'][i]/2+1.5; W.append([*(d['P'][i]-h-[0,1.5,0]),*(d['P'][i]+h+[0,7,0])])
        fixes.put(d); mine.EXTRA=W
        out=mine.run(d,n,'first'); a=np.fromfile(out+'.res',T); x0,z0,nx,nz=struct.unpack('<ffii',open(out,'rb').read(16))
        X=np.c_[x0+a['x']*.5,a['y'],z0+a['z']*.5]; ins=np.zeros(len(a),bool)
        tight=[[*q] for q in W] if rd>=SK else []
        for l in [n]+mine.WAYS.get(n,[]):
            O=d['extra']['origins'][l]; A_=np.array(add.D[l.split('.')[0]]['air'],float).reshape(-1,6)
            for q in A_: p=np.array([q[:3]-[.5,2,.5],q[:3]+q[3:]+.5])@O[:3,:3].T+O[:3,3]; tight.append([*p.min(0),*p.max(0)])
        kk=a['z'].astype('i8')*nx+a['x']; od=np.argsort(kk,kind='stable'); a=a[od]; X=X[od]; kk=kk[od]; np.array(a).tofile(out+'.res'); yy=X[:,1]
        for q in np.array(tight):
            i0,i1=max(0,int(np.ceil((q[0]-x0)*2))),min(nx-1,int((q[3]-x0)*2)); j0,j1=max(0,int(np.ceil((q[2]-z0)*2))),min(nz-1,int((q[5]-z0)*2))
            if i1<i0 or j1<j0: continue
            r=np.arange(j0,j1+1)*nx; s_=np.searchsorted(kk,r+i0); e_=np.searchsorted(kk,r+i1+1)
            for u,w in zip(s_,e_): ins[u:w]|=(yy[u:w]>=q[1])&(yy[u:w]<=q[4])
        v=(a['f']&255)==4; B=((a['f']>>8)&1)>0; sky=a['c']>9e5; 
        mk=(~sky&~ins)|v; gi_,lab_,N_=spots.groups(a,nx,mk); hol=np.zeros(len(a),bool)
        if N_:
            ism=np.array([d['name'].get(d['parent'].get(int(d['ref'][t])),'').startswith('MINE') for t in range(0)]) if 0 else None
            u,iv=np.unique(a['id'][gi_],return_inverse=True); lm=np.array([bool(t<len(d['ref'])) and spots.label(d,int(t)).startswith(('MINE','LIDS')) for t in u])[iv]
            cnt=np.bincount(lab_,minlength=N_); mc=np.bincount(lab_,weights=lm,minlength=N_); vc=np.bincount(lab_,weights=v[gi_],minlength=N_); sc=np.bincount(lab_,weights=~B[gi_]&~v[gi_],minlength=N_); hg=(mc/cnt>.2)&(cnt>40)&(sc/cnt>.3)|(vc>0); hol[gi_]=hg[lab_]
        good=B&~v&~hol&(sky|(rd>=SK))
        st=np.searchsorted(kk,np.arange(nx*nz+1)); G_=np.nonzero(good)[0]; bad=np.zeros(len(a),bool); rimm=np.zeros(len(a),bool); nbad=hol|~B|v
        for dz in(-1,0,1):
            for dx in(-1,0,1):
                zz=a['z'][G_]+dz; xx=a['x'][G_]+dx; ok0=(zz>=0)&(zz<nz)&(xx>=0)&(xx<nx); g_=G_[ok0]; c_=zz[ok0].astype('i8')*nx+xx[ok0]
                for t in range(6):
                    q=st[c_]+t; ok=q<st[c_+1]; i=g_[ok]; j=q[ok]; m=np.maximum(a['y'][i],a['y'][j]); g=nbad[j]&(m<=a['c'][j]-.1)&(m<=a['c'][i]-.1)&(a['y'][j]-a['y'][i]<6.4); bad[j[g]]=True; rimm[i[g]]=True
        bad|=sky&~B&~v; P=np.c_[np.nonzero(rimm)[0]]
        gi=np.nonzero(good&((a['f']&255)<3))[0]; tr=cKDTree(X[gi][:,[0,2]])
        nb=nbad; q=np.nonzero(nb)[0]; rt=cKDTree(X[np.unique(P[:,0])][:,[0,2]]) if len(P) else None
        if rt is not None:
            t=cKDTree(X[bad][:,[0,2]]); dd,_=t.query(X[q][:,[0,2]],distance_upper_bound=1.6); bad[q[np.isfinite(dd)&((a['y'][q]>-1e4)|True)]]=True
        if n=='CoalCave': M_=(X-d['extra']['origins'][n][:3,3])@d['extra']['origins'][n][:3,:3]; bad&=~((np.abs(M_[:,0])<13)&(np.abs(M_[:,2])<13))
        q=np.nonzero(bad&~v)[0]; RR=np.nonzero(rimm)[0]
        if len(q) and len(RR):
            tt=cKDTree(X[RR][:,[0,2]]); dd,w_=tt.query(X[q][:,[0,2]]); bad[q[(X[RR[w_]][:,1]-a['y'][q]<2)]]=False
            mv=np.array([ 'Move_' in spots.label(d,int(t)) for t in np.unique(a['id'][RR])]); ms=set(np.unique(a['id'][RR])[mv].tolist()); q=np.nonzero(bad)[0]; dd,w_=tt.query(X[q][:,[0,2]]); bad[q[np.array([int(a['id'][RR[t]]) in ms for t in w_],bool)]]=False
        q=np.nonzero(bad)[0]
        if len(q):
            ui=np.unique(a['id'][RR]); own={int(t):('MINE' in l_ or 'LIDS' in l_ or 'CaveEntrances' in l_ or 'CaveGround' in l_ or 'Ground.Mine' in l_) for t in ui for l_ in [spots.label(d,int(t))]}; tt=cKDTree(X[RR][:,[0,2]]); dd,w_=tt.query(X[q][:,[0,2]]); bad[q[~np.array([own[int(a['id'][RR[t]])] for t in w_],bool)]]=False
        g=np.zeros((nz,nx),bool); g[a['z'][bad],a['x'][bad]]=True; L,k=label(g,np.ones((3,3))); lb=L[a['z'],a['x']]
        print(n,'round',rd,'void',int(v.sum()),'stuck',int((~B&~v).sum()),'| leaks',k,'cells',int(bad.sum()))
        cells={}; BD=np.nonzero(bad)[0]
        if rd<RN and not len(BD) and rd<SK: continue
        if rd==RN or not len(BD):
            for i in range(1,min(k,15)+1):
                m=bad&(lb==i); print('   left',m.sum()*.25,X[m][np.argmax(X[m][:,1])].round(1),[spots.label(d,int(q)).split('.',1)[-1][-30:] for q,_ in collections.Counter(a['id'][m].tolist()).most_common(2)],'void' if v[m].any() else '')
            break
        walls={}
        for j in BD:
            if not sky[j] and not ins[j]:
                nb=tr.query_ball_point(X[j][[0,2]],1.5); ys=[X[gi[t]][1] for t in nb if (v[j] or X[gi[t]][1]>a['y'][j]-1.3) and X[gi[t]][1]<a['c'][j]+2.5]
                if not ys: continue
                lo=np.floor(max(a['y'][j],min(ys)-3)/2)*2; hi=np.ceil(min(a['c'][j]+5,max(ys)+14)/2)*2; k_=(int(a['x'][j]),int(a['z'][j])); w_=walls.get(k_); walls[k_]=(min(lo,w_[0]),max(hi,w_[1])) if w_ else (lo,hi); continue
            nb=tr.query_ball_point(X[j][[0,2]],2.1); ys=[X[gi[t]][1] for t in nb if (v[j] or X[gi[t]][1]>a['y'][j]-.6) and X[gi[t]][1]<a['c'][j]+2.5]
            if not ys: continue
            dd=[np.hypot(*(X[gi[t]][[0,2]]-X[j][[0,2]])) for t in nb if (v[j] or X[gi[t]][1]>a['y'][j]-.6) and X[gi[t]][1]<a['c'][j]+2.5]; s=sorted(zip(dd,ys))[:3]; y=np.floor((min(q[1] for q in s)-.1)*2)/2; y=min(y,a['c'][j]-.1)
            if y<a['y'][j]+.1: continue
            cells[(int(a['x'][j]),int(a['z'][j]))]=max(cells.get((int(a['x'][j]),int(a['z'][j])),-1e9),y)
        F=fixes.read(); inv=np.linalg.inv(d['extra']['origins'][n]); N=[]
        for x,z,w,h,l in fixes.boxes(cells):
            c=np.array([x0+(x+(w-1)/2)*.5,l-.5,z0+(z+(h-1)/2)*.5,1]); s=np.abs(inv[:3,:3]@np.array([w*.5+.3,1,h*.5+.3])); N.append([round(float(q),2) for q in (*(inv@c)[:3],*s)])
        nw=0
        for x,z,w,h,l in fixes.boxes(walls):
            c=np.array([x0+(x+(w-1)/2)*.5,(l[0]+l[1])/2,z0+(z+(h-1)/2)*.5,1]); s=np.abs(inv[:3,:3]@np.array([w*.5+.1,l[1]-l[0],h*.5+.1])); N.append([round(float(q),2) for q in (*(inv@c)[:3],*s)]); nw+=1
        print('   walls',nw)
        F.setdefault(n,{}).setdefault('lids',[]).extend(N); json.dump(F,open(J,'w')); print('   +',len(N),'lids')
