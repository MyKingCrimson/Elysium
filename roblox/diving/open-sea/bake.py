"""The pieces as game models: python3 bake.py OUTDIR -> Sea_1.glb .. Sea_4.glb (every piece in a few meshes), pieces.json for pack_luau.py.
What wears one of the land's surfaces becomes a mesh of its own with that surface's tint in its corners (the game lays the picture, MaterialVariant WS_...), modelled in the axes the picture runs along.
Everything painted by hand, and small things in a land surface, go on one shared picture a file. What shines is a mesh of its own (Neon). Budget: at most 3 meshes a piece, 4 where the grain runs several ways."""
import sys,os,json,zlib,time
import numpy as np
sys.argv,ARGS=[sys.argv[0],'1','bare'],sys.argv[1:]
import kit,surf,places,places_a,places_c,drake_kit as K
from scipy import ndimage
from PIL import Image
import xatlas
sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../game-places'))
from glb import File,Y
TEX=1024; OVER=2
FILES=[['rocks_a','rocks_b','rocks_dark','outcrop_a','outcrop_b','pillars_tall','pillars_low','terrace','steps','tree','tree_dead','tree_picked','press','grass','kelp','pebbles','shells','tuft','crab','flatfish','clam','drift','ripples','mounds','gravel','stars','jars'],
['coral_warm','coral_plum','fan_warm','fan_gold','reef_tower','reef_arch','lilies','tubes_amber','tubes_sea'],
['wreck','longship','gondola','logs','cottage','great_stones','ribs','bones','anchor','anchor_bronze','traps','net']]
VARIANT=dict(planks='WS_planks',beams='WS_beams',boards='WS_boards',logwall='WS_logwall',fieldwall_a1='WS_fieldwall_a1',king_stone='WS_king_stone',canvas='WS_canvas',apple_bark='WS_apple_bark',pass_a='WS_rock_pass_a')
class Rec:
    def __init__(s,**k): s.__dict__.update(k)
class Mesh(surf.Mesh):
    def __init__(s): super().__init__(); s.rec=[]
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        T=np.asarray(T,float)
        if len(T)==0: return
        fn=K.unit(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])); N=np.repeat(fn[:,None],3,1); ok=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)>1e-5
        if soft is not None: N=K.unit(N*K.HARD+np.asarray(soft)*(1-K.HARD))
        X=np.zeros((len(T),3,2)) if X is None else np.asarray(X,float)
        if X.shape[2]==1: X=np.concatenate([X,X*0],2)
        s.tris+=int(ok.sum()); s.rec.append(Rec(T=T[ok],X=X[ok],N=N[ok],paint=paint,surf=s.wear or getattr(paint,'surf',None),frame=s.frame))
def record(name):
    r=np.random.default_rng(zlib.crc32(name.encode()))
    for m in (places,places_c,places_a,kit): m.R_=r
    M=Mesh()
    if name in kit.SKIN:
        Q=kit.SKIN[name](); M.add(Q,lambda p,x,n:(np.ones((len(p),3)),np.zeros(len(p))),soft=kit.rounded(Q) if name!='gravel' else None); M.rec[0].surf='skin'; return M.rec
    kit.KIT[name][0](M); return M.rec
def area(T): return np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2
def ev(r,B):
    """paint at places given by corner weights B (n,k,3) of every face -> colour (n,k,3), glow (n,k)"""
    f=lambda A:np.einsum('nkj,njd->nkd',B,A).reshape(-1,A.shape[2]); c,g=r.paint(f(r.T),f(r.X),K.unit(f(r.N))); k=B.shape[:2]; return np.broadcast_to(c,(k[0]*k[1],3)).reshape(*k,3),np.broadcast_to(g,(k[0]*k[1],)).reshape(k)
