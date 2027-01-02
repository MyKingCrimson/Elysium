import sys; which=sys.argv[1]; sys.argv=['x','none']
from pack import *
from PIL import Image
def lin(c): return 12.92*c if c<=.0031308 else 1.055*c**(1/2.4)-.055
used=set()
for i,d in PLC.items():
    sk=d.get('surfaces') or {}; ks={p['piece'] for p in d['pieces'] if not p.get('real')}|{k for k in R if os.path.exists(f'{M}{i}/{k}.glb')}
    for k in ks:
        for m in R.get(k,{}).get('materials',[]):
            m=sk.get(m,m)
            if m in TILE: used.add(m)
used=sorted(used-set(json.load(open('/tmp/pk/surf.json'))))
def mat(n,maps):
    m=bpy.data.materials.new(n); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.85; b.inputs['Metallic'].default_value=0
    def tex(f,data): t=nt.nodes.new('ShaderNodeTexImage'); t.image=bpy.data.images.load(f,check_existing=True); (setattr(t.image.colorspace_settings,'name','Non-Color') if data else None); return t
    nt.links.new(tex(maps['Color'],False).outputs[0],b.inputs['Base Color'])
    if 'Normal' in maps: q=nt.nodes.new('ShaderNodeNormalMap'); nt.links.new(tex(maps['Normal'],True).outputs[0],q.inputs[1]); nt.links.new(q.outputs[0],b.inputs['Normal'])
    for a,i in (('Roughness','Roughness'),('Metalness','Metallic')):
        if a in maps: nt.links.new(tex(maps[a],True).outputs[0],b.inputs[i])
    return m
clean()
if which=='surf':
    im=Image.new('RGB',(256,256))
    for k in PAL:
        i=PAL.index(k); im.paste(tuple(int(round(255*lin(v))) for v in PLAIN[k]),(i%8*32,i//8*32,i%8*32+32,i//8*32+32))
    assert (len(PAL)-1)//8<8
    print('palette',len(PAL),'rows',(len(PAL)-1)//8+1); im=im.crop((0,0,256,32*8)) if 0 else im; Q=Image.new('RGB',(256,256)); Q.paste(im,(0,0)); Q.save('/tmp/pk2/palette.png')
    L=[(k,dict(Color=f'/tmp/k/tex/{k}.png',Normal=f'/tmp/k/tex/{k}_n.png')) for k in used]+[('palette2',dict(Color='/tmp/pk2/palette.png',Roughness='/tmp/pk2/rough.png'))]; out={}
    for q in range(0,len(L),8):
        n=f'Below_SurfacesB{q//8+1}'
        for j,(k,mp) in enumerate(L[q:q+8]): p=np.array([(-3,-3,0),(3,-3,0),(3,3,0),(-3,3,0),(0,0,-1)],float)+(j*8,0,0); obj(f'Surf__{k}',p,[[0,1,2],[0,2,3],[1,0,4],[0,3,4],[3,2,4],[2,1,4]],[(0,0),(1,0),(1,1),(0,1),(.5,.5)],None,mat('Surf_'+k,mp)); out[k]=n
        print(n,round(write(n,True),1),'MB',[k for k,_ in L[q:q+8]],flush=True); [bpy.data.materials.remove(m) for m in list(bpy.data.materials)]; [bpy.data.images.remove(m) for m in list(bpy.data.images)]
    json.dump(out,open('surf.json','w'))
else:
    import props; real=sorted({p['piece'] for d in PLC.values() for p in d['pieces'] if p.get('real')}); res={}
    for q in range(0,len(real),7):
        n=f'Below_Props{q//7+1}'
        for k in real[q:q+7]:
            ms,_,_=props.mesh(k,True)
            for me in ms:
                kind={'G':'Glow','P':'Pane','S':'Body'}[me.materials[0].name[0]]; me.calc_loop_triangles(); base=props.NAMES[k]
                me.materials[0].name='tmp'; 
                S=split(k,type('X',(),{})()) if 0 else None
                P=np.array([v.co[:] for v in me.vertices]); u=me.uv_layers[0].data; ln=np.array([c.vector[:] for c in me.corner_normals]); V={};vs=[];us=[];nn=[];F=[]
                for t in me.loop_triangles:
                    f=[]
                    for li,vi in zip(t.loops,t.vertices):
                        key=(vi,*np.round(u[li].uv,4),*np.round(ln[li],2))
                        if key not in V: V[key]=len(vs); vs.append(P[vi]); us.append(tuple(u[li].uv)); nn.append(ln[li])
                        f.append(V[key])
                    a,b,c=(vs[i] for i in f)
                    if np.linalg.norm(np.cross(b-a,c-a))>1e-6: F.append(f)
                vs=np.array(vs); idx=sorted({i for f in F for i in f}); mp={i:j for j,i in enumerate(idx)}; vs=vs[idx]; us=np.array(us)[idx]; nn=np.array(nn)[idx]; F=[[mp[i] for i in f] for f in F]
                nm=f'{k}__{kind}'; m=mat('Prop_'+k,{a:f'{base}_{a}.png' for a in('Color','Normal','Roughness','Metalness') if os.path.exists(f'{base}_{a}.png')}) if kind=='Body' else None
                obj(nm,vs,F,us,nn,m); lo,hi=vs.min(0),vs.max(0); c=(lo+hi)/2; s=hi-lo; res[nm]=dict(file=n,piece=k,surface=kind,tris=len(F),centre=[round(float(x),3) for x in(c[0],c[2],-c[1])],size=[round(float(x),3) for x in(s[0],s[2],s[1])])
        marks(n); print(n,round(write(n,True),1),'MB',real[q:q+7],flush=True)
    json.dump(res,open('res_props.json','w'))
