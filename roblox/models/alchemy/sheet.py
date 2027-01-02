"""python3 sheet.py [name ...] : per plant a picture with today's model beside the new one, and a small one with a player in the area's new grass"""
import sys,pickle,json,math,os,numpy as np
import look as K,bpy
from look import *
O=pickle.load(open('out.pkl','rb'));FL=json.load(open('/tmp/al/old/roblox/assets/flowers/flowers.json'))
def obj(f):
    R={};V=[];F=[];n=None;b=0
    for l in open(f):
        w=l.split()
        if not w:continue
        if w[0]=='o':
            if n:R[n]=(np.array(V,float),np.array(F)-b-1);b+=len(V)
            n=w[1];V=[];F=[]
        elif w[0]=='v':V.append(w[1:4])
        elif w[0]=='f':q=[int(x.split('/')[0]) for x in w[1:]];F+=[[q[0],q[i],q[i+1]] for i in range(1,len(q)-1)]
    R[n]=(np.array(V,float),np.array(F)-b-1);return R
OLD=obj('/tmp/al/old/roblox/assets/flowers/flowers_all.obj')
def old(n,p,a=0):
    for k in('Stem','Bloom','Heart'):
        V,F=OLD[f'{n}_{k}'];q=FL[n][k];g=D[n][k];c=FX.get((n,k),g['color']) if k=='Heart' else g['color'];put(mesh('o',dict(V=V*np.array(q['size'])+q['offset'],F=F),mat('col',hexl(c),0 if D[n]['rare'] or g['glow']<.2 else .95),False),p,1,a)
GR={}
def grass(tint,c={}):
    if not GR:
        before=set(bpy.data.objects);bpy.ops.import_scene.fbx(filepath='/mnt/project-files/grass-carpet/repair-2jan/look/grass_look.fbx')
        for o in set(bpy.data.objects)-before:GR[o.name[3:]]=o.data;bpy.data.objects.remove(o)
        for m in GR.values():m.use_fake_user=True
    m=bpy.data.materials.new('gr');m.use_nodes=True;n=m.node_tree;n.nodes.clear();N=n.nodes.new;L=n.links.new;i=N('ShaderNodeVertexColor');i.layer_name='Col';x=N('ShaderNodeMix');x.data_type='RGBA';x.blend_type='MULTIPLY';x.inputs[0].default_value=1;L(i.outputs[0],x.inputs[6]);x.inputs[7].default_value=(*[min(1.9*q,3) for q in tint],1);d=N('ShaderNodeBsdfDiffuse');L(x.outputs[2],d.inputs[0]);o=N('ShaderNodeOutputMaterial');L(d.outputs[0],o.inputs[0]);return m
def blade(k,mt,p,s,h,a):
    me=GR[k];me.materials.clear();me.materials.append(mt);o=bpy.data.objects.new('g',me);bpy.context.scene.collection.objects.link(o);o.location=(p[0],-p[2],0);o.rotation_mode='QUATERNION'
    from mathutils import Quaternion as Q;o.rotation_quaternion=Q((0,0,1),a)@Q((1,0,0),math.pi/2);o.scale=(s,s*h,s)
