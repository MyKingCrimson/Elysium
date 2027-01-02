"""What the game's own code puts at a spot of the open sea: spot(x, z, reach) -> heights of the ground's corners, things, region. Runs DiveGround and DiveSites on the sea's real bed.
The sea's shared modules: folder in SEA; the luau binary: LUAU."""
import os,re,subprocess,tempfile,json,numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); SET=os.path.dirname(HERE); LUAU=os.environ.get('LUAU','/tmp/luau/bin/luau'); SEA=os.environ.get('SEA','/tmp/seash2')
read=lambda p:open(p,encoding='utf-8').read().replace('--!strict\n','\n')
LIVING=('DiveConfig','DiveGround','DiveRules','DivePlaces','DivePlaceFinds','DiveSites','DiveLife','DiveBeasts')
def run(code,mods=('DiveConfig','DiveGround','DiveRules','DivePlaces','DivePlaceFinds','DiveSites')):
    o='MODS = {}\n'+read(SET+'/offline-tests/stubs.luau')
    for n in mods: o+='MODS["%s"] = function(script, require)\n%s\nend\n'%(n,read(f'{SET}/{n}.lua'))
    o+='function THEME(UI, hex)\n%s\nend\n'%read(SET+'/theme_dive.lua.txt')
    for n in sorted(os.listdir(SEA)):
        if re.fullmatch(r'Sea(Config|Field|BedData|ShoreData|Clear|Whirl|Beast|Churn|Water|)\.luau?',n): o+='MODS["%s"] = function(script, require)\n%s\nend\n'%(n.split('.')[0],read(f'{SEA}/{n}'))
    o+='''do local RS=services.ReplicatedStorage local set=make("Folder","Diving",RS)
for _,n in {%s} do place(n,set) end for _, n in { "SeaWater", "Sea", "SeaConfig", "SeaField", "SeaBedData", "SeaShoreData", "SeaClear", "SeaWhirl", "SeaBeast", "SeaChurn" } do if MODS[n] then place(n, RS) end end
place("QualityService", RS, { GetLevel = function() return 3 end, OnChanged = function() end })
local hex=Color3.fromHex local theme={Color={},Sea={foam=hex("#ffffff")}} THEME(theme,hex) place("ElysiumTheme",RS,theme)
make("Folder","DivePlaces",RS) for _, p in lib("DivePlaces").List do make("Model","Place_"..p.id,RS.DivePlaces) end
Sea, Ground, Sites = lib("Sea"), lib("DiveGround"), lib("DiveSites") Sea.setClock(0,1)
land = { floor = function(x,z) return Sites.floor(x,z,Sea.bed(x,z)) end, region = function(x,z) return (Sea.region(x,z)) end, free = function(x,z) return Sea.covers(x,z) and not Sites.kept(x,z,12) end }
%s
end'''%(','.join('"%s"'%n for n in mods),code)
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False,encoding='utf-8') as f: f.write(o)
    r=subprocess.run([LUAU,f.name],capture_output=True,text=True); os.unlink(f.name); assert r.returncode==0,r.stderr[-1500:]+r.stdout[-500:]; return r.stdout
def spot(cx,cz,reach=190,cell=14,sea=True):
    out=run('''local CX,CZ,R,C=%r,%r,%r,%r
local n=math.ceil(R/C) local x0,z0=math.floor(CX/C)*C,math.floor(CZ/C)*C
for j=-n,n do local t={} for i=-n,n do t[#t+1]=string.format("%%.2f",land.floor(x0+i*C,z0+j*C)) end print("H "..table.concat(t," ")) end
print("M",x0,z0,n,land.region(CX,CZ),Sea.bed(CX,CZ))
local S,big=Ground.Scene,{}
for j=math.floor((CZ-R)/S)-1,math.floor((CZ+R)/S)+1 do for i=math.floor((CX-R)/S)-1,math.floor((CX+R)/S)+1 do for _,t in Ground.scene(i,j,land) do table.insert(big,t) end end end
local function say(t) if (t.x-CX)^2+(t.z-CZ)^2<(R+20)^2 then local g,b=theme.Dive.Growth[land.region(t.x,t.z)] or theme.Dive.Growth.orchard,t.build or {1,1,1} local c=t.tone and g[1+math.floor(t.tone*#g)]
print(string.format("T %%s %%.2f %%.2f %%.2f %%.3f %%.3f %%.3f %%.4f %%.4f %%s %%.2f %%.2f %%.2f",t.kind,t.x,t.y-(t.down or 0),t.z,t.yaw,t.size,t.lean,t.gx,t.gz,c and string.format("#%%02x%%02x%%02x",c.R*255,c.G*255,c.B*255) or "-",b[1],b[2],b[3])) end end
for _,t in big do say(t) end
S=Ground.Small for j=math.floor((CZ-R)/S),math.floor((CZ+R)/S) do for i=math.floor((CX-R)/S),math.floor((CX+R)/S) do for _,t in Ground.strewn(i,j,land,big) do say(t) end end end
S=Ground.Fine for j=math.floor((CZ-75)/S),math.floor((CZ+75)/S) do for i=math.floor((CX-75)/S),math.floor((CX+75)/S) do for _,t in Ground.fine(i,j,land) do say(t) end end end
S=Ground.Crawl for j=math.floor((CZ-R)/S),math.floor((CZ+R)/S) do for i=math.floor((CX-R)/S),math.floor((CX+R)/S) do local t=Ground.crawler(i,j,land) if t then say(t) end end end'''%(float(cx),float(cz),float(reach),float(cell)))
    H=[];T=[];M=None
    for l in out.splitlines():
        w=l.split()
        if w[0]=='H': H.append([float(q) for q in w[1:]])
        elif w[0]=='T': T.append((w[1],*map(float,w[2:10]),w[10],*map(float,w[11:14])))
        elif w[0]=='M': M=w
    return dict(h=np.array(H),x0=float(M[1]),z0=float(M[2]),n=int(float(M[3])),cell=cell,region=M[4],bed=float(M[5]),things=T)
