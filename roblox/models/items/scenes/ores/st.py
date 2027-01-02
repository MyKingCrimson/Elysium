# st.py out samples width_px stage names : one ore each, cracked, dark hall. stage 1,2,3
import sys; ARGS=sys.argv[:]; sys.path.insert(0,'/tmp/mg'); from row import *; import v1
v1.EM[0]=1.3
LUA=open('/home/user/Elysium/roblox/src/shared/VeinLook.lua').read()
ORE={m[0]:dict(chip=m[1],color=m[2],lip=m[3],core=m[4],dust=m[5],heat=float(m[6]),spark=m[7]) for m in re.findall(r'(\w+) = \{ chip = "(\w+)", color = "#(\w+)", lip = "#(\w+)"(?:, core = "#(\w+)")?, dust = "#(\w+)", heat = ([\d.]+)(?:, slack = [\d.]+)?(?:, spark = "(\w+)")? \}',LUA)}
for k in('CopperWall','CopperWallShort'): ORE[k]=ORE['Copper']
ORE['IronWall']=ORE['Iron']
LIP={k:v['lip'] for k,v in ORE.items()}; HOT={k:v['heat'] for k,v in ORE.items() if v['heat']}; METAL={k for k,v in ORE.items() if v['spark']=='Metal'}
D3='/tmp/or3'
def crackmat(n,power):
    m=bpy.data.materials.new('crack'); m.use_nodes=True; t=m.node_tree; p=t.nodes['Principled BSDF']; N=t.nodes.new; L=t.links.new
    def im(c):
        i=bpy.data.images.load(f'{D3}/VeinCrack_{c}.png',check_existing=True); i.colorspace_settings.name='sRGB' if c=='Color' else 'Non-Color'; q=N('ShaderNodeTexImage'); q.image=i; return q
    c=im('Color'); x=N('ShaderNodeMix'); x.data_type='RGBA'; x.blend_type='MULTIPLY'; x.inputs[0].default_value=1; x.inputs[7].default_value=(*lin(LIP[n]),1); L(c.outputs[0],x.inputs[6]); L(x.outputs[2],p.inputs['Base Color']); L(c.outputs[1],p.inputs['Alpha'])
    k=N('ShaderNodeNormalMap'); L(im('Normal').outputs[0],k.inputs[1]); L(k.outputs[0],p.inputs['Normal']); p.inputs['Roughness'].default_value=.38 if n in METAL else .6
    if power:
        y=N('ShaderNodeMix'); y.data_type='RGBA'; y.blend_type='MULTIPLY'; y.inputs[0].default_value=1; y.inputs[7].default_value=(*lin(ORE[n]['core'] or GC[n]),1); L(c.outputs[0],y.inputs[6]); L(y.outputs[2],p.inputs['Emission Color']); e=N('ShaderNodeMath'); e.operation='MULTIPLY'; e.inputs[1].default_value=power; L(im('Emissive').outputs[0],e.inputs[0]); L(e.outputs[0],p.inputs['Emission Strength'])
    return m
SHOW={0:('','A','B','C','Glow'),1:('','A','B','C','Glow','Crack'),2:('','A','B','C','Glow','Reach','Loose'),3:('','B','C','Glow','Reach'),4:('Broken',)}
POWER={1:0,2:30,3:60,4:0}
def vein(n,stage,at=(0,0,0),yaw=14,flash=0):
    bpy.ops.object.select_all(action='DESELECT'); bpy.ops.import_scene.fbx(filepath=f'{D3}/Vein{n}.fbx'); keep=[]; M=v1.mat('Vein'+n,D3); C=crackmat(n,HOT.get(n,0)*POWER.get(stage,0)+flash)
    for o in [o for o in bpy.context.selected_objects if o.type=='MESH']:
        k=o.name.split('.')[0].partition('_')[2]
        if k not in SHOW[stage] or (k=='Glow' and n not in HOT): bpy.data.objects.remove(o); continue
        o.data.materials.clear(); o.data.materials.append(C if k in('Crack','Reach','Loose') else glow(GC[n],1+stage) if k=='Glow' else M); o['k']=k
        o.matrix_world=Matrix.Translation(at)@Matrix.Rotation(math.radians(yaw),4,'Z')@o.matrix_world; keep.append(o)
    bpy.context.view_layer.update(); loosen(n,stage,keep); return keep
SLACK={k:float(v) for k,v in re.findall(r'(\w+) = \{ chip.*?slack = ([\d.]+)',LUA)}
def loosen(n,stage,keep):  # as pose() in VeinLook.lua
    k0={1:.4,2:.8,3:1.15}.get(stage,0); st=[o for o in keep if o['k']=='']
    if not k0 or not st: return
    l,h=box(st); mid=Vector(((l[0]+h[0])/2,(l[1]+h[1])/2,0)); M={}
    for o in keep:
        if o['k'] not in 'ABC' or not o['k']: continue
        k=k0*({'A':max(SLACK.get(n,0),.5),'C':SLACK.get(n,0)*.7}.get(o['k'],SLACK.get(n,0))); l,h=box([o]); foot=Vector(((l[0]+h[0])/2,(l[1]+h[1])/2,l[2])); d=Vector((foot.x-mid.x,foot.y-mid.y,0)); d=d.normalized() if d.length>.05 else Vector((0,-1,0))
        M[o['k']]=Matrix.Translation(foot+d*.24*k+Vector((0,0,.05*k)))@Matrix.Rotation(math.radians(6*k),4,Vector((0,0,1)).cross(d))@Matrix.Translation(-foot)
    for o in keep:
        q=M.get('A' if o['k']=='Loose' else o['k'])
        if q: o.matrix_world=q@o.matrix_world
    bpy.context.view_layer.update()
def box(obs):
    c=[o.matrix_world@v.co for o in obs for v in o.data.vertices]; return [min(q[i] for q in c) for i in range(3)],[max(q[i] for q in c) for i in range(3)]
if __name__=='__main__':
    out,sm,px,stage=ARGS[1],int(ARGS[2]),int(ARGS[3]),int(ARGS[4]); x=0; H=6
    for n in ARGS[5].split(','):
        ob=vein(n,stage); lo,hi=box(ob); H=max(H,hi[2])
        for o in ob: o.matrix_world=Matrix.Translation((x-lo[0],0,3 if 'Wall' in n else 0))@o.matrix_world
        if n in HOT and stage>1: lamp((x+(hi[0]-lo[0])/2,-2.6,3),GC[n],120*HOT[n]*(stage-1)*.6,.5)
        x+=hi[0]-lo[0]+1.2
    wide=x-.6; hall(0,wide,10)
    area((wide*.2,-16,H+13),(wide*.5,0,H*.35),'ffd9ae',wide*190,9); area((wide*.9,-6,H+9),(wide*.5,2,H*.4),'86a4ff',wide*110,8); area((wide*.5,8,H+8),(wide*.5,-2,2),'9fb6ff',wide*70,wide*.5)
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.type='ORTHO'; W_=wide+1.2; cam.data.ortho_scale=W_; aim=Vector((wide/2,0,H*.5-.1)); cam.location=aim+Vector((0,-70,14)); cam.rotation_euler=(aim-cam.location).to_track_quat('-Z','Y').to_euler()
    sc.cycles.transparent_max_bounces=12; finish(out,(px,int(px*(H+2.6)/W_)),sm)
