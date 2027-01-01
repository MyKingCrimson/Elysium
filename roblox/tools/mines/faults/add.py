"""scene.pkl + the seven mines and both copies of every way at their places -> mines.pkl; moving pieces in pose 0 (arg: 'last' = their last pose)"""
import sys,re,pickle,json,numpy as np; sys.path[:0]=['/tmp/sm/roblox/tools/smooth']
from rbx import *
F='/mnt/user-data/uploads/elysium roblox game/Elysium Playtest 24dec.rbxl'
LAST=len(sys.argv)>1 and sys.argv[1]=='last'
p=Place(F); d=pickle.load(open('/tmp/sc/scene.pkl','rb'))
SP=dict(EmeraldCave=None)
T=open('/home/user/Elysium/roblox/mines/MineConfig.lua').read()
SP={m[0]:[float(x) for x in m[1].split(',')] for m in re.findall(r'^\t(\w+) = \{ (-?[\d\.]+, -?[\d\.]+, -?[\d\.]+, -?\d+) \},',T,re.M)}
J={}
for l in T.split('\n'):
    m=re.match(r'\t(\w+) = \{ mine = "(\w+)", at = \{ ([^}]*) \}, turn = (-?\d+)(?:, to = \{ mine = "(\w+)", at = \{ ([^}]*) \}, turn = (-?\d+) \})?(?:, sea = \{ ([^}]*) \})?',l)
    if m: J[m[1]]=m
D={n:json.load(open(f'/tmp/dd/{n}.json')) for n in list(SP)+list(J)}
def CF(x,y,z,q=0):
    a=q*np.pi/2; c,s=round(np.cos(a)),round(np.sin(a)); M=np.eye(4); M[:3,:3]=[[c,0,s],[0,1,0],[-s,0,c]]; M[:3,3]=[x,y,z]; return M
def pose(q): M=np.eye(4); M[:3,3]=q[1:4]; M[:3,:3]=np.array(q[4:13]).reshape(3,3); return M
O={n:CF(*q) for n,q in SP.items()}
PL={n:[(n,o)] for n,o in O.items()}
fl=lambda s:[float(x) for x in s.split(',')]
for n,m in J.items():
    a=O[m[2]]@CF(*fl(m[3]),int(m[4])); last=D[n]['path'][-1]; PL[n]=[(n+'.A',a)]
    if m[5]:
        out=O[m[5]]@CF(*fl(m[6]),int(m[7])+2); PL[n].append((n+'.B',out@CF(*[-v for v in last])))
def main():
    mm=[r for r,n in p.name.items() if n=='MineModels'][0]; cols={}
    def sub(r):
        for k in p.kids.get(r,[]): yield k; yield from sub(k)
    allp={c:{k:i for i,k in enumerate(p.refs[c].tolist())} for c in PARTS if c in p.refs}
    A={c:dict(cf=p.arr(c,'CFrame'),**{k:p.arr(c,k) for k in('size','Transparency','CanCollide','Material','InitialSize','PhysicalConfigData','shape','Anchored','CastShadow')}) for c in allp}
    add={k:[] for k in 'ref cls col anch tr size R P shape mat grp pcd isz'.split()}; pc={b:i for i,b in enumerate(d['plist'])}; nr=10**8; extra=dict(links=[],water=[],origins={})
    for m in p.kids[mm]:
        n=p.name[m]
        if n not in PL: print('no place',n); continue
        for label,o in PL[n]:
            root=nr; nr+=1; d['name'][root]='MINE '+label; d['parent'][root]=d['ws']; extra['origins'][label]=o
            piece={}
            for k in sub(m):
                if p.cls[k]=='Model' and p.name[p.parent[k]]=='Pieces': piece[k]=p.name[k]
            for k in sub(m):
                c=p.cls[k]
                if c not in allp: continue
                i=allp[c][k]; a=A[c]; M=np.eye(4); M[:3,:3]=a['cf'][0][i]; M[:3,3]=a['cf'][1][i]
                pa=p.parent[k]; q=D[n]['poses'].get(piece[pa]) if pa in piece and D[n].get('poses') else None
                M=o@(pose(q[-1 if LAST else 0])@M if q else M)
                r=nr; nr+=1; d['name'][r]=(piece[pa]+'/' if pa in piece else '')+p.name[k]; d['parent'][r]=root
                b=a['PhysicalConfigData'][i] if a['PhysicalConfigData'] else b''
                if b not in pc: pc[b]=len(d['plist']); d['plist'].append(b)
                for kk,v in dict(ref=r,cls=c,col=bool(a['CanCollide'][i]),anch=True,tr=a['Transparency'][i],size=a['size'][i],R=M[:3,:3],P=M[:3,3],shape=a['shape'][i] if a['shape'] is not None else 1,mat=a['Material'][i],grp='Default',pcd=pc[b],isz=a['InitialSize'][i] if a['InitialSize'] is not None else a['size'][i]).items(): add[kk].append(v)
            for c in D[n].get('climb') or []:
                h=max(2,int(c[3]//2)*2); v=(o@np.array([c[0],c[1],c[2],1]))[:3]; extra['links'].append((label,v[0],v[2],v[1],v[1]+h))
            for w in D[n].get('water') or []: extra['water'].append((label,w['level'],o,w['boxes'],w.get('dry')))
            if label.endswith(('.A','.B')) :
                pth=D[n]['path']; A_=label.endswith('.A'); q=pth[-1] if A_ else pth[0]; M=o@CF(q[0]+1 if A_ else -1,q[1]+5,q[2])
                r=nr; nr+=1; d['name'][r]='Shut'; d['parent'][r]=root
                for kk,v in dict(ref=r,cls='Part',col=True,anch=True,tr=0,size=np.array([2,18,18.]),R=M[:3,:3],P=M[:3,3],shape=1,mat=896,grp='Default',pcd=pc.get(b'',0),isz=np.array([2,18,18.])).items(): add[kk].append(v)
    for k,v in add.items(): d[k]=np.concatenate([d[k],np.array(v)])
    d['extra']=extra; pickle.dump(d,open('/tmp/sc/mines_last.pkl' if LAST else '/tmp/sc/mines.pkl','wb'),protocol=4); print(len(add['ref']),'added',list(extra['origins']))
if __name__=='__main__': main()
