import bpy,json,sys,math,random,os,glob,numpy as np,mathutils as M
which=sys.argv[1]; random.seed(5+ord(which[0])); R=random.random; G=random.gauss
W='/mnt/project-files/world-surfaces/woods-v2/'
bpy.ops.wm.read_factory_settings(use_empty=True); S=bpy.context.scene
V=M.Vector
# --- meshes by colour: everything one mesh with colours on its faces (x right, y away from the eye, z up)
class Me:
    def __init__(s): s.v=[];s.f=[];s.c=[]
    def face(s,p,c): n=len(s.v); s.v+=[tuple(q) for q in p]; s.f.append(tuple(range(n,n+len(p)))); s.c.append(c)
    def done(s,name,smooth=False,both=True):
        me=bpy.data.meshes.new(name); me.from_pydata(s.v,[],s.f); a=me.color_attributes.new('c','FLOAT_COLOR','CORNER'); k=[]
        for f,c in zip(s.f,s.c): k+=[*c,1]*len(f)
        a.data.foreach_set('color',k); me.polygons.foreach_set('use_smooth',[smooth]*len(s.f)); me.materials.append(MAT); o=bpy.data.objects.new(name,me); S.collection.objects.link(o); return o
MAT=bpy.data.materials.new('m'); MAT.use_nodes=True; t=MAT.node_tree; b=t.nodes['Principled BSDF']; b.inputs['Roughness'].default_value=.95; b.inputs['Specular IOR Level'].default_value=.1
a=t.nodes.new('ShaderNodeVertexColor'); a.layer_name='c'; nz=t.nodes.new('ShaderNodeTexNoise'); nz.inputs['Scale'].default_value=2.2; nz.inputs['Detail'].default_value=8; nz.inputs['Roughness'].default_value=.7; mp=t.nodes.new('ShaderNodeMapRange'); mp.inputs[3].default_value=.66; mp.inputs[4].default_value=1.3
tc=t.nodes.new('ShaderNodeNewGeometry'); t.links.new(tc.outputs['Position'],nz.inputs['Vector']); mx=t.nodes.new('ShaderNodeVectorMath'); mx.operation='SCALE'; t.links.new(nz.outputs[0],mp.inputs[0]); t.links.new(a.outputs[0],mx.inputs[0]); t.links.new(mp.outputs[0],mx.inputs['Scale']); t.links.new(mx.outputs[0],b.inputs[0])
def vary(c,a=.1): k=1+a*G(0,1); return tuple(max(0,x*k*(1+.009*G(0,1))) for x in c)
def mix(a,b,t): return tuple(x*(1-t)+y*t for x,y in zip(a,b))
def block(m,x,y,z,w,d,h,c,bev=.07,rot=0,j=.03):
    """a stone with worn edges, front towards -y"""
    p=[]
    for sz in(0,1):
        for(sx,sy) in((0,0),(1,0),(1,1),(0,1)): p.append(V((x+w*sx+j*G(0,1),y+d*sy+j*G(0,1)*.6,z+h*sz+j*G(0,1))))
    cen=V((x+w/2,y+d/2,z+h/2)); Q=M.Matrix.Rotation(rot,3,'Y') if not isinstance(rot,M.Matrix) else rot
    p=[cen+Q@(q-cen) for q in p]
    f=[(0,1,5,4),(4,5,6,7),(1,2,6,5),(3,0,4,7),(2,3,7,6),(3,2,1,0)]
    def inn(i,fc): # towards the face's middle
        m0=sum((p[k] for k in fc),V())/4; return p[i]+(m0-p[i]).normalized()*bev*1.5
    nr=[]
    for fc in f:
        n=(p[fc[1]]-p[fc[0]]).cross(p[fc[3]]-p[fc[0]]).normalized(); q=[inn(i,fc)+n*0 for i in fc]; nr.append((fc,q,n))
    for fc,q,n in nr:
        m.face([a+n*bev for a in q],c)
        for i in range(4): a,b2=fc[i],fc[(i+1)%4]; m.face([p[a],p[b2],q[(i+1)%4]+n*bev,q[i]+n*bev],mix(c,(0,0,0),.12))
# ----- plants
def leafshape(m,at,n,down,s,c):
    """an ivy leaf: three lobes, folded a little along its rib"""
    n=n.normalized(); d=(down-n*down.dot(n)).normalized(); r=d.cross(n); L=lambda a,b2,h: at+r*a*s+d*b2*s+n*h*s
    o=L(0,-.12,.05); tip=L(0,.95,.02)
    for k in(-1,1):
        c2=vary(c,.08) if k>0 else mix(c,(0,0,0),.1); m.face([o,L(.62*k,.12,.16),L(.26*k,.42,.12)],c2); m.face([o,L(.26*k,.42,.12),tip],c2); m.face([o,L(.3*k,-.32,.1),L(.62*k,.12,.16)],mix(c2,(.3,.35,.15),.1))
