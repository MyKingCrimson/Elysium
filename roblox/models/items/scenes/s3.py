import sys; sys.path.insert(0,'/tmp/mg'); from lib import *; from painted import facet,block
Q=len(sys.argv)>1; R=np.random.default_rng(5); W,WD=M.WOOD,M.WOOD_DARK
ST=('Paint#8d8580~r0.95~e0.4~t1','Paint#7b7576~r0.95~e0.4~t1','Paint#9a8c7e~r0.95~e0.4~t1','Paint#6f6b72~r0.95~e0.4~t1')
# back wall of big stones, a window with blue dusk, floor of setts
ps=[]
for r in range(10):
    x=-22+(r%2)*1.6
    while x<24:
        w=R.uniform(1.4,2.4); cx,cz=x+w,1.0+2.0*r
        if not(cx+w>7.9 and cx-w<14.5 and 7<cz<14): ps.append(block(ST[R.integers(4)],(cx,9+R.uniform(-.12,.12),cz),(w-.05,.8,.95),chip=.14,seed=int(R.integers(1,9999))))
        x+=2*w
ps.append(block('Paint#2a2624~e0',(0,9.6,9),(24,.3,10)))
show(ps)
show([block(W,(11.2,8.6,6.6),(3.7,1.0,.32),chip=.08,seed=2),block(W,(11.2,8.6,14.3),(3.7,.9,.36),chip=.08,seed=3),block(WD,(7.8,8.6,10.4),(.32,.8,3.9),chip=.06),block(WD,(14.6,8.6,10.4),(.32,.8,3.9),chip=.06),block(WD,(11.2,8.6,10.4),(.18,.3,3.7),chip=.03),block(WD,(11.2,8.6,10.6),(3.2,.3,.18),chip=.03)])
bpy.ops.mesh.primitive_plane_add(size=1,location=(11.2,9.0,10.4),rotation=(math.radians(90),0,0)); g=bpy.context.object; g.scale=(7,8,1); g.data.materials.append(glowmat('#5673b8',.55))
fs=[]
for j in range(13):
    x=-20+(j%2)*1.1
    while x<22:
        w=R.uniform(.9,1.5); d=1.05+.0*j; fs.append(block(('Paint#77706e~r0.75~e0.35~t1','Paint#6a6468~r0.75~e0.35~t1','Paint#847a70~r0.75~e0.35~t1')[R.integers(3)],(x+w,-15+2.1*j,-.28+R.uniform(-.05,.05)),(w-.05,d-.05,.3),chip=.12,seed=int(R.integers(1,9999)))); x+=2*w
show(fs); show([block('Paint#2c2624~r1~e0~t1',(0,0,-.35),(30,20,.2))])
for x in(-12.8,17.5): show([block(W,(x,7.6,9),(.8,.8,9),chip=.12,seed=8)])
show([block(WD,(2,y,16.0),(24,.55,.6),chip=.12,seed=4+y) for y in(-1,8)]+[block((W,WD)[i%2],(-20+2.05*i,3,16.9),(1.0,14,.16),chip=.06,seed=i+60) for i in range(22) if not -9.6<-20+2.05*i<-3.4 or False]+[block((W,WD)[i%2],(-20+2.05*i,y,16.9),(1.0,l,.16),chip=.06,seed=i+90) for i in range(22) if -9.6<-20+2.05*i<-3.4 for y,l in((-6,5.2),(9,2.6))])
FS=1.5; show(M.furnace(),(-6.4,3.6,0),16,scale=FS,name='furnace',power=2.0); show(M.anvil(),(5.5,-4.6,0),252,scale=.76,name='anvil')
show([block(M.STONES[i%4],(-6.4+.1*i,4.1,18.9+1.7*i),(1.65,1.65,.95),(0,0,5*i),(.92,.92),.1,i+5) for i in range(3)])
show(M.crucible(),(-1.6,-4.6,0),-14,name='crucible',power=3.4)
# fire: crossed tongues
c,s_=math.cos(math.radians(16)),math.sin(math.radians(16)); F=lambda x,y,z:(-6.4+FS*(x*c-y*s_),3.6+FS*(x*s_+y*c),FS*z)
# one body of fire: uneven peaks, dark red outside, white-orange inside
import bmesh
def fire(k,h,col,pw,y,turn):
    pts=[(-1.5,0),(-1.42,.5),(-1.15,1.0),(-1.0,.62),(-.72,1.35),(-.5,2.0),(-.36,1.4),(-.05,2.5),(.16,3.25),(.34,2.3),(.5,1.55),(.78,2.05),(.92,1.2),(1.18,.66),(1.3,1.05),(1.46,.4),(1.5,0)]
    bm=bmesh.new(); a=math.radians(turn+16); v=[]
    for px,pz in pts: v.append(bm.verts.new((px*k*math.cos(a),px*k*math.sin(a),pz*h)))
    f=bm.faces.new(v); bmesh.ops.triangulate(bm,faces=[f]); show(S.solid(forge._object('T',bm,'Glow#'+col)),F(0,y,.95),power=pw,scale=FS)
