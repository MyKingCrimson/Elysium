"""python3 film_live_shaqum.py SCENE k [pictures]   painted stills of Shaqum moved by LeviathanLivingShaqum itself (as film_live.py for Lotan). Open grey water, as the game has it today; the ship lies 1,100 studs off."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
from live_shaqum import run,joint; V=lambda *a:np.array(a,float); ST0='if f==0 then a:stage("measure",t) end '; W=lambda id,at,wind,z=-1100:f'if f==60*{at} then a:windup("{id}",0,{z},{wind},t) end'
LAND=((40,-92,6.),(13,0,14.5),27); DECK=((52,-7,3.2),(2,0,22.5),15)
SC=dict(
 rise=dict(t=[3.5,3.8,4.15,4.9,6.0,8.6],ev=ST0,cam=LAND),
 stand=dict(t=[11,12.2,13.5,14.9,16.3,18],ev=ST0,look='return vector.create(0,0,-1100)',cam=LAND),
 sickles=dict(t=[14.2,16.1,16.5,16.8,17.0,18.6],ev=ST0+W('sickles',14,3),cam=LAND),
 warning=dict(t=[16.2],ev=ST0+W('sickles',14,3),cam=DECK),
 yank=dict(t=[20.4,20.8,21.1,21.5],ev=ST0+W('sickles',14,3),cam=LAND),
 breach=dict(t=[14.8,17.5,17.7,17.9,18.2,19.0],ev=ST0+W('breach',14,3.6),cam=((84,-70,6.),(36,0,11),26)),
 feelers=dict(t=[15.9,17.1,17.9,18.2,18.6,20.0],ev=ST0+W('feelers',14,4.2),cam=((31,-52,9.),(36.7,0,5.4),56)))
TILT=0.; s=SC[SC_]; R=run(s['t'],s['ev'],look=s.get('look','return vector.create(0,0,-1100)')); import pose,json,bpy
sys.argv=['x','shaqum','pre']; os.chdir('/tmp/g/o2'); import film,dread; from dread import heaven,sun; from common import ship_on
E,A,LENS=s['cam']; C0=dict(lo='#7d868d',hi='#1d2329',glow='#b9c8d2',glowdir=(-.42,1,.42),top=.6,gk=.3,gp=8,gw=.3,sea=.45,fog=(90,300,12,1.5),ck=.45,cs=1.2,seed=6,exp=1.25,fw=1.15,mist=.35)
heaven('#7d868d','#2a3036',(20,0),0.,amb=.34); bpy.data.objects['s'].data.energy=0; sun(22,-150,2.4,(.86,.93,1.)); sun(30,60,2.4,(.85,.92,1.))
sea=film.Sea('#070b0f #0f161c #1a242c #35444e #c3ced4',E,A,.45); ride=ship_on(E,.45,lambda t:(36.7,0,28)+((0,0,0) if not TILT else (-.25*TILT,-.35*TILT,.38*TILT)),lambda t:[],60); film.SPR=(.56,.60,.63); sp=film.Spray()
Z={p:dict(np.load(f'/tmp/g/out2/shaqum/{p}.npz')) for p in ('Head','Front','Middle')}; ob=[(p,k,pose.show('shaqum',None,1/30,only=[p])[0]) for p,k in [('Head',0),('Front',0)]+[('Middle',k) for k in range(1,5)]]
J=json.load(open('/tmp/g/out2/shaqum/bones.json')); im=[]
for i,(t,mode,D) in enumerate(R):
    if ONLY and i not in ONLY: continue
    S=[]; HOLE=[]
    for p,k,o in ob:
        if not D: o.hide_render=True; continue
        P,N=pose.bend(Z[p],D[k]); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-60)
    if D:
        q=[]
        for k in range(5): q+=[joint(D[k],f'{"S" if k==0 else "M"}{n:02d}') for n in range(20 if k==0 else 26)]
        q=np.array(q)
        for a,b in zip(q[:-1],q[1:]):
            if (a[2]<0)!=(b[2]<0) and np.linalg.norm(a-b)<6: f=a[2]/(a[2]-b[2]); S.append((*(a+(b-a)*f)[:2],5.2,4.6,10))
        for f in range(1,6):
            l=np.array([joint(D[0],f'Feel{f}_{n}') for n in range(1,10)])
            for a,b in zip(l[:-1],l[1:]):
                if (a[2]<0)!=(b[2]<0): g=a[2]/(a[2]-b[2]); HOLE.append((*(a+(b-a)*g)[:2],1.2,1.0,4))
    lift=[] if SC_ not in('rise','breach') or not D else [(0. if SC_=='rise' else 36.7,0.,0.,2.6*max(0,1-abs(t-(3.5 if SC_=='rise' else 17.5))/1.3))]+([(0. if SC_=='rise' else 36.7,0.,9*(t-(3.7 if SC_=='rise' else 17.7)),1.5)] if t>(3.9 if SC_=='rise' else 17.8) else [])
    sea.set(t,lift+[(x,y,4.6,.9) for x,y,*_ in S[:3]]+[(x,y,1.5,.35) for x,y,*_ in HOLE]); c=dict(C0); c['surf']=(S+HOLE)[:8]; c['t']=t; c['rs']=1000+i
    burst=S and (SC_ in('rise','breach') and mode=='rise' or SC_=='sickles' and t>=17 and t<18); at=S[0][:2] if S else None
    if SC_=='sickles' and t>=17: h=joint(D[0],'Head'); at=(h[0]+2,h[1])
    if burst: dd=film.Drops([(0,.5,6000,lambda q,x=at[0],y=at[1]:(x,y),5.,14.,5.,.09)]); sp.set(*dd.at(.7))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    if SC_=='feelers': TILT=float(np.clip((t-18.)/.6,0,1))
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.34; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fs_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); n=2 if len(im)==4 else n; w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fs_{SC_}.jpg',quality=90)