def climber(m,x,z0,y,height,spread,dens=1,leaf=.55,inside=lambda x,z:True,cols=((.055,.105,.035),(.075,.13,.04),(.10,.145,.05)),old=(.16,.09,.04)):
    """ivy against a wall in the plane y: stems that fork upward, leaves like scales along them"""
    stems=[[x+G(0,.25),z0,G(0,.25),height*(.75+.35*R()),0] for _ in range(3)]; out=[]
    while stems:
        px,pz,a,l,g=stems.pop()
        while l>0:
            st=.28; nx,nz=px+math.sin(a)*st,pz+math.cos(a)*st
            if not inside(nx,nz): break
            w=.05*(1-g*.2); m.face([(px-w,y-.05,pz),(px+w,y-.05,pz),(nx+w,y-.06,nz),(nx-w,y-.06,nz)],(.10,.075,.05))
            t=(nz-z0)/height
            for _ in range(int(3*dens*(1.35-t*.7)+R())):
                q=V((nx+G(0,.34)*spread,y-.1-.22*R(),nz+G(0,.3))); 
                if inside(q.x,q.z): out.append((q,t))
            px,pz=nx,nz; a=a*.93+G(0,.16); l-=st
            if g<4 and R()<.13*(1.2-g*.2): stems.append([px,pz,a+random.choice((-1,1))*(.5+.5*R()),l*(.45+.4*R()),g+1])
    for q,t in out:
        c=random.choice(cols); c=mix(c,(.17,.20,.075),.55*R()*max(0,t)); 
        if R()<.035: c=old
        leafshape(m,q,V((G(0,.3),-1,.25+G(0,.25))),V((G(0,.35),0,-1)),leaf*(.55+.6*R())*(1.1-.4*t),vary(c,.16))
def hanger(m,x,y,z,l,leaf=.42,cols=((.07,.12,.04),(.10,.15,.05))):
    px,pz,py=x,z,y; ph=R()*6
    for i in range(int(l/.17)):
        nx=px+.05*math.sin(i*.35+ph)+G(0,.015); nz=pz-.17; m.face([(px-.025,py,pz),(px+.025,py,pz),(nx+.025,py,nz),(nx-.025,py,nz)],(.11,.08,.05))
        for k in(-1,1):
            if R()<.85: leafshape(m,V((nx+k*.12,py-.05-.08*R(),nz)),V((k*.5,-1,.3)),V((k*.6,0,-1)),leaf*(1.05-.6*i*.17/l)*(.7+.5*R()),vary(random.choice(cols),.15))
        px,pz=nx,nz
def moss(m,x,y,z,r,n=V((0,-1,0)),c=(.068,.09,.028),h=.4):
    """a cushion of short green points on a surface with normal n"""
    n=n.normalized(); u=n.orthogonal().normalized(); w=n.cross(u); o=V((x,y,z)); N=9
    rim=[r*(.75+.4*R()) for _ in range(N)]; P=lambda i,k:o+(u*math.cos(i/N*6.283)+w*math.sin(i/N*6.283))*rim[i%N]*k+n*r*h*math.sqrt(max(0,1-k*k))
    for i in range(N):
        cc=vary(mix(c,(0,0,0),.35),.1); m.face([P(i,1),P(i+1,1),P(i+1,.6),P(i,.6)],cc); m.face([P(i,.6),P(i+1,.6),o+n*r*h],cc)
    for _ in range(int(40+420*r*r)):
        k=math.sqrt(R()); a=R()*6.283; q=o+(u*math.cos(a)+w*math.sin(a))*r*k*.95+n*r*h*math.sqrt(max(0,1-k*k))*.97; s=.02+.02*R(); d=(u*G(0,1)+w*G(0,1)).normalized(); m.face([q-d*s,q+d*s,q+n*(.035+.045*R())+d*G(0,.03)+V((0,0,.015))],vary(mix(c,(.17,.19,.055),R()*.6),.18))
def mossline(m,x,y,z,l,n,size=.15,c=(.068,.09,.028),yo=None):
    "moss filling a joint: small cushions in a row that swells and thins"
    a=x; ph=R()*6
    while a<x+l:
        k=.55+.45*math.sin((a-x)*2.1+ph); rr=size*(.45+.75*k*R()+.25*k); moss(m,a,y,z+G(0,.03),rr,n,vary(c,.1),h=.32); a+=rr*(.95+.5*R())
