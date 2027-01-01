"""python3 film_live.py new|old SCENE k cam: quarter stills; SCENES below"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import numpy as np,math,importlib,os; from PIL import Image
AGE,SC_,K=sys.argv[1],sys.argv[2],float(sys.argv[3]); import move_lotan as real; from live import run,joint; V=lambda *a:np.array(a,float)
SHIPL='return vector.create(945,0,-927)'
# name: times new, events, place, times old (film seconds), eye, aim, lens
CAM=((34,-104,7.5),(6,0,19.5),29)
SC=dict(
 idle=dict(t=[14,16,18,20,22,24],look='return vector.create(120,0,-1100)',ev='if f==0 then a:stage("measure",t) end',old=None,cam=CAM),
 rise=dict(t=[1.6,2.6,3.4,4.4,5.6,7.4],ev='if f==0 then a:stage("measure",t) end',old=None,cam=CAM),
 turn=dict(t=[15.0,16.0,17.0,18.5,20.5,23],ev='if f==0 then a:stage("measure",t) end',look='if t<15 then return vector.create(-800,0,-900) end return vector.create(1300,0,-200)',cam=CAM),
 ram=dict(t=[14.0,15.1,15.6,16.25,16.55,17.2],ev='if f==0 then a:stage("measure",t) end if f==60*13 then a:windup("ram",480,-1120,3.4,t) end',cam=CAM),
 swim=dict(t=[18,20,22],ev='if f==0 then a:stage("measure",t) end if f==60*9 then a:stage("shadow",t) end',place='return 400*math.sin(t/9),-t*260+2000,0',cam=None))
if os.environ.get('FRONT'): SC['ram']['cam']=((60,-48,5),(-1,0,27),33)
s=SC[SC_]; ROOT=V(-3.5,3,0)
if os.environ.get('T'): s['t']=eval(os.environ['T'])
if AGE=='new':
    R=run(s['t'],s['ev'],place=s.get('place','return 0,0,0'),look=s.get('look',SHIPL),seed=int(os.environ.get('SEED','3')))
    def moved(D):
        M=np.eye(4); M[:3,3]=ROOT*30; return {n:M@m for n,m in D.items()}
    P=[(t,moved(D)) for t,m,D in R]; WHO='/tmp/g/out2'
else:
    P=[(t,real.at(t)[0]) for t in eval(os.environ.get('OLD') or dict(idle='[5.8,8.06,6.66,6.66,8.06,5.8]',rise='[1.42,2.2,2.8,3.6,4.6,6.]',turn='[7.0,7.0,7.9,8.06,6.66,6.66]',ram='[7.72,8.72,9.62,9.97,10.27,10.92]')[SC_])]
    if SC_=='turn':
        h=joint(real.at(7.)[0],'Head')*30; w=[41-122*(1-math.exp(-2.1*max(t-15,0))) for t in s['t']]
        def rot(D,g): R=np.eye(4); c,q=math.cos(math.radians(g)),math.sin(math.radians(g)); R[:2,:2]=[[c,-q],[q,c]]; o=V(h[0]-450,h[1],0); R[:3,3]=o-R[:3,:3]@o; return {n:R@m for n,m in D.items()}
        P=[(t,rot(D,g)) for (t,D),g in zip(P,w)]
WHO='/tmp/g/out2' if AGE=='new' else '/tmp/g/out'
import pose,json,bpy
sys.argv=['x','lotan','pre']
os.chdir('/tmp/g/o2' if AGE=='new' else '/tmp/g'); import film,dread
J=json.load(open(f'{WHO}/lotan/bones.json')); SP=[b['n'] for b in J['bones'] if b['n'][0]=='S' and b['n'][1].isdigit()]; HH={b['n']:np.array(b['h'],float) for b in J['bones']}
def spine(D): return np.array([(D[n]@np.r_[HH[n],1])[:3]/30 for n in SP])
film.mv=real
class Live(film.Live):
    def __init__(s): s.k=None; s.o=pose.show('lotan',None,1/30); s.z=[np.load(f'{WHO}/lotan/{o.name.split(".")[0]}.npz') for o in s.o]; s.z=[{k:z[k] for k in z.files} for z in s.z]
st=real.stage(K); cam=s['cam']
if SC_=='swim': E=(0,0,0)
sea=film.Sea(st['pal'],cam[0],cam[1],st['h']); L=Live(); film.SPR=(.62,.68,.76); sp=film.Spray(); im=[]
for i,(t,D) in enumerate(P):
    bpy.data.orphans_purge(do_recursive=True); L.set(D); q=spine(D); S=[]; dr=[]
    for a,b in zip(q[:-1],q[1:]):
        if (a[2]<0)!=(b[2]<0): f=a[2]/(a[2]-b[2]); S.append((*(a+(b-a)*f)[:2],3.8,3.4,9)); 
    fast=SC_ in('ram','rise') and S
    rg=[(x,y,3.5,.8) for x,y,*_ in S[:3]]; sea.set(t,rg); c=dict(st['c']); c['surf']=S[:6]; c['mist']=.4; c['fog']=(100,330,11,1.5); c['t']=t; c['rs']=1000+i; c['exp']=1.35
    if fast and ((SC_=='rise' and i<3) or (SC_=='ram' and i>=3)):
        x,y=S[0][:2]; dd=film.Drops([(0,.5,5000,lambda q,x=x,y=y:(x,y),4.,13.,4.,.08)]); A,z,v=dd.at(.9); sp.set(A,z,v)
    elif sp.o: bpy.data.meshes.remove(sp.o.data); sp.o=None
    st['ship'](10.)
    for cm in [q for q in bpy.data.objects if q.type=='CAMERA']: bpy.data.objects.remove(cm)
    bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=st['amb']; bpy.context.view_layer.material_override=None
    p=f'/tmp/g/fl_{AGE}_{SC_}_{i}.png'; dread.cine(p,cam[0],cam[1],cam[2],(int(1920*K),int(1080*K)),c,8); im.append(Image.open(p).convert('RGB'))
w,h=im[0].size; sh=Image.new('RGB',(w*3,h*-(-len(im)//3))); [sh.paste(a,(i%3*w,i//3*h)) for i,a in enumerate(im)]; sh.save(f'/tmp/g/fl_{AGE}_{SC_}.jpg',quality=90)
