"""python3 roof.py : install/18_living_roof.lua out of BelowVault, BelowVaultData, BelowCliffGlow, tools/vault.json (src-jan1/packvault.py), BelowRoof, BelowServer, Below (its Roof) and BelowClient; then a dry run: install, again, undo, on the file as it was on Dec 31"""
import os,subprocess,sys,json
H=os.path.dirname(os.path.abspath(__file__))+'/'; R=H+'../'; rd=lambda f:open(R+f).read()
b=rd('Below.lua'); a=b.index('\tRoof = {'); blk=b[a:b.index('\n\t},',a)+4]
OLD1='''if Air then
	game:GetService("RunService").PreRender:Connect(function() if under then Air.frame() end end)
end'''; c=rd('BelowClient.client.lua'); i=c.index('game:GetService("RunService").PreRender'); NEW1=c[i:c.index('\nend)\n',i)+5]
j=c.index('	if under and Roof and not core then Lighting.Ambient'); NEW2=c[j:c.index('\n',c.index('Air.show(core)',j))]; OLD2='	if under and Air and camera then Air.show(core) end'
line=lambda s,k:next(l for l in s.split('\n') if k in l)
BACK,SWIM=line(b,'op = "back"'),line(b,'op = "swim"'); sv=rd('BelowServer.server.lua'); UP='\telseif op == "up" then'
J=json.load(open(H+'vault.json')); SH=''.join('\t{ "%s", %s },\n'%(x[0],', '.join(f'{v:.5f}'.rstrip('0').rstrip('.') for v in x[1:])) for x in J)
t=rd('tools/roof.lua')
for k,v in {'--@BASE':rd('tools/base.lua'),'@VAULT':rd('BelowVault.lua'),'@DATA':rd('BelowVaultData.lua'),'@CLIFF':rd('BelowCliffGlow.lua'),'@SHAPES':SH,'@OLD3':BACK,'@NEW3':BACK+'\n'+SWIM,'@OLD4':UP,'@NEW4':sv[sv.index('\telseif op == "swim"'):sv.index(UP)]+UP,'@ROOFLUA':rd('BelowRoof.lua'),'@BLOCK':blk,'@OLD1':OLD1,'@NEW1':NEW1,'@OLD2':OLD2,'@NEW2':NEW2}.items(): assert ']==]' not in v; t=t.replace(k,v)
open(R+'install/18_living_roof.lua','w').write(t)
if len(sys.argv)>1: # python3 roof.py COMMIT : the scripts as they stand in the file (that commit), the shapes as the importer may bring them (100 times smaller, half turned), and a run without them
    w=lambda s:'[=====[\n'+s+']=====]'; old=lambda f:subprocess.run(['git','show',sys.argv[1]+':./../'+f],cwd=H,capture_output=True,text=True).stdout
    o=open(H+'mock.luau').read().replace('os.date=nil','').replace('local M={}','M={}',1).replace('local function inst','function inst',1)+'''
local CF=getmetatable(CFrame.new(0,0,0)) CF.__index=function(s,k) local r=rawget(s,"r") if k=="RightVector" then return Vector3.new(r[1],r[4],r[7]) end if k=="UpVector" then return Vector3.new(r[2],r[5],r[8]) end return CF[k] end CFrame.identity=CFrame.new(0,0,0) Vector3.zero=Vector3.new(0,0,0) function M.CreateMeshPartAsync() return {} end function M.ApplyMesh() end function M.Destroy(s) s.Parent=nil end
local RS,ST,SS,LIB=game:GetService("ReplicatedStorage"),game:GetService("StarterPlayer"),game:GetService("ServerScriptService"),nil local sp=Instance.new("Folder") sp.Name="StarterPlayerScripts" sp.Parent=ST LIB=Instance.new("Folder") LIB.Name="BelowLibrary" LIB.Parent=game:GetService("ServerStorage")
'''
    for n,f,p in (('Below','Below.lua','RS'),('BelowRoof','BelowRoof.lua','RS'),('BelowClient','BelowClient.client.lua','sp'),('BelowServer','BelowServer.server.lua','SS')): o+=f'do local s=Instance.new("ModuleScript") s.Name="{n}" s.Source={w(old(f))} s.Parent={p} end\n'
    o+='local I='+w(t.replace('_G.','GX.'))+'local function bring(k) local top=Instance.new("Folder") top.Name="Below_Vault1" top.Parent=workspace local T=CFrame.new(50,9,-7)*CFrame.Angles(0,math.pi,0) local function put(n,x,y,z,a,b,c) local p=inst("MeshPart") p.Name=n p.Size=Vector3.new(a,b,c)*k p.CFrame=T*CFrame.new(Vector3.new(x,y,z)*k)*CFrame.Angles(0,math.pi,0) p.Parent=top end put("MarkO__Below_Vault1",0,0,0,2,2,2) put("MarkX__Below_Vault1",40,0,0,2,2,2) put("MarkY__Below_Vault1",0,0,-40,2,2,2)\n'
    o+=''.join(f'put("{x[0]}",{",".join(str(v*x[1]) for v in x[2:])})\n' for x in J)+'''end
local at=function() return RS.Below.Source,RS.BelowRoof.Source,sp.BelowClient.Source,SS.BelowServer.Source end local A,B,C,D=at() local function same(a,b,c,d) local q,w,e,r=at() return a==q and b==w and c==e and d==r end
local function run(n) local f,e=loadstring(I,n) assert(f,e) print(n,pcall(f)) end run("without the shapes") print("untouched",same(A,B,C,D)) bring(.01) run("install") print("workspace empty",not workspace:FindFirstChild("Below_Vault1"),"shapes",#RS.BelowVaultMeshes:GetChildren(),RS.BelowVaultMeshes.VaultA_P01.Size) print("changed",not same(A,B,C,D)) local a,b,c,d=at() run("again") print("same again",same(a,b,c,d))
GX.BelowUndo=true run("undo") print("as before",same(A,B,C,D),"shapes kept",LIB:FindFirstChild("BelowVaultMeshes")~=nil) run("install after undo") print("same as first",same(a,b,c,d)) for _,s in {a,b,c,d} do assert(loadstring(s)) end
'''
    open('/tmp/roofinst.luau','w').write(o); r=subprocess.run(['/tmp/luau/luau','/tmp/roofinst.luau'],capture_output=True,text=True); print((r.stdout+r.stderr)[-3500:])
