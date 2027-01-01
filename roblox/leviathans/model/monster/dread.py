"""The five leviathans as they are met: at their true size (1 unit = 30 studs), nearly without colour, in weather.
python3 dread.py lotan|kishar|shaqum|nuru|labbu VIEW SCALE. The picture is drawn plain, then mist, cloud, rain and glow are laid in by distance."""
import sys,os,math,time,numpy as np
os.environ.setdefault('DET','1.25')
import lk; from lk import *
import bpy
from scipy.ndimage import gaussian_filter as gf, map_coordinates as mc
SHIP=3.5                                                                  # 105 studs
# ---------- a hide without colour: old, wet, grown over
class Dark(Mesh):
    def __init__(s,tint,sat=.30,lo=.006,k=.26,g=1.25,keep=None,crust=1.):
        super().__init__(); s.t=hx(tint); s.t=s.t/(s.t@V(.3,.59,.11)); s.o=(sat,lo,k,g); s.keep=keep; s.crust=crust
    def add(s,T,paint,X=None,soft=None,cell=.13,both=False):
        sat,lo,k,g=s.o
        def f(p,x,n):
            c,gl=paint(p,x,n); c=np.broadcast_to(c,(len(p),3)).astype(float); gl=np.broadcast_to(gl,(len(p),)).astype(float).copy(); L=np.maximum(c@V(.3,.59,.11),1e-4); hue=c/L[:,None]
            l=lo+k*L**g; pa=wob(p,.55,3)+.6*wob(p,1.6,1); U_,V_=p[:,0]+.61*p[:,2]+400,p[:,1]-.47*p[:,2]+400; n1=fbm(U_*1.1,V_*1.1,41,4); n2=fbm(U_*5.,V_*5.,42,3); cr=(pa>.10)&(n1*.5+n2*.6>.545); ck=np.abs(fbm(U_*.42,V_*.42,43,5)-.485)<.0055+.004*n2; sc_=(np.abs(((U_*.31+V_*.12+.9*n1)%1)-.5)<.012)&(fbm(U_*.10,V_*.10,44,2)>.42); l=np.where(cr,l*.92+.013*s.crust*(.6+1.1*n2),l); l=np.where(ck,l*.38,l); l=np.where(sc_,l*1.35+.006,l); st=wob(p*V(1.7,1.7,.10),1.,4)+.5*wob(p*V(4.1,4.1,.2),1.,1); l=l*np.where(st>.55,.55,1.)*(1+.16*wob(p,4.2,6))
            o=np.clip(l,.002,1)[:,None]*(s.t*(1-sat)+hue*sat); on=gl>0
            if on.any():
                m,kk=(np.zeros(len(p),bool),1.) if s.keep is None else s.keep(gl,p); o=np.where((on&m)[:,None],c*np.reshape(kk,(-1,1) if np.ndim(kk) else (1,1)),o); gl[on&~m]=0; gl[on&m]=1
            return o,gl
        super().add(T,f,X,soft,cell,both)
# ---------- the sea, heavier: steep swells against a small ship
SEA=dict(h=1.,seed=0.)
def swell(x,y,h):
    r=lambda q:1-2*(np.sin(q)**2+.02)**.5; return h*(.62*r(.105*x+.052*y+.4)+.42*r(.12*y-.10*x+1.3+.5*np.sin(.05*x))+.26*np.sin(.41*x+.33*y+.6)+.14*np.sin(.9*x-.65*y)+.07*np.sin(1.7*y+1.2*x))