def tuft(m,x,y,z,h,n=14,c0=(.05,.075,.025),c1=(.19,.205,.085),lean=.45):
    for _ in range(n):
        a=R()*6.283; l=h*(.55+.6*R()); w=.035+.02*R(); d=V((math.cos(a),math.sin(a)*.6-.25,0))*lean*l*(.4+.8*R()); s=V((-math.sin(a),math.cos(a),0))*w; b0=V((x+G(0,.06),y+G(0,.04),z)); m1=b0+d*.35+V((0,0,l*.62)); c=vary(mix(c0,c1,.35),.12); c2=vary(mix(c0,c1,1),.15)
        m.face([b0-s,b0+s,m1+s*.7,m1-s*.7],c); m.face([m1-s*.7,m1+s*.7,b0+d+V((0,0,l*(1-.18*R())))],c2)
def flower(m,x,y,z,c,s=.13,h=.35):
    m.face([(x-.012,y,z),(x+.012,y,z),(x+.02,y-.04,z+h)],(.10,.14,.05)); o=V((x+.01,y-.05,z+h))
    for i in range(5): a=i/5*6.283; b2=a+1.1; m.face([o,o+V((math.cos(a)*s,-.05,math.sin(a)*s)),o+V((math.cos(b2)*s,-.05,math.sin(b2)*s))],vary(c,.08))
def fern(m,x,y,z,s):
    for i in range(9):
        a=math.pi+R()*math.pi+.0; d=V((math.cos(a),math.sin(a)*.8,0)); l=s*(.7+.5*R()); pr=None
        for k in range(10):
            t=k/9; q=V((x,y,z))+d*l*t+V((0,0,l*(.95*t-.85*t*t)*1.2)); 
            if pr is not None:
                sd=d.cross(V((0,0,1))).normalized(); w=.24*l*math.sin(math.pi*min(1,t*.9+.1))
                for e in(-1,1): m.face([pr,q,pr+(q-pr)*.9+sd*e*w-V((0,0,w*.25))],vary((.085,.125,.04),.15))
            pr=q
def litter(m,n,x0,x1,y0,y1,cols):
    for _ in range(n): x,y=x0+(x1-x0)*R(),y0+(y1-y0)*R(); a=R()*6.28; s=.1+.14*R(); u=V((math.cos(a),math.sin(a),0))*s; w=V((-math.sin(a),math.cos(a),0))*s*.5; o=V((x,y,.03)); m.face([o-u,o+w+V((0,0,.05*R())),o+u,o-w],vary(random.choice(cols),.15))
from mathutils import noise as NO
def mat_moss(m,us,vs,pos,n,f,step=.09,c=(.066,.088,.027),h=.16):
    """one soft sheet of moss: pos(u,v) on the surface, f(u,v) 0..1 how thick; no edge stands up, nothing hovers"""
    U=np.arange(us[0],us[1],step); Vv=np.arange(vs[0],vs[1],step); n=n.normalized(); A={}
    def at(i,k):
        if (i,k) not in A:
            u=U[i]+step*.35*G(0,1); v=Vv[k]+step*.35*G(0,1); q=min(1,max(0,f(u,v))); A[i,k]=(pos(u,v)+n*(h*math.sqrt(q)*(.8+.35*R()) - (.03 if q<=0 else 0)),q)
        return A[i,k]
    for i in range(len(U)-1):
        for k in range(len(Vv)-1):
            if f(U[i],Vv[k])<=0 and f(U[i+1],Vv[k+1])<=0: continue
            P=[at(i,k),at(i+1,k),at(i+1,k+1),at(i,k+1)]; q=sum(p[1] for p in P)/4
            if q<=0: continue
            w=.5+.5*NO.noise(V((U[i]*.9,Vv[k]*1.3,3))); cc=mix(mix(c,(.055,.08,.022),.6*(1-w)),(.125,.135,.045),.45*w*q); cc=vary(cc,.13); m.face([p[0] for p in P],cc)
            if R()<.75*q:
                o=(P[0][0]+P[2][0])/2; d=(P[1][0]-P[0][0]).normalized()*.022; m.face([o-d,o+d,o+n*(.03+.05*R())+V((G(0,.02),0,.02))],vary(mix(cc,(.20,.22,.07),.4),.15))
