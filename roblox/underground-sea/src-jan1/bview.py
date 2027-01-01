"""bview.py [clay] [wW] VIEW... -> /tmp/r2/b_VIEW.png + .npz"""
import sys; A=sys.argv[1:]; sys.argv=['x']; sys.path[:0]=['/tmp/k','/tmp/m','/tmp/o1']
import bpy,math,numpy as np; from mathutils import Vector,Matrix
import bastion as B,geo; from geo import V,Geo,unit
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
CLAY='clay' in A; W=int([a[1:] for a in A if a[0]=='w' and a[1:].isdigit()][0]) if any(a[0]=='w' and a[1:].isdigit() for a in A) else 1500
def put(me,at=(0,0,0),yaw=0,k=1,sh=True): o=bpy.data.objects.new(me.name,me); o.matrix_world=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(k,4); o.visible_shadow=sh; bpy.context.collection.objects.link(o); return o
def lamp(p,e,c=(1,.55,.22),r=1.2): l=bpy.data.lights.new('l','POINT'); l.energy=e; l.color=c; l.shadow_soft_size=r; o=bpy.data.objects.new('l',l); o.location=p; bpy.context.collection.objects.link(o)
def fm_():
    m=bpy.data.materials.new('fell'); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); N=t.nodes.new; o=N('ShaderNodeOutputMaterial'); e=N('ShaderNodeEmission'); e.inputs[0].default_value=(.80,.90,.83,1); e.inputs[1].default_value=.62; x=N('ShaderNodeMixShader'); lw=N('ShaderNodeLayerWeight'); lw.inputs[0].default_value=.5; r=N('ShaderNodeMapRange'); r.inputs[1].default_value=0; r.inputs[2].default_value=.8; r.inputs[3].default_value=.42; r.inputs[4].default_value=0.; t.links.new(lw.outputs['Facing'],r.inputs[0]); t.links.new(r.outputs[0],x.inputs[0]); t.links.new(N('ShaderNodeBsdfTransparent').outputs[0],x.inputs[1]); cr=N('ShaderNodeMix'); cr.data_type='RGBA'; cr.inputs[6].default_value=(.86,.90,.85,1); cr.inputs[7].default_value=(.16,.30,.22,1); pw=N('ShaderNodeMath'); pw.operation='POWER'; pw.inputs[1].default_value=.7; t.links.new(lw.outputs['Facing'],pw.inputs[0]); t.links.new(pw.outputs[0],cr.inputs[0]); t.links.new(cr.outputs[2],e.inputs[0]); t.links.new(e.outputs[0],x.inputs[2]); t.links.new(x.outputs[0],o.inputs[0]); return m
def em(n,c,s,al=1.):
    m=bpy.data.materials.new(n); m.use_nodes=True; t=m.node_tree; t.nodes.clear(); o=t.nodes.new('ShaderNodeOutputMaterial'); e=t.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value=(*c,1); e.inputs[1].default_value=s
    if al<1: x=t.nodes.new('ShaderNodeMixShader'); x.inputs[0].default_value=al; t.links.new(t.nodes.new('ShaderNodeBsdfTransparent').outputs[0],x.inputs[1]); t.links.new(e.outputs[0],x.inputs[2]); e=x
    t.links.new(e.outputs[0],o.inputs[0]); return m
FELL=(.78,.86,.81)
for g in B.parts(): put(g.obj())
fig=B.figure('StandingFigure',3); fm=fig.obj(); BO=[]
def bowlfire(p,s=1.):
    r=np.random.default_rng(4); g=Geo('fire')
    for i in range(44): q=r.uniform(0,6.3); d=r.uniform(0,11)*s; k_=1 if s>.9 else .32; h=r.uniform(4,15)*s*(1.25-d/14/s)*(1 if s>.9 else 1.9)*(1-.6*d/11/s if s<.9 else 1); ph=r.uniform(0,6); g.sweep([(p[0]+math.cos(q)*d+2.6*k_*t*math.sin(3*t+ph),p[1]+math.sin(q)*d+2.6*k_*t*math.cos(3*t+ph),p[2]-3+h*t,(1.5*s*(.5+2*t*(1-t))*(1-t)**.5+.05)) for t in np.linspace(0,1,9)],1.,'glow',7)
    me=g.obj(); me.materials.clear(); FM=bpy.data.materials.get('fell') or fm_(); me.materials.append(FM); put(me,sh=False)
