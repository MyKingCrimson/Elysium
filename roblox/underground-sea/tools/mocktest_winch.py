"""python3 mocktest_winch.py OUTDIR : runs 14, 15, 16 in a mock of the engine on a mock library and the real installers of the two islands; then walks the winch hall's unseen boxes."""
import json,re,subprocess,sys,os,math
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; out=sys.argv[1]; os.makedirs(out,exist_ok=True); rd=lambda f:open(R+f).read(); J=json.load(open(R+'src-jan1/res.json'))
wrap=lambda s:'[=====[\n'+s.replace('_G.','GX.')+']=====]'; o=[open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)]
o.append('''
local CF=getmetatable(CFrame.new(0,0,0)) CF.__index=function(s,k) if k=="Rotation" then return CF.Angles(0,0,0)*(s-s.Position) end if k=="LookVector" then return VN(-s.r[3],-s.r[6],-s.r[9]) end return CF[k] end
CF.identity=CFrame.new(0,0,0) function CF.PointToObjectSpace(s,p) return s:ToObjectSpace(CFrame.new(p)).Position end function CF.VectorToWorldSpace(s,v) return s.Rotation*v end function CF.VectorToObjectSpace(s,v) return CF.PointToObjectSpace(s.Rotation,v) end CF.PointToWorldSpace=function(s,v) return s*v end
Vector3.yAxis=Vector3.new(0,1,0) Vector3.xAxis=Vector3.new(1,0,0) VN=Vector3.new
Content={none={}} ColorSequence={new=function(x) return x end} NumberSequence={new=function(x) return x end} NumberSequenceKeypoint={new=function(t,v) return {t,v} end} Vector2=Vector2 or {new=function(x,y) return {X=x,Y=y} end} NumberRange={new=function(a,b) return {a,b} end}
local T={} function M.AddTag(_,i,t) T[t]=T[t] or {} T[t][i]=true end function M.RemoveTag(_,i,t) if T[t] then T[t][i]=nil end end function M.GetTagged(_,t) local r={} for i in T[t] or {} do table.insert(r,i) end return r end function M.HasTag(_,i,t) return T[t] and T[t][i] or false end
function M.IsDescendantOf(s,a) local p=s._p.Parent while p do if p==a then return true end p=p._p.Parent end return false end function M.ApplyMesh() end function M.CreateMeshPartAsync() return inst("MeshPart") end
function M.GetPivot(s) return s._piv or s.WorldPivot or CFrame.identity end
function M.PivotTo(s,c) local old=s:GetPivot() for _,d in s:GetDescendants() do if d:IsA("BasePart") then d.CFrame=c*old:ToObjectSpace(d.CFrame) end end s._piv=c end
local lib=inst("Folder") lib.Name="BelowLibrary" lib.Parent=game:GetService("ServerStorage") local sf,pc=inst("Folder"),inst("Folder") sf.Name="Surfaces" pc.Name="Pieces" sf.Parent=lib pc.Parent=lib
local function piece(a,s,x,y,z,w,h,d,f) local m=pc:FindFirstChild(a) if not m then m=inst("Folder") m.Name=a m.Parent=pc end local p=inst("MeshPart") p.Name=a.."__"..s p:SetAttribute("Surface",s) p.CFrame=CFrame.new(x,y,z) p.Size=VN(w,h,d) p.CanCollide=f~=0 p.CastShadow=true p.Transparency=0 p.Parent=m end
local function plate(n) local p=inst("MeshPart") p.Name=n p.TextureID="" local a=inst("SurfaceAppearance") a.ColorMap=n a.Color="w" a.Parent=p p.Parent=sf end
local function imp(n,x,y,z,w,h,d) local p=inst("MeshPart") p.Name=n p.TextureID="" p.CFrame=CFrame.new(x+50,y+9,z-4) p.Size=VN(w,h,d) p.Transparency=0 p.Parent=workspace return p end
local function run(name,src) local f,e=loadstring(src,name) assert(f,e) local ok,r=pcall(f) print("== "..name) print(ok,r) return ok end
''')
one=rd('install/1_library.lua'); rows=re.findall(r'\{ "([^"]+)", "([^"]+)", ([-\d., ]+) \}',one); b=[f'piece("{a}","{s}",{n})' for a,s,n in rows]; plates=sorted(set(re.findall(r'"([a-z_0-9]+)"',one.split('local SURFACES = {')[1].split('}')[0]))|{'palette2'}|{s for _,s,_ in rows}); b+=[f'plate("{p}")' for p in plates]
for q in range(0,len(b),150): o.append('do '+'\n'.join(b[q:q+150])+' end')
o.append('do local m=inst("Folder") m.Name="MineModels" m.Parent=game:GetService("ServerStorage") local g=inst("Model") g.Name="GalleryRun" g.Parent=m local p=inst("Part") p.Name="Floor" p.CFrame=CFrame.new(40,-0.5,-3) p.Size=VN(82,1,9) p.Parent=g local a=inst("Folder") a.Name="AxholmGallery" a.Parent=m local f=inst("Folder") f.Name="MouthFence" f.Parent=a local s=inst("Folder") s.Name="StarterPlayerScripts" s.Parent=game:GetService("StarterPlayer") end')
for n,par in (('Below','ReplicatedStorage'),('BelowServer','ServerScriptService')):
    o.append(f'do local s=inst("Script") s.Name="{n}" s.Source={wrap(rd(n+(".lua" if n=="Below" else ".server.lua")))} s.Parent=game:GetService("{par}") end')