lk.swell=swell
def water(pal,pos,look,h,foam=(),hole=None,px=.0045,fov=60,crest=.62,far=1e9):
    G=Mesh(); P=ramp(pal); P=np.r_[P[:-1]*1.9,P[-1:]]; ex,ey=pos[0],pos[1]; a0=math.atan2(look[1]-ey,look[0]-ex); an=a0+np.radians(np.linspace(-fov,fov,330)); rs=4*1.0165**np.arange(316)
    def f(p,x,n):
        q=np.hypot(p[:,0]-ex,p[:,1]-ey); a=wob(p*V(.12,.34,1),1.);b=wob(p*V(.5,1.2,1),1.,2); c_=wob(p*V(1.5,3.4,1),1.,4)*ss(110,30,q); Z=p[:,2]/max(h,.01)*(1+(q/170)**2) if hole is None else np.zeros(len(p)); t=.30+.16*a+.13*b+.10*c_+.22*np.clip(Z,-1,1)
        if hole is not None:
            u,v=p[:,0]-hole[0],p[:,1]-hole[1]; r=np.hypot(u,v); sw=np.arctan2(v,u)/(2*np.pi); L=np.log(np.maximum(r,.5)); inn=ss(hole[3]*3.4,hole[3]*.9,r); s1=tri(sw*4+L*1.7+.07*b+.05*c_); s2=tri(sw*9+L*3.1+.12*b); t=t+inn*(.34*(s1-.5)+.20*(s2-.5))-.22*ss(hole[3]*1.5,hole[3]*.6,r)
        col=tone(P[:-1],t); fo=(Z>crest+.10+.3*b+.1*c_)&(tri(p[:,1]*1.1-p[:,0]*.35+.9*b+.4*c_)>.62) if hole is None else np.zeros(len(p),bool)
        for (cx,cy,rx,ry) in foam: e=np.hypot((p[:,0]-cx)/rx,(p[:,1]-cy)/ry); col=np.where((e<1.05)[:,None],col*.6,col)
        fa=0. if hole is not None else (ss(0,.42,Z-crest-.10-.3*b-.1*c_)*ss(.52,.95,tri(p[:,1]*1.1-p[:,0]*.35+.9*b+.4*c_))*(.7+.3*np.clip(c_,-1,1)))[:,None]; col=col*(1-fa)+P[-1]*.62*fa; cut=np.zeros(len(p),bool) if hole is None else np.hypot(p[:,0]-hole[0],p[:,1]-hole[1])<hole[4]
        return col,np.where(cut,-1.,0.)
    for i in range(0,315,21):
        r=rs[i:i+22]
        if len(r)<2 or r[0]>far: break
        A,Rr=np.meshgrid(an,r); X=ex+Rr*np.cos(A); Y=ey+Rr*np.sin(A); Z=swell(X,Y,h)/(1+(Rr/170)**2)
        if hole is not None: d=np.hypot(X-hole[0],Y-hole[1]); Z=Z*ss(hole[3]*1.5,hole[3]*4,d)-hole[2]*np.exp(-(d/hole[3])**1.4)
        Q=np.stack([X,Y,Z],-1).transpose(1,0,2); G.grid(Q,np.zeros(Q.shape[:2]+(2,)),f,cell=max(r[0]*px,.03),soft=True)
    G.build('sea'); m=bpy.data.materials['paint'].copy(); m.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value=.62; m.node_tree.nodes['Principled BSDF'].inputs['Specular IOR Level'].default_value=0.; bpy.data.objects['sea'].data.materials[0]=m
    for c in foam: lk.foam_ring(c,h,ex,ey,P[-1]*.6,hole)
def longship(at,yaw,heel=0.,L=SHIP,pitch=0.,black=False):
    """the approved Dalbry longship (105 studs) from the ships' own game model"""
    if 'LSHIP' not in globals():
        old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath='/tmp/m/longship.glb'); globals()['LSHIP']=[o for o in bpy.data.objects if o not in old]
        for o in list(LSHIP):
            if any(k in o.name for k in ('Furled','Stump','Mended','Hides')): bpy.data.objects.remove(o); LSHIP.remove(o)
        src=LSHIP
    else: src=[]; [src.append(o.copy()) or bpy.context.collection.objects.link(src[-1]) for o in LSHIP if o.type=='MESH']
    from mathutils import Matrix
    W=Matrix.Translation(Vector(at))@Matrix.Rotation(math.radians(yaw-90),4,'Z')@Matrix.Rotation(math.radians(-pitch),4,'X')@Matrix.Rotation(math.radians(heel),4,'Y')@Matrix.Scale(L/105.,4)
    for o in src:
        if o.type!='MESH': continue
        if 'loc' not in o: o['loc']=[x for r in o.matrix_world for x in r]
        m=Matrix([list(o['loc'])[k*4:k*4+4] for k in range(4)]); o.parent=None; o.matrix_world=W@m
        if black:                                                          # only the outline, against the light behind it
            if 'tar' not in bpy.data.materials: t=bpy.data.materials.new('tar'); t.use_nodes=True; b=t.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value=(.004,.004,.005,1); b.inputs['Specular IOR Level'].default_value=0.
            for k in o.material_slots: k.material=bpy.data.materials['tar']
def pour(pal,hd,hr,rot_=0.):
    """the sea bending over the edge of the throat: one thick dark sheet that tears into strands as it falls"""
    P=ramp(pal); zw=lambda r:-hd*np.exp(-(r/hr)**1.4); pr=curve([(13.0,0,zw(13.0)+.03,1),(12.2,0,zw(12.2)+.02,1),(11.55,0,zw(11.55)-.10,1),(11.1,0,-4.95,1),(10.85,0,-6.0,1),(10.7,0,-8.,1),(10.6,0,-10.5,1),(10.5,0,-13.,1)],40)[:,:3]; th=np.linspace(0,2*np.pi,360,endpoint=False); T,I=np.meshgrid(th,np.arange(40)); s=I/39.; fo_=np.sin(T*11+1.5*np.sin(T*3))+.6*np.sin(T*27+2*np.sin(T*5))+.4*np.sin(T*53)
    r=pr[I,0]+.20*fo_*ss(.15,.6,s); z=pr[I,2]; Q=np.stack([r*np.cos(T),r*np.sin(T),z],-1)
    def f(p,x,n):
        s_=x[:,0]; an=np.arctan2(p[:,1],p[:,0]); u,v=np.cos(an)*12,np.sin(an)*12; q=np.stack([u,v,p[:,2]*.10],1); n1=.5*wob(q,.9)+.6*wob(q,2.1,1)+.5*wob(q,4.6,3); th_=1.9-2.35*ss(.42,.95,s_); torn=n1>th_; ed=ss(.55,.0,th_-n1)*ss(.40,.62,s_); st=wob(np.stack([u,v,p[:,2]*.05],1),3.,5); t=.20+.16*st+.10*ss(.05,.25,s_)*ss(.45,.25,s_); c=tone(P[:-1],np.clip(t,0,1)); k=(.75*ed+.30*ss(.60,1.,s_)*(st>.1))[:,None]; return c*(1-k)+P[-1]*.62*k,np.where(torn,-1.,0.)
    G=Mesh(); G.grid(Q,np.stack([s,T],-1),f,close=True,both=True,cell=.10,soft=True); G.build('pour')
