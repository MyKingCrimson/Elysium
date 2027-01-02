"""python3 out_luau.py : writes ../DivePlaces.lua and ../SeaAnimalMoves.lua from the places and the movement tables, and tries out every film path so that nobody swims through anything"""
import sys,os,json,math,numpy as np; H=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[os.path.join(H,'../game-animals'),os.path.join(H,'../sea-animals')]
from scipy.spatial import cKDTree; from motion import ALL,Animal
C=np.array([[1,0,0],[0,0,1],[0,-1,0]],float); V=lambda *a:np.array(a,float); unit=lambda v:v/np.linalg.norm(v)
def turn(yaw=0,pitch=0,roll=0): a,b,c=np.radians([yaw,pitch,roll]); return np.array([[np.cos(a),-np.sin(a),0],[np.sin(a),np.cos(a),0],[0,0,1]])@np.array([[np.cos(b),0,-np.sin(b)],[0,1,0],[np.sin(b),0,np.cos(b)]])@np.array([[1,0,0],[0,np.cos(c),-np.sin(c)],[0,np.sin(c),np.cos(c)]])
def n(v): s=f'{float(v):.3f}'.rstrip('0').rstrip('.'); return '0' if s in('-0','') else s
def lua(v):
    if isinstance(v,str): return json.dumps(v,ensure_ascii=False)
    if isinstance(v,bool): return str(v).lower()
    if isinstance(v,(int,float,np.floating,np.integer)): return n(v)
    if isinstance(v,dict): return '{ '+', '.join(f'{k} = {lua(q)}' for k,q in v.items() if q is not None)+' }'
    return '{ '+', '.join(lua(q) for q in v)+' }'
vec=lambda p:'Vector3.new('+', '.join(n(q) for q in C@np.asarray(p,float))+')'; hx=lambda h:f'hex("{h}")'
class Raw(str): pass
_l=lua; lua=lambda v:str(v) if isinstance(v,Raw) else ('{ '+', '.join(f'{k} = {lua(q)}' for k,q in v.items() if q is not None)+' }' if isinstance(v,dict) else '{ '+', '.join(lua(q) for q in v)+' }' if isinstance(v,(list,tuple,np.ndarray)) else _l(v))
cf=lambda R,p:Raw('CFrame.new('+', '.join(n(q) for q in C@np.asarray(p,float))+', '+', '.join(f'{q:.5f}'.rstrip('0').rstrip('.') for q in (C@R@C.T).ravel())+')')
#        name, region, x, z, yaw, height of the drawing's zero, radius, site it belongs to
W=dict(A=('The Drowned Street',-10340,-1180,.35,-34,'street'),B=('The Wine Barge',-9842,2895,-.7,-58,'barge'),C=('The Pearl Gardens',14420,-7180,0,-62,'gardens'),D=('The Broken Jaeger',6120,-3890,.5,-89,'jaeger'),E=('The Drowned Press',-15500,-3700,.2,-136,'press'),F=('The Toll Fleet',-18893,-4500,1.2,-112,'toll'),G=('The White Grave',-998,-14825,-.3,-66,'grave'),H=('The Offering Floor',7077,13775,0,-178,'offering'),
 I=('Open water',-19500,5200,.3,-52,None),J=('The Drowned Terraces',-11050,1100,.2,-62,None),K=('The Storm Pillars',-19000,-8000,.6,-120,None),L=('The Ploughed Floor',-6800,-14800,0,-51,None),M=('The Reef Towers',16600,-1500,-.4,-88,None),N=('The Sandfalls',-6500,14100,0,-140,None),O=('The Anchor Field',5000,-2150,.4,-78,None),P=('The Net Rows',2300,-4450,0,-33.5,None),Q=('The Black Plain',-23200,-17600,.2,-318,None))
