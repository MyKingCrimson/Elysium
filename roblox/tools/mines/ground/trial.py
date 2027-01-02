"""Runs install/fit_ground.lua outside Studio on the plates of the saved place; the result goes to FIT, for cover.py and scene.py.   LUAU=/path/to/luau"""
import os, sys; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.dirname(HERE)]
from ray import *; from sites import SITES_; import subprocess,json
R = os.path.join(HERE, '../../../'); w=open(R+'mines/offline-tests/world.luau').read()
w+='''
PART.WedgePart=true
local VM=getmetatable(Vector3.zero) VM.__unm=function(a) return a*-1 end VM.Lerp=function(a,b,t) return a+(b-a)*t end
function CFrame.fromMatrix(p,x,y,z) return CFrame.new(p.X,p.Y,p.Z,x.X,y.X,z.X,x.Y,y.Y,z.Y,x.Z,y.Z,z.Z) end
local CS=game:GetService("CollectionService") rawset(CS,"GetTags",function() return {} end) local TG={} rawset(CS,"AddTag",function(_,o,t) TG[t]=TG[t] or {} table.insert(TG[t],o) end) rawset(CS,"GetTagged",function(_,t) local r={} for _,o in ipairs(TG[t] or {}) do if o.Parent then table.insert(r,o) end end return r end)
rawset(workspace,"GetPartBoundsInBox",function() return {} end)
rawset(getmetatable(workspace),"GetAttributes",function(o) return table.clone(rawget(o,"attrs")) end)
local map=Instance.new("Folder") map.Name="ElysiumMap" map.Parent=workspace
local g=Instance.new("Folder") g.Name="Ground" g.Parent=map
local ce=Instance.new("Folder") ce.Name="CaveEntrances" ce.Parent=map
for _,n in ipairs({"EmeraldCave","RubyCave"}) do local f=Instance.new("Folder") f.Name=n f.Parent=ce end
local bh=Instance.new("Folder") bh.Name="HearthholmBlueHour" bh.Parent=map local lk=Instance.new("Folder") lk.Name="Look" lk.Parent=bh local so=Instance.new("Folder") so.Name="Solid" so.Parent=bh
local mm=Instance.new("Folder") mm.Name="MineModels" mm.Parent=game:GetService("ServerStorage")
for _,n in ipairs({"HB_mine__earth","HB_mine__plain"}) do local p=Instance.new("MeshPart") p.Name=n p.Parent=lk local q=Instance.new("MeshPart") q.Name=n.."_open" q.Parent=mm end
for _,z in ipairs({4615,4654.5}) do local p=Instance.new("Part") p.Name="Solid" p.Size=Vector3.new(13,18,4) p.CFrame=CFrame.new(-6518,135.4,z) p.Parent=so end
'''
seen=set(); L=[]
for s in SITES_.values():
    o=s['o']; S=near(o[0],o[2],260)
    for j in S:
        if j in seen or 'ElysiumMap/Ground' not in top(I[j],2) or K[j]>1: continue
        seen.add(j); p=POS[j]; r=ROT[j].ravel(); c=RGB[j]
        L.append(f'{{{int(K[j])},{p[0]},{p[1]},{p[2]},{SZ[j][0]},{SZ[j][1]},{SZ[j][2]},'+','.join('%.7f'%q for q in r)+f',{c[0]},{c[1]},{c[2]}}}')
w+='local D={'+',\n'.join(L)+'}\nfor _,d in ipairs(D) do local p=Instance.new(d[1]==1 and "WedgePart" or "Part") p.Name="G" p.Size=Vector3.new(d[5],d[6],d[7]) p.CFrame=CFrame.new(d[2],d[3],d[4],d[8],d[9],d[10],d[11],d[12],d[13],d[14],d[15],d[16]) p.Color=Color3.fromRGB(d[17],d[18],d[19]) p.Parent=g end\n'
w+='local before=#g:GetDescendants()\nfunction ServerStorage_() return game:GetService("ServerStorage") end\nlocal function FIT()\n'+open(R+'install/fit_ground.lua').read()+'\nend\nFIT() FIT()\nprint("door:") for _,f in ipairs({lk,so}) do for _,p in ipairs(f:GetChildren()) do print("  "..p.Name) end end\nfor _,m in ipairs(g:GetChildren()) do if m.Name:match("^Mine_") then for _,p in ipairs(m:GetChildren()) do local c,s=p.CFrame,p.Size print(("@ %s %.4f %.4f %.4f %.4f %.4f %.4f %s %.0f %.0f %.0f"):format(m.Name,c.p.X,c.p.Y,c.p.Z,s.X,s.Y,s.Z,table.concat(c.r," "),p.Color[1] or 120,p.Color[2] or 140,p.Color[3] or 100)) end end end\nfor _,p in ipairs(ServerStorage_().MineGroundBackup:GetDescendants()) do if p:IsA("BasePart") then print(("@- %.3f %.3f %.3f %s"):format(p.CFrame.p.X,p.CFrame.p.Y,p.CFrame.p.Z,table.concat(p.CFrame.r," "))) end end\nprint("plates",before,#g:GetDescendants())\n'
open('/tmp/fit.luau','w').write(w.replace('--!strict',''))
r=subprocess.run([os.environ.get('LUAU', 'luau'),'/tmp/fit.luau'],capture_output=True,text=True); out=(r.stdout+r.stderr).splitlines(); print('\n'.join(l[:300] for l in out if not l.startswith('@')))
open(os.environ.get('FIT', '/tmp/fit.txt'),'w').write('\n'.join(l for l in out if l.startswith('@')))
