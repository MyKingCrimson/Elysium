"""The baked sea props on the Halfway Rock itself, with the island's own scene and mist (underground-sea/src/models/halfway.py).
python3 p3.py landing|room SCALE. Writes the positions in placement.json's form."""
import sys,os; WH=sys.argv[1]; K_=float(sys.argv[2]) if len(sys.argv)>2 else 1.
sys.path[:0]=['/tmp/k','/home/user/Elysium/roblox/models/items']; from halfway import *; import halfway as HW
from mathutils import Matrix,Euler
B='/tmp/mg/bq'; ADD=[]; CACHE={}; SC=Matrix.Scale(.1,4)
ORDER=['b%d'%i for i in range(1,6)]
def pbr(n):
    d=next(f'{B}/{b}/{n}' for b in ORDER if os.path.exists(f'{B}/{b}/{n}.fbx')); m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; b=t.nodes['Principled BSDF']; b.inputs['Specular IOR Level'].default_value=.3
    def img(s): q=t.nodes.new('ShaderNodeTexImage'); q.image=bpy.data.images.load(d+s+'.png'); q.image.colorspace_settings.name='sRGB' if s=='_Color' else 'Non-Color'; return q.outputs[0]
    t.links.new(img('_Color'),b.inputs['Base Color']); t.links.new(img('_Roughness'),b.inputs['Roughness']); t.links.new(img('_Metalness'),b.inputs['Metallic']); q=t.nodes.new('ShaderNodeNormalMap'); t.links.new(img('_Normal'),q.inputs[1]); t.links.new(q.outputs[0],b.inputs['Normal']); return d,m
def emit(name,c,e):
    m=bpy.data.materials.get(name) or bpy.data.materials.new(name); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(*[x*.3 for x in c],1); b.inputs['Emission Color'].default_value=(*c,1); b.inputs['Emission Strength'].default_value=e; return m
def load(n):
    if n in CACHE: return CACHE[n]
    d,m=pbr(n); old=set(bpy.data.objects); bpy.ops.import_scene.fbx(filepath=d+'.fbx'); bpy.context.view_layer.update(); out=[]
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type=='MESH': me=o.data.copy(); me.transform(o.matrix_world); out.append((o.name,me))
    for o in [o for o in bpy.data.objects if o not in old]: bpy.data.objects.remove(o)
    CACHE[n]=(out,m); return CACHE[n]
def prop(n,x,y,z=None,yaw=0.,s=1.,lit=True):
    z=float(Hh(x,y)) if z is None else z; parts,m=load(n); M=SC@Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(s,4); ADD.append(dict(piece=n,pos=[round(float(v),2) for v in(x,y,z)],yaw=round(yaw,1),scale=s,tilt=0.,lean=0.,lit=lit))
    for k,me in parts:
        me=me.copy(); me.materials.clear(); hot=n in('ShoreFire','IronStove')
        me.materials.append(emit('p_ember',(.75,.10,.012),1.6) if hot and '_Glow' in k else emit('p_flame',(1.,.50,.13),2.6 if WH=='room' else 5.) if '_Glow' in k and lit else emit('p_pane',(.42,.115,.018),.9) if '_Pane' in k and lit else emit('p_dark',(.03,.018,.01),.04) if '_Pane' in k or '_Glow' in k else m)
        if '_Glow' in k and not lit: continue
        o=bpy.data.objects.new(k,me); o.matrix_world=M; bpy.context.collection.objects.link(o)
def person(x,y,z,yaw,cloth=(.045,.05,.06),lean=0,arm=20,s=1.):
    M=SC@Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Rotation(math.radians(lean),4,'X')@Matrix.Scale(s,4); g=Geo('Figure'); q=[((-.5,0,1),(.9,.9,2),'dark'),((.5,0,1),(.9,.9,2),'dark'),((0,0,3),(2,1,2),'cl'),((0,0,4.55),(1.1,1.1,1.1),'sk'),((0,.05,5.0),(1.25,1.25,.5),'dark'),((0,.5,4.5),(1.2,.4,.9),'dark')]; a=math.radians(-arm); R=np.array([[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]])
    import geo; geo.PLAIN['cl']=cloth; geo.PLAIN['sk']=(.30,.17,.10)
    for c,sz,k in q: g.box(c,sz,k)
    for sx in(-1,1): g.box(V(sx*1.48,0,3.8)+R@V(0,0,-.75),(.85,.85,1.6),'cl',R); g.box(V(sx*1.48,0,3.8)+R@V(0,0,-1.7),(.75,.75,.5),'sk',R)
    o=bpy.data.objects.new('Figure',g.obj()); o.matrix_world=M; bpy.context.collection.objects.link(o)