for f,y in B.FIG:
    put(fm,f,y); R=np.array(Matrix.Rotation(math.radians(y),3,'Z')); b=V(*f)+R@fig.bowl; BO.append(b); bowlfire(b); lamp(b+V(0,0,10),95000,FELL,8)
if 'glasshouse' not in A: pass

LQ=[]
IN=any(a in A for a in('lies','shaft','hall','seam'))
if IN:
    for q in(0,1,2,3): a_=q*math.pi/2+.6; b_=V(30*math.cos(a_),22+20*math.sin(a_),88); g=Geo('cres'); g.disc(b_,4.2,-1.5,1.5,'b_green',12,5); g.beam(b_,b_+V(0,0,195),.3,mat='oldiron'); put(g.obj()); bowlfire(b_+V(0,0,3),.33); lamp(b_+V(0,0,-5),32000,FELL,4)
    lamp(V(0,0,240),160000,(.30,.55,.55),14); lamp(V(-46,4,44),26000,(.55,.75,.72),8); lamp(V(0,150,22),45000,(.25,.5,.5),10); lamp(V(-20,-40,60),160000,FELL,6)
    for p_ in((-118,24,20),(112,20,20)): lamp(V(*p_),5000,(1,.55,.22),1.5); LQ.append(p_)
import props
LM=None
def hang(p,top=40):
    global LM
    LM=LM or props.mesh('HangingLamp')[0]; [put(m_,(p[0],p[1],p[2]+1.5),0,1.3) for m_ in LM]; g=Geo('r'); g.beam(V(*p)+V(0,0,3),V(*p)+V(0,0,top),.16,mat='oldiron'); put(g.obj())
def player(x,y,z,yaw=0,k=1.1):
    M=Matrix.Translation((x,y,z))@Matrix.Rotation(math.radians(yaw),4,'Z')@Matrix.Scale(k,4)
    def b(c,s_,col):
        import bmesh; me=bpy.data.meshes.new('pl'); bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1); bmesh.ops.scale(bm,vec=s_,verts=bm.verts); bmesh.ops.bevel(bm,geom=bm.edges[:],offset=.12,segments=3,affect='EDGES'); bmesh.ops.translate(bm,vec=c,verts=bm.verts); bm.to_mesh(me); bm.free(); m=bpy.data.materials.new('pl'); m.use_nodes=True; q=m.node_tree.nodes['Principled BSDF']; q.inputs['Base Color'].default_value=(*col,1); q.inputs['Roughness'].default_value=.85; me.materials.append(m); me.polygons.foreach_set('use_smooth',[True]*len(me.polygons)); o=bpy.data.objects.new('pl',me); o.matrix_world=M; bpy.context.collection.objects.link(o)
    L=(.045,.035,.028); C=(.07,.085,.10); S_=(.42,.27,.18)
    for s in(-1,1): b((s*.5,0,1),(.94,.94,2),L); b((s*1.48,0,3.05),(.9,.95,1.9),C); b((s*1.48,0,2.0),(.8,.8,.35),S_)
    b((0,0,3),(2,1,2),(.10,.06,.035)); b((0,-.62,2.5),(2.25,.3,3.1),C); b((0,-.1,4.0),(2.1,1.3,.5),C); b((0,0,4.6),(1.15,1.15,1.15),S_); b((0,-.1,4.95),(1.28,1.25,.62),(.03,.02,.015)); b((0,-.5,4.6),(1.2,.35,1.1),(.03,.02,.015))