CALLED={'cobbleshark': 'Cobble Shark', 'kraken': 'Lesser Kraken', 'ray': 'Pearl Ray', 'saltdrake': 'Salt-drake', 'caskbreaker': 'Cask-breaker', 'thresher': 'Storm Thresher', 'seal': 'Rime Seal', 'viper': 'Offering Viper', 'whale': 'Dwarf Whale'}
SPEED=dict(cobbleshark=0,kraken=-3.2,ray=6,saltdrake=5,caskbreaker=1.6,thresher=6.5,seal=6,viper=4.5,whale=4)
DOWN={'J':6}; UP={'B':5}                                                             # seen in the game: the camera looks lower for the shark on the ground; the swimmer stays clear of the kraken's arms
FILM=13.; MID=5.5                                                                     # seconds a place; where in the film the picture stands
def film(l,J):
    d=np.load(f'/tmp/gp/{l}.npz'); T=np.concatenate([d[p['name']+'_P'] for p in J['pieces'] if p['kind']!='roof']).astype(float); r=np.random.default_rng(1); a=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1)/2; k=np.repeat(np.arange(len(T)),np.minimum(400,np.ceil(a*3)).astype(int)); b=r.dirichlet((1,1,1),len(k)); K=cKDTree(np.r_[np.einsum('ij,ijk->ik',b,T[k]),T.mean(1)]); ts=np.linspace(0,FILM,40); out=[]; tracks=[]
    def free(path,pts,least): return min(K.query(p[None]+pts,k=1)[0].min() for p in path)-least
    for name,at,y,pi,ro,s in J['beasts']:
        A=Animal(name); R=turn(y,pi,ro); P=A.pose(A.angles(1.))[0][::7]@R.T*s; h=unit(R[:,0]*[1,1,.35]); at=V(*at); base=K.query(at+P,k=1)[0].min(); best=0
        for q in (1,.75,.5,.3,.15):
            v=SPEED[name]*q
            if v==0: break
            if min(K.query(at+h*v*(t-MID)+P,k=1)[0].min() for t in ts[::3])>=min(.5,base*.8): best=v; break
        out.append((name,at,R,s,h*best,base)); tracks.append((at,h*best,np.linalg.norm(P,axis=1).max()*.35))
    at,y,p,c=J['swim'][0]; at=V(*at); R=turn(y,p); pts=V((0,0,0),(2.5,0,0),(-2.5,0,0),(0,1,0),(0,-1,0)) if 0 else np.array([(0,0,0),(2.6,0,0),(-2.6,0,0),(0,0,1.),(0,0,-1.)],float); best=None
    for v in (6,5,4,3,2):
        for dz in (0,2,-2,4,6):
            for dy in (0,-20,15,-35,35):
                h=turn(y+dy,p*.6)[:,0]; q=[at+V(0,0,dz)+h*v*(t-MID) for t in ts]; c_=free(q,pts,1.6); w=min(np.linalg.norm(a+v_*(t-MID)-z)-g for a,v_,g in tracks for t,z in zip(ts,q)) if tracks else 9
                sc=min(c_,1.5)*3+min(w,2)+v*.8-abs(dz)*.3-abs(dy)*.03
                if best is None or sc>best[0]: best=(sc,at+V(0,0,dz),h*v,c_,w)
    cam=V(*J['camera']['cam']); look=V(*J['camera']['look']); f=unit(look-cam); rt=unit(np.cross(f,V(0,0,1))); cb=None
    for side in (16,-16,11,-11,6,-6):
        a=cam+rt*side+V(0,0,3.); b=cam+f*13-rt*side*.45; cl=min(K.query(a+(b-a)*t)[0] for t in np.linspace(0,1,20)); sc=min(cl,5)+abs(side)*.12
        if cb is None or sc>cb[0]: cb=(sc,a,b,cl)
    print(l,'swimmer free',round(best[3],1),'from animals',round(best[4],1),'speed',round(float(np.linalg.norm(best[2])),1),'camera free',round(cb[3],1),[(o[0],round(float(np.linalg.norm(o[4])),1),round(float(o[5]),1)) for o in out],flush=True); return out,best,cb