def fire(x,y,z,w,h,seed=1):
    """low and uneven: many short tongues round a bed of embers, two layers only"""
    r=np.random.default_rng(seed); q=[]
    for i in range(11):
        a=r.uniform(0,6.28); d=w*r.uniform(.05,.72)**.8; q.append((d*math.cos(a),d*math.sin(a),h*r.uniform(.35,.8)*(1-.45*d/w),r.uniform(.13,.24)*w*1.6))
    q[0]=(.05*w,-.1*w,h,.30*w)
    for k,(col,e,sc_) in enumerate((((.85,.10,.008),2.4,1.),((1.,.36,.05),4.6,.6))):
        g=bmesh_new=__import__('bmesh').new()
        for (dx,dy,hh,rr) in q:
            n=6; rg_=[]; bend=(r.uniform(-.3,.3)*rr,r.uniform(-.3,.3)*rr)
            for t,wd in((0,.75),(.22,1.),(.5,.72),(.78,.32)): rg_.append([g.verts.new((dx+bend[0]*t*2+rr*wd*sc_*math.cos(i*2*math.pi/n),dy+bend[1]*t*2+rr*wd*sc_*math.sin(i*2*math.pi/n)-(0 if k==0 else .0),hh*t*sc_)) for i in range(n)])
            tip=g.verts.new((dx+bend[0]*2.6,dy+bend[1]*2.6,hh*sc_))
            for a,b in zip(rg_,rg_[1:]): [g.faces.new((a[i],a[(i+1)%n],b[(i+1)%n],b[i])) for i in range(n)]
            [g.faces.new((rg_[-1][i],rg_[-1][(i+1)%n],tip)) for i in range(n)]
        me=bpy.data.meshes.new('Fire'); g.to_mesh(me); m=emit('p_fire%d'%k,col,e)
        if k==0:   # the outer flame is thin: you look through it into the bright heart
            nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Alpha'].default_value=.5
        me.materials.append(m); o=bpy.data.objects.new('Fire',me); o.matrix_world=SC@Matrix.Translation((x,y,z)); bpy.context.collection.objects.link(o)
    sp=Geo('Sparks')
    for i in range(16): t=r.uniform(.2,1.)**.8; sp.box((r.normal(0,.35+.8*t)*w,r.normal(0,.3+.8*t)*w,h*.6+t*4.2),(.035,.035,.09),'dark')
    ms=sp.obj(); ms.materials.clear(); ms.materials.append(emit('p_spark',(1.,.30,.05),3.)); o=bpy.data.objects.new('Sparks',ms); o.matrix_world=SC@Matrix.Translation((x,y,z)); bpy.context.collection.objects.link(o)
OUT=[(-194.72,-46.12),(-172.,-50.),(-146.,-50.),(-137.66,-43.35),(-189.64,-62.25),(-166.27,-87.45),(-140.,-42.),(-150.,-34.)]  # stand-ins these props replace, and the stone in the way
def lamps(skip=lambda q:False):
    for p in PL:
        q=V(*p['pos'])*.1
        if p['piece']=='ShipLantern' and not skip(p['pos']): lamp(q+V(0,0,-.16),24. if abs(p['pos'][0]-12.6)<.1 else 7.5,(1.,.56,.24),.06)