def torn(r):
    """holes: faces are cut finer only where the paint says torn away"""
    for _ in range(3):
        g=np.random.default_rng(1).dirichlet((1,1,1),24)[None].repeat(len(r.T),0); q=ev(r,g)[1]<0; some=q.any(1)
        if not some.any(): return
        keep=~q.all(1); e=some&keep
        D=np.concatenate([r.T,r.X,r.N],2); a,b,c=D[e][:,0],D[e][:,1],D[e][:,2]; ab,bc,ca=(a+b)/2,(b+c)/2,(c+a)/2; D=np.concatenate([D[keep&~some]]+[np.stack(t,1) for t in ((a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca))]); k=r.X.shape[2]; r.T,r.X,r.N=D[...,:3],D[...,3:3+k],D[...,3+k:]
    m=ev(r,np.full((len(r.T),1,3),1/3))[1][:,0]>=0; r.T,r.X,r.N=r.T[m],r.X[m],r.N[m]
CORNER=np.array([[.98,.01,.01],[.01,.98,.01],[.01,.01,.98]])
def turnback(a,b,grain):
    """how far two frames differ, where a picture without grain does not mind a quarter turn"""
    R=a.T@b
    if not grain: R=kit.turn(-90*np.round(np.degrees(np.arctan2(R[1,0],R[0,0]))/90))@R
    return np.degrees(np.arccos(np.clip((np.trace(R)-1)/2,-1,1)))
def split(name):
    """-> land parts [(variant, frame turn, T, N, colours)], painted records, shining records"""
    rec=record(name); land={}; paint=[]; shine=[]; tot=sum(area(r.T).sum() for r in rec)
    by={}
    for r in rec: torn(r)
    rec=[r for r in rec if len(r.T)]
    for r in rec: by[r.surf]=by.get(r.surf,0)+area(r.T).sum()
    big=sorted([k for k in by if k and (k in ('skin','rock') or k in VARIANT and by[k]>.13*tot)],key=lambda k:-by[k])[:2]
    if 'rock' in by and 'rock' not in big: big=big[:1]+['rock']
    for r in rec:
        if r.surf in big:
            R=np.eye(3) if r.frame is None else np.asarray(r.frame[0],float); grain=r.surf in ('planks','beams','boards','logwall'); g=land.setdefault(r.surf,[])
            for q in g:
                if turnback(q[0],R,grain)<14: q[1].append(r); break
            else: g.append([R,[r]])
        else:
            g=ev(r,np.full((len(r.T),1,3),1/3))[1][:,0]; m=g>.34
            if m.any(): shine.append(Rec(T=r.T[m],X=r.X[m],N=r.N[m],paint=r.paint,surf=r.surf,frame=r.frame))
            if (~m).any(): paint.append(Rec(T=r.T[~m],X=r.X[~m],N=r.N[~m],paint=r.paint,surf=r.surf,frame=r.frame))
    return [(k,R,q) for k,g in land.items() for R,q in g],paint,shine,tot
PIC={}
def sample(r,p,n,c):
    """a small thing in a land surface, painted onto the shared picture: the surface's own picture times the tint"""
    nm='pass_a' if r.surf=='rock' else r.surf
    if nm not in PIC: PIC[nm]=np.asarray(Image.open(f'{surf.T_}/{nm}_Color.png').convert('RGB').resize((512,512)),float)/255
    R,o=(np.eye(3),0) if r.frame is None else r.frame; q=(p-o)@R; a=np.abs(n@R).argmax(1); u=np.where(a==0,q[:,1],q[:,0]); v=np.where(a==2,q[:,1],q[:,2]); t=surf.TILE[nm]; I=PIC[nm]; x=I[(np.floor(-v/t*512).astype(int))%512,(np.floor(u/t*512).astype(int))%512]; return c*np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
