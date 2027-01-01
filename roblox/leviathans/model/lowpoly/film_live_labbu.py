"""python3 film_live_labbu.py SCENE k [pictures]   painted stills of Labbu moved by LeviathanLivingLabbu itself (as film_live_nuru.py). Grey day over a shoal; the ship lies 700 studs off."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
from live_labbu import run,joint,Z,H; V=lambda *a:np.array(a,float); M='if f==0 then a:stage("measure",t) end '; S0='if f==0 then a:stage("hunt",t) end '; W=lambda id,at,wind,z=-700:f'if f==60*{at} then a:windup("{id}",0,{z},{wind},t) end'
SIDE=((50,-58,13.),(3,0,5.),37); DECK=((43,-7.,4.4),(0,1.,8.5),22); HIGH=((52,-52,31.),(2,0,1.),36)
SC=dict(
 rise=dict(t=[3.95,4.2,4.6,5.2,6.4,9.],ev=M,cam=SIDE),
 time=dict(t=[9,17,23,27,31,37],ev=M+'if f==60*33 then a:stage("hunt",t) end',cam=HIGH),
 alive=dict(t=[20,21.4,22.8,24.2,25.6,27.],ev=S0,cam=((56,-38,15.),(4,0,3.5),35)),
 warning=dict(t=[17.1,20.6,17.0],cam=DECK),
 stones=dict(t=[14.8,16.9,17.55,17.9,18.4,19.8],ev=S0+W('stones',15,2.8,0),cam=SIDE),
 drink=dict(t=[15.6,18.2,20.8,21.45,21.9,25.],ev=S0+W('drink',15,6.5,0),cam=HIGH),
 feeler=dict(t=[16.0,17.0,17.4,17.6,17.9,19.],ev=S0+W('feeler',15,2.6),cam=((58,-36,9.),(5,0,6.),30)))
s=SC[SC_]; HIT={'stones':17.8,'drink':21.5,'feeler':17.6}.get(SC_,99); look='return vector.create(0,0,-700)'
R=[run([t],S0+W(id,15,w,z),look=look)[0] for t,id,w,z in zip(s['t'],('stones','drink','feeler'),(2.8,6.5,2.6),(0,0,-640))] if SC_=='warning' else run(s['t'],s['ev'],look=look)
import pose,bpy
sys.argv=['x','labbu','pre']; os.chdir('/tmp/g'); import film,dread,look as lk; from dread import heaven,sun,lamp; from common import ship_on
E,A,LENS=s['cam']; lk.EYEK=.6
heaven('#76756f','#33373b',(20,0),0.,amb=.32); bpy.data.objects['s'].data.energy=0; sun(24,-165,2.2,(1.,.94,.85)); sun(52,30,2.4,(.85,.92,1.)); old=set(bpy.data.objects); lamp((0,0,-12),9000,(.42,.50,.50),2.); DEEP=[o for o in bpy.data.objects if o not in old and o.type=='LIGHT']
C0=dict(lo='#4a4944',hi='#121417',glow='#8f8878',glowdir=(-.1,1,.10),top=.6,gk=.5,gp=6,gw=.4,sea=.3,mist=.07,run=.25,fw=.3,fog=(64,320,8,.55),ck=.12,cs=1.3,seed=3,exp=1.75,rain=dread.RAIN[:2])
HOLE=[0.]; WV=[]; bowl=lambda q:HOLE[0]*math.exp(-(q/33.)**1.4); SL=lambda:-(bowl(20)-bowl(26))
if SC_ in('drink','warning'): film.mv=type('M',(),{'well':staticmethod(lambda t:(HOLE[0],33.,15.,0.))})
sea=film.Sea('#060a0b #0d1516 #182324 #31403f #b4bab0',E,A,.3); ride=ship_on(E,.5,lambda t:(23.3,0,200,-bowl(23.3),.5*SL(),0),lambda t:WV,40); film.SPR=(.42,.44,.42); sp=film.Spray()
ss_=lambda a,b,x:float(np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1)))
ob=[(p,pose.show('labbu',None,1/30,only=[p])[0]) for p in Z]; im=[]
m_=bpy.data.objects['MouthLegs'].data.materials[0].node_tree; b_=next(n for n in m_.nodes if n.type=='BSDF_PRINCIPLED'); x_=m_.nodes.new('ShaderNodeMixRGB'); x_.inputs[0].default_value=.2; x_.inputs[2].default_value=(.42,.47,.48,1); k_=b_.inputs['Base Color']; (m_.links.new(k_.links[0].from_socket,x_.inputs[1]) if k_.links else setattr(x_.inputs[1],'default_value',k_.default_value)); m_.links.new(x_.outputs[0],k_)      # wet and pale, as SHAPE.Pale does in the game
N_=[(f'Stone{k}',H[f'Stone{k}']/30) for k in range(1,9)]
for i,(t,mode,D) in enumerate(R):
    if ONLY and i not in ONLY: continue
    for p,o in ob:
        P,N=pose.bend(Z[p],D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-60)
    deep=float(-(D['Mouth']@np.r_[0,0,0,1])[2]/30); S=[]; b=[joint(D,n) for n,_ in N_]
    for q in b:
        if q[2]>-9: S.append((q[0]*1.02,q[1]*1.02,3.9,3.9,4.5 if SC_ not in('time','rise') else 1.2))
    at=(23.3,0.) if SC_=='feeler' else (0.,0.); u=t-HIT; big=1. if SC_=='feeler' else 2.6; wave=[]
    HOLE[0]=4.3*ss_(15,18,t)*(1-ss_(22.5,27,t)) if SC_=='drink' or SC_=='warning' and i==1 else 0.
    c=dict(C0)
    if 0<=u<4: wave=[(*at,(5 if big==1. else 13)+13*u,(1. if big==1. else 1.7)*math.exp(-u*.35))]
    if HOLE[0]: c.update(whirl=(HOLE[0],33.,15.),wk=1.)
    WV[:]=wave
    sea.set(t,wave+[(x,y,2.,.35) for x,y,*_ in S]); c['surf']=([] if HOLE[0] else S); c['t']=t; c['rs']=1000+i
    for o in DEEP: o.data.energy=9000*(.25+.75*ss_(7,3,deep))
    dr=[]
    if SC_=='rise' and t<5.5: dr=[(0,.5,7000,lambda q,x=x,y=y:(x,y),3.9,4.5,1.6,.045) for (x,y,*_),q in zip(S,b)]; sp.set(*film.Drops(dr).at(.5)) if dr else None
    elif 0<=u<2.4: sp.set(*film.Drops([(0,.30,int(26000*big),lambda q:at,.9*big,22.*big**.3,2.6,.11),(.01,.32,int(26000*big),lambda q:at,2.4*big,17.*big**.3,3.6,.10),(.02,.25,int(20000*big),lambda q:at,4.*big,13.,5.,.08),(.05,.35,int(16000*big),lambda q:at,6.*big,6.,13.,.07)],seed=5).at(.12+u))
    elif SC_=='warning' or t>HIT-3:
        F=[joint(D,f'Leg{k}C') for k in range(1,17)] if SC_!='stones' and not(SC_=='warning' and i==0) else [(D[n]@np.r_[H[n]+np.array([0,0,330.]),1])[:3]/30 for n,_ in N_]; rg=np.random.default_rng(3); P_=[]
        for q in F:
            if q[2]>2: m=500; z=rg.uniform(-.2,1,m)**1.; P_.append(np.c_[q[0]+rg.normal(0,.32,m),q[1]+rg.normal(0,.32,m),q[2]*(1-np.abs(z))])
        if P_: P_=np.concatenate(P_); sp.set(P_,np.full(len(P_),.05),np.tile([0,0,-9.],(len(P_),1)))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.32; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fl_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fl_{SC_}.jpg',quality=90)
