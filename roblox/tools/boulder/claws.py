"""python3 claws.py SHOTS MODELS   The lowest point of each claw as the crab stands, for BoulderData.Look.Claws. SHOTS: a folder with idle_<Crab>.txt (run.py LUAU MAP shots:<Site>:<a moment it stands>); MODELS: the folder with Boulder_<Crab>Limbs.fbx. Prints: height over its feet, x y z in the model, bone."""
import bpy,sys,numpy as np
# lowest point of each claw in the idle pose: rest mesh + S lines
C=sys.argv[2]+'/'
M=np.array([[-1,0,0],[0,0,1.],[0,1,0]])
for who in ['Meadow','Shore','Moor','Forest','Basalt','Young']:
    T={};
    for l in open(sys.argv[1]+'/idle_%s.txt'%who):
        q=l.split()
        if l.startswith('S ') and q[2]=='body': v=np.array(q[-12:],float);T[q[3]]=(v[:3],v[3:].reshape(3,3))
    bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.fbx(filepath=C+f'Boulder_{who}Limbs.fbx')
    o=next(o for o in bpy.data.objects if o.type=='MESH');P=np.array([o.matrix_world@v.co for v in o.data.vertices])*100@M
    G=[g.name for g in o.vertex_groups];out={}
    foot=min((P[i]@T[G[max(v.groups,key=lambda g:g.weight).group]][1].T+T[G[max(v.groups,key=lambda g:g.weight).group]][0])[1] for i,v in enumerate(o.data.vertices) if G[max(v.groups,key=lambda g:g.weight).group].endswith('_3'))
    for i,v in enumerate(o.data.vertices):
        b=G[max(v.groups,key=lambda g:g.weight).group]
        if b[:4] in('Claw','Fing'):
            p=P[i]@T[b][1].T+T[b][0];k=b[-1];out[k]=min(out.get(k,(9e9,)),(round(p[1]-foot,2),*[round(x,1) for x in P[i]],b))
    print(who,out)
