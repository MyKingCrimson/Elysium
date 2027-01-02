import json,glob,subprocess,re
T={}
for f in ('res_files_0','res_files_1','res_props'): T.update(json.load(open(f+'.json')))
[T.update(json.load(open(f'/tmp/pk2/res_files_{i}.json'))) for i in(0,1)]
T.update(json.load(open('/tmp/pk3/res.json')))
surf={**json.load(open('/tmp/pk3/surf.json')),**json.load(open('surf.json')),**json.load(open('/tmp/pk2/surf.json'))}; o=[open('mock.luau').read().replace('os.date=nil','')]
wrap=lambda s:'[=====[\n'+s.replace('_G.','GX.')+']=====]'
# the import: each file turned by a quarter and moved, one of them 3.571 times too large, some names with .001
o.append('local IMP={}\nlocal function add(file,name,c,s,k,turn) local m=workspace:FindFirstChild(file) if not m then m=Instance.new("Model") m.Name=file m.Parent=workspace end local p=Instance.new("MeshPart") p.Name=name p.TextureID="" local W=CFrame.new(100,50,7)*CFrame.Angles(0,math.rad(turn),0) p.CFrame=W*CFrame.new(c*k) p.Size=s*k p.Parent=m return p end\n')
v=lambda p:'Vector3.new(%s,%s,%s)'%tuple(p); files=sorted({t['file'] for t in T.values()}); b=[]
for j,f in enumerate(files):
    k=3.571 if j==1 else 1; t=90 if j%2 else 0
    for n,c in (('O',(0,0,0)),('X',(40,0,0)),('Y',(0,0,-40))): b.append(f'add("{f}","Mark{n}__{f}",{v(c)},{v((2,2,2))},{k},{t})')
for i,(n,m) in enumerate(T.items()): j=files.index(m['file']); b.append(f'add("{m["file"]}","{n}{".001" if i%50==0 else ""}",{v(m["centre"])},{v(m["size"])},{3.571 if j==1 else 1},{90 if j%2 else 0})')
for s,f in surf.items(): b.append(f'do local p=add("{f}","Surf__{s}",Vector3.new(0,0,0),Vector3.one,1,0) local a=Instance.new("SurfaceAppearance") a.Name="{s}" a.Parent=p end')
for q in range(0,len(b),150): o.append('do '+'\n'.join(b[q:q+150])+' end')
o.append('local function run(name,src) local f,e=loadstring(src,name) assert(f,e) local ok,r=pcall(f) print("== "..name) print(ok,r) return ok end')
for f in sorted(glob.glob('turn/[125678]*')): o.append(f'run("{f}",{wrap(open(f).read())})')
D=open('/mnt/project-files/diving/game-models/install_diving_4.lua').read(); R='/home/user/Elysium/roblox/src/'
src={'ServerScriptService.DiveService':'x\n'+re.search(r'.*if not d.human.Sit and p.Y < SeaConfig.*',D).group(0)+'\ny','ServerScriptService.AdminServer':open(R+'server/AdminServer.server.lua').read(),'StarterPlayer.StarterPlayerScripts.AdminClient':open(R+'client/AdminClient.client.lua').read()}
o.append('do local s=Instance.new("Folder") s.Name="StarterPlayerScripts" s.Parent=game:GetService("StarterPlayer") end')
for p,s in src.items():
    a,n=p.rsplit('.',1); par='game:GetService("%s")'%a.split('.')[0]+(':FindFirstChild("StarterPlayerScripts")' if '.' in a else ''); o.append(f'do local s=Instance.new("LocalScript") s.Name="{n}" s.Source={wrap(s)} s.Parent={par} end')
three=wrap(open('turn/3_scripts.lua').read())
o.append(f'local three={three}\nlocal ac=game:GetService("StarterPlayer").StarterPlayerScripts.AdminClient local before=ac.Source run("3",three) run("3 again",three) local e={{}} for _,p in {{ac,game:GetService("ServerScriptService").AdminServer,game:GetService("ServerScriptService").BelowServer,game:GetService("StarterPlayer").StarterPlayerScripts.BelowClient,game:GetService("ReplicatedStorage").BelowRoof,game:GetService("ReplicatedStorage").Below}} do local f,err=loadstring(p.Source,p.Name) print("compiles",p.Name,f~=nil,err) end print("PATCHED",ac.Source)\nGX.BelowUndo=true run("3 undo",three) print("same as before",ac.Source==before,workspace.FallenPartsDestroyHeight,game:GetService("ServerScriptService"):FindFirstChild("BelowServer"))')
o.append('''print("DUMP") for _,m in workspace.Below:GetChildren() do local all={} for _,p in m:GetChildren() do if p.Name=="Rising" then for _,q in p:GetChildren() do table.insert(all,q) end else table.insert(all,p) end end for _,p in all do local c=p.CFrame local r=c.r print(table.concat({"P",m.Name,p.Name,p.CanCollide and 1 or 0,c.Position.X,c.Position.Y,c.Position.Z,p.Size.X,p.Size.Y,p.Size.Z,r[1],r[2],r[3],r[4],r[5],r[6],r[7],r[8],r[9]}," ")) end end print("fills",fills)''')
o.append(f'GX.BelowUndo=true run("undo island",{wrap(open("turn/2_island_01_RopeHarbour.lua").read())}) print("left",#workspace.Below:GetChildren())')
open('mockrun.luau','w').write('\n'.join(o))
r=subprocess.run(['/tmp/luau/luau','mockrun.luau'],capture_output=True,text=True); open('mock.out','w').write(r.stdout+r.stderr)