def build(v):
    light(.21,'#4a5a62','#12181c',((36,-140,1.25,(.70,.84,.92)),(22,35,1.9,(.56,.76,.88))))
    lay=HW.layout
    def layout2():
        lay(); PL[:]=[p for p in PL if not any(abs(p['pos'][0]-x)<.1 and abs(p['pos'][1]-y)<.1 for x,y in OUT)]
    HW.layout=layout2; build_scene(); a=math.radians(8); hw=lambda x,y,z:V(-98,4,30.2)+V(x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a),z)
    top=(V(10,5,46)+P_.axis(183))*.1; lamp(top,2600,(1.,.60,.28),.25)
    if v=='landing':
        E0=V(-200,-46); d=V(.945,.327); r=V(.327,-.945); at=lambda a,b:E0+d*a+r*b; face=-70.9
        E=V(*(at(-1,2.5)),16.4)*.1; T_=V(*at(40,2.5),12.2)*.1; ln=25; water('#030608 #07101a #0c1a24 #132632 #7f979c',E,T_,.20,crest=1.6); lamps()
        f=at(27,1.2); fz=float(Hh(*f)); prop('ShoreFire',*f,yaw=20); fire(f[0],f[1],fz+2.35,.98,2.5,4); lamp(V(f[0]-.8,f[1]-.5,fz+4.6)*.1,20,(1.,.36,.09),.07); lamp(V(f[0],f[1],fz+1.4)*.1,3,(1.,.30,.07),.05)
        c=at(23.5,6.6); cz=float(Hh(*c)); prop('SeaCrate',*c,yaw=face+16); prop('ShipLantern',c[0],c[1],cz+2.42,yaw=face+4,s=1.15); lamp(V(c[0]-1.9,c[1]-.4,cz+4.)*.1,5.,(1.,.50,.18),.06); lamp(V(c[0]+.6,c[1]+1.8,cz+4.)*.1,3.,(1.,.50,.18),.06)
        prop('SeaBarrel',*at(26.6,8.8),yaw=30); prop('SeaSack',*at(23.8,3.9),yaw=face-30); prop('SeaBarrel',*at(25.,-15.4),yaw=100); prop('SeaCrate',*at(28.5,-17.4),yaw=face-20)
        prop('HullBench',*at(24.,-6.6),yaw=face+24); prop('BellFrame',*at(39,3.4),yaw=face-6); prop('OverdueBoard',*at(38,-5.6),yaw=face+12); prop('FishRack',*at(32.5,-14.5),yaw=face+30); prop('NetFrame',*at(46,-16),yaw=face+18)
        s=at(37.5,13.2); sz=float(Hh(*s))+.1; sy=face-24; prop('WreckStall',*s,sz,yaw=sy); w=math.radians(sy); L=lambda x,y,z:(s[0]+x*math.cos(w)-y*math.sin(w),s[1]+x*math.sin(w)+y*math.cos(w),sz+z)
        prop('BrassScales',*L(-1.6,-1.6,3.08),yaw=sy); prop('OilFlask',*L(.6,-1.7,3.08),yaw=sy+20,lit=False); prop('OilFlask',*L(1.5,-1.4,3.08),yaw=sy-15,lit=False); prop('SeaSack',*L(3.6,-1.4,3.08),yaw=sy,s=.7); prop('SeaBarrel',*L(-6.2,-1.0,-.1),yaw=0)
        # the one lit post, the island's own, with the new lamp
        q=at(34.5,-10.2); qz=float(Hh(*q)); ADD.append(dict(piece='LampPost',pos=[round(float(q[0]),2),round(float(q[1]),2),round(qz,2)],yaw=-30.,scale=1.,tilt=0.,lean=0.)); o=bpy.data.objects.new('LP',P_.LIB['LampPost']().obj()); ya=-30; o.matrix_world=SC@Matrix.Translation((*q,qz))@Matrix.Rotation(math.radians(ya),4,'Z'); bpy.context.collection.objects.link(o)
        l=(q[0]+2.7*math.cos(math.radians(ya)),q[1]+2.7*math.sin(math.radians(ya)),qz+7.7); prop('HangingLamp',*l,yaw=face,s=1.); lamp(V(l[0]-.7,l[1]-.3,l[2]+.5)*.1,3.4,(1.,.50,.18),.05)
        g=at(30.,-2.6); person(*g,float(Hh(*g)),face+62,lean=3,arm=35); g=L(.4,1.0,0); person(*g,sy,(.07,.045,.03),arm=20); 
        fg=(.35,1,.06)
    else:
        E=hw(1.2,-9.2,7.4)*.1; T_=hw(.4,9,4.6)*.1; ln=21.; lamps(lambda p:True)
        m=bpy.data.materials['glow'].node_tree.nodes['Principled BSDF']; m.inputs['Emission Color'].default_value=(.055,.115,.145,1); m.inputs['Emission Strength'].default_value=.55; m.inputs['Base Color'].default_value=(.02,.04,.05,1)
        fl=1.5; I=lambda n,x,y,z=0,yaw=0,**k: prop(n,*hw(x,y,fl+z),yaw=8+yaw,**k); lp=lambda x,y,z,w,c,r=.05: lamp(hw(x,y,fl+z)*.1,w,c,r)
        I('IronStove',-9.6,7.6,yaw=10); lp(-9.4,5.2,1.3,9,(1.,.30,.06)); I('Lectern',-5.2,3.4,yaw=20); lp(-4.4,3.2,5.2,1.1,(1.,.55,.2),.02)
        I('ChartTable',1.4,4.4,yaw=2); I('HullBench',1.6,.6,yaw=-3); I('KeeperCot',10.6,7.0,yaw=-3); I('SeaCrate',12.2,.6,yaw=-14); I('ShipLantern',12.2,.6,2.42,yaw=8,lit=False); I('SeaBarrel',-12.6,2.8); I('SeaSack',-11.6,-.4,yaw=-20); I('SeaCrate',-14.6,-1.0,yaw=12); I('OilFlask',3.7,5.0,2.9,yaw=-10,lit=False)
        I('HangingLamp',-.4,3.6,7.0,yaw=0,s=1.1); lp(-.4,2.9,7.2,12,(1.,.48,.16),.05); g=Geo('Cord'); g.sweep([V(-.4,3.6,fl+9.2),V(-.4,3.6,fl+16)],.06,'rope',5); o=bpy.data.objects.new('Cord',g.obj()); o.matrix_world=SC@Matrix.Translation((-98,4,30.2))@Matrix.Rotation(a,4,'Z'); bpy.context.collection.objects.link(o)
        g=hw(-.8,8.0,fl); person(*g,8+10,arm=52,lean=8); lp(1,-7,9,5,(.55,.72,.85),.4); fg=(.35,1,.06)
        # the keeper's one own thing: a small boat somebody carved, on the window sill
        g=Geo('Frame'); g.box((1,10.35,7.5),(.28,.3,5),'wood'); g.box((1,10.35,7.7),(4,.3,.28),'wood'); g.box((1,10.1,4.75),(5.4,1.3,.35),'wood'); g.box((1,10.3,10.2),(5,.5,.5),'wood'); [g.box((1+e*2.2,10.3,7.5),(.5,.5,5.4),'wood') for e in(-1,1)]; o=bpy.data.objects.new('Frame',g.obj()); o.matrix_world=SC@Matrix.Translation((-98,4,30.2))@Matrix.Rotation(a,4,'Z'); bpy.context.collection.objects.link(o)
        o=bpy.data.objects.new('Toy',P_.LIB['RowBoat']().obj()); o.matrix_world=SC@Matrix.Translation(tuple(hw(2.1,9.95,5.0)))@Matrix.Rotation(math.radians(8),4,'Z')@Matrix.Scale(.12,4); bpy.context.collection.objects.link(o)
    a_=math.radians(150); d_=unit(V(math.cos(a_),math.sin(a_)*.65-.0,.055)); BEAM[:]=[(top,d_,.55),(top,-d_*V(1,1,-.4),.34)] if v=='landing' else []
    json.dump(dict(place='HalfwayRock',view=v,remove=[list(o) for o in OUT],pieces=ADD),open(f'/tmp/mg/placement-{v}.json','w'),indent=0)
    c=air('#22333c','#05080c','#557a86',glowdir=fg,fog=(38,150,7,.55),exp=1.55,seed=14,th=.45,bloom=1.0,hang=[(.72,.55,.50,31),(.06,.34,.30,33)],hk=.35,cave=sky2)
    return E,T_,ln,c,(1600,900)
run('p3',build,['x',WH,str(K_)])
