import sys; sys.path.insert(0,'/tmp/mg'); from lib import *; from painted import facet
ST=sys.argv[1]; Q=len(sys.argv)>2; R=np.random.default_rng(5)
RK=(M.ROCK_DARK,'Paint#5a6078~r0.95~e0.35~d0.6~t1','Paint#6b6470~r0.95~e0.35~d0.6~t1')
ps=[]
for x in range(-28,30,7):
    for z in(1,9,17,25): ps.append(facet(RK[R.integers(3)],(x+R.uniform(-1.5,1.5),15+R.uniform(-1.5,1.5),z),(5.5*R.uniform(.8,1.2),4.6,5.5*R.uniform(.8,1.2)),int(R.integers(1,9999)),12,(R.uniform(-20,20),R.uniform(-20,20),R.uniform(0,360)),.75))
show(ps)
import bmesh
bm=bmesh.new(); n=36; vs=[[bm.verts.new((-35+2*i+R.uniform(-.5,.5),-26+1.5*j,R.uniform(-.25,.2)-.1)) for j in range(n)] for i in range(n)]
for i in range(n-1):
    for j in range(n-1): bm.faces.new((vs[i][j],vs[i+1][j],vs[i+1][j+1])); bm.faces.new((vs[i][j],vs[i+1][j+1],vs[i][j+1]))
show([P._piece(bm,'Paint#625d62~r0.75~e0.2~t1~q1')]); show([facet(RK[i%3],(R.uniform(-16,16),R.uniform(-9,9),0),tuple(R.uniform(.1,.42)*np.array([1,.9,.7])),200+i,8,(0,0,R.uniform(0,360)),.6) for i in range(90)])
T,GC='#a552f7','#dba4ff'; big=M.GEMS[0]; AT,WAY,RAD,TALL,SPIN=Vector(big[0]),Vector(big[1]).normalized(),*big[2:]
def on(t): return AT+WAY*TALL*t
def lit(e,p,size=5): light((.3,-3.6,1.6),'#b265ff',e,.5); halo((0,0,2.0),'#a04cff',size,p)
gem=lambda k: P.crystal(M.GEM,*k[:4],6,k[4],dark=.72)
heart=lambda s: facet('Glow#FFFFFF@Glow',(.2,-.3,.2),(1.9*s,1.4*s,.42*s),2,9)
light((-3,-7,9),'#8a86c8',420,1.0)  # so the crystal shows without its own light
if ST=='1':
    show(M.gem_rock(0)); show([gem(k) for k in M.GEMS],tint=T); show([heart(.8)],glow='#8a3fd6',power=.9); light((.3,-3.2,.9),'#a050f0',120,.4); halo((0,0,1),'#a04cff',3,.05)
elif ST=='2':
    rock=M.gem_rock(.13)
    hero=gem(big); b=on(.74); P.cut(hero,b,(.55,-.1,.83))
    rest=[gem(k) for k in M.GEMS[1:]]
    ln=[P.crack('Glow#FFFFFF@Glow',hero+rest,s,p,w) for s,p,w in(((-.05,-14,1.0),[(-.35,1.0),(.45,.9),(-.55,1.1),(.35,.8),(-.5,1.1),(.3,.7)],.2),((-.45,-14,3.3),[(.6,.5),(.2,.7)],.12),((-.9,-14,4.7),[(-.45,.5),(.1,.5)],.1),((1.35,-14,1.6),[(.35,.9),(-.1,.8),(.5,.9)],.14),((-1.7,-14,1.2),[(-.6,.4),(-.3,.6),(-.7,.4)],.12))]
    lr=[P.crack('Glow#FFFFFF@Glow',rock,s,p,.15) for s,p in(((1.2,-14,1.5),[(.5,-.5),(.4,.3),(.5,-.6)]),((-1.2,-14,1.4),[(-.5,-.4),(-.4,.3),(-.5,-.6)]))]
    show(rock)
    show(hero+rest,tint=T); show(ln+lr,glow=GC,power=3.2); show([heart(1.0)],glow=GC,power=3.2); lit(620,.13,4.5); light(on(.45)+Vector((-.4,-2.6,0)),'#b878ff',260,.4)
    tip=P.crystal(M.GEM,(0,0,-TALL*.80),(0,0,1),RAD,TALL,6,SPIN,dark=.72); P.cut(tip,(0,0,-TALL*.10),(-.45,.1,-.9)); show(tip,(2.7,-1.4,8.0),rot=(12,58,20),tint=T); light((1.6,-2.6,7.4),'#c890ff',130,.3)
    show([facet(M.GEM,on(.74)+Vector((x,y,z)),(q,q*.7,q*1.5),600+i,8,(40*i,65*i,0),.6) for i,(x,y,z,q) in enumerate(((.9,-.6,.5,.2),(1.5,-.9,-.2,.15),(.3,-.8,1.1,.13),(2.1,-.7,-.8,.18),(-.9,-.8,.4,.12),(1.2,-1.2,-1.1,.1),(2.9,-.9,-1.6,.13),(-1.4,-1,-.5,.1)))],tint=T)
    bm=bmesh.new()
    for k,(an,L) in enumerate([(-1.9,2.0),(-1.3,1.7),(-.7,2.2),(-2.5,1.8)]):
        r=2.9; x,y=r*math.cos(an),r*math.sin(an); pr=None
        for q in range(5):
            h=an+(.5 if q%2 else -.45); wd=.13*(1-q/4.4); sx,sy=-math.sin(h)*wd,math.cos(h)*wd; row=(bm.verts.new((x+sx,y+sy,.17)),bm.verts.new((x-sx,y-sy,.17)))
            if pr: bm.faces.new((pr[0],pr[1],row[1],row[0]))
            pr=row; x+=math.cos(h)*L/4.4; y+=math.sin(h)*L/4.4
    show(S.solid(forge._object('Floor',bm,'Glow#FFFFFF')),glow=GC,power=2.2)
    show([facet(M.ROCK_DARK,(x,y,z),(q,q*.8,q*.8),300+i,9,(30*i,20*i,0),.7) for i,(x,y,z,q) in enumerate(((3.4,-3.4,1.6,.34),(2.6,-4.0,.2,.4),(-3.6,-3.4,.15,.42),(-3.9,-3.0,1.9,.26),(4.3,-2.8,.2,.3),(3.9,-3.6,2.6,.2)))])