def places():
    q=['--!strict','-- Purpose: the seventeen places under the sea: where each lies, its water, lamps, falling sand, fish, animals, and the path of the camera that films it (data only, written by game-places/out_luau.py).','-- Dependencies: none. The meshes are ReplicatedStorage.DivePlaces.Place_<letter>.','-- Public: .List, .ById (letter), .on() -> are its models in the game, .near(x, z, reach) -> Place?, .floor(x, z, bed) -> y (the ground under a place, a little lower than its own)','','local function hex(s: string): Color3','	return Color3.fromHex(s)','end','','export type Place = any','local Places = {}','Places.Radius, Places.Edge, Places.Film, Places.Mid = 125, 120, '+n(FILM)+', '+n(MID)+' -- studs a place fills, studs until the sea\'s own bed; seconds a place is filmed; the second at which everything stands as in the picture','Places.List = {']
    for l,(nm,x,z,yaw,y,site) in W.items():
        J=json.load(open(f'/tmp/gp/{l}.json')); B,S,Cm=film(l,J); w=J['water']; c=J['camera']; low=min(np.load(f'/tmp/gp/{l}.npz')[p['name']+'_P'][...,2].min() for p in J['pieces']); v=math.degrees(2*math.atan(36/c['lens']*.3125)); flash=[]
        L=[]
        for p,col,r,s in J['lamps']:
            col=np.array(col); srgb=np.where(col<=.0031308,col*12.92,1.055*col**(1/2.4)-.055).clip(0,1); h='#%02x%02x%02x'%tuple((srgb*255).round().astype(int))
            if h in('#d9d8f4','#cfd0f6'): continue
            if any(np.linalg.norm(V(*p)-V(*b[0][0])-0)<4 for b in [J['swim']]): continue      # the swimmer carries a real lamp
            L.append((r*s,p,h,r,s))
        L.sort(key=lambda k:-k[0]); L=L[:36]
        q+=['	{',f'		id = "{l}", {"open = true, " if l in "IL" else ""}name = "{nm}", x = {n(x)}, y = {n(y)}, z = {n(z)}, yaw = {n(yaw)}, sink = {n(max(0,-low)+1.2)},'+(f' site = "{site}",' if site else ''),
            f'		water = {{ near = {n(w["near"])}, far = {n(w["dist"])}, tones = {{ {", ".join(hx(k) for k in w["cols"])} }}, light = {n(c["amb"])}, sun = {n(c["sun"])}, sunTone = {hx(c["suncol"])}'+(f', mist = {{ tone = {hx(w["mist"][0])}, high = {n(w["mist"][1])}, strong = {n(w["mist"][3])} }}' if w['mist'] else '')+(f', shaft = {hx(c["shafts"][0])}, shafts = {c["shafts"][1]}' if c['shafts'] else '')+(f', mote = {hx(c["motes"][0])}' if c['motes'] else '')+' },']
        if L: q.append('		lamps = { '+', '.join(f'{{ {vec(p)}, {hx(h)}, {n(r)}, {n(s)} }}' for _,p,h,r,s in L)+' }, -- where, tone, reach, strength')
        if J['streams']: q.append('		sand = { '+', '.join(f'{{ {vec(a[0])}, {vec(a[-1])}, {n(b[0])}, {hx(b[1])}, {hx(b[2])}, {n(b[3])} }}' for a,*b in J['streams'])+' }, -- from, to, width, dark, light, strength')
        if J['shoals']: q.append('		fish = { '+', '.join(f'{{ at = {vec(a)}, n = {k}, spread = Vector3.new({n(sp[0])}, {n(sp[2])}, {n(sp[1])}), back = {hx(a_)}, belly = {hx(b_)}, long = {n(s)}, yaw = {n(yw)} }}' for a,k,sp,a_,b_,s,yw in J['shoals'])+(ESCORT if l=='I' else '')+' },')
        q.append('		animals = { '+', '.join(f'{{ kind = "{b[0]}", at = {cf(b[2],b[1])}, size = {n(b[3])}, drift = {vec(b[4])}, road = {{ '+', '.join('Vector3.new('+', '.join(n(round(v,1)) for v in p)+')' for p in way)+' } }' for b,way in zip(B,ROADS[l]))+' },') # the roads: plan_roads.py
        q.append(f'		film = {{ from = {vec(Cm[1])}, to = {vec(Cm[2])}, look = {vec(V(*c["look"])-V(0,0,DOWN.get(l,0)))}, view = {n(v)}, swim = {vec(S[1]+V(0,0,UP.get(l,0)))}, drift = {vec(S[2])} }},'); q.append('	},')
    q+=['} :: { Place }','','Places.ById = {} :: { [string]: Place }','for _, place in Places.List do','	place.cf = CFrame.new(place.x, place.y, place.z) * CFrame.Angles(0, place.yaw, 0)','	Places.ById[place.id] = place','end','','-- Are the models in the game? Until they are, the older dive sites stand.', 'local ready = false', 'function Places.on(): boolean', '	ready = ready or game:GetService("ReplicatedStorage"):FindFirstChild("DivePlaces") ~= nil', '	return ready', 'end', '','function Places.near(x: number, z: number, reach: number): Place?','	local r = Places.Radius + reach','	for _, place in Places.List do','		if (x - place.x) ^ 2 + (z - place.z) ^ 2 < r * r then','			return place','		end','	end','	return nil','end','','function Places.floor(x: number, z: number, bed: number): number','	local place = Places.near(x, z, Places.Edge)','	if not place then','		return bed','	end','	local far = math.sqrt((x - place.x) ^ 2 + (z - place.z) ^ 2)','	local k = math.clamp((Places.Radius + Places.Edge - far) / Places.Edge, 0, 1)','	k = k * k * (3 - 2 * k)','	return bed + (place.y - place.sink - bed) * k','end','','return Places','']
    open(H+'/../DivePlaces.lua','w').write('\n'.join(q))
