"""python3 lay_finds.py [SHEETDIR] : writes ../DivePlaceFinds.lua: what lies, where the eel waits and where air is caught in the new places. Positions below are in drawing space (x right, y away, see chart.py);
the height is read from the model, so nothing hangs or is buried. A third number = the storey nearest to that height (a deck, a ledge); without it, the ground. Complains when a spot is steep, blocked or crowded."""
import sys,os,math,numpy as np; import chart as K
HERE=os.path.dirname(os.path.abspath(__file__))
F=dict(
 A=dict(amphorae=[(-13,8),(13,72)],iron=[(12,-14)],silver=[(-46,48)],clam=[(56,34)],chest=[(46,92)],name=[(4,113)],eel=[(-44,20,-1,0)]),
 B=dict(amphorae=[(-18,-4),(15,-11),(-15,20,18)],cask=[(3,-13)],oak=[(-38,34)],iron=[(50,14)],bell=[(6,13,12.5)],name=[(52,-8)],eel=[(-22,32,0,1)]),
 C=dict(clam=[(16,8),(-26,15),(47,17),(-8,22),(6,-16)],red=[(-54,20),(36,-24),(74,30)],dark_clam=[(-72,90),(72,92)],hoard=[(8,94)],name=[(34,94)],eel=[(24,30,0,-1),(-62,18,0,-1)]),
 D=dict(chest=[(-2,8)],iron=[(-31,8)],cask=[(12,8),(26,22)],copper=[(44,2)],bell=[(62,15,.4)],oak=[(-54,20)],name=[(20,8),(-18,22)],eel=[(-10,-3,0,-1),(34,32,0,1)],air=[(59,15,15.6,4)]),
 E=dict(hoard=[(0,20)],amphorae=[(-22,20),(22,20),(-10,2)],cask=[(40,14)],chest=[(8,38)],dark_clam=[(-46,8),(56,-8)],red=[(-34,-24)],oak=[(-42,28)],name=[(14,0),(-14,36)],eel=[(-40,20,-1,0)],air=[(0,16,16,4)]),
 F=dict(glass=[(16,-6),(-34,2),(52,-4)],copper=[(-10,-2),(26,0)],chest=[(10,19,13.5),(62,76,12.3)],silver=[(-55,68,12)],hoard=[(4,40)],name=[(-6,17,13.8),(60,50)],eel=[(-44,30,-1,0)],air=[(-29.5,22,12.6,3.6)]),
 G=dict(hoard=[(-8,24)],oak=[(-42,-14),(22,8)],silver=[(14,-8),(-20,-20)],iron=[(38,-10)],name=[(-12,9),(18,30),(-4,36)],air=[(4,2,15.5,4.5)]),
 H=dict(toll=[(8,-10),(-13,-4),(28,-7)],idol=[(0,33.5,32.3)],hoard=[(2,72)],dark_clam=[(70,10),(-72,8)],red=[(38,-20)],eel=[(-38,30,-1,0)],air=[(0,33.5,37,3.4)]),
 J=dict(amphorae=[(-20,-5),(30,17),(-30,39)],cask=[(56,-5)],chest=[(-44,104)],silver=[(20,92)],clam=[(-96,14)],oak=[(50,60)],name=[(-4,15),(84,38)],eel=[(-24,-24,0,-1)]),
 K=dict(copper=[(0,36),(16,42)],glass=[(-2,-38),(20,72),(-14,100)],chest=[(2,56)],iron=[(14,30)],dark_clam=[(-4,86)],name=[(-52,-30),(8,64)]),
 L=dict(iron=[(-20,-14)],silver=[(-12,-20)],oak=[(58,-24)],chest=[(-24,52)],cask=[(-70,16)],dark_clam=[(64,30)],glass=[(100,60)],name=[(12,72),(-78,-20)],eel=[(-44,-32,0,-1)]),
 M=dict(red=[(-6,-22),(44,-36),(-64,-20)],clam=[(8,-30),(-76,4),(76,-16)],dark_clam=[(6,60),(-6,80)],chest=[(2,40)],silver=[(14,34)],name=[(-10,30),(100,44)],eel=[(-20,-36,0,-1)]),
 N=dict(amphorae=[(10,4),(-36,-6),(30,16)],silver=[(-10,-12)],chest=[(24,20)],idol=[(-56,12)],red=[(-80,4)],dark_clam=[(72,2)],name=[(50,-14),(-20,-24)],eel=[(-70,18,0,-1)]),
 O=dict(iron=[(-20,16),(20,18),(72,52),(-60,46)],copper=[(8,-6)],bell=[(-14,40)],oak=[(12,70)],cask=[(50,14)],chest=[(-60,92)],name=[(6,82),(44,60)],eel=[(-44,-8,-1,0)]),
 P=dict(cask=[(-4,-6)],iron=[(18,6)],silver=[(28,22)],amphorae=[(-46,4)],clam=[(50,-12)],chest=[(-28,46)],name=[(20,44)]),
 Q=dict(dark_clam=[(-40,-22),(-42,30),(60,-14)],glass=[(-70,56),(34,40)],chest=[(20,28)],bell=[(-16,52)],silver=[(-14,-34)],name=[(40,68),(-80,20)]),
)
CELL=8; GX,GZ=30,23                                                                                                          # the server has no models: it knows the ground of a place by one letter for every eight studs
def ground(S):
    t=''
    for j in range(GZ):
        for i in range(GX):
            x,y=K.X0+CELL*(i+.5),K.Y0+CELL*(j+.5); h=[min(v for v,r in q if r>2.5) for q in (S(x+a,y+b) for a in (-3,0,3) for b in (-3,0,3)) if q and any(r>2.5 for _,r in q)]
            t+=chr(35+int(np.clip(round(np.median(h)) if h else -45,-45,48))+45) if h else '!'
    return t.replace('\\','[')