else:
    fly=[((6.0,.8,3.6),(30,70,40)),((-5.6,1.6,3.0),(-20,-75,20)),((4.4,-3.4,1.4),(-70,40,30)),((-3.4,-1.6,1.2),(-60,-50,0)),((2.2,5.2,7.6),(50,20,10))]
    for (at,half,seed,rot,f),(to,rr) in zip(M.GEM_ROCKS,fly): show([facet(f,(0,0,0),tuple(.8*h for h in half),seed,12,(0,0,0),.52)],to,rot=rr)
    # the giant itself: foot, middle and point
    for lo,hi,to,rr in((0,.36,(-1.5,.6,4.9),(6,-34,10)),(.36,.7,(1.5,.3,6.9),(-8,26,-20)),(.7,1.1,(-.9,-.4,10.0),(14,-24,30))):
        c=P.crystal(M.GEM,(0,0,-TALL*(max(lo,0)+min(hi,1))/2),(0,0,1),RAD,TALL,6,SPIN,dark=.5); md=(max(lo,0)+min(hi,1))/2*TALL
        if hi<1: P.cut(c,(0,0,hi*TALL-md),(.35,.15,.92))
        if lo>0: P.cut(c,(0,0,lo*TALL-md),(-.35,-.15,-.92))
        show(c,to,rot=rr,tint=T)
    up=[((4.2,-1.2,6.6),(10,48,0)),((-4.3,-.4,7.6),(20,-46,0)),((3.2,-4.0,3.4),(50,60,0)),((-3.2,1,10.0),(-20,-30,0)),((6.0,-1.6,1.6),(20,80,0)),((-4.8,.6,5.0),(0,-70,30))]
    for (at,way,r,tall,spin),(to,rr) in zip(M.GEMS[1:],up): show(P.crystal(M.GEM,(0,0,-tall*.4),(0,0,1),r*.95,tall*.82,6,spin,dark=.5),to,rot=rr,tint=T)
    # the reward: three clean lumps on their way to the player
    show([facet(M.GEM.replace('~d0.9','~d0.3'),at,(q,q*.86,q*.95),810+i,12,(20*i,35*i,0),.8,squash=.25) for i,(at,q) in enumerate((((-3.5,-5.2,3.9),.5),((-4.7,-5.4,2.9),.42),((-2.4,-5.0,2.6),.36)))],tint='#c98aff'); light((-3.6,-7.6,4.4),'#e6c8ff',170,.3)
    light((.2,-1.6,2.6),'#c07aff',3300,.35); light((0,-5,5),'#c98aff',500,1); halo((.2,0,2.6),'#a04cff',6,.2)
    show([facet('Glow#FFFFFF@Glow',(.2,0,2.6),(.34,.34,.34),2,10)],glow='#f3dcff',power=8)
    show([facet(RK[i%3],(x*1.0,y,z),(q,q*.8,q*.7),400+i,8,(40*i,70*i,0),.7) for i,(x,y,z,q) in enumerate([(math.cos(a)*d,-1-abs(math.sin(a*3))*2,2.2+math.sin(a)*d*.8,.1+.26*((i*7)%5)/5) for i,(a,d) in enumerate([(i*.72,3.6+((i*5)%7)*.75) for i in range(34)])]) if z>.2])
sw={'1':(118,95,4,20),'2':(56,44,12,50),'3':(46,75,-8,55)}[ST]; person((-6.3 if ST!='3' else -7.0,-3.4,0),70,'#a4553a',arm=sw[0],arm2=sw[1],lean=sw[2],wrist=sw[3])
light((-9,-10,8),'#ffb870',1100,.4); light((8,8,15),'#6f8fe0',900,2)
shell(60); camera((-1.2,-24,4.2),(-1.2,0,5.2),44); world('#33406a',.26)
render('/tmp/mg/s2'+ST,*( (370,450,16) if Q else (740,900,26)))
