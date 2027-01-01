"""what every film shares: the approved longship riding the same sea, seconds told as events"""
from pose import *; import dread
def ship_on(E,h,where,rings,energy=45):
    import film; from mathutils import Matrix
    old=set(bpy.data.objects); dread.longship((0,0,0),0,0); L=[o for o in bpy.data.objects if o not in old]; root=bpy.data.objects.new('hull',None); bpy.context.collection.objects.link(root)
    for o in L:
        if o.parent is None or o.parent not in L: m=o.matrix_world.copy(); o.parent=root; o.matrix_world=m
    lp=bpy.data.lights.new('p','POINT'); lp.energy=energy; lp.color=(1.,.62,.3); lp.shadow_soft_size=.05; lo=bpy.data.objects.new('p',lp); lo.location=(-3.5*.42,0,.8); lo.parent=root; bpy.context.collection.objects.link(lo)
    def ship(t):
        x,y,yw=where(t)[:3]; ex=where(t)[3:] or (0,0,0); yaw=math.radians(yw); cl=float(film.calm(math.hypot(x-E[0],y-E[1]))); H=lambda u,v:float(film.seaz(np.array(x+u),np.array(y+v),t,h))*cl+sum(a*math.exp(-((math.hypot(x+u-q,y+v-w)-r)/(1.6+.12*r))**2) for q,w,r,a in rings(t)); f=V(math.cos(yaw),math.sin(yaw),0); s=V(-f[1],f[0],0); z=(H(0,0)+H(*(f*1.6)[:2])+H(*(-f*1.6)[:2]))/3; fw=unit(f*3.2+V(0,0,H(*(f*1.6)[:2])-H(*(-f*1.6)[:2])+ex[1])); sd=unit(s*1.1+V(0,0,H(*(s*.55)[:2])-H(*(-s*.55)[:2])+ex[2])); up=unit(np.cross(fw,sd)); sd=np.cross(up,fw); M=np.eye(4); M[:3,:3]=np.stack([fw,sd,up],1); M[:3,3]=(x,y,z-.10+ex[0]); root.matrix_world=Matrix(M.tolist())
    return ship
def tip(who,bone):
    """the point of a piece furthest from its own joint, in drawing units"""
    J=json.load(open(f'/tmp/g/out/{who}/bones.json')); h=next(b['h'] for b in J['bones'] if b['n']==bone)
    for p in J['pieces']:
        z=np.load(f'/tmp/g/out/{who}/{p}.npz')
        if bone in z['bones']: i=list(z['bones']).index(bone); m=((z['j']==i)*(z['w']>.9)).any(1); P=z['P'][m]; return P[np.argmax(np.linalg.norm(P-h,axis=1))]/SC
