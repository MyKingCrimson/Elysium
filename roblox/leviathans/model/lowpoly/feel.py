"""python3 feel.py WHO name t  : one close look at the head in the pose of second t, the camera fixed to the head's rest frame"""
import sys; sys.path[:0]=['/tmp/g','/tmp/m']; import dread; from dread import *; from pose import *; import importlib
CAM=dict(lotan=('Head',(17,-30,3),(3.,0,-1.5),42),kishar=('Body',None,None,0),nuru=('Head',None,None,0),labbu=('Mouth',None,None,0),shaqum=('Head',(17,-20,9),(3,0,0),45))
who,name,t=sys.argv[1],sys.argv[2],float(sys.argv[3]); mv=importlib.import_module('move_'+who); J=json.load(open(f'out/{who}/bones.json')); H={b['n']:np.array(b['h'],float) for b in J['bones']}
D=mv.at(t)[0]; D=D[0] if isinstance(D,list) else D; bone,c,l,fov=CAM[who]
if len(sys.argv)>4: c,l,fov=eval(sys.argv[4])
B=np.linalg.inv(D[bone]); D={k:B@M for k,M in D.items()}; h=H[bone]/SC                      # seen from her own head
heaven('#e3e4e6','#c4c9d6',(42,30),6,amb=1.6); only=[p for p in J['pieces'] if set(str(b) for b in np.load(f'out/{who}/{p}.npz')['bones'])<=set(D)]
bpy.context.scene.render.film_transparent=True; bpy.context.scene.render.image_settings.color_mode='RGBA'
show(who,D,1/SC,gain=3.,only=only); print(who,h,only); shoot(f'e_{who}_{name}.png',tuple(h+np.array(c)),tuple(h+np.array(l)),fov,(900,640),24)
