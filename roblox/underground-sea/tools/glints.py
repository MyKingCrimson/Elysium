"""python3 glints.py : install/21_lamp_path.lua; dry run in the mock: install, again, undo, a changed script; then BelowAir itself beside two lamps at all four levels"""
import os,subprocess
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read(); old=subprocess.run(['git','show','e25135e4:./../BelowAir.lua'],cwd=H,capture_output=True,text=True,check=True).stdout.replace('sea + 0.55','sea + 1.3'); new=rd('BelowAir.lua')
t=rd('tools/glints.lua')
for k,v in {'--@BASE':rd('tools/base.lua'),'@OLD':old,'@NEW':new}.items(): assert ']==]' not in v; t=t.replace(k,v,1)
open(R+'install/21_lamp_path.lua','w').write(t); print(len(t.encode()),'bytes'); w=lambda s:'[=====[\n'+s+']=====]'
o=open(H+'mock.luau').read().replace('os.date=nil','')+'GX={} local RS=game:GetService("ReplicatedStorage") local s=Instance.new("ModuleScript") s.Name="BelowAir" s.Parent=RS s.Source='+w(old)+' local I='+w(t.replace('_G.','GX.'))+'''
local function run(n) local a=s.Source local f,e=loadstring(I,n) assert(f,e) print(n,pcall(f)) print("changed",s.Source~=a) end local A=s.Source run("install") run("again") GX.BelowUndo=true run("undo") print("as before",s.Source==A) s.Source=s.Source:gsub("sea %+ 1%.3","sea + 0.55") A=s.Source run("with 0.55") print("0.55 kept",s.Source:find("sea + 0.55",1,true)~=nil) GX.BelowUndo=true run("undo") print("as before",s.Source==A) s.Source..="-- mine" run("a changed script")'''
open('/tmp/gl.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/gl.luau'],capture_output=True,text=True); print('\n'.join(l for l in (r.stdout+r.stderr).split('\n') if not l.startswith('[Below]'))[-1500:])
src=open(H+'mocktest_roof.py').read(); ns={'__file__':H+'mocktest_roof.py'}; exec(src[:src.index("o+='''\nlocal cam=")],ns); o=ns['o']
o+='local air=Instance.new("ModuleScript") air.Name="BelowAir" air.Parent=RS air.Source='+w(new)+'''
local cam={ViewportSize={X=1920,Y=844},FieldOfView=70} workspace.CurrentCamera=cam cam.CFrame=CFrame.new(-6000,-2985,4700)
local B=workspace:FindFirstChild("Below") or Instance.new("Folder") B.Name="Below" B.Parent=workspace B.DescendantAdded={Connect=function() return {Disconnect=function() end} end} B.DescendantRemoving=B.DescendantAdded
for i,x in {-6024,-6040} do local p=Instance.new("Part") p.CFrame=CFrame.new(x,-2986,4300) p.Parent=B local l=Instance.new("PointLight") l.Name="Lamp" l.Range=60 l.Color=setmetatable({},{__index={Lerp=function(a) return a end}}) l.Parent=p end
Random={new=function(a) local q=a or 1 return {NextNumber=function(_,x,y) q=(q*16807)%2147483647 local v=q/2147483647 return (x or 0)+((y or 1)-(x or 0))*v end} end} NumberSequence={new=function(k) return k end}
local Air=(loadstring(air.Source,"BelowAir"))()
for L=0,3 do P.LocalPlayer:SetAttribute("Quality",L) Air.show(false) Air.frame() local n,on=0,0 for _,b in workspace:FindFirstChild("BelowAir"):GetChildren() do if b.ClassName=="Beam" and b.TextureLength and b.Texture==require(RS.Below).Air.Glint then n+=1 if b.Enabled then on+=1 end if L==3 then print("beam",b.Brightness,"width",b.Width1,"repeat",b.TextureLength,"keys",#b.Transparency,"from",b.Attachment0.WorldPosition.Z,"to",b.Attachment1.WorldPosition.Z) local last=-1 for _,k in b.Transparency do assert(k[1]>=last and k[1]<=1 and k[2]>=0 and k[2]<=1) last=k[1] end assert(b.Transparency[1][1]==0 and last==1) end end end print("level",L,"glint beams",n,"on",on) end Air.hide() print("left behind",workspace:FindFirstChild("BelowAir"))
'''
open('/tmp/ga.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/ga.luau'],capture_output=True,text=True); print((r.stdout+r.stderr)[-2500:])