def atlas(items,path):
    """items = [(piece, records, points a stud)] -> UV of every face, one picture"""
    T=np.concatenate([r.T*d for _,rs,d in items for r in rs]); own=np.repeat(np.arange(sum(len(rs) for _,rs,_ in items)),[len(r.T) for _,rs,_ in items for r in rs]); N=np.concatenate([r.N for _,rs,_ in items for r in rs])
    key=np.round(np.c_[T.reshape(-1,3)*60,np.repeat(own,3)*10]).astype(np.int64); _,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True); inv=inv.reshape(-1,3); good=(inv[:,0]!=inv[:,1])&(inv[:,1]!=inv[:,2])&(inv[:,0]!=inv[:,2])
    P=T.reshape(-1,3)[first].astype('f'); at=xatlas.Atlas(); at.add_mesh(P,inv[good].astype('uint32')); co=xatlas.ChartOptions(); co.max_iterations=1; co.max_cost=8.; best=None
    for sc in np.geomspace(4,.2,34):
        po=xatlas.PackOptions(); po.resolution=TEX; po.padding=2; po.bilinear=True; po.texels_per_unit=float(sc); po.create_image=False; at.generate(co,po)
        if at.atlas_count==1 and max(at.width,at.height)<=TEX: best=float(sc); break
    assert best,'no room'
    vm,ix,uv=at[0]; UV=np.zeros((len(T),3,2)); UV[good]=uv[ix]; e1,e2=UV[:,1]-UV[:,0],UV[:,2]-UV[:,0]; flat=np.abs(e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0])<1e-9; lost=~good|flat
    for o in np.unique(own[lost]):                                                     # slivers get the colour of the face beside them
        w=np.nonzero((own==o)&lost)[0]; h=np.nonzero((own==o)&~lost)[0]
        if len(h): c=T.mean(1); UV[w]=UV[h[((c[w][:,None]-c[h][None])**2).sum(2).argmin(1)]].mean(1)[:,None]
    R=TEX*OVER; UV*=np.array([at.width,at.height])/TEX
    img=np.zeros((R,R,3),'f'); has=np.zeros((R,R),bool); k0=0
    for r in [r for _,rs,_ in items for r in rs]:
        px=UV[k0:k0+len(r.T)]*R; k0+=len(r.T); ys,xs,ts,bs=[],[],[],[]
        for j in range(len(px)):
            a,b,c=px[j]; D=(b[0]-a[0])*(c[1]-a[1])-(c[0]-a[0])*(b[1]-a[1])
            if abs(D)<1e-9: continue
            lo=np.floor(px[j].min(0)-1).astype(int).clip(0,R-1); hi=np.ceil(px[j].max(0)+1).astype(int).clip(1,R); x=np.arange(lo[0],hi[0])[None]+.5-a[0]; y=np.arange(lo[1],hi[1])[:,None]+.5-a[1]; v=(x*(c[1]-a[1])-y*(c[0]-a[0]))/D; w=(y*(b[0]-a[0])-x*(b[1]-a[1]))/D; e=1.2/max(1.,abs(D)**.5); q=np.nonzero((v>-e)&(w>-e)&(v+w<1+e)); ys.append(q[0]+lo[1]); xs.append(q[1]+lo[0]); ts.append(np.full(len(q[0]),j)); v,w=v[q],w[q]; bs.append(np.stack([1-v-w,v,w],1))
        if not ys: continue
        y,x,t,b=map(np.concatenate,(ys,xs,ts,bs)); f=lambda A:np.einsum('ij,ijk->ik',b,A[t]); p,n=f(r.T),K.unit(f(r.N)); c,_=r.paint(p,f(r.X),n); c=np.broadcast_to(c,(len(t),3)).astype(float)
        if r.surf: c=sample(r,p,n,c)
        img[y,x]=c; has[y,x]=True
    i=ndimage.distance_transform_edt(~has,return_distances=False,return_indices=True); c=np.clip(img[i[0],i[1]].reshape(TEX,OVER,TEX,OVER,3).mean((1,3)),0,1); c=np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055); Image.fromarray(np.round(c*255).astype('uint8')).save(path); return UV,best,float(has.mean())
