"""the repairs: fix.json {site: {lids:[[x,y,z,sx,sy,sz]] in mine studs, climb:[[label, piece name]]}} put into the scene; `python3 fixes.py <tag> [mines]` adds lids where one still gets in"""
import sys,json,os,numpy as np; sys.path[:0]=['/tmp/w/stuck','/tmp/sc']
import add
J='/tmp/sc/fix.json'
def read(): return json.load(open(J)) if os.path.exists(J) else {}
def put(d):
    F=read(); ref=np.array(d['ref']); ids=[]; idx={}
    for i in np.nonzero(ref>=10**8)[0]: r=int(ref[i]); idx.setdefault((d['name'][d['parent'][r]][5:],d['name'][r]),[]).append(i)
    new={k:[] for k in 'ref cls col anch tr size R P shape mat grp pcd isz'.split()}; nr=3*10**8; pc=d['plist'].index(b'') if b'' in d['plist'] else 0
    for s,f in F.items():
        for l,n in f.get('climb',[]): ids+=idx[(l,n)]
        O=d['extra']['origins'][s]; root=nr; nr+=1; d['name'][root]='LIDS '+s; d['parent'][root]=d['ws']
        for b in f.get('lids',[]):
            r=nr; nr+=1; d['name'][r]='Lid'; d['parent'][r]=root; sz=np.array(b[3:6],float)
            for kk,v in dict(ref=r,cls='Part',col=True,anch=True,tr=1,size=sz,R=O[:3,:3],P=(O@np.array([*b[:3],1.]))[:3],shape=1,mat=256,grp='Default',pcd=pc,isz=sz).items(): new[kk].append(v)
    WJ='/tmp/sc/wedges.json'
    if os.path.exists(WJ):
        for s,ps in json.load(open(WJ)).items():
            O=d['extra']['origins'][s]; root=nr; nr+=1; d['name'][root]='MINE '+s; d['parent'][root]=d['ws']
            for p,ws in ps.items():
                for i in idx[(s,p)]: d['col'][i]=False
                for w in ws:
                    r=nr; nr+=1; d['name'][r]=p+'+'; d['parent'][r]=root; sz=np.array(w[:3]); R=O[:3,:3]@np.array(w[6:15]).reshape(3,3).T
                    for kk,v in dict(ref=r,cls='WedgePart',col=True,anch=True,tr=1,size=sz,R=R,P=(O@np.array([*w[3:6],1.]))[:3],shape=1,mat=256,grp='Default',pcd=pc,isz=sz).items(): new[kk].append(v)
    if new['ref']:
        for k,v in new.items(): d[k]=np.concatenate([d[k],np.array(v)])
    np.array(ids,'i4').tofile('/tmp/sc/tags.bin')
def boxes(cells):
    "cells {(ix,iz):level} -> greedy rectangles of one level"
    left=dict(cells); out=[]
    for c in sorted(cells):
        if c not in left: continue
        x,z=c; l=left[c]; w=1
        while left.get((x+w,z))==l: w+=1
        h=1
        while all(left.get((x+i,z+h))==l for i in range(w)): h+=1
        for i in range(w):
            for j in range(h): del left[(x+i,z+j)]
        out.append((x,z,w,h,l))
    return out
if __name__=='__main__':
    import doors,pickle
    from scipy.spatial import cKDTree
    d=pickle.load(open('/tmp/sc/mines.pkl','rb')); put(d); import spots,collections; F=read(); DEPTH=float(os.environ.get('DEPTH',3)); tag=sys.argv[1]; SMALL=float(os.environ.get('SMALL',60))
    for n in sys.argv[2:] or add.SP:
        x0,z0,nx,nz,a,area,grp,P=doors.pairs(n,tag)
        if not len(P): print(n,'clean'); continue
        kind=a['f']&255; o=np.linalg.inv(d['extra']['origins'][n]); cells={}
        rim=np.c_[a['x'][P[:,0]],a['z'][P[:,0]]]; ry=np.maximum(a['y'][P[:,0]],a['y'][P[:,1]]); T=cKDTree(rim)
        gs=set(grp[P[:,1]].tolist())-{-1}; take=np.zeros(len(a),bool)
        for g in gs:
            m=np.nonzero(grp==g)[0]; own=spots.label(d,collections.Counter(a['id'][m].tolist()).most_common(1)[0][0]); r_=ry[grp[P[:,1]]==g]
            hole=(kind[m]==4).any()
            if not os.environ.get('ALL') and not (own.startswith(('MINE','LIDS')) or hole and any(spots.label(d,a['id'][q]).startswith(('MINE','LIDS')) for q in P[grp[P[:,1]]==g][:,0])) or (not hole and r_.max()-a['y'][m].min()<DEPTH): continue
            if len(m)*.25<=SMALL and not (kind[m]==4).any(): take[m]=True
            elif (kind[m]==4).any():
                q=m; dd,_=T.query(np.c_[a['x'][q],a['z'][q]],distance_upper_bound=3.1); take[q[np.isfinite(dd)]]=True
        for j in np.nonzero(take)[0]:
            dd,k=T.query((a['x'][j],a['z'][j]),k=min(6,len(rim)),distance_upper_bound=40); k=np.atleast_1d(k); k=k[k<len(rim)]; ys=[ry[t] for t in k if a['y'][j]-.6<ry[t]<a['c'][j]+2.5]
            if not ys: continue
            y=round(min(ys[:3])*2-.3)/2; y=min(y,a['c'][j]-.1)
            if y<a['y'][j]+.15: continue
            c=(int(a['x'][j]),int(a['z'][j])); cells[c]=max(cells.get(c,-1e9),y)
        L=[]
        for x,z,w,h,l in boxes(cells):
            c=np.array([x0+(x+(w-1)/2)*.5,l-.5,z0+(z+(h-1)/2)*.5,1]); s=np.array([w*.5+.3,1,h*.5+.3]); q=(o@c)[:3]; s2=np.abs(o[:3,:3]@s); L.append([round(float(v),2) for v in (*q,*s2)])
        f=F.setdefault(n,{}); f.setdefault('lids',[]).extend(L); print(n,'+',len(L),'lids, now',len(f['lids']),'cells',len(cells))
    json.dump(F,open(J,'w'))
