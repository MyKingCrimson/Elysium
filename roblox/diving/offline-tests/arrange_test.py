"""python3 arrange_test.py <luau> PACKDIR : runs arrange_places.lua on stand-ins of the imported files, as they are and turned round by the import"""
import sys,os,re,json,subprocess; H=os.path.dirname(os.path.abspath(__file__)); luau,O=sys.argv[1:]; read=lambda p:open(p,encoding='utf-8').read().replace('--!strict\n','\n')
L=json.load(open(O+'/list.json')); T=['F={']
for f,ps in [('Place_'+l,p) for l,p in L['places'].items()]+[('Sea_'+a,[p]) for a,p in L['animals'].items()]: T.append(f'["{f}"]={{'+','.join('{"%s",Vector3.new(%s),Vector3.new(%s)}'%(p['name'],','.join(map(str,p['middle'])),','.join(map(str,p['size']))) for p in ps)+'},')
code=read(H+'/stubs.luau')+'\nMODS={SeaAnimalMoves=function() '+read(H+'/../SeaAnimalMoves.lua')+' end}\n'+'\n'.join(T)+'}\n'+'''
Color3.fromRGB=nil Content.fromUri=function(u) return u end Enum=Enum
local I2=getmetatable(make("Part")) I2.m.WaitForChild=I2.m.WaitForChild
local set=make("Folder","Diving",services.ReplicatedStorage) place("SeaAnimalMoves",set)
local M=lib("SeaAnimalMoves")
local clone=I2.m.Clone I2.m.Clone=function(t) if t.Name=="SeaAnimalMoves" then return t end return clone(t) end
local require=lib2
for _, turn in {0,180} do
	local R=CFrame.new(40,7,-90)*CFrame.Angles(0,math.rad(turn),0)
	for file,rows in F do
		local model=make("Model",file,workspace)
		for _,r in rows do local p=make("MeshPart",r[1],model) p.Size=r[3] p.CFrame=CFrame.new(R*r[2]) p.TextureID="rbxassetid://1" 
			if file:sub(1,4)=="Sea_" then local moves=M[file:sub(5)] local rig=make("Bone","Rig",p) rig.WorldPosition=R*Vector3.zero rig.WorldCFrame=R for i,n in moves.names do local b=make("Bone",n,rig) b.WorldPosition=R*moves.joints[i] end end end
	end
	local function run() '''+read(O+'/arrange_places.lua')+''' end
	run() run()
	local n=0
	for file,rows in F do for _,r in rows do
		if file:sub(1,4)=="Sea_" then check(services.ReplicatedStorage.SeaAnimals[file]:GetAttribute("Turn")==turn,file.." turned") else
		local p=services.ReplicatedStorage.DivePlaces[file][r[1]] check((p.Position-r[2]).Magnitude<0.01,file) check(math.abs(p.CFrame.LookVector.Z+math.cos(math.rad(turn)))<1e-3,file.." looks") end n+=1 end end
	check(n==90,n)
end
print("arrange ok",CHECKS)
'''
open('/tmp/at.luau','w').write(code); sys.exit(subprocess.run([luau,'/tmp/at.luau']).returncode)