def fbm(x,y,z=0): return .6*NO.noise(V((x,y,z)))+.3*NO.noise(V((x*2.3,y*2.3,z+5)))+.15*NO.noise(V((x*5.1,y*5.1,z+9)))
def wallmoss(m,J,amount,yo=lambda z:0,top=12,x0=-21,x1=21,bev=.09,seed=1,hang=.3):
    """moss on a wall: born in the level joints, creeping unevenly over the edge of the stone below"""
    import bisect
    L=sorted({round(z,3) for a,z,h,w in J}); ends={}
    for a,z,h,w in J: ends.setdefault(round(z,3),[]).append(a)
    for e in ends.values(): e.sort()
    rows={}
    for a,z,h,w in J: rows.setdefault(round(z,3),[]).append((a,w,z+h))
    def stone(u,v):
        i=bisect.bisect_right(L,v-.02)-1; return i>=0 and any(a-.06<u<a+w+.06 and v<t+.05 for a,w,t in rows[L[i]])
    def f(u,v):
        if not(stone(u,v) and stone(u-.14,v) and stone(u+.14,v)): return 0
        i=bisect.bisect_right(L,v)-1; lo=L[max(i,0)]; hi=L[min(i+1,len(L)-1)]
        dn=hi-v; up=v-lo; reach=hang*(.45+1.5*max(0,.5+fbm(u*1.1,hi*3,seed))); k=max(1-dn/reach,1-up/.13)
        e=ends[lo]; j=bisect.bisect(e,u); dx=min([abs(u-q) for q in e[max(0,j-1):j+1]] or [9]); k=max(k,(1-dx/.14)*.8)
        return min(1,k*1.5)*min(1,max(0,(amount(u,v)+.95*fbm(u*.33,v*.45,seed+20)-.5)*3.2)) if k>0 else 0
    def pos(u,v): i=max(0,bisect.bisect_right(L,v)-1); return V((u,yo(L[i])-bev+.02,v))
    mat_moss(m,(x0,x1),(0.02,top),pos,F+UP*.25,f,h=.13)
def creeper(m,x,z,y,ang,l,thick=.05,leaf=.4,dens=1.0,inside=lambda x,z:True,pull=-1,wander=.16,fork=.07,depth=0,bark=(.10,.072,.045),cols=((.06,.11,.035),(.08,.135,.042),(.12,.15,.05)),gap=0):
    """one shoot lying on the wall; ang 0 = up, pi = down; pull draws it down (-1) or up (1)"""
    px,pz=x,z; L0=l; yy=y; seg=.2; ph=R()*9
    while l>0:
        t=l/L0; ang+=G(0,wander); goal=0 if pull>0 else math.pi; ang+=.05*math.sin(ang-goal)*(-1 if pull<0 else -1)*(1 if pull else 0); nx,nz=px+math.sin(ang)*seg,pz+math.cos(ang)*seg
        if not inside(nx,nz): break
        w=thick*(.35+.65*t); sx,sz=math.cos(ang)*w,-math.sin(ang)*w; b1,b2=vary(bark,.12),vary(mix(bark,(0,0,0),.35),.1)
        for e,cc in((-1,b1),(1,b2)): m.face([(px,y-w*1.5,pz),(nx,y-w*1.5,nz),(nx+sx*e,y,nz+sz*e),(px+sx*e,y,pz+sz*e)],cc)
        bare=gap and NO.noise(V((ph,l*.5,0)))<gap-.5
        if not bare:
            for k in(-1,1):
                if R()<.62*dens: q=V((nx+math.cos(ang)*k*(.10+.14*R()),y-w-.05-.12*R(),nz-math.sin(ang)*k*(.10+.14*R()))); leafshape(m,q,V((G(0,.3),-1,.3+G(0,.2))),V((math.cos(ang)*k*.9,0,-.8)),leaf*(.45+.6*t)*(.7+.5*R()),vary(random.choice(cols),.16))
        if depth<2 and R()<fork*t: creeper(m,nx,nz,y,ang+random.choice((-1,1))*(.5+.6*R()),l*(.35+.4*R()),thick*.6,leaf*.85,dens,inside,pull,wander,fork*.7,depth+1,bark,cols,gap)
        px,pz=nx,nz; l-=seg
def trunkstem(m,x,z0,y,h,thick,lean=0):
    a=lean
    px,pz=x,z0; n=int(h/.25); ph=R()*6
    for i in range(n):
        nx=px+.07*math.sin(i*.55+ph)+a*.25; nz=pz+.25; w0,w1=thick*(1-.6*i/n),thick*(1-.6*(i+1)/n)
        for q in range(6):
            A,B=math.pi+q/6*math.pi,math.pi+(q+1)/6*math.pi; m.face([(px+math.cos(A)*w0,y+math.sin(A)*w0,pz),(px+math.cos(B)*w0,y+math.sin(B)*w0,pz),(nx+math.cos(B)*w1,y+math.sin(B)*w1,nz),(nx+math.cos(A)*w1,y+math.sin(A)*w1,nz)],vary((.13,.095,.062) if (i+q)%3 else (.09,.065,.042),.12))
        px,pz=nx,nz
    return px,pz
def man(x,y):
    m=Me(); D=(.018,.017,.019); 
    for q in((-.82,0,0,.78,.75,2,(.05,.035,.027)),(.04,0,0,.78,.75,2,(.05,.035,.027)),(-.85,-.1,1.9,1.7,.95,2,D),(-1.5,0,2,.6,.7,1.9,D),(.9,0,2,.6,.7,1.9,D),(-.95,.75,1.0,1.9,.25,3.2,(.09,.022,.018)),(-.5,-.05,3.95,1,1,1.0,(.28,.17,.11)),(-.57,0,4.35,1.14,1.15,.72,(.035,.02,.013))): block(m,x+q[0],y+q[1],q[2],*q[3:6],q[6],bev=.05,j=0)
    m.done('man')