def put(f,name,P,N,UV=None,C=None,png=None):
    """a mesh in the file, in studs; returns its middle and size in the game's axes"""
    P,N=Y(P).astype('f'),Y(N).astype('f'); cols=[np.round(P*1000),np.round(N*100)]+([np.round(UV*8192)] if UV is not None else [])+([np.round(C*255)] if C is not None else []); _,i,inv=np.unique(np.concatenate(cols,1).astype(np.int64),axis=0,return_index=True,return_inverse=True); ix=inv.reshape(-1,3); ix=ix[(ix[:,0]!=ix[:,1])&(ix[:,1]!=ix[:,2])&(ix[:,0]!=ix[:,2])]
    at=dict(POSITION=f.acc(P[i],'VEC3',5126,34962,True),NORMAL=f.acc(K.unit(N[i]).astype('f'),'VEC3',5126,34962))
    at['TEXCOORD_0']=f.acc((UV[i] if UV is not None else np.zeros((len(i),2))).astype('f'),'VEC2',5126,34962)
    if C is not None: at['COLOR_0']=f.acc(C[i].astype('f'),'VEC3',5126,34962)
    m=dict(metallicFactor=0,roughnessFactor=1)
    if png is not None:
        if not f.j['images']: f.j['images'].append(dict(bufferView=f.view(open(png,'rb').read()),mimeType='image/png',name=os.path.basename(png)[:-4])); f.j['textures'].append(dict(source=0,sampler=0)); f.j['materials'].append(dict(name='paint',doubleSided=True,pbrMetallicRoughness=dict(m,baseColorTexture=dict(index=0))))
        k=[q['name'] for q in f.j['materials']].index('paint')
    else:
        if 'plain' not in [q['name'] for q in f.j['materials']]: f.j['materials'].append(dict(name='plain',doubleSided=True,pbrMetallicRoughness=m))
        k=[q['name'] for q in f.j['materials']].index('plain')
    f.j['meshes'].append(dict(name=name,primitives=[dict(attributes=at,indices=f.acc(ix.reshape(-1).astype('<u4'),'SCALAR',5125,34963),material=k)])); f.j['nodes'].append(dict(name=name,mesh=len(f.j['meshes'])-1)); f.j['scenes'][0]['nodes'].append(len(f.j['nodes'])-1); lo,hi=P.min(0),P.max(0); return (lo+hi)/2,hi-lo,len(ix)
def cf(R,mid):
    """drawing turn R and a middle in the turned mesh's game axes -> where it stands in the piece, game axes (12 numbers)"""
    A=np.array([[1,0,0],[0,0,1],[0,-1,0]],float); G=A@R@A.T; return [round(float(v),4) for v in (*(G@mid),*G.reshape(-1))]
