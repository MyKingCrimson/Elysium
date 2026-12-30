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
show([P._piece(bm,'Paint#5f5c66~r0.7~e0.22~t1')]); show([facet(RK[i%3],(R.uniform(-16,16),R.uniform(-9,9),0),tuple(R.uniform(.15,.5)*np.array([1,.9,.7])),200+i,8,(0,0,R.uniform(0,360)),.6) for i in range(40)])
T,GC='#a552f7','#dba4ff'
def lit(e,p,size=5): light((.3,-3.6,2.0),'#b265ff',e,.6); light((-2.5,2.6,8),'#9a5cff',e*.7,.8); halo((0,0,3.2),'#a04cff',size,p)
if ST=='1':
    rock=M.gem_rock(0); show(rock); show(M.gem_good(),(0,0,0),0,T,GC,2.6,name='gem'); lit(420,.11)
elif ST=='2':
    rock=M.gem_rock(.12); cr=[P.crack('Glow#FFFFFF@Glow',rock,s,p,.24) for s,p in(((1.0,-14,2.5),[(.7,-.7),(.5,.5),(.6,-1.0),(.4,-.5)]),((1.8,-14,1.8),[(.5,.8),(.6,.6),(-.1,.7)]),((-1.3,-14,2.4),[(-.7,-.6),(-.4,.6),(-.7,-.9),(-.4,-.6)]),((-2.0,-14,1.8),[(-.5,.9),(-.5,.5),(.1,.7)]),((-.8,-14,1.3),[(-.6,-.4),(-.6,.3),(-.5,-.6)]),((.9,-14,1.2),[(.5,-.5),(.6,.2),(.6,-.5)]))]
    show(rock); show(cr,glow=GC,power=4); show(M.gem_good(),(0,0,0),0,T,GC,4.0); lit(900,.2,5.5)
    bm=bmesh.new()
    for k,(an,L) in enumerate([(-1.9,5.5),(-1.35,4.2),(-.75,6.0),(-2.5,5.0),(-.2,4.6),(-3.0,4.4)]):
        r=2.6; x,y=r*math.cos(an),r*math.sin(an); pr=None; h=an
        for q in range(7):
            h=an+(.5 if q%2 else -.45); wd=.2*(1-q/6.5); sx,sy=-math.sin(h)*wd,math.cos(h)*wd; row=(bm.verts.new((x+sx,y+sy,.17)),bm.verts.new((x-sx,y-sy,.17)))
            if pr: bm.faces.new((pr[0],pr[1],row[1],row[0]))
            pr=row; x+=math.cos(h)*L/6.5; y+=math.sin(h)*L/6.5
    show(S.solid(forge._object('Floor',bm,'Glow#FFFFFF')),glow=GC,power=3.5)
    show([facet(M.ROCK_DARK,(x,y,z),(q,q*.8,q*.8),300+i,9,(30*i,20*i,0),.7) for i,(x,y,z,q) in enumerate(((3.4,-3.4,1.6,.34),(2.6,-4.0,.2,.4),(-3.6,-3.4,.15,.42),(-3.9,-3.0,1.9,.26),(4.3,-2.8,.2,.3),(3.9,-3.6,2.6,.2)))])
else:
    fly=[((5.6,.8,4.6),(30,70,40)),((-5.8,.9,4.0),(-20,-75,20)),((4.0,-3.4,1.7),(-70,40,30)),((-3.8,-3.6,2.0),(-60,-50,0)),((1.2,5.2,6.6),(50,20,10))]
    for (at,half,seed,rot,f),(to,rr) in zip(M.GEM_ROCKS,fly): show([facet(f,(0,0,0),tuple(.82*h for h in half),seed,12,(0,0,0),.52)],to,rot=rr)
    up=[((-.4,-.4,5.4),(4,-12,10)),((3.6,-1.5,7.2),(10,38,0)),((-3.6,-1.6,7.4),(20,-46,0)),((1.9,-4.0,4.2),(50,30,0)),((-1.6,1,9.6),(-20,-20,0)),((5.8,-1.6,2.4),(20,80,0)),((-5.4,-2.6,1.4),(0,-85,30))]
    for (at,way,r,tall,spin),(to,rr) in zip(M.GEMS,up): show([crystal_ for crystal_ in [P.crystal(M.GEM,(0,0,-tall*.4),(0,0,1),r*.95,tall*.82,6,spin,dark=.5)]],to,rot=rr,tint=T)
    show([facet('Glow#FFFFFF@Glow',(0,0,1.4),(1.5,1.2,1.3),2,10)],glow='#f3dcff',power=7); lit(3200,.52,6.5); light((0,-5,5),'#c98aff',900,1)
    show([facet(RK[i%3],(x*1.0,y,z),(q,q*.8,q*.7),400+i,8,(40*i,70*i,0),.7) for i,(x,y,z,q) in enumerate([(math.cos(a)*d,-2-abs(math.sin(a*3))*2,2.2+abs(math.sin(a))*d*.9,.12+.32*((i*7)%5)/5) for i,(a,d) in enumerate([(i*.72,3.4+((i*5)%7)*.75) for i in range(34)])])])
# the player at work
sw={'1':(118,95,4),'2':(52,44,12),'3':(38,60,-10)}[ST]; person((-6.3 if ST!='3' else -7.0,-3.4,0),70,'#a4553a',arm=sw[0],arm2=sw[1],lean=sw[2])
light((-9,-10,8),'#ffb870',1100,.4); light((8,8,15),'#6f8fe0',900,2)
shell(60); camera((-1.2,-24,4.2),(-1.2,0,4.9),46); world('#33406a',.26)
render('/tmp/mg/s2'+ST,*( (440,500,20) if Q else (740,900,32)))
