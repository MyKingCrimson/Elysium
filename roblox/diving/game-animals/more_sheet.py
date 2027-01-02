"""python3 more_sheet.py LUAU KIND OUT.jpg : what the joints of rig_more.py do, always without them above and with them below: two looks while the animal swims, one at its blow (the salt drake: one while it walks), four moments each"""
from strobe import *
# (where: share of its length from the middle, from where the eye looks: ahead, left, up; how far in lengths, studs of its own across the slice), seconds between the moments
VIEW=dict(viper=((-.36,(-.5,-.45,.95),.36,.4),(.055,(-.15,-.75,-.8),.26,1.15)),cobbleshark=((.2,(1,-.45,.75),.42,.6),(-.2,(-.35,-.5,1),.62,.7)),seal=((.24,(.75,-.8,.25),.4,.8),(-.3,(-.7,-.6,.35),.5,.5)),saltdrake=((.06,(.25,-1,-.25),.42,1.),(-.06,(-.3,-.8,.5),.5,.35)),thresher=((-.3,(-.3,-1,.3),.62,.33),(.05,(.35,-1,.15),.48,.5)))
BLOW=dict(viper=(.16,(.5,-.9,.3),.5),cobbleshark=(.2,(1,-.6,.55),.5),seal=(.2,(.6,-1,.25),.6),saltdrake=(.02,(.3,-1,.55),.62),thresher=(-.05,(.2,-1,.35),.95))
AT=dict(viper=(1.1,1.3,1.6,2.0),cobbleshark=(1.06,1.25,1.5,1.8),seal=(1.1,1.3,1.6,2.1),saltdrake=(1.1,1.3,1.6,2.1),thresher=(1.2,1.46,1.8,2.2))
luau,name,out=A[1],A[2],A[3]; l=living.LONG[name]; W,H=500,360; n0=len(np.load(f'/tmp/ga/{name}_rig.v1.npz')['names'])
x=np.linspace(-400,400,20); road=np.r_[np.c_[x,x*0,x*0],np.c_[x[::-1],x*0,x*0+300]]; drake=name=='saltdrake'
R=living.record(luau,[dict(kind=name,road=road,seconds=16,fps=60,seed=3),dict(kind=name,road=road,seconds=16,fps=60,seed=3,act=10.),dict(kind=name,road=road,seconds=16,fps=60,seed=3,ground=-3.9*l/41.5*1.0 if drake else None)])
a=Animal(name); d=np.load(f'/tmp/ga/{name}.npz'); studio(); bpy.context.scene.render.film_transparent=False; bpy.context.scene.render.use_persistent_data=True; load(name); o=bpy.data.objects[name]
V3=[(R[2 if drake and i==1 else 0],[600+int(j*v[3]*60) for j in range(4)],v) for i,v in enumerate(VIEW[name])]+[(R[1],[600+int(t*60) for t in AT[name]],BLOW[name])]; S=Image.new('RGB',(W*4,H*6))
for r,(rec,F,v) in enumerate(V3):
    far,side,dist=v[:3]
    for i,f in enumerate(F):
        for k in (0,1):
            t=rec['turns'][f].copy()
            if not k: t[n0:]=0
            P=put(o,a,d,t,rec['at'][f],rec['rot'][f]); h=unit((Q@rec['rot'][f]@V(1,0,0))*V(1,1,0)); s=V(-h[1],h[0],0); u=(P-Q@rec['at'][f])@h; m=abs(u-far*l)<1.5; c=(P[m].min(0)+P[m].max(0))/2; p=f'/tmp/ga/_m{os.getpid()}.png'
            shoot(p,tuple(c+unit(h*side[0]+s*side[1]+V(0,0,side[2]))*l*dist),tuple(c),42,(W,H),8); S.paste(Image.open(p).convert('RGB'),(W*i,H*(2*r+k)))
S.save(out,quality=90)
