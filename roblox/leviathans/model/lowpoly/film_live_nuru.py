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
C0=dict(lo='#343a46',hi='#07080c',glow='#4f6470',glowdir=(-.4,1,.06),top=.5,gk=.25,gp=9,gw=.35,sea=.8,fw=1.3,fog=(70,300,14,1.7),ck=.6,cs=1.4,seed=8,exp=1.5,th=.5,bloom=1.1)
g=lk.hx('#a9f2d8') if hasattr(lk,'hx') else (.66,.95,.85); L=[]
for w in (9000,7000):
    l=bpy.data.lights.new('q','POINT'); l.energy=w; l.color=tuple(g); l.shadow_soft_size=1.; o=bpy.data.objects.new('q',l); bpy.context.collection.objects.link(o); L.append(o)
sea=film.Sea('#04060a #0a0e14 #141b24 #26323c #9fb4b2',E,A,.5); ride=ship_on(E,.5,lambda t:(48.3,0,200),lambda t:[],60); film.SPR=(.40,.47,.50); sp=film.Spray()
ss_=lambda a,b,x:float(np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1)))
def BRIGHT(t):
    e=t-{'arms':17.8,'warning':17.8,'lure':17.6,'drown':18.8}.get(SC_,99)
    if SC_ in('arms','warning'): return [.8-.52*ss_(-2.8,-1.8,e)]*2
    if SC_=='lure': return [.25+.95*ss_(-2.1,-.7,e) if e>-2.6 else .5,.8*(1-ss_(-2.6,-1.6,e))]
    if SC_=='drown': return [.8*(1-ss_(-3.8,-2.6,e))]*2
    return [.8,.8]
ob=[(p,pose.show('nuru',None,1/30,only=[p])[0]) for p in Z]; im=[]
nt=bpy.data.objects['Lamps'].data.materials[0].node_tree; e_=next(n for n in nt.nodes if n.type=='EMISSION'); v_=nt.nodes.new('ShaderNodeVectorMath'); v_.operation='MULTIPLY'; v_.inputs[1].default_value=(.42,1.,.80); nt.links.new(e_.inputs['Color'].links[0].from_socket,v_.inputs[0]); nt.links.new(v_.outputs[0],e_.inputs['Color'])      # green-blue, with the ribs still to be seen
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
    for a in 'RL':
        for k in range(2,7):
            p0,p1=joint(D,f'Lamp{a}{k}'),joint(D,f'Lamp{a}{k+1}')
            if (p0[2]<0)!=(p1[2]<0): f=p0[2]/(p0[2]-p1[2]); q=p0+(p1-p0)*f; S.insert(0,(q[0],q[1],2.6,2.6,7.))
        p0,p1=joint(D,'Head'),joint(D,f'Lamp{a}2')
        if p0[2]<0<p1[2]: f=p0[2]/(p0[2]-p1[2]); q=p0+(p1-p0)*f; S.insert(0,(q[0],q[1],3.2,3.,9.))
    hit={'arms':17.8,'lure':17.6,'drown':18.8}.get(SC_,99); at=(48.,0.) if SC_!='drown' else (22.,-8.); u=t-hit; big=1.7 if SC_=='drown' else 1.; wave=[]
    if 0<=u<3: wave=[(*at,(5+13*u)*big**.5,1.3*big*math.exp(-u*.45)),(*at,(1+13*u)*big**.5,-.9*big*math.exp(-u*.55))]
    b=BRIGHT(t); [setattr(o.data,'energy',w*b[n]) for n,(o,w) in enumerate(zip(L,(5200,4200)))]
    for q in bpy.data.objects['Lamps'].data.materials[0].node_tree.nodes:
        if q.type=='EMISSION': q.inputs[1].default_value=.34*max(b)+.005
    sea.set(t,wave+[(x,y,2.,.4) for x,y,*_ in S]); c=dict(C0); c['surf']=S[:12]+([(*at,(6+13*u)*big**.5,(6+13*u)*big**.5,2.)] if 0<=u<2 else []); c['t']=t; c['rs']=1000+i
    if 0<=u<2.4:
        xy=lambda q:at; dd=film.Drops([(0,.30,int(16000*big),xy,.9*big,22.*big**.4,2.6,.20),(.01,.32,int(18000*big),xy,2.4*big,17.*big**.4,3.6,.19),(.02,.25,int(16000*big),xy,4.*big,14.,5.,.15),(.05,.35,int(12000*big),xy,6.*big,6.5,13.,.13)],seed=5); sp.set(*dd.at(.12+u))
    elif SC_=='rise' and S: dd=film.Drops([(0,.5,2600,lambda q,x=x,y=y:(x,y),3.,7.5,2.6,.08) for x,y,*_ in S[:8]]); sp.set(*dd.at(.55))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.36; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fn_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fn_{SC_}.jpg',quality=90)