st=Me(); gr=Me(); UP=V((0,0,1)); F=V((0,-1,0)); EYE=(0,-26,5.5); AIM=(0,0,6.2)
DAMP=[3.5,.5]
def damp(c,z): k=DAMP[1]*math.exp(-z/DAMP[0]); return mix(c,(.12,.135,.085),k)
def courses(x0,x1,z0,top,hs,ws,col,y=0,d=2.5,keep=lambda x,z,w,h:True,j=.05,bev=.09,shift=None):
    """courses of stones; gives the joints back"""
    J=[];z=z0;r=0
    while z<top:
        h=hs[0]+(hs[1]-hs[0])*R(); x=x0-ws[1]*R()
        while x<x1:
            w=ws[0]+(ws[1]-ws[0])*R(); a,b2=max(x,x0),min(x+w,x1)
            if b2-a>.3 and keep((a+b2)/2,z+h/2,w,h): block(st,a+.045,y+j*G(0,1)+(shift(z) if shift else 0),z+.045,b2-a-.09,d,h-.09,damp(vary(random.choice(col),.09),z),bev=bev); J.append((a,z,h,b2-a))
            x+=w
        z+=h; r+=1
    return J
def joints(J,n,low,y=-.02,yo=None):
    """spots in the joints, more of them low down; low = height where half are gone"""
    o=[]
    while len(o)<n:
        a,z,h,w=random.choice(J)
        if R()<math.exp(-z/low*.69): o.append((a+w*R(),z) if R()<.72 else (a,z+h*R()))
    return [(x,(yo(z) if yo else 0)+y,z) for x,z in o]
def back(x0,x1,top,c=(.03,.028,.025),y=.35): st.face([(x0,y,0),(x1,y,0),(x1,y,top),(x0,y,top)],c)
GROUND=(.10,.085,.055)
if which=='city':
    col=[(.27,.27,.265),(.31,.305,.29),(.235,.24,.24),(.29,.275,.25)]; bat=lambda z:-max(0,3.2-z)*.42
    back(-24,24,15.6); J=courses(-22,22,0,16,(1.25,1.9),(2.2,4.4),col,shift=bat)
    for x in np.arange(-21.5,22,5.2): J2=[block(st,x+a,-.35,16+b2*1.3,1.55,2.6,1.25,vary(random.choice(col),.09),bev=.09) for a in(0,1.6) for b2 in(0,1,2)]
    for x in np.arange(-22,22,3.1): block(st,x,-.75,15.5,3.0,3.2,.65,vary((.30,.295,.28),.07))
    wallmoss(gr,J,lambda u,v: .18+.62*math.exp(-v/4.0),yo=bat,top=13,seed=4)
    for x,y,z in joints(J,22,5,yo=bat): tuft(gr,x,y-.03,z,.45+.6*R(),9)
    for x,y,z in joints(J,13,6,yo=bat): [flower(gr,x+G(0,.16),y-.1,z-.10+.05*R(),(.42,.26,.45),.085,.07+.07*R()) for _ in range(5)]; [leafshape(gr,V((x+G(0,.2),y-.12,z-.02-.16*R())),F+UP*.3,V((G(0,.5),0,-1)),.12,vary((.09,.14,.05),.15)) for _ in range(12)]
    
    for x,h,k,l in((-12.6,2.6,.26,.12),(-11.9,2.2,.19,-.1)): a=trunkstem(gr,x,-.1,-1.15 if 0 else bat(1)-.1,h,k,l); climber(gr,a[0],a[1]-.3,bat(3)-.12,9.8 if x<-12 else 7,.95,1.0,.52)
    for _ in range(13): creeper(gr,-12+G(0,1.7),2.5+6.5*R(),-.16,random.choice((-1,1))*(.5+.9*R()),2.5+4.5*R(),.035,.38,.8,pull=1,fork=.05)
    for x,l,t,d in((-4.5,5.5,.05,.9),(5.4,7.5,.08,1.1),(6.0,3.2,.035,.8),(7.1,4.8,.05,.25),(13.5,4,.04,.9)): creeper(gr,x,15.4,-.15,math.pi+G(0,.2),l,t,.4,d,wander=.09,fork=.06,gap=.3)
    for x in np.arange(-22,22,1.3): tuft(gr,x+G(0,.4),-1.55-.25*R(),0,.9+1.0*R(),18)
    for x in(-6.5,-4.8,9.5,15.5): fern(gr,x,-1.9,0,1.9)
    man(8.3,-4.2); GROUND=(.095,.085,.05)