def boat(x,y,yaw,lit=True):
    "a rowing boat, only for the pictures"
    g=Geo('boat'); u=np.linspace(-1,1,15); W_=3.3; Q=[]
    for a in np.linspace(-1,1,9): Q.append([V(13*q,W_*a*(1-abs(q)**2.6)**.7*(1 if abs(q)<1 else 0),3.0*abs(a)**1.8*(1-.2*(1-q*q))+1.1*abs(q)**3-.6) for q in u])
    g.loft(np.array(Q),'woodtar',smooth=True); g.both=True; [g.box((q,0,1.5),(1.2,5.6,.25),'woodworn') for q in(-5,0,5)]; [g.beam((0,s*3,2.6),(-4,s*12,-.2),.3,mat='woodworn') for s in(-1,1)]; g.beam((-11,0,1),(-11,0,8.5),.35,mat='woodtar'); g.disc((-11,0,8.),.75,-1,1,'lamp',8); put(g.obj(),(x,y,.1),yaw); R=np.array(Matrix.Rotation(math.radians(yaw),3,'Z')); lamp(V(x,y,7.)+R@V(-11,0,0),5200,(1,.55,.22),1.); p_=V(x,y,1.2)+R@V(1,0,0); player(*p_,yaw-90)
import numpy.random as nr; r=nr.default_rng(12)
def jelly(p,s,seed):
    q=nr.default_rng(seed); g=Geo('jelly'); a=np.arange(20)/20*2*np.pi; tilt=q.uniform(-.25,.25,2)
    g.loft(np.array([np.stack([R_*np.cos(a)*(1+.05*np.cos(10*a)*(z<.1)),R_*np.sin(a)*(1+.05*np.cos(10*a)*(z<.1)),np.full(20,z)],1) for R_,z in((.02,1.),(.35,.95),(.7,.75),(.93,.42),(1.,.1),(.93,-.05),(.7,.12),(.3,.3))])*s,'glow',True,True)
    for k in range(9): w=q.uniform(0,6.3); l=q.uniform(3.,9.); ph=q.uniform(0,6); g.sweep([(s*(math.cos(w)*.7*(1-.4*t)+.25*math.sin(3*t+ph)*t),s*(math.sin(w)*.7*(1-.4*t)+.25*math.cos(3*t+ph)*t),-s*l*t,s*.035*(1-.8*t)) for t in np.linspace(0,1,9)],1.,'glow',4)
    me=g.obj(); me.materials.clear(); me.materials.append(JM); o=put(me,p,0,1,False); o.rotation_euler=(tilt[0],tilt[1],0)
JM=em('jelly',(.40,.66,.62),1.,.30)
def jm_():
    t=JM.node_tree; N=t.nodes.new; x=[n for n in t.nodes if n.type=='MIX_SHADER'][0]; lw=N('ShaderNodeLayerWeight'); lw.inputs[0].default_value=.35; r=N('ShaderNodeMapRange'); r.inputs[3].default_value=.10; r.inputs[4].default_value=.55; t.links.new(lw.outputs['Facing'],r.inputs[0]); t.links.new(r.outputs[0],x.inputs[0])
jm_()
for i in range(46):
    u=i/45; z=170+1150*u**1.1; c=V(122+ -90*u+60*math.sin(u*5+.5),104+50*u+45*math.cos(u*4.2),z)+V(*r.normal(0,1,3))*V(38,38,18)*(.35+u); jelly(tuple(c),2.6+9*r.random()**2.2,i)
