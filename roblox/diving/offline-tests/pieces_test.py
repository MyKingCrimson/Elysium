"""Puts the packed pieces in place in a stand-in game, whichever way the import turned them, then lets the game's own code stand them on the sea floor.
Usage: python3 pieces_test.py <luau> <folder written by open-sea/bake.py>"""
import json,os,subprocess,sys,tempfile
HERE=os.path.dirname(os.path.abspath(__file__)); D=sys.argv[2]; rows=json.load(open(D+'/pieces.json')); script=open(D+'/1-place-pieces.lua').read(); stubs=open(HERE+'/stubs.luau').read()
v=lambda a:'Vector3.new(%s)'%','.join(map(str,a))
code='MODS={}\n'+stubs+'''
rawget(workspace,"d").Name="Workspace" game.Name="Elysium Playtest.rbxl" services.RunService.IsRunning=function() return false end
local RS,SS,MS=services.ReplicatedStorage,services.ServerStorage,services.MaterialService
local function RUN(MODE,PIC)
'''+script+'''
end
local ROWS={'''+',\n'.join('{%s,%s,%s,%s,%s,%s,%s,{%s}}'%(*map(json.dumps,r[:5]),v(r[6]),v(r[7]),','.join(map(str,r[8]))) for r in rows)+'''}
for _,n in {"WS_planks","WS_beams","WS_boards","WS_logwall","WS_fieldwall_a1","WS_king_stone","WS_canvas","WS_apple_bark","WS_rock_pass_a"} do local m=make("MaterialVariant",n,MS) m.BaseMaterial="Enum.Material.Plaster" end
local PI={} for _,k in {"sand","silt","grit"} do PI[k.."_Color"]="c"..k PI[k.."_Normal"]="n"..k end
check(string.find(RUN("place",PI),"NOTHING CHANGED"),"nothing imported, nothing done")
local DM=make("Folder","DiveMeshes",RS)
local function old(n) local p=make("MeshPart",n,DM) p.Material,p.Reflectance,p.TextureID="old",0,"" return p end old("Fish") old("JellyBell")
local function import(way)
	local F={}
	for _,r in ROWS do
		local f=F[r[1]] if not f then f=make("Model",r[1],workspace) F[r[1]]=f end
		local p=make("MeshPart",r[3],f) p.Size,p.TextureID,p.Reflectance=r[7],if r[4]=="paint" then "pic"..r[1] else "",0
		local t=CFrame.Angles(0,if way=="straight" then 0 else math.pi,0)
		p.CFrame=if way=="carried" then CFrame.new(40,7,-3)*t*CFrame.new(r[6]) else CFrame.new(40,7,-3)+t*r[6]
		p:SetAttribute("local",way=="baked")
	end
end
for _,way in {"straight","baked","carried"} do
	import(way)
	local said=RUN("check",PI) check(string.find(said,"check: all"),said)
	said=RUN("place",PI) check(string.find(said,"placed: 48 pieces"),said)
	check((string.find(said,"backwards")~=nil)==(way=="baked"),"the fish: "..way)
	for _,r in ROWS do if r[4]~="life" then
		local m=RS.DiveModels["Sea_"..r[2]] local p
		for _,q in m:GetChildren() do if (q.Size-r[7]).Magnitude<1e-3 then p=q end end
		check(p,"its mesh "..r[3])
		local want,c=CFrame.new(table.unpack(r[8])),Vector3.new(.3,1.1,-2)
		local own=if p:GetAttribute("local") then CFrame.Angles(0,math.pi,0)*c else c
		check((p.CFrame*own-want*c).Magnitude<1e-3,way..": stands as it was made "..r[3])
		check((p.TextureID=="pic"..r[1])==(r[4]=="paint"),"its picture "..r[3])
		check(m:FindFirstChild("Rock")~=nil or r[4]~="rock","the rock of its coast")
	end end
	check(DM:FindFirstChild("Fish") and DM:FindFirstChild("JellyBell") and #DM:GetChildren()==2 and #SS.OpenSeaBackup:GetChildren()>=1,"the old life is kept")
	check(not workspace:FindFirstChild("Sea_1"),"Workspace is clean")
	check(string.find(RUN("check",PI),#ROWS-2 .." already in place"),"seen as in place")
end
check(MS.WD_silt.NormalMap=="nsilt" and MS.WD_sand.BaseMaterial=="Material.Sand","the ground's surfaces")
local said=RUN("undo") check(string.find(said,"48 pieces out"),said)
check(#RS.DiveModels:GetChildren()==0 and DM.Fish.Material=="old" and DM.JellyBell.Material=="old" and not MS:FindFirstChild("WD_grit"),"all as it was")
print("pieces_test ok, "..CHECKS.." checks")
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(code)
c=subprocess.run([sys.argv[1],f.name]).returncode; os.unlink(f.name); sys.exit(c)