for t in(0,90): fire(.98,.9,'C8380C',1.3,-1.0,t); fire(.76,.72,'FF7A1E',2.4,-1.12,t); fire(.5,.52,'FFC468',5.0,-1.24,t); fire(.28,.34,'FFF3CC',9.0,-1.36,t)
light(F(0,-1.9,2.0),'#ff7a28',2600,.6); light(F(0,-4.6,2.6),'#ff7a30',2600,1.0); halo(F(0,-2.2,1.7),'#ff6a1e',7.5,.13); halo(F(0,-2,1.3),'#ffb45a',2.6,.22)
light((.6,-5.6,2.2),'#ffae48',420,.3); halo((.2,-5,1.4),'#ff9a34',2.2,.12)
# hot blade on the anvil, the smith and a helper
a=math.radians(252); K=.76; A=lambda x,y,z:(5.5+K*(x*math.cos(a)-y*math.sin(a)),-4.6+K*(x*math.sin(a)+y*math.cos(a)),K*z)
show([block('Glow#FFB23E',(0,0,0),(.24,1.5,.08),taper=(.75,.98),chip=.03)],A(0,.1,3.9),252,power=5); show([block('Glow#FF5A1C',(0,0,0),(.2,.6,.07),chip=.03)],A(0,2.1,3.88),252,power=2.0); show([block('Paint#3a3c44~r0.5~e0.5',(0,0,0),(.12,1.0,.07),chip=.02)],A(0,3.6,3.88),252)
light((5.6,-5.6,4.2),'#ffc070',900,.12); light((6.6,-4.4,3.9),'#ffcf8a',420,.1); halo((5.5,-4.4,3.6),'#ff9c40',3.4,.22); halo((5.2,-2,7.4),'#e08a48',3.4,.15); halo((4.4,0,10.4),'#b8683a',3.6,.09)
person((9.7,-3.1,0),-60,'#8a5a44',arm=84,arm2=52,tool='hammer',scale=1.08,hand=-1,wrist=90,lean=6)
# tools on the dark wall
show([block(WD,(3.0,7.9,10.6),(4.4,.2,.24),chip=.05)])
for i,(x,kind) in enumerate(((-.8,'h'),(.6,'t'),(2.0,'s'),(3.4,'h2'),(4.8,'t'),(6.4,'s'))):
    if kind[0]=='h': show([block(W,(x,7.7,9.0),(.11,.11,1.5),chip=.02),block(M.BRIGHT,(x,7.6,7.4),(.6 if kind=='h' else .42,.26,.3),chip=.06)])
    if kind=='t': show([block(M.BAND,(x+e*.2,7.7,8.7),(.07,.08,1.8),(0,e*7,0),chip=.01) for e in(-1,1)])
    if kind=='s': show([block(M.BRIGHT,(x,7.7,8.2),(.2,.05,1.7),taper=(1,1),chip=.02),block(M.BAND,(x,7.7,10.0),(.5,.1,.1),chip=.02),block(W,(x,7.7,10.3),(.1,.1,.3),chip=.01)])
light((3,3.2,12),'#7e98e8',380,.8)
show([block(WD,(14.2,1.2,.9),(1.4,2.4,.9),taper=(1.08,1.05),chip=.1,seed=5),block('Paint#1d2c3c~r0.05~e0',(14.2,1.2,1.74),(1.2,2.2,.06),chip=.0),block(M.BAND,(14.2,0,1),(1.5,.14,.95),taper=(1.08,1),chip=.03),block(M.BAND,(14.2,2.4,1),(1.5,.14,.95),taper=(1.08,1),chip=.03)])
show([block('PaintTint~r0.4~e0.95~d0.4',(x,y,z),(.72,.3,.2),(0,0,t),(.85,.75),.03) for x,y,z,t in((-8.6,-5.6,.22,20),(-8.4,-6.4,.22,14),(-8.5,-6.0,.62,24))],(0,0,0),0,'#ffbe3c')
show([facet(M.COAL,(-13+R.uniform(-1.6,1.6),4.5+R.uniform(-1,1),.3+R.uniform(0,1.1)),(.7,.6,.5),500+i,9) for i in range(16)])
l=bpy.data.lights.new('a','AREA'); l.color=lin('#5f8cff'); l.energy=3600; l.size=7; o=bpy.data.objects.new('a',l); o.location=(12,5,12); o.rotation_euler=(math.radians(-58),0,math.radians(-18)); sc.collection.objects.link(o); o.visible_camera=False
light((3,-15,12),'#5a78d0',1100,3); light((1.5,-11,5),'#ff9a50',420,1)
shell(60); camera((2.6,-26,6.2),(0.6,2,7.7),29); world('#3a4470',.22)
render('/tmp/mg/s3',*( (960,540,20) if Q else (1600,900,24)))

from bpy_extras.object_utils import world_to_camera_view as wv_
p=wv_(sc,sc.camera,Vector((5.5,-4.6,3.1))); open('/tmp/mg/xy.txt','w').write(f'{p.x} {1-p.y}')
