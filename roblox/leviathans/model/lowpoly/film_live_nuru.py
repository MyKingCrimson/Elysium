"""python3 film_live_nuru.py SCENE k [pictures]   painted stills of Nuru moved by LeviathanLivingNuru itself (as film_live_kishar.py). The ship lies 1,450 studs off; the light comes from her own lanterns."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
from live_nuru import run,joint,Z; V=lambda *a:np.array(a,float); S0='if f==0 then a:stage("hunt",t) end '; W=lambda id,at,wind:f'if f==60*{at} then a:windup("{id}",0,-1450,{wind},t) end'
SIDE=((104,-62,6.),(20,0,18),27); DECK=((70,-11,4.2),(8,1,20),15)
SC=dict(
 lights=dict(t=[8.],ev='if f==0 then a:stage("measure",t) end ',cam=((92,-13,4.2),(30,0,7),26)),
 rise=dict(t=[2.3,3.2,4.2,5.4,7.2,9.],ev=S0,cam=SIDE),
 alive=dict(t=[14,15.2,16.4,17.6,18.8,20.],ev=S0,cam=SIDE),
 warning=dict(t=[17.2],ev=S0+W('arms',15,2.8),cam=DECK),
 arms=dict(t=[16.2,17.2,17.6,17.85,18.3,19.3],ev=S0+W('arms',15,2.8),cam=SIDE),
 lure=dict(t=[16.0,16.8,17.3,17.5,17.65,18.3],ev=S0+W('lure',15,2.6),cam=SIDE),
 drown=dict(t=[16.4,18.0,18.55,18.72,18.95,19.6],ev=S0+W('drown',15,3.8),cam=SIDE))
s=SC[SC_]; R=run(s['t'],s['ev'],look='return vector.create(0,0,-1450)'); import pose,bpy
sys.argv=['x','nuru','pre']; os.chdir('/tmp/g'); import film,dread,look as lk; from dread import heaven,sun; from common import ship_on
E,A,LENS=s['cam']; lk.EYEK=.95
heaven('#343a46','#0d0e13',(20,0),0.,amb=.36); bpy.data.objects['s'].data.energy=0; sun(16,-160,1.7,(.75,.86,1.)); sun(30,40,.9,(.7,.82,1.))
C0=dict(lo='#343a46',hi='#07080c',glow='#4f6470',glowdir=(-.4,1,.06),top=.5,gk=.25,gp=9,gw=.35,sea=.8,fw=1.3,fog=(70,300,14,1.7),ck=.6,cs=1.4,seed=8,exp=1.5,th=.5,bloom=1.25)
g=lk.hx('#a9f2d8') if hasattr(lk,'hx') else (.66,.95,.85); L=[]
for w in (9000,7000):
    l=bpy.data.lights.new('q','POINT'); l.energy=w; l.color=tuple(g); l.shadow_soft_size=1.; o=bpy.data.objects.new('q',l); bpy.context.collection.objects.link(o); L.append(o)
sea=film.Sea('#04060a #0a0e14 #141b24 #26323c #9fb4b2',E,A,.5); ride=ship_on(E,.5,lambda t:(48.3,0,200),lambda t:[],60); film.SPR=(.40,.47,.50); sp=film.Spray()
ob=[(p,pose.show('nuru',None,1/30,only=[p])[0]) for p in Z]; im=[]
for i,(t,mode,D) in enumerate(R):
    if ONLY and i not in ONLY: continue
    S=[]
    for p,o in ob:
        P,N=pose.bend(Z[p],D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-60)
    for a in range(1,8):
        q=np.array([joint(D,f'Arm{a}_{k}') for k in range(1,10)])
        for k in range(8):
            if (q[k][2]<0)!=(q[k+1][2]<0): f=q[k][2]/(q[k][2]-q[k+1][2]); x=q[k]+(q[k+1]-q[k])*f; r=2.9-.22*k; S.append((x[0],x[1],r,r*.9,5.))
    b=joint(D,'Shell')
    if -12<b[2]<16 and (mode!='lights'): S.append((b[0]+2,b[1],11.,9.,8))
    for o,n in zip(L,'RL'): q=joint(D,f'Lamp{n}7'); d=q-joint(D,f'Lamp{n}6'); o.location=tuple(q+d/np.linalg.norm(d)*5.)
    hit={'arms':17.8,'lure':17.6,'drown':18.8}.get(SC_,99); at=(48.,0.) if SC_!='drown' else (30.,0.); u=t-hit; wave=[(at[0]+(4+11*u)*math.cos(a),at[1]+(4+11*u)*math.sin(a),2.2,.09*(4+11*u)*math.exp(-u*.6)) for a in np.arange(0,2*np.pi,.26)] if 0<=u<3 else []
    sea.set(t,wave+[(x,y,2.,.4) for x,y,*_ in S]); c=dict(C0); c['surf']=S[:10]; c['t']=t; c['rs']=1000+i
    if 0<=u<2: n=1 if SC_=='lure' else 1.6; dd=film.Drops([(0,.22,int(14000*n),lambda q,x=at[0],y=at[1]:(x,y),3.*n,16.,5.,.11),(.05,.3,5000,lambda q,x=at[0],y=at[1]:(x,y),5.*n,6.,13.,.1)]); sp.set(*dd.at(.25+u))
    elif SC_=='rise' and S: dd=film.Drops([(0,.5,2600,lambda q,x=x,y=y:(x,y),3.,7.5,2.6,.08) for x,y,*_ in S[:8]]); sp.set(*dd.at(.55))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.36; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fn_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fn_{SC_}.jpg',quality=90)