if which=='ruin':
    col=[(.235,.225,.20),(.275,.26,.225),(.20,.20,.19),(.255,.23,.19)]
    prof=lambda x: 14.2-.62*abs(x+7.5)+.5*math.sin(x*1.1) if x<1 else (3.0+1.1*math.sin(x*1.7) if x<8.5 else 8.5+.9*math.sin(x*1.9)-.3*(x-9))
    arch=lambda x,z: (x-4.7)**2/3.4**2+(max(0,z-4.5))**2/3.4**2<1
    DAMP[:]=[5,.55]; J=courses(-22,22,0,14,(1.0,1.6),(1.5,3.4),col,keep=lambda x,z,w,h: z+h/2<min(prof(x-w*.45),prof(x+w*.45),prof(x)) and not(abs(x-4.7)<2.6 and z<4.6),j=.09,bev=.13)
    DAMP[:]=[5,.5]
    top={}
    for a,z,h,w in J: 
        k=round((a+w/2)*1.3); top[k]=max(top.get(k,(0,0,0)),(z+h,a,w))
    for z,a,w in top.values():
        mossline(gr,a,.1,z+.03,w,UP+F*.4,.3); mossline(gr,a,.7,z+.03,w,UP,.42); mossline(gr,a,1.5,z+.03,w,UP,.4)
        for _ in range(3): tuft(gr,a+w*R(),.05+.9*R(),z,.7+.9*R(),15)
    wallmoss(gr,J,lambda u,v:(.33+.36*math.exp(-v/4)) if v<prof(u)+.3 and not(abs(u-4.7)<3 and v<5) else 0,top=13,bev=.13,seed=8,hang=.42)
    for x,y,z in joints(J,60,9): tuft(gr,x,y-.03,z,.5+.6*R(),10)
    IN=lambda x,z:z<prof(x)-.05 and not(abs(x-4.7)<2.9 and z<4.6)
    a=trunkstem(gr,-13.6,-.1,-.25,2.4,.27,.1); b2=trunkstem(gr,-12.9,-.1,-.25,2.0,.18,-.06)
    for x,z,l,t,d,g in((-8.6,12.6,9,.12,.9,.35),(-5.2,11.8,4.2,.045,1.1,0),(-3.4,10.6,7.5,.07,.55,.55),(-1.0,9.4,3,.035,1,0),(-6.9,12.9,6.5,.06,.0,0),(.2,8.2,6,.05,.05,0),(10,8.2,5.5,.09,.9,.3),(11.8,8,3,.04,1,0)): creeper(gr,x,min(z,prof(x)-.35),-.2,math.pi+G(0,.35),l,t,.42,d,IN,wander=.13,fork=.13,gap=g)
    for _ in range(14): creeper(gr,-13.6+G(0,1.6),2.5+4.5*R(),-.2,random.choice((-1,1))*(.4+1.0*R()),2.5+4*R(),.035,.4,.8,IN,pull=1,fork=.05)
    climber(gr,a[0],a[1]-.3,-.18,7,1.05,1.05,.55,lambda x,z:z<prof(x)+.3); climber(gr,14.5,0,-.15,7,1.2,1.1,.55,lambda x,z:z<prof(x)+.3 and x>8.2)
    for i in range(17): 
        x,y=2.5+5.5*R() if i<9 else G(4,9),-1.3-5.0*R(); 
        if abs(x-1.6)<2.0: continue
        q=M.Euler((G(0,.25),G(0,.3),R()*3)).to_matrix(); w,d,h=1.1+1.4*R(),1+.8*R(),.8+.5*R(); block(st,x,y,-.25,w,d,h,vary(random.choice(col),.1),bev=.14,rot=q,j=.08); [moss(gr,x+w*(.2+.6*R()),y+d*(.2+.6*R()),h-.22,.3+.35*R(),UP,h=.5) for _ in range(3)]; [tuft(gr,x+w*R(),y-.15,0,.8+.7*R(),14) for _ in range(3)]
    for x in np.arange(-22,22,.8): 
        if not 2.4<x<7: tuft(gr,x+G(0,.3),-.3-.5*R(),0,1+1.4*R(),18)
    for x in(-15.5,-9.8,-5,8.6,10.2,16): fern(gr,x,-1,0,2.5)
    man(1.6,-3.8)
    GROUND=(.085,.085,.045)