for f in ('2_island_01_RopeHarbour','2_island_02_HalfwayRock'): o.append(f'run("{f}",{wrap(rd(f"install/{f}.lua"))})')
F='Below_Winch1'; o+=[f'imp("MarkO__{F}",0,0,0,2,2,2) imp("MarkX__{F}",40,0,0,2,2,2) imp("MarkY__{F}",0,0,-40,2,2,2)']
for n,v in J['res'].items(): o.append(f'imp("{v["piece"]}__{v["surface"]}",{",".join(map(str,v["centre"]+v["size"]))})')
for s in ('basalt_col','rock_beds'): o.append(f'do local p=imp("Surf__{s}",0,0,0,1,1,1) local a=inst("SurfaceAppearance") a.ColorMap="{s}" a.Parent=p end')
for v,f in (('A','14_library_winch'),('B','15_cliff_and_ground'),('C','16_winch_hall')): o.append(f'local {v}={wrap(rd(f"install/{f}.lua")).replace("[==[","[===[").replace("]==]","]===]")} run("{f}",{v}) run("{f} again",{v})')
o.append('''local RS,SS=game:GetService("ReplicatedStorage"),game:GetService("ServerScriptService") for _,s in {RS.Below,SS.BelowServer,RS.BelowWinch,SS.BelowWinchServer,game:GetService("StarterPlayer").StarterPlayerScripts.BelowWinchClient} do local f,e=loadstring(s.Source,s.Name) print("compiles",s.Name,f~=nil,e) end
local _,n=RS.Below.Source:gsub("ElysiumWinch","") local _,k=SS.BelowServer.Source:gsub("ElysiumWinch","") print("patches",n,k)
for _,m in {workspace.Below.Below_WinchHall,workspace.Below.Below_RopeHarbour} do for _,p in m:GetDescendants() do if p:IsA("BasePart") then local c=p.CFrame local r=c.r print(table.concat({"P",p.Parent.Name,p.Name,p.CanCollide~=false and 1 or 0,c.Position.X,c.Position.Y,c.Position.Z,p.Size.X,p.Size.Y,p.Size.Z,r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]}," ")) end end end
GX.BelowUndo=true run("undo16",C) GX.BelowUndo=true run("undo15",B) local _,n2=RS.Below.Source:gsub("ElysiumWinch","") print("after undo",n2,workspace.Below:FindFirstChild("Below_WinchHall"),game:GetService("ServerStorage").MineModels.AxholmGallery:FindFirstChild("MouthFence")~=nil,#game:GetService("CollectionService"):GetTagged("BelowOldShape"))''')
open(out+'/run.luau','w').write('\n'.join(o)); r=subprocess.run(['/tmp/luau/luau',out+'/run.luau'],capture_output=True,text=True,timeout=100); open(out+'/out.txt','w').write(r.stdout+r.stderr)
print('\n'.join(l for l in (r.stdout+r.stderr).split('\n') if not l.startswith('P '))[-6000:])
