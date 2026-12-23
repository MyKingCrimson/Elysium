"""Runs Studio installers offline, in order, on the scripts of a saved place, and compiles every script they changed.

Purpose: shows before a Studio turn which patches no longer fit newer work in the place. Instances are small stand-ins: sources, names,
attributes and folders are real, meshes and geometry are not, and require() gives an empty table.
Dependencies: rbxl_scripts.py (extracts the place), a luau and a luau-compile binary (LUAU_DIR, default /tmp/luau).
Usage: python roblox/tools/rbxl_scripts.py place.rbxl /tmp/place; python roblox/tools/installer_rig/run.py /tmp/place a.lua b.lua ...
  PACKS=<folder of *.manifest.json> stands every armour pack in the workspace, as Studio's importer would. The changed scripts land in /tmp/installer_rig/after. INSTANCES=<json of [path, class]> adds mesh folders of the place. Exit 1 on a failure.
"""
import json,sys,subprocess,os
HERE=os.path.abspath(__file__)
if os.environ.get('PACKS'): os.environ['PACKS']=os.path.abspath(os.environ['PACKS'])
src=os.path.abspath(sys.argv[1]); files=[os.path.abspath(f) for f in sys.argv[2:]]; LUAU=os.environ.get('LUAU_DIR','/tmp/luau'); os.makedirs('/tmp/installer_rig',exist_ok=True); os.chdir('/tmp/installer_rig'); INSTANCES=json.load(open(os.environ['INSTANCES'])) if os.environ.get('INSTANCES') else []
def L(s):
    n=8
    while ']'+'='*n+']' in s: n+=1
    return '['+'='*n+'[\n'+s+']'+'='*n+']'
idx=json.load(open(src+'/_index.json')); tree=[]
for e in idx: tree.append('{path=%s,class="%s",src=%s}'%(L(e['path']),e['class'],L(open(f"{src}/{e['file']}",errors='replace').read())))
stub=r'''
local I={} 
local function new(class,name) return setmetatable({_c=class,_n=name or class,_k={},_a={},_p=nil,_props={}},I) end
local M={}
I.__index=function(o,k)
 if k=="_p" then return nil end if M[k] then return M[k] end
 if k=="Name" then return rawget(o,"_n") elseif k=="ClassName" then return rawget(o,"_c") elseif k=="Parent" then return rawget(o,"_p") end
 local v=rawget(o,"_props")[k] if v~=nil then return v end
 for _,c in rawget(o,"_k") do if c._n==k then return c end end
 if k=="Source" or k=="Value" or k=="TextureID" then return "" end
 error(k.." is not a member of "..o:GetFullName(),2) end
I.__newindex=function(o,k,v)
 if k=="Name" then rawset(o,"_n",v) elseif k=="Parent" then
  local p=rawget(o,"_p") if p then local t=rawget(p,"_k") table.remove(t,table.find(t,o)) end
  rawset(o,"_p",v) if v then table.insert(rawget(v,"_k"),o) end
 else rawget(o,"_props")[k]=v end end
I.__tostring=function(o) return o._n end
function M:FindFirstChild(n,r) for _,c in self._k do if c._n==n then return c end end if r then for _,c in self._k do local f=c:FindFirstChild(n,true) if f then return f end end end return nil end
M.WaitForChild=M.FindFirstChild
function M:FindFirstChildOfClass(n) for _,c in self._k do if c._c==n then return c end end return nil end
M.FindFirstChildWhichIsA=M.FindFirstChildOfClass
function M:GetChildren() return table.clone(self._k) end
function M:GetDescendants() local o={} local function w(x) for _,c in x._k do table.insert(o,c) w(c) end end w(self) return o end
local SUP={Script={LuaSourceContainer=true,BaseScript=true},LocalScript={LuaSourceContainer=true,BaseScript=true},ModuleScript={LuaSourceContainer=true},MeshPart={BasePart=true},Part={BasePart=true}}
function M:IsA(n) return n==self._c or n=="Instance" or (SUP[self._c] or {})[n]==true end
function M:GetAttribute(k) return self._a[k] end
function M:SetAttribute(k,v) self._a[k]=v end
function M:GetFullName() local n=self._n local p=self._p while p and p._p do n=p._n.."."..n p=p._p end return n end
function M:Destroy() self.Parent=nil end
function M:Clone() local c=new(self._c,self._n) c._props=table.clone(self._props) c._a=table.clone(self._a) for _,k in self._k do k:Clone().Parent=c end return c end
function M:IsDescendantOf(x) local p=self._p while p do if p==x then return true end p=p._p end return false end
function M:SetWaypoint() end
local game=new("DataModel","Game")
local SV={} function M:GetService(n) if not SV[n] then local s=game:FindFirstChild(n) or new(n,n) if not s._p then s.Parent=game end SV[n]=s end return SV[n] end
local workspace=game:GetService("Workspace")
local Instance={new=function(c,p) local o=new(c) if p then o.Parent=p end return o end}
local function put(path,class,src)
 -- longest known parent first: names may hold dots
 local at=game local parts=string.split(path,".") 
 for i=1,#parts-1 do local n=parts[i] local c if at==game then c=game:GetService(n) else c=at:FindFirstChild(n) end if not c then c=new("Folder",n) c.Parent=at end at=c end
 local old=class~="MeshPart" and at:FindFirstChild(parts[#parts]) local s if old and old._c=="Folder" and old.Source=="" then s=old rawset(s,"_c",class) else s=new(class,parts[#parts]) s.Parent=at end s.Source=src return s end
local CFrame={identity={},new=function() return {} end} local Enum=setmetatable({},{__index=function() return setmetatable({},{__index=function(_,k) return k end}) end})
function M:GetPivot() return {ToObjectSpace=function() return {} end} end
function M:FindFirstAncestorWhichIsA(c) local p=self._p while p do if p:IsA(c) then return p end p=p._p end return nil end
local require=function() return {} end
local warn=function(...) print("WARN",...) end
'''
INST='local N={'+',\n'.join('{%s,"%s"}'%(L(p),c) for p,c in INSTANCES if p.count('.')<4 and p.split('.')[1:2] and p.split('.')[1] in ('HairMeshes','ItemMeshes','ClothMeshes','FaceItemMeshes'))+'}\nfor _,e in N do put(e[1],e[2],"") end'
PACK=''
if os.environ.get('PACKS'):
    from pathlib import Path
    sys.path.insert(0,str(Path(HERE).parents[2]/'models'/'items')); from write_model_data import left_entries
    for f in sorted(Path(os.environ['PACKS']).glob('pack_armour_*.manifest.json')):
        names=[m for module,models in json.loads(f.read_text()).items() for e in {**models,**left_entries(module,models)}.values() for m in e['meshes']]
        PACK+='do local p=new("Model","%s") p.Parent=workspace for _,n in {%s} do local m=new("MeshPart",n) m.CFrame={} m.Parent=p local a=new("SurfaceAppearance") a.ColorMap,a.NormalMap,a.RoughnessMap,a.MetalnessMap=n,n,n,n a.Parent=m end end\n'%(f.name.split('.')[0],','.join('"%s"'%n for n in names))
