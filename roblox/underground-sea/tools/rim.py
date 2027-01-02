"""python3 rim.py : install/20_rim_and_arch.lua out of BelowRoof and the Veil in Below; then a dry run in the mock: install, again, undo, a changed script"""
import os,subprocess,re
LAID='b7084875'; H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read(); old=lambda f:subprocess.run(['git','show',LAID+':./../'+f],cwd=H,capture_output=True,text=True,check=True).stdout
ROCKS='{ -5976, -2887, 4225, 20, 1 }, { -5950, -2890, 4226, 110, 1.15 }, { -5926, -2896, 4229, 200, 1.2 }, { -5906, -2916, 4227, 290, 1.1 }, { -5893, -2934, 4226, 60, 1 }'
nb=rd('Below.lua'); a=nb.index('\t\tVeil = {'); veil=nb[a:nb.index('\t\tHaze = { On',a)]; t=rd('tools/rim.lua')
for k,v in {'--@BASE':rd('tools/base.lua'),'@OLDROOF':old('BelowRoof.lua'),'@NEWROOF':rd('BelowRoof.lua'),'@VEIL':veil,'@ROCKS':ROCKS}.items(): assert ']==]' not in v; t=t.replace(k,v,1)
open(R+'install/20_rim_and_arch.lua','w').write(t); print(len(t.encode()),'bytes')
laid=old('Below.lua').replace('Clear = 0.95, Bright = 0.6','Clear = 0.95, Bright = 2.4'); assert laid[:laid.index('\t\tHaze = { On')]+veil+laid[laid.index('\t\tHaze = { On'):]==nb
w=lambda s:'[=====[\n'+s+']=====]'; o=open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)+'''
local get=C.__index C.__index=function(s,k) if k=="Rotation" then return CFrame.fromMatrix(Vector3.new(),Vector3.new(s.r[1],s.r[4],s.r[7]),Vector3.new(s.r[2],s.r[5],s.r[8]),Vector3.new(s.r[3],s.r[6],s.r[9])) end return if type(get)=="function" then get(s,k) else get[k] end
local RS=game:GetService("ReplicatedStorage") local B=Instance.new("Folder") B.Name="Below" B.Parent=workspace local S=Instance.new("Model") S.Name="Below_HearthSpur" S.Parent=B
for i,x in {-6042,-5960} do local p=Instance.new("MeshPart") p.Name="HangRock1__rock" p.Size=Vector3.new(51.6,36.7,43.1) p.CFrame=CFrame.new(x,-2890,4003)*CFrame.Angles(0,math.pi,0) p.Parent=S end
'''
for n,s in (('Below',laid),('BelowRoof',old('BelowRoof.lua'))): o+=f'do local s=Instance.new("ModuleScript") s.Name="{n}" s.Parent=RS s.Source={w(s)} end\n'
o+='local NB='+w(nb)+' local I='+w(t.replace('_G.','GX.'))+'''
GX={} local function at() return RS.Below.Source..RS.BelowRoof.Source..#S:GetDescendants() end local function run(n) local f,e=loadstring(I,n) assert(f,e) print(n,pcall(f)) end
local A=at() run("install") local b=at() print("Below as in the repo",RS.Below.Source==NB) for _,d in S:GetDescendants() do print(d.Name,d.Position.X,d.Position.Y,d.Position.Z,d.Size.X) end run("again") print("same",at()==b) GX.BelowUndo=true run("undo") print("as before",at()==A) RS.BelowRoof.Source..="-- mine" local c=at() run("changed") print("untouched",at()==c)
'''
open('/tmp/rim.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/rim.luau'],capture_output=True,text=True); print((r.stdout+r.stderr)[-3500:])