def crest(x,y,h,E,rg=6.):
    """the nearest wave from which the ship is seen from the camera, not hidden in a trough"""
    sw=lambda X,Y:swell(X,Y,h)/(1+(np.hypot(X-E[0],Y-E[1])/170)**2); b=(-9e9,x,y); t=np.linspace(.05,.985,160)
    for dx in np.arange(-rg,rg+.1,1.):
        for dy in np.arange(-rg,rg+.1,1.):
            X,Y=x+dx,y+dy; z=float(sw(np.array(X),np.array(Y)))+.12; cl=float(np.min(E[2]+(z-E[2])*t-sw(E[0]+(X-E[0])*t,E[1]+(Y-E[1])*t))); q=min(cl,.15)*8+z*.5-.04*math.hypot(dx,dy)
            if q>b[0]: b=(q,X,Y)
    return b[1],b[2]
def boat(x,y,yaw,h,E,heel=0.,L=SHIP,dz=0.): x,y=crest(x,y,h,E) if h>.5 else (x,y); d=math.hypot(x-E[0],y-E[1]); z=float(swell(np.array(x),np.array(y),h))/(1+(d/170)**2)+dz-.10; longship((x,y,z+.02),yaw,heel,L); a=math.radians(yaw); lamp(V(x-math.cos(a)*L*.42,y-math.sin(a)*L*.42,z+L*.22),18,(1.,.62,.3),.05)
def lamp(p,power,col,r=.6): l=bpy.data.lights.new('p','POINT'); l.energy=power; l.color=tuple(col); l.shadow_soft_size=r; o=bpy.data.objects.new('p',l); o.location=p; bpy.context.collection.objects.link(o)
def sun(el,az,power,col): l=bpy.data.lights.new('k','SUN'); l.energy=power; l.color=col; l.angle=.15; o=bpy.data.objects.new('k',l); o.rotation_euler=(math.radians(90-el),0,math.radians(az)); bpy.context.collection.objects.link(o)
# ---------- drawing, then weather
def pixels(path):
    im=bpy.data.images.load(path,check_existing=False); im.colorspace_settings.name='Non-Color'; w,h=im.size; a=np.empty(w*h*4,'f'); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(h,w,4)[::-1,:,:3].copy()
def fbm(u,v,seed=0,o=5):
    r=np.random.default_rng(seed); out=0; am=.5
    for k in range(o): g=r.random((64,64),dtype='f'); out=out+am*mc(g,[(v*2**k)%64,(u*2**k)%64],order=1,mode='grid-wrap'); am*=.5
    return out