out=[stub,'local T={'+',\n'.join(tree)+'}','local seen={} for _,t in T do put(t.path,t.class,t.src) end','local before={} for _,d in game:GetDescendants() do if d:IsA("LuaSourceContainer") then before[d]=d.Source end end',INST,PACK]
for f in files:
    s=open(f).read().replace('--!strict','')
    out.append(f'print("===== {os.path.basename(f)}") do local ok,e=xpcall(function()\n{s}\nend,function(m) return m.."\\n"..debug.traceback() end) if not ok then print("FAILED",string.sub(e,1,700)) end end')
    out.append('for _,v in game:GetService("ServerStorage"):GetChildren() do if v:IsA("StringValue") and not v._a.shown then v._a.shown=true print("REPORT",v.Name) print(v.Value) end end')
out.append('for _,d in game:GetDescendants() do if d:IsA("LuaSourceContainer") and before[d]~=d.Source then print("@@FILE",d:GetFullName(),before[d]==nil and "new" or "changed") print(d.Source) print("@@END") end end')
open('run.luau','w').write('\n'.join(out))
r=subprocess.run([LUAU+'/luau','run.luau'],capture_output=True,text=True); o=r.stdout; print(r.stderr[:1500])
os.makedirs('after',exist_ok=True); [os.remove('after/'+f) for f in os.listdir('after')]
head,*fs=o.split('@@FILE\t'); print(head); bad=0
for f in fs:
    n,body=f.split('\n',1); name,st=n.rsplit(None,1); body=body.rsplit('\n@@END',1)[0]; fn='after/'+name.strip().replace(' ','_')+'.lua'; open(fn,'w').write(body)
    c=subprocess.run([LUAU+'/luau-compile','--null',fn],capture_output=True,text=True); ok=c.returncode==0 and 'Error' not in c.stdout+c.stderr and len(body)<200000; bad+=not ok # Studio refuses a Source of 200,000 characters or more
    print(st,name,len(body),'compiles' if ok else 'BROKEN '+(c.stdout+c.stderr)[:300])
print('broken',bad); sys.exit(1 if bad or 'FAILED' in head or r.returncode else 0)