S=bpy.context.scene; S.render.engine='CYCLES'; S.cycles.samples=12 if CLAY else 36; S.cycles.use_denoising=True; S.cycles.max_bounces=3; S.cycles.transparent_max_bounces=32; S.render.resolution_x,S.render.resolution_y=W,round(W*.5625); S.render.film_transparent=True; S.view_settings.view_transform='Filmic'; S.view_settings.exposure=.45
mo=bpy.data.materials.get('b_old'); mo.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.78; mo.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value=.2
pm=bpy.data.materials['pool'].node_tree.nodes['Principled BSDF']; pm.inputs['Roughness'].default_value=.06; pm.inputs['Specular IOR Level'].default_value=.6
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.10,.20,.24,1); w.node_tree.nodes['Background'].inputs[1].default_value=3. if CLAY else .34
me=bpy.data.meshes.new('w'); me.from_pydata([(-600000,-600000,0),(60000,-600000,0),(60000,60000,0),(-600000,60000,0)],[],[[0,1,2,3]]); m=bpy.data.materials.new('wt'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.004,.008,.010,1); b.inputs['Roughness'].default_value=.10; n=m.node_tree.nodes.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=.05; n.inputs['Detail'].default_value=3; tc=m.node_tree.nodes.new('ShaderNodeTexCoord'); bu=m.node_tree.nodes.new('ShaderNodeBump'); bu.inputs['Strength'].default_value=.25; bu.inputs['Distance'].default_value=1.5; m.node_tree.links.new(tc.outputs['Object'],n.inputs[0]); m.node_tree.links.new(n.outputs[0],bu.inputs['Height']); m.node_tree.links.new(bu.outputs[0],b.inputs['Normal']); me.materials.append(m); put(me)
def sun(e,c,d): l=bpy.data.lights.new('s','SUN'); l.specular_factor=.15; l.energy=e; l.color=c; l.angle=.5; o=bpy.data.objects.new('s',l); o.visible_glossy=False; o.rotation_euler=Vector(d).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o)
sun(1.5 if CLAY else 1.25,(.55,.85,.92),(.45,.62,-.62)); sun(.6 if CLAY else .34,(.5,.8,.9),(-.7,.5,-.4))
p=B.pol
VW=dict(over=((-900,-2100,1500),(60,-130,100),26),channel=((p(-127,965)[0],p(-127,965)[1],15),(p(-88,880)[0],p(-88,880)[1],130),17),lies=((-108,-22,16),(10,62,42),12),shaft=((-20,-34,14),(6,22,150),11),hall=((-51.5,-21,113),(4,26,100),12),seam=((14,-28,13),(0,60,32),20),turn=((300,-588,17),(30,-60,205),17),rift=((118,-352,15),(2,-120,168),14),door=((-40,-290,112),(6,-88,182),14),pan=((-330,-420,104),(0,0,230),18),top=((0,40,1700),(0,-131,0),18),crown=((14,-62,560),(210,-700,120),14),front=((-58,-432,110),(4,-100,212),16),above=((-700,-2150,1200),(-50,-230,440),19),cut=((0,-900,318),(0,0,318),30),lip=((60,-300,112),(20,-200,92),20),fig=((8,-345,104),(-62,-206,140),22))
PL=dict(front=[(-70,-318,96.6,-8),(-64,-322,96.6,4)],lies=[(-101,-1,8.2,-50)],hall=[(-50.5,-8,104.1,-60)],door=[(-64,-140,96.6,-35)],pan=[(-262,-330,96.3,140)],crown=[(4,-37.5,520.2,0)])
for p_ in LQ: hang(p_)
qg=[g for g in B.quay()][0].lamp[0]; hang(tuple(qg+V(0,0,9)),.1); q2=[g for g in B.quay()][0].lamp[1]; hang(tuple(q2),9); lamp(q2-V(0,0,1.5),9000,(1,.55,.22),1.2); g=Geo('p'); g.beam(qg-V(0,0,1),qg+V(0,0,12.4),.5,mat='wooddamp'); put(g.obj()); lamp(qg+V(0,0,7.),7000,(1,.55,.22),1.2)
def scene(v):
    [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.name.startswith(('pl','boat'))]; [player(*q) for q in PL.get(v,[])]
    if v=='turn': boat(246,-492,128)
    if v=='rift': boat(44,-262,108)
    if v=='channel': boat(p(-112,908)[0],p(-112,908)[1],15)
