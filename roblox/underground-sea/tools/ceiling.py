"""python3 ceiling.py : install/19_one_vault.lua out of BelowVault, BelowVaultData, BelowRoof and Below as they are now, and as 18 laid them (commit BASE); then a dry run in the mock: install, again, undo, a changed script, no roof"""
import os,subprocess,sys,re
BASE='7534f0b6'; H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; at=lambda c,f:subprocess.run(['git','show',c+':./../'+f],cwd=H,capture_output=True,text=True,check=True).stdout; old=lambda f:at(BASE,f); LAID='b7084875'; rd=lambda f:open(R+f).read() if f.startswith('tools') else at(LAID,f).replace('Clear = 0.95, Bright = 0.6','Clear = 0.95, Bright = 2.4') # 2.4: found by eye in the game; 19 is in the file as commit LAID had it; later changes come with 20
def blk(b): a=b.index('\tRoof = {'); return b[a:b.index('\n\t},',a)+4]
mist=lambda b:next(l for l in b.split('\n') if 'FogEnd = 3000' in l); nb,ob=rd('Below.lua'),old('Below.lua')
t=rd('tools/ceiling.lua')
for k,v in {'--@BASE':rd('tools/base.lua'),'@OLDVAULT':old('BelowVault.lua'),'@OLDDATA':old('BelowVaultData.lua'),'@OLDROOF':old('BelowRoof.lua'),'@NEWVAULT':rd('BelowVault.lua'),'@NEWDATA':rd('BelowVaultData.lua'),'@NEWROOF':rd('BelowRoof.lua'),'@OLDBLOCK':blk(ob)+'\n','@NEWBLOCK':blk(nb)+'\n','@OLDMIST':mist(ob)+'\n','@NEWMIST':mist(nb)+'\n'}.items(): assert ']==]' not in v; t=t.replace(k,v,1)
open(R+'install/19_one_vault.lua','w').write(t); print(len(t.encode()),'bytes')
w=lambda s:'[=====[\n'+s+']=====]'; o=open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)+'''
local mats={} Enum=setmetatable({Material=setmetatable({},{__index=function(_,k) mats[k]=mats[k] or {Name=k} return mats[k] end})},{__index=Enum})
function M.FindFirstAncestorWhichIsA(s,n) local p=s.Parent while p do if p:IsA(n) then return p end p=p.Parent end end
local RS,LIB=game:GetService("ReplicatedStorage"),Instance.new("Folder") LIB.Name="BelowLibrary" LIB.Parent=game:GetService("ServerStorage") local MS=game:GetService("MaterialService")
local function new(c,n,p) local x=inst(c) x.Name=n x.Parent=p return x end local SU=new("Folder","Surfaces",LIB) for i,n in {"band","rock_beds","band_foot"} do local a=new("SurfaceAppearance","SurfaceAppearance",new("MeshPart",n,SU)) a.ColorMap=n a.NormalMap=n.."_n" a.Color="white" end
local function sky() local B=new("Folder","Below",workspace) local S=new("Model","Below_HearthSpur",B) for i,n in {"hearth-spur.Cave__rock","Boulder1__rock","MouthArch__shore","OldShelf__wood","OldShelf__iron"} do local p=new("MeshPart",n,S) p.Color="c"..i p.Material=Enum.Material.Plastic p.MaterialVariant="" p.CFrame=CFrame.new(-5990-i,-2980,4040) if i<4 then local a=new("SurfaceAppearance","SurfaceAppearance",p) a.ColorMap=i<3 and "band" or "band_foot" a.Color="white" end local l=new("PointLight","Lamp",p) l.Brightness=i end return S end local S=sky()
'''
for n,f in (('Below','Below.lua'),('BelowRoof','BelowRoof.lua'),('BelowVault','BelowVault.lua'),('BelowVaultData','BelowVaultData.lua')): o+=f'do local s=new("ModuleScript","{n}",RS) s.Source={w(old(f).rstrip()+chr(10))} end\n'
o+='local I='+w(t.replace('_G.','GX.'))+'''
local function at() local q={} for _,s in RS:GetChildren() do q[s.Name]=s.Source end for i,d in S:GetDescendants() do for _,k in {"Brightness","Color","Material","MaterialVariant","CFrame"} do local ok,v=pcall(function() return d[k] end) if ok and v~=nil then q[i..d.Name..k]=if k=="CFrame" then tostring(v.Position.X) elseif k=="Material" then v.Name else tostring(v) end end end local n=0 for _,d in S:GetDescendants() do if d.ClassName=="SurfaceAppearance" then n+=1 end end q.skins=n return q end
local function same(a,b) for k,v in a do if b[k]~=v and not k:find("^%d") then print("differs",k) return false end end return a.skins==b.skins end local function lightsum() local n=0 for _,d in S:GetDescendants() do if d.ClassName=="PointLight" then n+=d.Brightness end end return n end
local function run(n) local f,e=loadstring(I,n) assert(f,e) print(n,pcall(f)) end
local A=at() local l0=lightsum() run("install") local B=at() print("changed",not same(A,B),"lights",l0,lightsum(),"skins",A.skins,B.skins) run("again") print("same again",same(B,at()),lightsum()) GX.BelowUndo=true run("undo") print("as before",same(A,at()),lightsum(),"variant gone",MS:FindFirstChild("BelowBeds")==nil) run("install after undo") print("same as first",same(B,at()))
GX.BelowUndo=true run("undo") RS.BelowRoof.Source..="-- mine" local C=at() run("a changed script") print("untouched",same(C,at())) for _,s in B do if type(s)=="string" and #s>2000 then assert(loadstring(s)) end end
'''
open('/tmp/ceil.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/ceil.luau'],capture_output=True,text=True); print((r.stdout+r.stderr)[-4500:])