def main(out):
    os.makedirs(out,exist_ok=True); rows=[]
    for k,names in enumerate(FILES,1):
        t0=time.time(); f=File(); todo=[]; got={}
        for n in names:
            land,paint,shine,tot=split(n); got[n]=(land,shine)
            if paint: a=sum(area(r.T).sum() for r in paint); w=max(1.,np.ptp(np.concatenate([r.T for r in paint]).reshape(-1,3),axis=0).max()); todo.append((n,paint,float(np.clip(30/w**.6,2.6,14))*(.55 if n.startswith('reef') else 2.3 if n=='jars' else 1)))
        png=f'{out}/Sea_{k}_paint.png'; UV,sc,fill=atlas(todo,png); print('file',k,'picture at',round(sc,2),'full',round(fill,2),round(time.time()-t0),'s',flush=True); k0=0
        where={}
        for n,rs,d in todo: m=sum(len(r.T) for r in rs); where[n]=UV[k0:k0+m]; k0+=m
        seen=set()
        for n in names:
            land,shine=got[n]; i=0
            def add(kind,variant,R,P,N,**o):
                nonlocal i; i+=1; nm=f'{n}_{i}'; mid,size,t=put(f,nm,P.reshape(-1,3)@R,N.reshape(-1,3)@R,**o); assert t<19500,(nm,t); rows.append([f'Sea_{k}',n,nm,kind,variant,t,[round(float(v),4) for v in mid],[round(float(v),4) for v in size],cf(R,mid)]); return rows[-1]
            for s,R,rs in land:
                P=np.concatenate([r.T for r in rs]); N=np.concatenate([r.N for r in rs]); C=np.concatenate([ev(r,np.broadcast_to(CORNER,(len(r.T),3,3)))[0] for r in rs]).clip(0,1); add('rock' if s=='rock' else 'skin' if s=='skin' else 'land','' if s in ('rock','skin') else VARIANT[s],R,P,N,C=None if s=='skin' else C.reshape(-1,3))
            rs=next((q[1] for q in todo if q[0]==n),None)
            if rs: add('paint','',np.eye(3),np.concatenate([r.T for r in rs]),np.concatenate([r.N for r in rs]),UV=where[n].reshape(-1,2),png=png)
            if shine:
                c=np.concatenate([ev(r,np.full((len(r.T),1,3),1/3))[0][:,0] for r in shine]); a=np.concatenate([area(r.T) for r in shine]); c=(c*a[:,None]).sum(0)/a.sum()*.8; c=np.where(c<=.0031308,c*12.92,1.055*c**(1/2.4)-.055); add('glow','%02x%02x%02x'%tuple(int(round(float(v)*255)) for v in c.clip(0,1)),np.eye(3),np.concatenate([r.T for r in shine]),np.concatenate([r.N for r in shine]))
        if k==1 and ('pebbles' in names):                                              # the repainted fish and the jellyfish's bell go along
            sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'../model')); keep=sys.modules.pop('kit'); import life; sys.modules['kit']=keep
            for n,gain in (('Fish',1.),('JellyBell',1/1.6)):
                m=life.LIFE[n](); m=m[0] if isinstance(m,list) else m; D=lambda Q:np.stack([Q[:,0],-Q[:,2],Q[:,1]],1); mid,size,t=put(f,n,D(m.P),D(m.N),C=np.clip(m.C*gain,0,1)); rows.append(['Sea_1',n,n,'life','',t,[round(float(v),4) for v in mid],[round(float(v),4) for v in size],cf(np.eye(3),mid)])
        f.save(f'{out}/Sea_{k}.glb'); print('  meshes',sum(r[0]==f'Sea_{k}' for r in rows),'triangles',sum(r[5] for r in rows if r[0]==f'Sea_{k}'),round(os.path.getsize(f'{out}/Sea_{k}.glb')/1e6,1),'MB',round(time.time()-t0),'s',flush=True)
    json.dump(rows,open(f'{out}/pieces.json','w')); by={}
    here=os.path.dirname(os.path.abspath(__file__)); text=open(here+'/place_pieces.lua.txt').read(); line=lambda r:'\t{ "%s", "%s", "%s", "%s", "%s", %s, %s, { %s } },'%(r[0],r[1],r[2],r[3],r[4],'V(%s)'%', '.join('%.4g'%v for v in r[6]),'V(%s)'%', '.join('%.5g'%v for v in r[7]),', '.join('%.6g'%v for v in r[8]))
    open(f'{out}/1-place-pieces.lua','w').write(text.replace('--[[ROWS]]','\n'.join(map(line,rows))))
    for r in rows: by.setdefault(r[1],[]).append(r)
    for n,q in by.items(): print(n,len(q),sum(r[5] for r in q),' '.join(r[3]+(':'+r[4] if r[4] else '') for r in q))
if __name__=='__main__':
    if len(ARGS)>1: FILES[:]=[[n for n in q if n in ARGS[1:]] for q in FILES]; FILES[:]=[q for q in FILES if q]
    main(ARGS[0])
