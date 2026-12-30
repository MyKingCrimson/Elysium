import sys; sys.path.insert(0,'/tmp/mg'); from lib import *; from painted import facet,block
Q=len(sys.argv)>1; R=np.random.default_rng(5); W,WD=M.WOOD,M.WOOD_DARK
ST=('Paint#8d8580~r0.95~e0.4~t1','Paint#7b7576~r0.95~e0.4~t1','Paint#9a8c7e~r0.95~e0.4~t1','Paint#6f6b72~r0.95~e0.4~t1')
# back wall of big stones, a window with blue dusk, floor of setts
ps=[]
for r in range(9):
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
show([block(WD,(2,3.2,17.4),(22,.8,.8),chip=.15,seed=4)])
show(M.furnace(),(-5.4,2.6,0),22,name='furnace'); show(M.anvil(),(5.3,-2.6,0),66,scale=1.22,name='anvil')
# fire: crossed tongues
c,s_=math.cos(math.radians(22)),math.sin(math.radians(22)); F=lambda x,y,z:(-5.4+x*c-y*s_,2.6+x*s_+y*c,z)
def tongue(x,y,h,w,col,pw):
    for turn in(0,90):
        pts=[(-w,0),(-w*1.05,h*.22),(-w*.45,h*.55),(w*.12,h),(w*.38,h*.6),(w*1.0,h*.28),(w,0)]; bm=__import__('bmesh').new(); a=math.radians(turn+22); v=[bm.verts.new((px*math.cos(a),px*math.sin(a),pz)) for px,pz in pts]; bm.faces.new(v)
        o=S.solid(forge._object('T',bm,'Glow#'+col)); show(o,F(x,y,1.05),power=pw)
for i,(x,y,h,w) in enumerate([(-1.05,-1.3,1.5,.3),(-.5,-1.0,2.5,.4),(.15,-1.15,3.0,.46),(.75,-1.05,2.2,.36),(1.2,-1.4,1.35,.28),(-.2,-1.7,1.5,.3)]): tongue(x,y,h,w,'FF6A18',2.2); tongue(x+.03,y-.1,h*.66,w*.62,'FFB84A',4.0); tongue(x+.03,y-.18,h*.36,w*.4,'FFF0B8',6.0)
light(F(0,-2.0,2.4),'#ff7a28',1500,.6); light(F(0,-5.6,3.2),'#ff8636',2600,1.0); light(F(0,-5.1,1.6),'#ffb050',260,.3); light(F(0,.2,13.4),'#ff6a24',160,.6)
halo(F(0,-3,2.4),'#ff7a24',7.5,.22); halo(F(0,-5.1,.8),'#ffa53a',2.4,.22)
# hot blade on the anvil, the smith and a helper
a=math.radians(66); A=lambda x,y,z:(5.3+1.22*(x*math.cos(a)-y*math.sin(a)),-2.6+1.22*(x*math.sin(a)+y*math.cos(a)),1.22*z)
show([block('Glow#FFB23E',(0,0,0),(.24,1.5,.08),taper=(.75,.98),chip=.03)],A(0,.1,3.9),66,power=6); show([block('Glow#FF5A1C',(0,0,0),(.2,.6,.07),chip=.03)],A(0,2.1,3.88),66,power=2.2); show([block('Paint#3a3c44~r0.5~e0.5',(0,0,0),(.12,1.0,.07),chip=.02)],A(0,3.6,3.88),66)
light(A(0,0,4.7),'#ffa23c',520,.2); halo(A(0,0,4),'#ff9c38',2.8,.30)
person((10.2,-1.6,0),-62,'#8a5a44',arm=138,arm2=50,tool='hammer',scale=1.08,hand=-1); light((8.4,-6.5,6.5),'#ffb070',260,.5)
# rack of tools, trough, ingots
show([block(WD,(2.4,7.9,8.2),(3.0,.2,.22),chip=.05)]+[block(M.BAND,(x,7.75,7.0),(.08,.08,1.1),chip=.02) for x in(.4,1.4,3.4)]+[block(M.BRIGHT,(x,7.75,5.8),(q,.16,.3),chip=.05) for x,q in((.4,.5),(1.4,.34),(3.4,.42))])
show([block(WD,(13.2,1.2,.9),(1.4,2.4,.9),taper=(1.08,1.05),chip=.1,seed=5),block('Paint#1d2c3c~r0.05~e0',(13.2,1.2,1.74),(1.2,2.2,.06),chip=.0),block(M.BAND,(13.2,0,1),(1.5,.14,.95),taper=(1.08,1),chip=.03),block(M.BAND,(13.2,2.4,1),(1.5,.14,.95),taper=(1.08,1),chip=.03)])
show([block('PaintTint~r0.4~e0.95~d0.4',(x,y,z),(.72,.3,.2),(0,0,t),(.85,.75),.03) for x,y,z,t in((-.6,-4.6,.22,20),(-.4,-5.4,.22,14),(-.5,-5.0,.62,24))],(0,0,0),0,'#ffbe3c')
show([facet(M.COAL,(-13+R.uniform(-1.6,1.6),4.5+R.uniform(-1,1),.3+R.uniform(0,1.1)),(.7,.6,.5),500+i,9) for i in range(16)])
l=bpy.data.lights.new('a','AREA'); l.color=lin('#6f8fe6'); l.energy=1500; l.size=7; o=bpy.data.objects.new('a',l); o.location=(12,5,12); o.rotation_euler=(math.radians(-58),0,math.radians(-18)); sc.collection.objects.link(o); o.visible_camera=False
light((2,-14,13),'#6a80c8',900,3)
shell(60); camera((3.4,-24,5.6),(0.2,2,6.4),30); world('#3a4470',.22)
render('/tmp/mg/s3',*( (960,540,20) if Q else (1600,900,24)))