def cine(path,pos,look,lens,res,c,samples=28):
    sc=bpy.context.scene; cd=bpy.data.cameras.new('c'); cd.lens=lens; cd.clip_end=5000; o=bpy.data.objects.new('c',cd); bpy.context.collection.objects.link(o); o.location=pos; q=(Vector(look)-Vector(pos)).to_track_quat('-Z','Y'); q=q@__import__('mathutils').Quaternion((0,0,1),math.radians(c.get('roll',0))); o.rotation_mode='QUATERNION'; o.rotation_quaternion=q; sc.camera=o; R=np.array(q.to_matrix())
    sc.render.engine='CYCLES'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.cycles.max_bounces=2; sc.cycles.diffuse_bounces=0; sc.render.resolution_x,sc.render.resolution_y=res; sc.view_settings.view_transform='Raw'; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.image_settings.color_depth='32'; sc.render.filepath=f'/tmp/m/_c{os.getpid()}.exr'; bpy.ops.render.render(write_still=True); C=pixels(f'/tmp/m/_c{os.getpid()}.exr')
    m=bpy.data.materials.new('d'); m.use_nodes=True; nt=m.node_tree; e=nt.nodes.new('ShaderNodeEmission'); cam=nt.nodes.new('ShaderNodeCameraData'); nt.links.new(cam.outputs['View Distance'],e.inputs['Strength']); nt.links.new(e.outputs[0],[n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'][0].inputs[0])
    for ob in list(bpy.data.objects):
        if ob.name.startswith('foam'): ob.hide_render=True
    sc.view_layers[0].material_override=m; sc.cycles.samples=1; sc.cycles.use_denoising=False; bpy.data.worlds['w'].node_tree.nodes['Background'].inputs[1].default_value=0; sc.render.filepath=f'/tmp/m/_d{os.getpid()}.exr'; bpy.ops.render.render(write_still=True); D=pixels(f'/tmp/m/_d{os.getpid()}.exr')[...,0]; [os.remove(f'/tmp/m/_{k}{os.getpid()}.exr') for k in 'cd']
    np.savez('/tmp/m/_raw_%s.npz'%os.path.basename(path)[:-4],C=C.astype('f2'),D=D.astype('f4'),R=R,pos=np.array(pos,float),lens=lens); weather(path,C,D,R,np.array(pos,float),lens,c)
def weather(path,C,D,R,pos,lens,c):
    from PIL import Image,ImageDraw
    H,W=D.shape; x=(np.arange(W)+.5)/W-.5; y=(.5-(np.arange(H)+.5)/H)*H/W; X,Y=np.meshgrid(x,y); ray=X[...,None]*R[:,0]+Y[...,None]*R[:,1]-(lens/36)*R[:,2]; ray/=np.linalg.norm(ray,axis=-1,keepdims=True); sky=D<=1e-3; d=np.where(sky,1e5,D); el=ray[...,2]; s_=unit(V(*c['glowdir'])); g=np.clip(ray@s_,0,1)
    lo,hi,gc=hx(c['lo']),hx(c['hi']),hx(c['glow'])
    def air(e): t=np.clip(e/c.get('top',.55),0,1)[...,None]; return lo*(1-t)+hi*t+gc*(c.get('gk',.6)*g**c.get('gp',14)+c.get('gw',.25)*g**3)[...,None]
    S=air(np.maximum(el,0)); e_=np.maximum(el,.02)+.10; u=ray[...,0]/e_*c.get('cs',2.2)+30; v=ray[...,1]/e_*c.get('cs',2.2)+30; n=fbm(u+c.get('t',0)*.012+1.5*fbm(u*.5,v*.5,9,3),v,c.get('seed',1),6); cl=np.clip((n-.42)/.25,0,1)*np.clip(el*9,0,1); S=S*(1-c.get('ck',.55)*cl)[...,None]+gc[None,None]*(.12*c.get('gw',.25)*np.clip(1-np.abs(cl-.35)*4,0,1)*g**2)[...,None]
    if 'bolt' in c:
        ss_=2; im=Image.new('L',(W*ss_,H*ss_)); dr=ImageDraw.Draw(im); rg=np.random.default_rng(c['bolt'][-1])
        def arc(p,ang,ln,w):
            for _ in range(int(ln)):
                a=ang+rg.normal()*.55; l=H*rg.uniform(.012,.035)*ss_; q=(p[0]+math.sin(a)*l,p[1]+math.cos(a)*l); dr.line([p,q],fill=255,width=max(1,int(w*ss_*H/1000))); p=q
                if w>1.2 and rg.random()<.13: arc(p,ang+rg.choice([-1,1])*rg.uniform(.4,1.1),ln*.35,w*.45)
        for bx,by,an,ln in c['bolt'][0]: arc((bx*W*ss_,by*H*ss_),an,ln,4.2)
        B=np.asarray(im.resize((W,H),Image.LANCZOS),'f')/255; Bg=B*1.5+gf(B,H*.004)*1.6+gf(B,H*.02)*2.2+gf(B,H*.09)*5; S=S+Bg[...,None]*hx('#cfd8ff')*.8
    P=pos+ray*np.minimum(d,3000)[...,None]; mist=fbm(P[...,0]*.05+20,P[...,1]*.05+P[...,2]*.09+20,5,4)-.45; z=np.maximum(P[...,2],0); zc=max(pos[2],0); D0,DD,Hh,lowk=c['fog']
    if 'surf' in c or 'whirl' in c: P0=np.where(sky[...,None],0,P); nn=np.cross(np.gradient(P0,axis=1),np.gradient(P0,axis=0)); flat=gf((np.abs(nn[...,2])/np.maximum(np.linalg.norm(nn,axis=-1),1e-9)>.72).astype('f'),1.)      # only what lies flat is water
    if 'pit' in c: kr=ss(13.2,9.2,np.hypot(P[...,0],P[...,1]))*~sky; C=C*np.exp(np.minimum(P[...,2]-c['pit'],0)/c['pitk']*kr)[...,None]      # the gullet runs down into black
    if 'whirl' in c:                                                                       # foam drawn a pixel at a time on the water the depth picture shows
        hd,hr,hc=c['whirl']; wt=c.get('t',0)*.11; u,v=P[...,0]*math.cos(wt)-P[...,1]*math.sin(wt),P[...,0]*math.sin(wt)+P[...,1]*math.cos(wt); r_=np.hypot(u,v); zw=-hd*np.exp(-(r_/hr)**1.4); on=(np.abs(P[...,2]-zw)<.35+.5*ss(20,50,r_))&(r_>hc-.4)&~sky&(d<400); th=np.arctan2(v,u); L=np.log(np.maximum(r_,1)); q=th/(2*np.pi)
        cu,cv=np.cos(th+L*1.9)*r_,np.sin(th+L*1.9)*r_; n1=fbm(cu*.10+30,cv*.10+30,21,4); n2=fbm(u*.55+60,v*.55+60,22,4); n3=fbm(u*1.8+90,v*1.8+90,23,3)
        def tr(x): return 1-np.abs(((x)%1)*2-1)
        a_=np.maximum(ss(.80,.97,tr(q*3+L*1.8+.55*(n1-.5)))*ss(.42,.72,n2*.6+n3*.45),.55*ss(.82,1.,tr(q*7+L*4.2+.8*(n1-.5)))*ss(.50,.72,n2*.55+n3*.45)); a_=np.maximum(a_,.9*ss(hc+2.6,hc,r_+2.2*(n2-.5))*ss(.35,.6,n3)); a_=a_*ss(75,24,r_)*on*flat*c.get('wk',1.)
        C=C*(1-a_[...,None]*.9)+np.array([.30,.30,.285])*a_[...,None]*.55; 
    fm=0.
    for (cx,cy,rx,ry,hh) in c.get('surf',()):                                              # where a body breaks the sea: foam, water running off, mist at the foot
        ux,uy=(P[...,0]-cx)/rx,(P[...,1]-cy)/ry; e=np.hypot(ux,uy); nr=(e<3.2)&~sky
        if not nr.any(): continue
        i_,j_=np.where(nr.any(1))[0],np.where(nr.any(0))[0]; Q=(slice(i_[0],i_[-1]+1),slice(j_[0],j_[-1]+1)); P_=P[Q]; ux,uy,e,near,d_=ux[Q],uy[Q],e[Q],nr[Q],d[Q]      # only the pixels round it
        z_=P_[...,2]; zw=swell(P_[...,0],P_[...,1],c['sea'])/(1+(d_/170)**2); wat=(np.abs(z_-zw)<.30)&(flat[Q]>.5); th=np.arctan2(uy,ux)
        n2=fbm(P_[...,0]*.55+60,P_[...,1]*.55+60,31,4); n3=fbm(P_[...,0]*2.2+90,P_[...,1]*2.2+90,32,4); a_=ss(1.95,1.0,e+1.1*(n2-.5))*ss(.30,.52,n3*.6+n2*.4+.22*ss(1.5,1.,e)); a_=np.maximum(a_,.7*ss(3.,1.4,e)*ss(.93,1.,1-np.abs(((e*2.2+1.4*n2)%1)*2-1))*ss(.45,.6,n3))*near*wat
        lat=P_@R[:,0]; n4=fbm(lat*1.5+400,z_*.07+40+c.get('t',0)*.45,33,4); a2=near&~wat&(e<1.5)&(z_<hh); a2=a2*ss(hh,.0,z_+hh*.9*(fbm(lat*.6+400,z_*0+20,34,3)-.35))*ss(.46,.66,n4)*c.get('run',.6); a_=np.maximum(a_,a2)[...,None]
        C[Q]=C[Q]*(1-a_)+a_*lo*c.get('fw',1.05)
        if np.ndim(fm)==0: fm=np.zeros(sky.shape)
        fm[Q]=np.maximum(fm[Q],near*c.get('mist',.62)*np.exp(-np.maximum(z_,0)/(hh*.42))*ss(2.9,.8,e)*(.45+1.1*fbm(P_[...,0]*.12+P_[...,2]*.1+10,P_[...,1]*.12+P_[...,2]*.16+10,35,4)))
    dens=(1+lowk*np.exp(-z/Hh)*(1+2.2*mist)); f=1-np.exp(-np.maximum(np.minimum(d,3000)-D0,0)/DD*np.clip(dens,.05,None)); f=np.where(sky,0,f)[...,None]; f=f*np.exp(np.minimum(P[...,2]-c['pit'],0)/3*kr)[...,None] if 'pit' in c else f; f=f*(1-.62*ss(12.9,12.0,np.hypot(P[...,0],P[...,1]))*ss(-3.6,-4.6,P[...,2])*(~sky))[...,None] if 'whirl' in c else f; F=air(np.maximum(el,.0)*.6)*c.get('fk',1.)
    f=1-(1-f)*(1-np.clip(fm,0,.9)[...,None]) if 'surf' in c else f
    lum=np.maximum(C.max(-1)-c.get('th',.55),0); br=C*(lum/(lum+.25))[...,None]*~sky[...,None]; out=np.where(sky[...,None],S,C*(1-f)+F*f)
    for s,k in ((H*.004,.5),(H*.018,.45),(H*.06,.55),(H*.16,.5)): out=out+np.stack([gf(br[...,i],s) for i in range(3)],-1)*k*c.get('bloom',1.)
    rg=np.random.default_rng(c.get('rs',3))
    for n_,ln,w,a,ang in c.get('rain',()):
        im=Image.new('L',(W,H)); dr=ImageDraw.Draw(im)
        for _ in range(int(n_*W/1500)): px,py=rg.uniform(-.1,1.1)*W,rg.uniform(-.1,1.1)*H; l=ln*H*rg.uniform(.5,1.4); dr.line([(px,py),(px+math.sin(ang)*l,py+math.cos(ang)*l)],fill=int(rg.uniform(60,255)),width=max(1,round(w*H/1000)))
        q=gf(np.asarray(im,'f')/255,.6*H/1000*max(w*.6,1)); out=out+q[...,None]*a*(lo*.8+.05)
    out*=c.get('exp',1.); vg=1-c.get('vig',.45)*np.clip(((X/.5)**2+(Y/(.5*H/W))**2)/2,0,1)**1.4; out=out*vg[...,None]; out=np.clip(out,0,None); out=out*(1+out/2.2**2)/(1+out); s=np.where(out<=.0031308,out*12.92,1.055*np.maximum(out,1e-6)**(1/2.4)-.055); s=s+rg.normal(0,.011,(H,W,1)); Image.fromarray((np.clip(s,0,1)*255).astype('u1')).save(path)
# ---------- the five, met
RAIN=[(500,.05,1,.10,.22),(160,.10,1.6,.12,.24),(30,.22,3,.07,.26)]
LABCAM=((6,-37,8.0),(-.5,0,4.6),21)
def scene(who,view_,k):
    M=None; res=lambda w,h:(int(w*k),int(h*k))
    if who=='lotan':
        import lotan; lk.EYEK=.42; keep=lambda gl,p:((np.abs(gl-.5)<.02)|(np.abs(gl-.3)<.02)|((np.abs(gl-.85)<.02)&(wob(p,.35)>.0)),np.where(np.abs(gl-.5)<.02,1.6,np.where(np.abs(gl-.3)<.02,1.,.55))); M=Dark('#5d6675',.22,.004,.20,1.15,keep)
        c=dict(lo='#5f6878',hi='#10141d',glow='#9fb0cf',glowdir=(-.35,1,.10),top=.6,gk=.35,gp=7,gw=.30,sea=1.35,surf=[(-4.5,2.5,5.6,4.8,11),(20.6,32,4.6,4.4,8),(40.4,31.4,4.6,4.4,8),(59.5,16,3.0,2.8,7)],fog=(52,250,11,1.8),ck=.75,cs=1.7,seed=4,rain=RAIN,exp=1.25,bolt=([(.66,-.02,.10,22),(.17,-.02,-.12,15)],7)); heaven('#6b7688','#20242e',(20,0),0.,amb=.28); bpy.data.objects['s'].data.energy=.0; sun(24,-160,3.2,(.80,.88,1.)); sun(28,38,1.5,(.75,.84,1.))
        if view_=='hero': E,T_,ln=(47,-58,2.2),(13,-3,20),29; B=(28,-25); T,X=lotan.build(M,lotan.HUNT,(B[0],B[1],4),(1,-.38,-.40),44,pads=1.)
        else: E,T_,ln=(35,-38,20),(19.5,-4,31.),36; B=(29,-20); T,X=lotan.build(M,lotan.HUNT,(35,-38,20),(1,-.45,-.36),44)
        M.build('lotan'); water('#05080c #0a1118 #131d27 #253340 #aebac4',E,T_,1.35,[(-4.5,2.5,5.6,4.8),(20.6,32,4.6,4.4),(40.4,31.4,4.6,4.4),(59.5,16,3.0,2.8)]); boat(*B,205,1.35,E,heel=9)
    if who=='kishar':
        import kishar; lk.EYEK=.25; M=Dark('#6a6459',.25,.004,.17,1.2,lambda gl,p:(np.abs(gl-.5)<.02,.45),1.3)
        c=dict(lo='#8d8b84',hi='#2c2f33',glow='#cfc6b2',glowdir=(-.5,1,.16),top=.6,gk=.45,gp=10,gw=.35,sea=1.1,surf=[(19.7,-16.7,5.4,5.0,8),(16.6,16.7,5.4,5,8),(-16.9,-16.7,5.4,5,8),(-13.5,16.7,5.4,5,8)],fog=(64,330,10,1.7),ck=.5,cs=1.3,seed=11,exp=1.05,rain=[(260,.03,1,.05,.1)]); heaven('#8b8a86','#3a3d42',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(20,-155,2.6,(1.,.95,.86)); sun(30,40,1.5,(.9,.92,1.))
        FT=[(f[0],f[1],3.0,3.0,6) for f in kishar.feet()]; c['surf']=FT; F_=kishar.world((26,0,23)); E,T_,ln=((44,-80,2.2),(26,-4,22),23) if view_=='hero' else (tuple(F_+V(9,-31,-5.)),tuple(F_+V(1.,0,1.)),32)
        kishar.build(M,kishar.local(E)); M.build('kishar'); o=bpy.data.objects['kishar']; o.rotation_euler=(0,0,math.radians(kishar.YAW)); o.location=tuple(kishar.AT); water('#070a0a #0f1515 #1b2423 #37423f #b9bcb2',E,T_,1.1,[f[:4] for f in FT]); boat(33,-43,200,1.1,E,heel=7); lamp(F_+V(5,-15,3),5200,(.95,.92,.85),3.)
    if who=='shaqum':
        import shaqum as Q_; lk.EYEK=1.; M=Dark('#7f868c',.34,.005,.36,1.35,None,.25); Q_.ICE=ramp('#141b21 #28333b #48555d #6d7a81 #8c979c #a5adb0 #b9bfc1')
        c=dict(lo='#7d868d',hi='#1d2329',glow='#b9c8d2',glowdir=(-.42,1,.42),top=.6,gk=.3,gp=8,gw=.3,sea=.45,fog=(60,230,12,1.5),ck=.45,cs=1.2,seed=6,exp=1.05,rain=[(1500,.004,2,.30,1.2),(500,.012,3,.22,1.25),(60,.03,7,.12,1.3)]); heaven('#7d868d','#2a3036',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(22,-150,2.4,(.86,.93,1.)); sun(30,60,2.4,(.85,.92,1.))
        if view_=='long':                                                                   # from the air: the ship in the open lane, and how far he goes on under the ice
            Q_.PLW=.55; E,T_,ln=(16,-140,92),(2,44,0),27; T=Q_.build(M,Q_.LONG,(.80,-.42,-.42),V(*E)); M.build('shaqum'); H=Q_.crossings(T); water('#060b10 #0c141b #15202a #24323d #aab6bd',E,T_,.12,[],far=260); Q_.sheet_(H,*Q_.shade(T),E,T=T); c.update(fog=(215,300,14,.6),sea=.12,vig=.35,exp=1.22,rain=[(1200,.003,2,.22,1.2)]); m_,w_=Q_.lead(np.array(39.)); boat(39,float(m_)-.4,176,.12,E,heel=2); lamp((41,-50,18),5200,(.9,.95,1.),2.)
        elif view_=='wait':                                                                 # the moment before
            Q_.PLW=.3; E,T_,ln=(1.5,-66,8.4),(3.2,-40,2.0),27; Q_.tips(M,(-2.5,-49.5)); M.build('shaqum'); water('#060b10 #0c141b #15202a #24323d #aab6bd',E,T_,.12,[],far=60); Q_.sheet_([(-2.5+x,-49.5,.80) for x in (-3.6,-1.9,0,1.8,3.7)],None,None,E,fine=.07); c.update(fog=(40,120,10,.8),sea=.12,exp=1.1); m_,w_=Q_.lead(np.array(10.)); boat(10,float(m_)+.6,196,.12,E,heel=0); lamp((10,-45,9),900,(.9,.95,1.),2.)
        else:
            E,T_,ln=((46,-66,4.2),(13,-5,18.8),25) if view_=='hero' else ((33,-46,9),(20.,-21,17.5),27); T=Q_.build(M,Q_.UP,(.30,-.24,-.92),V(*E),None if view_=='hero' else 120.,back=V(*E)-V(19,-20,20)); M.build('shaqum'); H=Q_.crossings(T); water('#070b0f #0f161c #1a242c #35444e #c3ced4',E,T_,.45,[],far=62); Q_.shore(E,T_,50.,H,*Q_.shade(T),T=T); boat(28.5,-34,203,.45,E,heel=6); c['surf']=[(H[0][0],H[0][1],6.5,6.5,17),(H[1][0],H[1][1],6.,6.,11),(H[2][0],H[2][1],6.,6.,11)]; c['run']=.55; c['fw']=1.15
    if who=='nuru':
        import nuru; lk.EYEK=.95; lk.WET=1; M=Dark('#5b5560',.24,.003,.20,1.2,lambda gl,p:((gl>.99)|(np.abs(gl-.5)<.02),np.where(gl>.99,2.6,.20)),1.2)
        c=dict(lo='#2f3440',hi='#07080c',glow='#4f6470',glowdir=(-.4,1,.06),top=.5,gk=.25,gp=9,gw=.35,sea=.8,fw=1.3,surf=[(0,1,15,9,8),(18,-22,4,4,6),(50,-10,4.4,3.4,7),(20,-6,9,8,5)],fog=(50,210,12,1.8),ck=.6,cs=1.4,seed=8,exp=1.35,th=.8,bloom=1.25); heaven('#30353f','#0d0e13',(20,0),0.,amb=.30); bpy.data.objects['s'].data.energy=0; sun(16,-160,1.3,(.75,.86,1.))
        E,T_,ln=((44,-70,2.6),(17,-4,20),24) if view_=='hero' else ((29,-28,23),(8,-4,7.5),28); g=hx('#a9f2d8')
        A=[(a,r*1.12) for a,r in nuru.ARMS]; A[0]=([(27,-13,3),(34,-22,14),(35,-27,27),(29,-28,36),(23,-24,35)],2.7); A[4]=([(34,-8,-2),(47,-12,1),(56,-19,12),(57,-25,25),(51,-27,33)],2.7); nuru.LAMPS[0]=([(12,-9,28),(15,-20,39),(24,-26,40),(31,-28,31)],1.7); pass
        if view_=='hero': nuru.build(M,(-3,2,17),-31,0,A,nuru.LAMPS,(44,-50,2)); M.build('nuru')
        else:                                                                               # straight into the beak: the arms opened to both sides
            at=V(-3,2,21); W=rot(-31,0); H=at+W@V(9.5,0,-10.2); Fw,Ri=W@V(1,0,0),W@V(0,1,0); q=lambda a,b,z:tuple(H+Fw*a+Ri*b+V(0,0,z)); A=[]
            for i in range(7): s=1 if i%2 else -1; w=(1,1,.86,.86,.7,.7,.95)[i]; zz=(1.5,2.5,-4,-3,-9,-8,-12)[i]; A.append(([q(4,s*5*w,-5+zz*.3),q(9,s*13*w,-6+zz*.7),q(13,s*19*w,-3+zz),q(13,s*(21+3*math.sin(i*2))*w,5+zz),q(9,s*20*w,11+zz)],2.3-.1*i))
            nuru.LAMPS[:]=[([q(-2,-6,12),q(6,-10,17),q(13,-11,15),q(16,-10,11)],1.5),([q(-3,6,12),q(4,12,18),q(9,16,17),q(11,17,13)],1.2)]; E=tuple(H+Fw*32-Ri*17+V(0,0,-1.5)); T_=tuple(H+Fw*3.5+V(0,0,-1.5)); ln=32; nuru.build(M,tuple(at),-31,0,A,nuru.LAMPS,E); M.build('nuru')
        for (a,r) in nuru.LAMPS: q=V(*a[-1])+V(0,0,-r*1.75); lamp(q+V(0,0,-r*2.6),9000 if r>1.5 else 6500,g,1.); lamp(q+V(-4,-4,-2),2500,g,1.)
        if view_=='face': lamp(H+Fw*17+Ri*-15+V(0,0,13),4200,g,1.2)
        water('#04060a #0a0e14 #141b24 #26323c #9fb4b2',E,T_,.8,[] if view_=='face' else [(0,1,15,9),(18,-22,4,4),(50,-10,4.4,3.4),(20,-6,9,8)]); boat(38,-33,200,.8,E,heel=4)
    if who=='labbu':
        import labbu; labbu.BARE=1; labbu.SKIP={(5,1)} if view_=='hero' else (); lk.EYEK=.6; M=Dark('#645e57',.24,.003,.19,1.25,lambda gl,p:(((np.abs(gl-.7)<.02)&(p[:,2]>-20))|(np.abs(gl-.5)<.02),np.where(np.abs(gl-.7)<.02,.16,.12)),1.1); hero=view_=='hero'
        A8=[(17.6*math.cos(labbu.ang(i)),17.6*math.sin(labbu.ang(i)),3.3,3.3,4.5) for i in range(8)]
        c=dict(lo='#5b5a55',hi='#1b1e21',glow='#a39a86',glowdir=(-.1,1,.10),top=.6,gk=.5,gp=6,gw=.4,sea=.05,surf=A8 if hero else [],mist=.12,run=.4,fw=.6,fog=(36,130,6,1.0) if hero else (47,110,5,.8),ck=.6,cs=1.3,seed=3,exp=1.2,rain=RAIN[:2]); heaven('#76756f','#33373b',(20,0),0.,amb=.32); bpy.data.objects['s'].data.energy=0; sun(24,-165,2.2,(1.,.94,.85)); sun(52,30,2.4,(.85,.92,1.))
        E,T_,ln=LABCAM if hero else ((12,-34,34),(0,2,-1),30); labbu.build(M,(10,-24,8)); M.build('labbu'); bpy.data.objects['labbu'].location.z=-6.6 if hero else -4.2; lamp((0,0,-12 if hero else -14),23000 if hero else 7000,hx('#ffa27c'),2.)
        c.update(dict(exp=.95,lo='#4a4944',hi='#121417',glow='#8f8878',run=.25,pit=-9.,pitk=6.,whirl=(8.,15.,15.)) if hero else dict(pit=-3.,pitk=5.,exp=.72,lo='#45443f',hi='#141618',glow='#6f6a5d'))
        if hero: water('#060a0b #0d1516 #182324 #31403f #b4bab0',E,T_,.5,[],hole=(0,0,8.,15.,11.5),px=.0050); pour('#060a0b #0d1516 #182324 #31403f #b4bab0',8.,15.); longship((2.1,-11.1,-3.4),152,-10,L=SHIP,pitch=32,black=True)
    if view_=='face': c.pop('surf',0)
    if who=='nuru' and view_=='face': c['exp']*=.62
    if view_=='face': c['exp']=c.get('exp',1.)*1.4; sun(30,E[0]and math.degrees(math.atan2(E[0]-T_[0],-(E[1]-T_[1])))+35,1.4,(.9,.95,1.))
    print('triangles',M.tris,{o.name:len(o.data.polygons) for o in bpy.data.objects if o.type=='MESH' and len(o.data.polygons)>2e5}); cine(f'/tmp/m/d_{who}_{view_}.png',E,T_,ln,res(1920,1080) if view_ in('hero','long','wait') else res(1200,800),c)
if __name__=='__main__': t0=time.time(); scene(sys.argv[1],sys.argv[2],float(sys.argv[3])); print(round(time.time()-t0))
