"""Draws the packed game models again as the game puts them together, to compare with the drawings: python3 packed.py DIR OUT.png [names]. DIR = what bake.py wrote."""
import sys,json,struct,numpy as np
D,ARGV=sys.argv[1],sys.argv[2:]; sys.argv=['x','1','bare']
import bpy,kit,surf,drake_kit as K; from kit import studio,shoot
VAR={'WS_rock_'+k:k for k in ('pass_a','sea_a')}
def read(path):
    b=open(path,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); d=b[28+n:]; T={5126:'<f4',5125:'<u4'}; W=dict(VEC3=3,VEC2=2,SCALAR=1)
    def acc(i): a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; return np.frombuffer(d,T[a['componentType']],a['count']*W[a['type']],v['byteOffset']).reshape(a['count'],-1)
    for m in j['meshes']: p=m['primitives'][0]; yield m['name'],{k:acc(i) for k,i in p['attributes'].items()},acc(p['indices']).reshape(-1,3)
def picture(k):
    nm='paint_'+k
    if nm in bpy.data.materials: return bpy.data.materials[nm]
    m=bpy.data.materials.new(nm); m.use_nodes=True; n=m.node_tree; b=n.nodes['Principled BSDF']; i=n.nodes.new('ShaderNodeTexImage'); i.image=bpy.data.images.load(f'{D}/{k}_paint.png'); n.links.new(i.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=1; return m
def shining(c):
    m=bpy.data.materials.new('glow'); m.use_nodes=True; b=m.node_tree.nodes['Principled BSDF']; c=(*K.hx('#'+c),1); b.inputs['Base Color'].default_value=c; b.inputs['Emission Color'].default_value=c; b.inputs['Emission Strength'].default_value=1; return m
ROWS={r[2]:r for r in json.load(open(D+'/pieces.json'))}; MESH={n:(a,t) for k in (1,2,3) for n,a,t in read(f'{D}/Sea_{k}.glb')}
def make(name):
    """one piece, put together from its meshes by the numbers the game's script uses"""
    obs=[]; tris=0
    for r in [r for r in ROWS.values() if r[1]==name]:
        a,t=MESH[r[2]]; P=a['POSITION'].astype(float)-np.array(r[6]); m=np.array(r[8]); G=m[3:].reshape(3,3); Q=P@G.T+m[:3]; B=np.stack([Q[:,0],-Q[:,2],Q[:,1]],1); me=bpy.data.meshes.new(r[2]); me.from_pydata(B.tolist(),[],t.tolist()); ix=t.reshape(-1); uv=me.uv_layers.new(name='T'); tris+=len(t)
        if r[3]=='paint': uv.data.foreach_set('uv',(a['TEXCOORD_0'][ix]*V2+O2).ravel()); mat=picture(r[0])
        elif r[3]=='glow': mat=shining(r[4])
        else:
            s='rock' if r[3]=='rock' else 'sand' if r[3]=='skin' else {**{v:k for k,v in BACK.items()}}[r[4]]; p=a['POSITION']; p=np.stack([p[:,0],-p[:,2],p[:,1]],1); q=p[t]; n=np.abs(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])).argmax(1); u=np.where((n==0)[:,None],q[:,:,1],q[:,:,0]); v=np.where((n==2)[:,None],q[:,:,1],q[:,:,2]); uv.data.foreach_set('uv',(np.stack([u,v],-1)/surf.TILE[surf.real(s)]).astype('f').ravel()); mat=surf.matter(s)
            c=me.color_attributes.new(name='Col',type='FLOAT_COLOR',domain='CORNER'); C=a.get('COLOR_0',np.full((len(p),3),.5,'f'))[ix]; c.data.foreach_set('color',np.c_[C,np.zeros(len(C))].astype('f').ravel())
        me.materials.append(mat); o=bpy.data.objects.new(r[2],me); bpy.context.collection.objects.link(o); obs.append(o)
    return obs,tris
V2,O2=np.array([1,-1]),np.array([0,1])
BACK=dict(planks='WS_planks',beams='WS_beams',boards='WS_boards',logwall='WS_logwall',fieldwall_a1='WS_fieldwall_a1',king_stone='WS_king_stone',canvas='WS_canvas',apple_bark='WS_apple_bark',pass_a='WS_rock_pass_a')
if __name__=='__main__':
    want=ARGV[1:]; studio(.9,3.); c=6; n=len(want)
    if n==0:                                                                          # everything that is uploaded, on one sheet
        want=list(dict.fromkeys(r[1] for r in ROWS.values() if r[3]!='life')); c=8
        for i,k in enumerate(want):
            obs=make(k)[0]; s=11/max(max(abs(v) for q in o.bound_box for v in q) for o in obs)
            for o in obs: o.scale=(s,)*3; o.location=((i%c)*25,-(i//c)*27,0)
        shoot(ARGV[0],(87,-235,150),(87,-68,0),52,(1800,1150),10); sys.exit()
    for i,k in enumerate(want):
        for row,obs in enumerate(([kit.make(k)[0]],make(k)[0])):
            w=max(max(abs(v) for q in o.bound_box for v in q) for o in obs); s=11/w
            for o in obs: o.scale=(s,)*3; o.location=(i*27,-row*30,0)
    x=13.5*(n-1); shoot(ARGV[0],(x,-180,80),(x,-15-2,4),62 if n>3 else 90,(1500,660),8)
