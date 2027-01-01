"""python3 more_sheet.py LUAU KIND OUT.jpg : what the joints of rig_more.py do while the animal swims: its long fins from above and its head from below at four moments, without them and with them"""
from strobe import *
luau,name,out=A[1],A[2],A[3]; l=living.LONG[name]; W,H=500,360
x=np.linspace(-400,400,20); road=np.r_[np.c_[x,x*0,x*0],np.c_[x[::-1],x*0,x*0+300]]; rec=living.record(luau,[dict(kind=name,road=road,seconds=16,fps=60,seed=3)])[0]
a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); n0=len(np.load(f'/tmp/ga/{name}_rig.v1.npz')['names']); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]; S=Image.new('RGB',(W*4,H*4))
for i in range(4):
    for r,(far,side,dist) in enumerate(((-.36,(-.5,-.45,.95),.36),(.055,(-.15,-.75,-.8),.26))):
        f=600+i*(24 if r==0 else 70)
        for k in (0,1):
            t=rec['turns'][f].copy()
            if not k: t[n0:]=0
            P=put(o,a,d,t,rec['at'][f],rec['rot'][f]); h=unit((Q@rec['rot'][f]@V(1,0,0))*V(1,1,0)); s=V(-h[1],h[0],0); u=(P-Q@rec['at'][f])@h; m=abs(u-far*l)<1.5; c=(P[m].min(0)+P[m].max(0))/2; p=f'/tmp/ga/_m{os.getpid()}.png'
            shoot(p,tuple(c+unit(h*side[0]+s*side[1]+V(0,0,side[2]))*l*dist),tuple(c),42,(W,H),8); S.paste(Image.open(p).convert('RGB'),(W*i,H*(2*r+k)))
S.save(out,quality=92)