#            ground (linear)      grass tint         grass half height, share of ground covered
AREA=dict(meadow=((.10,.12,.045),(.62,.66,.30),1.9,1),coast=((.13,.14,.08),(.50,.62,.38),1.2,.9),bank=((.07,.10,.045),(.36,.58,.24),1.6,1),causse=((.20,.17,.085),(.80,.72,.36),1.2,.8),forest=((.055,.055,.028),(.26,.44,.18),1.9,.8),heath=((.11,.11,.06),(.52,.52,.32),1.0,.9),dune=((.48,.40,.25),(.86,.78,.48),1.0,.22),upland=((.17,.17,.12),(.60,.64,.40),1.0,.7),ash=((.11,.10,.095),(.40,.37,.34),1.3,.35),marsh=((.045,.055,.035),(.28,.40,.24),1.9,.85),lush=((.055,.10,.03),(.34,.62,.20),1.6,1))
AT=dict(WaysideMarigold='meadow',Rainbell='meadow',Stormthrift='coast',WineIris='bank',VintnersThistle='causse',AranyisLantern='forest',Bonebell='heath',Saltstar='dune',Frostcap='upland',Duskrose='causse',Feymoss='forest',Ashbloom='ash',SerpentsSap='marsh',FellLantern='marsh',BloomdustLily='lush',LedgerLily='heath',UnstillRose='lush',SaltlightAnemone='coast',Moonwrit='forest',AgnisWick='upland',PactBloom='ash',HorsemansStep='meadow')
def field(a,clear,seed,x0,x1,z0,z1,step=.95):
    g,t,h,sh=AREA[a];mt=grass(t);r=np.random.default_rng(seed)
    for x in np.arange(x0,x1,step):
        for z in np.arange(z0,z1,step):
            if r.random()>sh:continue
            px,pz=x+r.uniform(-.45,.45),z+r.uniform(-.45,.45)
            if any((px-c[0])**2+(pz-c[1])**2<c[2]**2 for c in clear):continue
            s=r.uniform(.6,.85);blade(r.choice(['Clump1','Clump2','Clump3']),mt,(px,0,pz),s,h/1.45/s*r.uniform(.75,1.15)*.9,r.uniform(0,6.3))
def figure(p,a=0):
    for c,s,q in(((-.5,1,0),(.96,2,.96),'#3a2c26'),((.5,1,0),(.96,2,.96),'#3a2c26'),((0,3,0),(2,2,1),'#5a2a2c'),((-1.5,3,0),(.96,2,.96),'#2c2c2e'),((1.5,3,0),(.96,2,.96),'#2c2c2e'),((0,4.6,0),(1.1,1.15,1.1),'#b08463'),((0,5.08,-.06),(1.22,.45,1.2),'#33241b')):
        V=np.array([[i,j,k] for i in(-.5,.5) for j in(-.5,.5) for k in(-.5,.5)])*s+c;F=np.array([[0,1,3],[0,3,2],[4,6,7],[4,7,5],[0,4,5],[0,5,1],[2,3,7],[2,7,6],[0,2,6],[0,6,4],[1,5,7],[1,7,3]]);put(mesh('f',dict(V=V,F=F),mat('col',hexl(q)),False),p,1,a)
def begin(w,h,spl):s=start(w,h,spl,(.60,.68,.72),.85);s.cycles.use_denoising=True;s.cycles.denoiser='OPENIMAGEDENOISE';return s
if __name__=='__main__':
    os.makedirs('p',exist_ok=True)
    for n in sys.argv[1:] or AT:
        a=AT[n];begin(1000,640,40);ground(AREA[a][0]);field(a,[(-1.55,.3,1.75),(1.55,.3,1.9),(0,1.2,2.2)],7,-6,6,-6,-1.2);old(n,(-1.55,0,0));plant(O,n,'near',(1.5,0,0),1,2.6 if n=='HorsemansStep' else 0,{})
        d=15;cam((0,4.9,d),(0,1.50,0),2*math.atan(1.90/d));shot(f'p/{n}-a.png')
        begin(460,640,32);ground(AREA[a][0]);r=np.random.default_rng(3);Q=[(.9,1.2,1),(2.3,.2,.9),(-.2,2.6,1.05),(2.0,2.5,.95)] if not D[n]['rare'] else [(1.4,1.5,1.05)]
        if n=='HorsemansStep':Q=[(-.1+.7*(i%2)+i*.75,4.3-i*1.9,.95) for i in range(6)]
        field(a,[(x,z,1.7 if n=='Feymoss' else 1.75 if n=='HorsemansStep' else 1.05) for x,z,_ in Q]+[(-1.9,-.9,1.1)],5,-7,8,-16,7.5);figure((-1.9,0,-.9),.25)
        for x,z,s in Q:plant(O,n,'near',(x,0,z),s,2.75 if n=='HorsemansStep' else r.uniform(-.5,.5),{})
        cam((1.6,10.5,13.5),(.9,1.1,-.6),math.radians(27)) if n=='HorsemansStep' else cam((1.,6.2,15),(.2,2.0,0),math.radians(27));shot(f'p/{n}-b.png')
