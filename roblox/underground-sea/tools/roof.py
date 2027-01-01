"""python3 roof.py : install/18_living_roof.lua out of BelowStars, BelowWalls, BelowRoof, Below (its Roof) and BelowClient; then a dry run: install, again, undo, on the file as it was on Dec 31"""
import os,subprocess,sys
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read()
b=rd('Below.lua'); a=b.index('\tRoof = {'); blk=b[a:b.index('\n\t},',a)+4]
OLD1='''if Air then
	game:GetService("RunService").PreRender:Connect(function() if under then Air.frame() end end)
end'''; c=rd('BelowClient.client.lua'); i=c.index('game:GetService("RunService").PreRender'); NEW1=c[i:c.index('\nend)\n',i)+5]
j=c.index('	if under and Roof and not core then Lighting.Ambient'); NEW2=c[j:c.index('\n',c.index('Air.show(core)',j))]; OLD2='	if under and Air and camera then Air.show(core) end'
t=rd('tools/roof.lua')
for k,v in {'--@BASE':rd('tools/base.lua'),'@STARS':rd('BelowStars.lua'),'@WALLS':rd('BelowWalls.lua'),'@ROOFLUA':rd('BelowRoof.lua'),'@BLOCK':blk,'@OLD1':OLD1,'@NEW1':NEW1,'@OLD2':OLD2,'@NEW2':NEW2}.items(): assert ']==]' not in v; t=t.replace(k,v)
open(R+'install/18_living_roof.lua','w').write(t)
if len(sys.argv)>1: # the old files, to try it on
    o=open(H+'mock.luau').read().replace('os.date=nil',''); w=lambda s:'[=====[\n'+s+']=====]'; old=lambda f:subprocess.run(['git','show',sys.argv[1]+':./../'+f],cwd=H,capture_output=True,text=True).stdout
    o+='\nlocal RS,ST=game:GetService("ReplicatedStorage"),game:GetService("StarterPlayer") local sp=Instance.new("Folder") sp.Name="StarterPlayerScripts" sp.Parent=ST local l=Instance.new("Folder") l.Name="BelowLibrary" l.Parent=game:GetService("ServerStorage")\n'
    for n,f,p in (('Below','Below.lua','RS'),('BelowRoof','BelowRoof.lua','RS'),('BelowClient','BelowClient.client.lua','sp')): o+=f'do local s=Instance.new("ModuleScript") s.Name="{n}" s.Source={w(old(f))} s.Parent={p} end\n'
    o+='local I='+w(t.replace('_G.','GX.'))+' local A,B,C=RS.Below.Source,RS.BelowRoof.Source,sp.BelowClient.Source local function run(n) local f,e=loadstring(I,n) assert(f,e) print(n,pcall(f)) end run("install") local A2,C2=RS.Below.Source,sp.BelowClient.Source run("again") print("same again",A2==RS.Below.Source,C2==sp.BelowClient.Source) OUT=A2 print("changed",A2~=A,C2~=C) GX.BelowUndo=true run("undo") print("as before",RS.Below.Source==A,RS.BelowRoof.Source==B,sp.BelowClient.Source==C,RS:FindFirstChild("BelowStars"))\n'
    open('/tmp/roofinst.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/roofinst.luau'],capture_output=True,text=True); print((r.stdout+r.stderr)[-1500:])
