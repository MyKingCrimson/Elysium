"""python3 film_live_labbu.py SCENE k [pictures]   painted stills of Labbu moved by LeviathanLivingLabbu itself (as film_live_nuru.py). Grey day over a shoal; the ship lies 700 studs off."""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import os,math,numpy as np; from PIL import Image
SC_,K=sys.argv[1],float(sys.argv[2]); ONLY=eval(sys.argv[3]) if len(sys.argv)>3 else None
from live_labbu import run,joint,Z,H; V=lambda *a:np.array(a,float); M='if f==0 then a:stage("measure",t) end '; S0='if f==0 then a:stage("hunt",t) end '; W=lambda id,at,wind,z=-700:f'if f==60*{at} then a:windup("{id}",0,{z},{wind},t) end'
SIDE=((50,-58,13.),(3,0,5.),37); DECK=((43,-7.,4.4),(0,1.,8.5),22); HIGH=((52,-52,31.),(2,0,1.),36)
SC=dict(
 rise=dict(t=[3.95,4.2,4.6,5.2,6.4,9.],ev=M,cam=SIDE),
 time=dict(t=[9,17,23,27,31,37],ev=M+'if f==60*33 then a:stage("hunt",t) end',cam=HIGH),
 warning=dict(t=[17.3,21.0,17.1],cam=DECK),
 stones=dict(t=[14.8,17.2,17.62,17.8,18.1,19.4],ev=S0+W('stones',15,2.8,0),cam=SIDE),
 drink=dict(t=[16,19.5,21.2,21.45,21.7,23.],ev=S0+W('drink',15,6.5,0),cam=HIGH),
 feeler=dict(t=[16.0,17.0,17.4,17.6,17.9,19.],ev=S0+W('feeler',15,2.6),cam=((58,-36,9.),(5,0,6.),30)))
s=SC[SC_]; HIT={'stones':17.8,'drink':21.5,'feeler':17.6}.get(SC_,99); look='return vector.create(0,0,-700)'
R=[run([t],S0+W(id,15,w,z),look=look)[0] for t,id,w,z in zip(s['t'],('stones','drink','feeler'),(2.8,6.5,2.6),(0,0,-640))] if SC_=='warning' else run(s['t'],s['ev'],look=look)
import pose,bpy
sys.argv=['x','labbu','pre']; os.chdir('/tmp/g'); import film,dread,look as lk; from dread import heaven,sun,lamp; from common import ship_on
E,A,LENS=s['cam']; lk.EYEK=.6
heaven('#76756f','#33373b',(20,0),0.,amb=.32); bpy.data.objects['s'].data.energy=0; sun(24,-165,2.2,(1.,.94,.85)); sun(52,30,2.4,(.85,.92,1.)); old=set(bpy.data.objects); lamp((0,0,-12),9000,(.42,.50,.50),2.); DEEP=[o for o in bpy.data.objects if o not in old and o.type=='LIGHT']
C0=dict(lo='#4a4944',hi='#121417',glow='#8f8878',glowdir=(-.1,1,.10),top=.6,gk=.5,gp=6,gw=.4,sea=.05,mist=.12,run=.25,fw=.6,fog=(60,260,8,.8),ck=.12,cs=1.3,seed=3,exp=1.75,rain=dread.RAIN[:2])
sea=film.Sea('#060a0b #0d1516 #182324 #31403f #b4bab0',E,A,.3); ride=ship_on(E,.5,lambda t:(23.3,0,200),lambda t:[],40); film.SPR=(.42,.44,.42); sp=film.Spray()
ss_=lambda a,b,x:float(np.clip((x-a)/(b-a),0,1)**2*(3-2*np.clip((x-a)/(b-a),0,1)))
ob=[(p,pose.show('labbu',None,1/30,only=[p])[0]) for p in Z]; im=[]; N_=[(f'Stone{k}',H[f'Stone{k}']/30) for k in range(1,9)]
for i,(t,mode,D) in enumerate(R):
    if ONLY and i not in ONLY: continue
    for p,o in ob:
        P,N=pose.bend(Z[p],D); me=o.data; me.vertices.foreach_set('co',(P/30).astype('f').ravel()); me.normals_split_custom_set_from_vertices(N.tolist()); me.update(); o.hide_render=bool(P[:,2].max()<-60)
    deep=float(-(D['Mouth']@np.r_[0,0,0,1])[2]/30); S=[]; b=[joint(D,n) for n,_ in N_]
    for q in b:
        if q[2]>-9: S.append((q[0]*1.02,q[1]*1.02,3.9,3.9,4.5 if SC_ not in('time','rise') else 1.2))
    at={'feeler':(23.3,0.)}.get(SC_,(0.,0.)); u=t-HIT; wide=0. if SC_=='feeler' else 15.; big=1. if SC_=='feeler' else 1.5; wave=[]
    if 0<=u<3: wave=[(*at,wide+5+13*u,1.*math.exp(-u*.45))]+([] if wide else [(*at,1+13*u,-.6*math.exp(-u*.55))])
    c=dict(C0); hole=2.3*ss_(15,19,t)*(1-ss_(21.4,22.2,t)) if SC_=='drink' or SC_=='warning' and i==1 else 0.
    if hole: wave.append((0.,0.,.1,0.)); c.update(whirl=(hole,24.,15.),wk=ss_(15,18,t))
    sea.set(t,wave+[(x,y,2.,.35) for x,y,*_ in S]); c['surf']=S; c['t']=t; c['rs']=1000+i
    for o in DEEP: o.data.energy=9000*(.25+.75*ss_(7,3,deep))
    dr=[]
    if SC_=='rise' and t<5.5: dr=[(0,.5,7000,lambda q,x=x,y=y:(x,y),3.9,4.5,1.6,.045) for (x,y,*_),q in zip(S,b)]; sp.set(*film.Drops(dr).at(.5)) if dr else None
    elif 0<=u<2.4 and SC_=='feeler': sp.set(*film.Drops([(0,.30,40000,lambda q:at,.9,20.,2.4,.10),(.02,.3,40000,lambda q:at,2.6,15.,3.8,.09),(.05,.35,25000,lambda q:at,5.,6.,11.,.07)],seed=5).at(.12+u))
    elif 0<=u<2.4: sp.set(*film.Drops([(0,.3,90000,lambda q:at,18.5,9.,2.2,.085),(.02,.35,90000,lambda q:at,19.5,15.,3.4,.08),(.05,.4,50000,lambda q:at,20.5,5.,9.,.07)],seed=5).at(.12+u))
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    ride(10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=.32; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fl_{SC_}_{i}.png'; dread.cine(p,E,A,LENS,(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB')); print(SC_,t,mode,flush=True)
n=min(3,len(im)); w,h=im[0].size; sh=Image.new('RGB',(w*n,h*-(-len(im)//n))); [sh.paste(a,(i%n*w,i//n*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fl_{SC_}.jpg',quality=90)