if which=='cottage':
    col=[(.24,.235,.22),(.29,.275,.245),(.21,.205,.195)]; T=(.075,.05,.033); P=(.42,.37,.285)
    J=courses(-13,13,0,2.5,(.6,.95),(.9,1.9),col,y=-.25,keep=lambda x,z,w,h: not 2.3<x<6.3,bev=.12,j=.05)
    for i in range(60):
        for k in range(16):
            if 2.0<-13+26*(i+.5)/60<6.5 and k<11: continue
            x0,x1,z0,z1=-13+26*i/60,-13+26*(i+1)/60,2.4+8*k/16,2.4+8*(k+1)/16; c=vary(mix(P,(.25,.24,.19),max(0,.5-.09*k)*.9+.25*(k>13)),.025); st.face([(x0,0,z0),(x1,0,z0),(x1,0,z1),(x0,0,z1)],c)
    for x in(-13,-8.2,-1.6,1.6,6.35,12.3): block(st,x,-.22,2.3 if not 1<x<7 else 0,.72,.5,8.2 if not 1<x<7 else 10.5,vary(T,.08),bev=.05,j=.04)
    for z in(2.35,6.6,10): 
        for a,b2 in((-13,1.6),(7,13)): block(st,a,-.26,z,b2-a,.5,.55,vary(T,.08),bev=.05,j=.03)
    block(st,2.3,-.25,7.6,4.1,.5,.6,T,bev=.05)
    for k in range(5): block(st,2.4+.79*k,.05,.15,.76,.25,7.4,vary((.13,.085,.05),.1),bev=.03,j=.01)
    for z in(1.5,5.6): block(st,2.45,-.03,z,3.8,.15,.28,(.05,.05,.052),bev=.03,j=0)
    block(st,2.0,-1.9,0,4.8,1.9,.28,(.30,.285,.25),bev=.1)
    for x in(-6.2,8.5):
        block(st,x-.3,-.3,4.0,3.2,.55,2.7,T,bev=.06,j=.02); block(st,x,-.36,4.25,1.25,.3,2.2,(.10,.085,.05),bev=.03,j=0); block(st,x+1.35,-.36,4.25,1.25,.3,2.2,(.10,.085,.05),bev=.03,j=0)
    # slate roof
    for r in range(9):
        y,z=-2.3+r*.62,10.1+r*.72; x=-15-R()
        while x<15: 
            w=.8+.6*R(); q=M.Matrix.Rotation(.86,3,'X'); block(st,x,y,z,w-.05,1.15,.14,vary(random.choice([(.15,.155,.165),(.18,.175,.17),(.13,.14,.145)]),.12),bev=.03,rot=q,j=.025)
            pass
            x+=w
    wallmoss(gr,[q for q in J],lambda u,v:.62 if not 1.9<u<6.7 else 0,yo=lambda z:-.25,top=2.5,x0=-13,x1=13,bev=.12,seed=3,hang=.28)
    SL=.86; nn=V((0,-math.sin(SL),math.cos(SL))); O=V((0,-2.3+.575,10.1+.07))+nn*.085; D=V((0,math.cos(SL),math.sin(SL)))
    def froof(u,v):
        row=(v+.575)/.95; w=row-math.floor(row); e=.34*math.exp(-max(0,row)/1.6)+.16*max(0,-u/13)+.06-.045*row # eaves and the shaded side, little at the ridge
        return min(1,max(0,(e+.85*fbm(u*.42,v*.62,31)-.17)*3.6))*(.55+.45*w)
    mat_moss(gr,(-14.6,14.6),(-.52,7.6),lambda u,v:V((u,0,0))+O+D*v,nn,froof,step=.1,h=.17)
    ok=lambda x,z: z<10.2 and not(-6.9<x<-2.9 and 3.7<z<7.0) and x>-12.9 and x<1.2
    a=trunkstem(gr,-10.4,-.1,-.45,2.5,.22,.1); b2=trunkstem(gr,-9.9,-.1,-.45,2.1,.15,-.05); climber(gr,a[0],a[1]-.3,-.44,7.2,1.0,1.05,.48,ok)
    for z,x,l in((6.9,-9,8.5),(6.75,-8.6,6.5),(10.1,-9.5,7.5),(2.65,-9,5)): creeper(gr,x,z,-.5,math.pi/2,l,.035,.36,.85,ok,pull=0,wander=.035,fork=.035)
    for _ in range(9): creeper(gr,-10+G(0,1.2),3+5*R(),-.42,random.choice((-1,1))*(.4+.8*R()),2+3*R(),.03,.34,.8,ok,pull=1,fork=.05)
    for x in np.arange(-13,13,.75):
        if not 1.4<x<7.4: tuft(gr,x+G(0,.25),-.5-.3*R(),0,.55+.75*R(),14)
    for x in(-5.2,-4.6,-3.9,-2.9,8.8,9.5,10.4): [flower(gr,x+G(0,.3),-.9-.3*R(),0,(.62,.60,.52) if x<0 else (.55,.20,.26),.17,.8+.6*R()) for _ in range(6)]; tuft(gr,x,-.9,0,.8,12)
    man(-1.3,-4.6); AIM=(-1,0,6.4); EYE=(1.5,-25,5.5); GROUND=(.115,.095,.065)
