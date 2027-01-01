"""python3 film_live_kishar.py SCENE k [pictures]   painted stills of Kishar moved by LeviathanLivingKishar itself (as film_live_shaqum.py). The ship lies 1,700 studs off."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
from live_kishar import run,joint; V=lambda *a:np.array(a,float); ST0='if f==0 then a:stage("measure",t) end '; W=lambda id,at,wind,z=-1700:f'if f==60*{at} then a:windup("{id}",0,{z},{wind},t) end'
LAND=((118,-74,6.),(12,2,27),25); DECK=((79,-9,3.4),(6,0,29),14)
WALK='local q=math.clamp((t-12)*.095,0,.5) return 1700*math.sin(q),-1700+1700*math.cos(q),0'
SC=dict(
 rise=dict(t=[3.6,4.8,6.0,7.0,8.2,10.4],ev=ST0,cam=LAND),
 walk=dict(t=[13.4,14.2,15.0,15.8,16.6,17.4],ev=ST0,place=WALK,cam=((122,-26,8.),(0,-4,26),25)),
 stand=dict(t=[11,12.6,14.3,16,17.8,19.6],ev=ST0,cam=LAND),
 claw=dict(t=[14.8,16.9,17.7,17.9,18.4,19.1],ev=ST0+W('claw',14,3.8),cam=LAND),
 warning=dict(t=[16.9],ev=ST0+W('claw',14,3.8),cam=DECK),
 stamp=dict(t=[15.2,16.8,17.3,17.5,18.0,18.8],ev=ST0+W('stamp',14,3.4),cam=LAND),
 tilt=dict(t=[14.8,16.6,17.95,18.3,18.8,19.5],ev=ST0+W('tilt',14,4.2),cam=LAND))
from live_kishar import H as HH; pose_H=lambda n:HH[n]
TILT=0.; s=SC[SC_]; R=run(s['t'],s['ev'],look='return vector.create(0,0,-1700)',place=s.get('place','return 0,0,0')); import pose,json,bpy
sys.argv=['x','kishar','pre']; os.chdir('/tmp/g'); import film,dread; from dread import heaven,sun; from common import ship_on
E,A,LENS=s['cam']; C0=dict(lo='#7d868d',hi='#1d2329',glow='#b9c8d2',glowdir=(-.42,1,.42),top=.6,gk=.3,gp=8,gw=.3,sea=.45,fog=(110,420,12,1.5),ck=.45,cs=1.2,seed=6,exp=1.25,fw=1.15,mist=.35)
heaven('#7d868d','#2a3036',(20,0),0.,amb=.34); bpy.data.objects['s'].data.energy=0; sun(22,-150,2.4,(.86,.93,1.)); sun(30,60,2.4,(.85,.92,1.))
sea=film.Sea('#070b0f #0f161c #1a242c #35444e #c3ced4',E,A,.45); ride=ship_on(E,.45,lambda t:(56.7,0,28)+((0,0,0) if not TILT else (-.25*TILT,-.35*TILT,.38*TILT)),lambda t:[],60); film.SPR=(.56,.60,.63); sp=film.Spray()
from live_kishar import Z
ob=[(p,0,pose.show('kishar',None,1/30,only=[p])[0]) for p in Z]; im=[]
for i,(t,mode,D) in enumerate(R):
    if ONLY and i not in ONLY: continue
    S=[]; HOLE=[]
    for p,k,o in ob:
        if not D: o.hide_render=True; continue
        P,N=pose.bend(Z[p],D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-60)
    if D:
        for L in 'LR':
            for k in range(1,5):
                l=[joint(D,f'Leg{L}{k}{q}') for q in 'ACD']; d=l[2]-l[1]; z=dict(Z[f'Legs{L}{"Front" if k<3 else "Back"}']); b=[str(q) for q in z['bones']].index(f'Leg{L}{k}D'); M=z['P'][(z['j']==b).any(1)&((z['w']*(z['j']==b)).sum(1)>.9)]; tip=M[np.linalg.norm(M-np.array(pose_H(f'Leg{L}{k}D')),axis=1).argmax()]; l.append((D[f'Leg{L}{k}D']@np.r_[tip,1])[:3]/30)
                for a,b2 in zip(l[:-1],l[1:]):
                    if (a[2]<0)!=(b2[2]<0): f=a[2]/(a[2]-b2[2]); S.append((*(a+(b2-a)*f)[:2],2.4,2.,6))
            l=[joint(D,f'Arm{L}{q}') for q in 'ABC']; z=Z[f'Claw{L}']; P=pose.bend(z,D)[0]/30; low=P[np.abs(P[:,2])<1.5]
            if len(low)>20: HOLE.append((*low[:,:2].mean(0),4.,3.4,6))
    lift=[(0.,0.,0.,3.2*max(0,1-abs(t-3.4)/1.2))] if SC_=='rise' else []
    hit={'claw':17.8,'stamp':17.4,'tilt':18.2}.get(SC_,99); at=(56.,0.) if SC_!='tilt' else (34.,13.); u=t-hit; wave=[(at[0]+(5+11*u)*math.cos(a),at[1]+(5+11*u)*math.sin(a),2.4,.095*(5+11*u)*math.exp(-u*.6)) for a in np.arange(0,2*np.pi,.26)] if 0<=u<3 else []
    sea.set(t,wave+lift+[(x,y,2.,.5) for x,y,*_ in S]+[(x,y,3.4,.8) for x,y,*_ in HOLE]); c=dict(C0); c['surf']=(HOLE+S)[:8]; c['t']=t; c['rs']=1000+i
    if 0<=t-hit<2: dd=film.Drops([(0,.22,26000,lambda q,x=at[0],y=at[1]:(x,y),4.,19.,6.,.15),(.05,.3,9000,lambda q,x=at[0],y=at[1]:(x,y),7.,7.,15.,.12)]); sp.set(*dd.at(.3+t-hit))      # the wall of water, late to fall, and the low foam running out
    elif SC_=='rise' and 3.4<t<8 and HOLE+S: dd=film.Drops([(0,.5,5000,lambda q,x=x,y=y:(x,y),3.4,9.,3.,.12) for x,y,*_ in (HOLE+S)[:6]]); sp.set(*dd.at(.6))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.34; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fs_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); n=2 if len(im)==4 else n; w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fs_{SC_}.jpg',quality=90)