ESCORT=', { at = Vector3.new(0, 0, 0), with = 1, n = 48, spread = Vector3.new(15, 7.5, 7), back = hex("#e8dca0"), belly = hex("#8aa08a"), long = 1.3, yaw = 0 }' # the small fish that keep to the first whale
ROADS=json.load(open(H+'/roads.json'))
def moves():
    q=['--!strict','-- Purpose: how the nine sea animals swim and strike: bones, waves and blows as numbers (data only, written by game-places/out_luau.py from game-animals/motion.py).','-- Dependencies: none. Degrees, seconds, studs; turns about the animal\'s own axes: pitch about -Z, yaw about Y, roll about X; it faces +X.','-- Public: [kind] = { called, speed, names, parent, joints, chains = { [name] = { first bone, bones } }, axes (bones that turn about their own), swim, fold, act, body, long }','','local function v(x: number, y: number, z: number): Vector3','	return Vector3.new(x, y, z)','end','','return {']
    for k,D in ALL.items():
        a=Animal(k); q.append(f'	{k} = {{'); q.append(f'		called = "{CALLED[k]}", speed = {n(D["speed"])}, long = {n(np.ptp(a.P[:,0]))},'); q.append('		names = '+lua(a.names)+','); q.append('		parent = '+lua([int(p)+1 for p in a.par])+', -- 0 = none'); q.append('		joints = { '+', '.join('v('+', '.join(n(x) for x in C@j)+')' for j in a.J)+' },'); q.append('		chains = { '+', '.join(f'{c} = {{ {i+1}, {m} }}' for c,(i,m) in a.at.items())+' },')
        if k=='kraken': q.append('		axes = { '+', '.join(f'{c} = {{ '+', '.join('v('+', '.join(n(x) for x in C@a.ax[i][w])+')' for w in range(3))+' }' for c,(i,m) in a.at.items() if c[:3] in('arm','whi'))+' }, -- roll, pitch, yaw')
        q.append('		swim = { -- chains, axis (1 roll, 2 pitch, 3 yaw), at the root, at the tip, later per bone, period, phase, steady'); ax=dict(roll=1,pitch=2,yaw=3)
        for c,x,r,t,lag,per,ph,off in D['swim']: q.append(f'			{{ {lua(c)}, {ax[x]}, {n(r)}, {n(t)}, {n(lag)}, {n(per)}, {n(ph)}, {n(off)} }},')
        q.append('		},')
        if 'fold' in D: q.append('		fold = '+lua(D['fold'])+',')
        q.append('		act = { -- chains, axis, share per bone, later per bone, { second, degrees }')
        for c,x,sh,lag,keys in D['act']:
            m=a.at[c[0]][1]; sh=np.array(sh,float) if len(sh)==m else np.interp(np.linspace(0,1,m),np.linspace(0,1,len(sh)),sh); q.append(f'			{{ {lua(c)}, {ax[x]}, {lua(sh)}, {n(lag)}, {lua([list(p) for p in keys])} }},')
        q.append('		},'); q.append('		body = '+lua({b:[list(p) for p in y] for b,y in D['body'].items()})+', -- the whole animal: x forward, z up'); q.append('	},')
    q+=['} :: { [string]: any }','']; open(H+'/../SeaAnimalMoves.lua','w').write('\n'.join(q))
if __name__=='__main__': moves(); places()