WIDE=dict(chest=2.2,hoard=2.8,clam=2.6,dark_clam=2.8,bell=1.5,cask=1.8,oak=3,idol=1); n=lambda v:f'{v:.2f}'.rstrip('0').rstrip('.').replace('-0','0') if abs(v)<.005 else f'{v:.2f}'.rstrip('0').rstrip('.')
def layers(l):
    c,z,_=K.points(l); o=np.lexsort((z,c)); c,z=c[o],z[o]; at=np.searchsorted(c,np.arange(K.W*K.H+1))
    def storeys(x,y):                                                                                                         # tops of everything over one spot, and the free room above each
        i=int((x-K.X0)/K.STEP)+int((y-K.Y0)/K.STEP)*K.W; s=z[at[i]:at[i+1]]
        if not len(s): return []
        e=np.where(np.diff(s)>1.)[0]; return [(float(s[k]),float(s[k+1]-s[k])) for k in e]+[(float(s[-1]),99.)]
    return storeys
def near(S,l,kind,p,done):                                                                                              # the clean spot closest to the one asked for, ten studs off at most
    best=None
    for r in (0,1.5,3,4.5,6,8,10):
        for a in np.arange(1 if r==0 else 12)/12*2*math.pi:
            try: x,h,y,w=spot(S,l,kind,(p[0]+math.cos(a)*r,p[1]+math.sin(a)*r,*p[2:3]))
            except (AssertionError,ValueError): continue
            w=w+[f'only {math.dist(q[:2],(x,y)):.1f} from {q[2]}' for q in done if math.dist(q[:2],(x,y))<7]
            if len(p)>2 and abs(h-p[2])>2.5: w=w+['another storey']
            if not w: return x,h,y,w
            best=best or (x,h,y,w)
    return best
def spot(S,l,kind,p):
    x,y=p[:2]; st=S(x,y); assert st,(l,kind,p,'no ground')
    h,room=min(st,key=lambda q:abs(q[0]-(p[2] if len(p)>2 else min(r[0] for r in st if r[1]>2.5)))); w=WIDE.get(kind,1.2); faults=[]
    if math.hypot(x,y)>118: faults.append('outside the place')
    if room<5: faults.append(f'only {room:.1f} studs of room')
    ring=[]
    for a in np.arange(12)/12*2*math.pi:
        for r in (.5,1): q=S(x+math.cos(a)*w*r,y+math.sin(a)*w*r); ring.append(max([v for v,_ in q if v<h+3.5] or [h-9]))
    ring=np.array(ring); hi,lo=ring.max()-h,h-ring.min()
    if hi>1.45: faults.append(f'something {hi:.1f} high beside it')
    if lo>1.6: faults.append(f'falls away by {lo:.1f}')
    return x,h-max(0,min(.5,lo*.4)),y,faults
if __name__=='__main__':
    out=[]; bad=0; total=0
    for l,T in F.items():
        S=layers(l); f=[]; eels=[]; air=[]; done=[]
        for kind,ps in T.items():
            for p in ps:
                if kind=='air': air.append(f'{{ x = {n(p[0])}, y = {n(p[2])}, z = {n(-p[1])}, r = {n(p[3])} }}'); continue
                if kind=='eel': x,h,y,w=near(S,l,kind,p[:2],done); eels.append(f'{{ x = {n(x)}, y = {n(h+.2)}, z = {n(-y)}, yaw = {n(math.atan2(-p[2],p[3]))} }}')
                else: x,h,y,w=near(S,l,kind,p,done); f.append(f'f("{kind}", {n(x)}, {n(h)}, {n(-y)})'); total+=1
                done.append((x,y,kind))
                if w: bad+=1; print(l,kind,p,f'at {h:.1f}:','; '.join(w))
        out.append(f'	{l} = {{\n		ground = "{ground(S)}",\n		finds = {{ {", ".join(f)} }},\n		eels = {{ {", ".join(eels)} }},\n		air = {{ {", ".join(air)} }},\n	}},'.replace('{  }','{}'))
    open(os.path.join(HERE,'..','DivePlaceFinds.lua'),'w').write('--!strict\n-- Purpose: what can be taken in each of the new places under the sea, where an eel waits and where air is caught (data only, written by game-places/lay_finds.py from the models themselves).\n-- Dependencies: none.\n-- Public: [letter of DivePlaces] = { finds, eels, air, ground }, in the place\'s own space: y above its middle, as its model has it.\n--   ground = its height every 8 studs, a letter each (byte - 80 studs; "!" = nothing there), 30 to a row from x -116, rows from z 43 backwards.\n\nlocal function f(kind: string, x: number, y: number, z: number): any\n	return { kind = kind, x = x, y = y, z = z }\nend\n\nreturn {\n'+'\n'.join(out)+'\n} :: { [string]: any }\n')
    print(total,'finds,',bad,'to look at')