if which=='kept':
    DAMP[:]=[1.5,.1]; col=[(.40,.385,.34),(.43,.41,.365),(.375,.36,.33)]
    back(-24,24,17,(.2,.19,.17)); J=courses(-22,22,1.5,16.5,(1.7,1.7001),(3.4,3.6),col,j=.008,bev=.05); [block(st,x,-.55,0,4.3,3,1.5,vary((.35,.335,.30),.04),bev=.08,j=.01) for x in np.arange(-22,22,4.4)]
    for x in(-9.5,9.5): block(st,x-1.2,-.9,1.5,2.4,1.5,15,(.42,.40,.355),bev=.1,j=.01); block(st,x-1.6,-1.2,0,3.2,1.8,1.9,(.38,.365,.33),bev=.1,j=.01)
    block(st,-22,-1.1,12.6,44,1.5,.8,(.42,.405,.36),bev=.12,j=0)
    for r in range(12):
        x=-26-3*R()
        while x<26: w=2.4+1.4*R(); block(st,x,-.6-2.2*(r+1),-.5,w-.07,2.13,.52,vary((.29,.275,.245),.06),bev=.05,j=.01); x+=w
    for x in(-13.2,-11.8,-6.8,-2.4,4.6,11.4,16.4): mossline(gr,x,-.64,.05,1.6+1.8*R(),F+UP,.17)
    for x,y in((-7.9,-.63),(12.1,-.63),(-3.2,-4.98)): tuft(gr,x,y,.0,.45+.2*R(),9)
    for x in(-20.5,-19.2,19.8): moss(gr,x,-.58,1.5,.16,F+UP,h=.3)
    man(7.2,-5); GROUND=(.30,.285,.25)
if which!='kept':
    N=70
    for i in range(N):
        for k in range(44):
            x0,x1=-40+80*i/N,-40+80*(i+1)/N; y0,y1=-28+30*k/44,-28+30*(k+1)/44; h=lambda x,y:.10*math.sin(x*.9+y*.4)+.07*math.sin(x*2.3-y*1.7)-.08
            cx,cy=(x0+x1)/2,(y0+y1)/2; w=.5+.5*math.sin(cx*.5+1.3*math.sin(cy*.6)); c=mix(GROUND,(.15,.115,.075),w*(1 if -13<cy<-4 else .3)); st.face([(x0,y0,h(x0,y0)),(x1,y0,h(x1,y0)),(x1,y1,h(x1,y1)),(x0,y1,h(x0,y1))],vary(c,.05))
    litter(gr,420,-18,18,-15,-.8,[(.17,.095,.04),(.13,.085,.045),(.20,.14,.06)])
    for _ in range(900 if which!='cottage' else 420):
        x,y=-20+40*R(),-17+16*R(); path=abs(y+6.5+.8*math.sin(x*.4))<2.3; 
        if which=='cottage' and abs(x-4.3)<3 and y>-9: continue
        if path and R()<.9: continue
        tuft(gr,x,y,-.1,.55+.75*R(),9)
    for _ in range(46): x,y=-18+36*R(),-16+15*R(); s=.15+.35*R()*R(); block(st,x,y,-.12,s*1.5,s*1.2,s*.9,vary((.24,.23,.21),.12),bev=.06,rot=R()*.5,j=.05)
st.done('stone'); gr.done('green')
w=bpy.data.worlds.new('w'); S.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.50,.57,.63,1); w.node_tree.nodes['Background'].inputs[1].default_value=.75
l=bpy.data.lights.new('s','SUN'); l.energy=3.0; l.color=(1,.90,.76); l.angle=.06; lo=bpy.data.objects.new('s',l); lo.rotation_euler=(math.radians(52),0,math.radians(-42)); S.collection.objects.link(lo)
c=bpy.data.cameras.new('c'); c.angle=math.radians(58); co=bpy.data.objects.new('c',c); S.collection.objects.link(co); S.camera=co; E=V(EYE); co.location=E; co.rotation_euler=(V(AIM)-E).to_track_quat('-Z','Y').to_euler()
S.render.engine='CYCLES'; S.cycles.device='CPU'; S.cycles.samples=int(os.environ.get('SPP','16')); S.cycles.use_denoising=True; S.cycles.max_bounces=3; S.render.resolution_x,S.render.resolution_y=1600,900; S.render.resolution_percentage=int(os.environ.get('PC','50')); S.view_settings.view_transform='Standard'; S.view_settings.exposure=.35
S.render.image_settings.file_format='JPEG'; S.render.image_settings.quality=94; S.render.filepath=f'/tmp/q/wall_{which}.jpg'
try: bpy.ops.render.render(write_still=True)
except RuntimeError: S.cycles.use_denoising=False; S.cycles.samples*=3; bpy.ops.render.render(write_still=True)