def life(cx,cy,cz,T,reach=170):
    """every shoal and animal the game's own code has within reach at second T: lists of (kind, 3x3 turn and place, size, colour)"""
    out=run('''local CX,CY,CZ,T,R=%r,%r,%r,%r,%r local Life,Beasts,Cfg,Theme=lib("DiveLife"),lib("DiveBeasts"),lib("DiveConfig"),theme
local function m(c) local p,r,u,l=c.Position,c.RightVector,c.UpVector,c.LookVector return string.format("%%.3f %%.3f %%.3f %%.4f %%.4f %%.4f %%.4f %%.4f %%.4f %%.4f %%.4f %%.4f",r.X,r.Y,r.Z,u.X,u.Y,u.Z,-l.X,-l.Y,-l.Z,p.X,p.Y,p.Z) end
local L=Cfg.Life local cell=L.Cell local n,fish=math.ceil(R/cell),0 local ci,cj=math.floor(CX/cell),math.floor(CZ/cell)
for ring=0,n do for i=-ring,ring do for j=-ring,ring do if math.max(math.abs(i),math.abs(j))==ring then local h=Life.home(ci+i,cj+j) local s=h.school
if s then local most=math.min(L.Each[3],L.Fish[3]-fish) if most>=5 then fish+=most local way=s.kind.way
for k=1,most do local at,nx=Life.swim(s,k,T),Life.swim(s,k,T+0.12) local z=Vector3.new(4.6,3.2,7)*L.Piece*s.kind.shape*(s.size*(s.kind.size or 1)*(0.75+0.5*Life.hash(k,s.seed))) local c=if s.light then Life.tone(s):Lerp(Theme.Dive.Life.Glow[1],0.55) else Life.tone(s)
print("F "..m(CFrame.lookAt(at,nx)),z.X,z.Y,z.Z,c.R,c.G,c.B,s.light and 1 or 0,way) end end end
for _,q in h.jellies do print("J",q.x,q.y,q.z,q.r,q.tint) end end end end end
local B=Cfg.Beasts local cb=B.Cell for i=math.floor(CX/cb)-1,math.floor(CX/cb)+1 do for j=math.floor(CZ/cb)-1,math.floor(CZ/cb)+1 do local b=Beasts.home(i,j) if b then local at,nx=Beasts.path(b,T),Beasts.path(b,T+0.3)
local k=B.Kinds[b.kind] local f=CFrame.lookAt(at,nx)*CFrame.Angles(0,0,k.bank*(if b.turn>0 then -1 else 1)) for _,one in Beasts.pieces(b.kind,T+b.seed,b.seed,0) do local c=one[2] print("B "..m(f*(c.Rotation+c.Position*b.size)),one[1],b.size) end end end end'''%(float(cx),float(cy),float(cz),float(T),float(reach)),LIVING)
    return [l.split() for l in out.splitlines()]
if __name__=='__main__':
    import sys,collections; s=spot(float(sys.argv[1]),float(sys.argv[2])); print(s['region'],'sea bed',s['bed'],'ground',s['h'].min(),s['h'].max(),'middle',s['h'][s['n'],s['n']]); print(len(s['things']),collections.Counter(t[0] for t in s['things']))
