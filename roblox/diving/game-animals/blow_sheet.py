"""python3 blow_sheet.py LUAU KIND OUT.jpg W H [boxes] : one blow of an animal at five moments, the camera standing still: drawn up, going, at its quickest, landed, after. boxes = also draw the hitbox of SeaAnimalBlows round the limbs while it is on (for checking, never shown in the game)"""
from strobe import *
import re
luau,name,out,W,H=A[1],A[2],A[3],int(A[4]),int(A[5]); boxes=len(A)>6; l=living.LONG[name]
k=re.search(r'\t%s = \{ from = ([\d.]+), to = ([\d.]+), line = \{ (.*) \}, wide = ([\d.]+)'%name,open(os.path.join(living.DIVE,'SeaAnimalBlows.lua')).read()); t0,t1,wide=map(float,(k[1],k[2],k[4])); line={c:[V(*map(float,p.split(',')))*V(1,1,1) for p in re.findall(r'v\((.*?)\)',v)] for c,v in re.findall(r'(\w+) = \{((?: v\(.*?\),?)* ?)\}',k[3])}
T=[t0-.12,t0+(t1-t0)*.2,(t0+t1)/2,t1,t1+.35]
x=np.linspace(-400,400,20); road=np.r_[np.c_[x,x*0,x*0],np.c_[x[::-1],x*0+5,x*0+300]]
rec=living.record(luau,[dict(kind=name,road=road,seconds=8,start=100,act=103,fps=60,seed=3)])[0]
a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]
F=[int((3+t)*60) for t in T]; side={'ray':(-.75,-.75,.55),'thresher':(-.35,-.6,1.1),'whale':(-.7,-1,.35),'kraken':(-.5,-1,.45)}.get(name,(.45,-1,.45 if not living_yaw(name) else .8))
B=[]; M=bpy.data.materials.new('box'); M.diffuse_color=(.1,1,.3,1); M.use_nodes=True; M.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(.05,.9,.2,1); M.node_tree.nodes['Principled BSDF'].inputs['Alpha'].default_value=.35
def joints(f):
    n=len(a.names); R=np.zeros((n,3,3)); O=np.zeros((n,3)); one=lambda k,d:rot(k,np.array(d)); R[0]=Q@rec['rot'][f]@Q.T; O[0]=Q@rec['at'][f]; t=rec['turns'][f]
    for i in range(1,n): p=a.par[i]; x=a.ax[i]; R[i]=R[p]@one(x[2],t[i][2])@one(x[1],t[i][1])@one(x[0],t[i][0]); O[i]=O[p]+R[p]@(a.J[i]-a.J[p])
    L=[]
    for c,ends in line.items(): i,m=a.at[c]; j=i+m-1; L.append(np.array([*O[i:j+1]]+[O[j]+R[j]@(Q@e) for e in ends])[-6:])
    return L
every=[put(o,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]) for f in F]; P=np.concatenate(every); c=(P.min(0)+P.max(0))/2; h=unit((Q@rec['rot'][F[0]]@V(1,0,0))*V(1,1,0)); s=V(-h[1],h[0],0); dr=unit(h*side[0]+s*side[1]+V(0,0,side[2])); S=Image.new('RGB',(W*5,H))
for i,f in enumerate(F):
    put(o,a,d,rec['turns'][f],rec['at'][f],rec['rot'][f]); more=[]
    if boxes and t0<=T[i]<=t1+1e-6:
        for L in joints(f):
            q=bpy.data.curves.new('b','CURVE'); q.dimensions='3D'; q.bevel_depth=wide; q.use_fill_caps=True; z=q.splines.new('POLY'); z.points.add(len(L)-1); z.points.foreach_set('co',np.c_[L,np.ones(len(L))].ravel()); q.materials.append(M); b=bpy.data.objects.new('b',q); bpy.context.collection.objects.link(b); more.append(b)
    shoot(f'/tmp/ga/_b{os.getpid()}.png',tuple(c+dr*l*1.95),tuple(c),50,(W,H),8); S.paste(Image.open(f'/tmp/ga/_b{os.getpid()}.png').convert('RGB'),(W*i,0))
    for b in more: bpy.data.objects.remove(b)
S.save(out,quality=92)