if 'hall' in A: put(B.desk().obj(),(-54,12,104.05),80); hang((-50,18,113.),80); lamp(V(-50,18,111.2),3600,(1,.55,.22),1.2)
if 'cut' in A:
    import bmesh
    for o in list(bpy.data.objects):
        if o.type!='MESH' or o.name.startswith(('glow','WhatLies','Callipers','Rods','fire')): continue
        bm=bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world); bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(0,20,0),plane_no=(0,1,0),clear_inner=True); m_=o.data.copy(); bm.to_mesh(m_); bm.free(); o.data=m_; o.matrix_world=Matrix()
    sun(2.2,(.8,.95,1),(.25,1,-.35))
for v in A:
    if v not in VW: continue
    scene(v)
    E,T,ln=VW[v]; c=bpy.data.cameras.new('c'); c.clip_end=30000; c.lens=ln; cut_=(v=='cut') and (setattr(c,'type','ORTHO'),setattr(c,'ortho_scale',1240),setattr(c,'clip_start',10),setattr(S,'film_transparent',True) if False else 0); o=bpy.data.objects.new('c',c); o.location=E; o.rotation_euler=(Vector(T)-Vector(E)).to_track_quat('-Z','Y').to_euler(); bpy.context.collection.objects.link(o); S.camera=o; S.render.filepath=f'/tmp/r2/b_{v}.png'; bpy.ops.render.render(write_still=True)
    if CLAY: continue
    R=np.array(o.matrix_world.to_3x3()); PM=bpy.data.materials.get('pos')
    if not PM: PM=bpy.data.materials.new('pos'); PM.use_nodes=True; t=PM.node_tree; t.nodes.clear(); e=t.nodes.new('ShaderNodeEmission'); t.links.new(t.nodes.new('ShaderNodeNewGeometry').outputs['Position'],e.inputs[0]); t.links.new(e.outputs[0],t.nodes.new('ShaderNodeOutputMaterial').inputs[0])
    gl=[x for x in bpy.data.objects if x.type=='MESH' and x.name.startswith(('jelly','fire'))]; [setattr(x,'hide_render',True) for x in gl]; VL=bpy.context.view_layer; VL.material_override=PM; old_=(S.cycles.samples,S.cycles.use_denoising,S.cycles.filter_width); S.cycles.samples=1; S.cycles.use_denoising=False; S.cycles.filter_width=.01; S.render.image_settings.file_format='OPEN_EXR'; S.render.image_settings.color_depth='32'; S.render.filepath='/tmp/r2/pos_'+v+'.exr'; bpy.ops.render.render(write_still=True)
    im=bpy.data.images.load('/tmp/r2/pos_'+v+'.exr'); im.colorspace_settings.name='Non-Color'; q=np.array(im.pixels[:],'f').reshape(im.size[1],im.size[0],4)[::-1]; P=q[...,:3]; hit=(q[...,3]>.5)&(np.abs(P).sum(-1)>1e-6); D=np.where(hit,np.linalg.norm(P-np.array(E),axis=-1)/10,0).astype('f')
    S.render.image_settings.file_format='PNG'; S.render.image_settings.color_depth='8'; VL.material_override=None; S.cycles.samples,S.cycles.use_denoising,S.cycles.filter_width=old_; [setattr(x,'hide_render',False) for x in gl]
    np.savez(f'/tmp/r2/b_{v}.npz',pos=np.array(E)/10,R=R,lens=ln,D=D); np.save(f'/tmp/r2/P_{v}.npy',np.where(hit[...,None],P,np.nan).astype('f'))
