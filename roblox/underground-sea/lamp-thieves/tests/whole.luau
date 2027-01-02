-- the pretended engine that whole.py plays in; the numbers of CombatServer's creature blow are its own (frames from t0, touch asked frame by frame)
local NOW=1000
local realClock=os.clock
_G={}
Random={new=function() return {NextNumber=function() return math.random() end,NextInteger=function(_,a,b) return math.random(a,b) end} end}
local C0=getmetatable(CFrame.new(0,0,0))
local old=CFrame.new
local function quat(x,y,z,w) return {1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w),2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w),2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)} end
local function rot(p,r) return CFrame.fromMatrix(p,Vector3.new(r[1],r[4],r[7]),Vector3.new(r[2],r[5],r[8]),Vector3.new(r[3],r[6],r[9])) end
CFrame.new=function(x,y,z,a,b,c,d) if a then return rot(Vector3.new(x,y,z),quat(a,b,c,d)) end return old(x or 0,y,z) end
function C0.Inverse(s) return s:ToObjectSpace(CFrame.new(0,0,0)) end
C0.__index=function(s,k) if k=="Rotation" then return rot(Vector3.new(),s.r) end return C0[k] end
Enum.X=nil
local ENUMS={} Enum=setmetatable({},{__index=function(_,k) ENUMS[k]=ENUMS[k] or setmetatable({},{__index=function(t,n) local v=k.."."..n rawset(t,n,v) return v end}) return ENUMS[k] end})
workspace.CurrentCamera=Instance.new("Camera")
local IMT=getmetatable(workspace)
local SIG={HealthChanged=1,Died=1,Event=1,OnClientEvent=1,OnServerEvent=1,Heartbeat=1,PreRender=1}
local function signal() local s={l={}} function s:Connect(f) local c={f=f,on=true} table.insert(s.l,c) return {Disconnect=function() c.on=false local i=table.find(s.l,c) if i then table.remove(s.l,i) end end} end function s:Fire(...) for _,c in table.clone(s.l) do if c.on then c.f(...) end end end return s end
local METH={}
function METH.WaitForChild(s,n) return s:FindFirstChild(n) or error("waits for ever: "..n) end
function METH.Destroy(s) s.Parent=nil end
function METH.Fire(s,...) s.Event:Fire(...) end
function METH.FireAllClients(s,...) s.OnClientEvent:Fire(...) end
function METH.FireClient(s,p,...) s.OnClientEvent:Fire(...) end
function METH.FireServer(s,...) s.OnServerEvent:Fire(PLAYER,...) end
function METH.Invoke(s,...) return s.OnInvoke(...) end
local PLAYED={} function METH.Play(s) PLAYED[s.Name]=(PLAYED[s.Name] or 0)+1 end
function METH.BulkMoveTo(_,p,c) for i in p do p[i].CFrame=c[i] end end
local oi,on=IMT.__index,IMT.__newindex
IMT.__index=function(s,k) if METH[k] then return METH[k] end if SIG[k] then local v=rawget(s,"_s") if not v then v={} rawset(s,"_s",v) end v[k]=v[k] or signal() return v[k] end return oi(s,k) end
IMT.__newindex=function(s,k,v) on(s,k,v) if k=="Health" then s.HealthChanged:Fire(v) end end
local waits={}
local task={spawn=function(f) local c=coroutine.create(f) local ok,w=coroutine.resume(c) assert(ok,w) if coroutine.status(c)~="dead" then table.insert(waits,{c,NOW+w}) end end,wait=function(t) return coroutine.yield(t or 0) end}
local G=function(n) return game:GetService(n) end
local RS,SS,SSS=G("ReplicatedStorage"),G("ServerStorage"),G("ServerScriptService")
local P=G("Players") local function new(c,n,p) local i=Instance.new(c) i.Name=n i.Parent=p return i end
PLAYER=new("Player","T",P) PLAYER.UserId=7 P.LocalPlayer=PLAYER
METH.GetPlayers=function() return {PLAYER} end METH.GetPlayerByUserId=function(_,i) return i==7 and PLAYER or nil end
local char=new("Model","Char",nil) PLAYER.Character=char local root=new("Part","HumanoidRootPart",char)
-- scripts of other threads, as far as this one needs them
new("ModuleScript","CombatServer",SSS) new("ModuleScript","MusterService",SSS) local shipM=new("ModuleScript","ShipService",SSS) local compM=new("ModuleScript","CompanyService",SSS)
local strikesM=new("ModuleScript","CreatureStrikes",SSS) strikesM.Source='local CreatureStrikes={}\nlocal made: { [string]: any } = {}\n\nfunction CreatureStrikes.of(kind: string): any\n return made[kind] end\nreturn CreatureStrikes'
new("ModuleScript","Below",RS).Source=BELOW:gsub('\t\t{ op = "thief[^\n]*\n','')
new("Script","BelowServer",SSS).Source='\treturn { ok = false, msg = "Unknown." }\nend\nPlayers.PlayerRemoving'
new("Folder","StarterPlayerScripts",G("StarterPlayer")) local shipsF=new("Folder","Ships",RS) local clientM=new("ModuleScript","ShipClient",shipsF)
-- the imported models: bones where the rigs say, the mesh turned as an importer might
local function sub(src) return src end
local loaded={}
local function env(script) local e={} e.script=script e.task=task e.os={clock=function() return NOW end,date=os.date} e.require=function(m) if loaded[m]==nil then if type(m)~="table" then error("require what? "..tostring(m)) end local f,err=loadstring(m.Source,m.Name) assert(f,err) setfenv(f,env(m)) loaded[m]=f() end return loaded[m] end
	return setmetatable(e,{__index=getfenv(0)}) end
local meshes={} local block=INSTALL:match("local MESHES = (%b{})") meshes=loadstring("return "..block)()
local scripts=loadstring("return "..INSTALL:match("local SCRIPTS = (%b{})\nlocal PATCHES"))()
local rigs={} for _,s in scripts do if s[2]:match("Rig$") then rigs[s[2]:sub(1,-4)]=loadstring(s[4])() end end
local TURN=CFrame.Angles(0,math.pi,0)*CFrame.Angles(math.pi/2,0,0)
for name,m in meshes do
	local part=new("MeshPart",name,workspace) part.Size=Vector3.new(m.size[1],m.size[3],m.size[2]) part.TextureID="" local sa=new("SurfaceAppearance","S",part) sa.ColorMap="pic"..name
	local rig=rigs[m.kind] local made,at={},{} local top=new("Bone","Root",part) local base=CFrame.new(1,2,3)*TURN top.CFrame=base
	for n,b in rig.names do local r=rig.at[b] local up=rig.parent[n] local g=CFrame.new(-r.y,r.z,-r.x)*CFrame.Angles(.3*n,.2,.1) at[b]=g local pn=up>0 and rig.names[up] or nil
		local bone=new("Bone",b,pn and made[pn] or top) bone.CFrame=(pn and at[pn] or CFrame.new(0,0,0)):Inverse()*g made[b]=bone end
end
local function install() local f,err=loadstring(INSTALL,"13") assert(f,err) return f() end
_G.ThiefPictures={StalkCup3Lit_Color="lit"} install() local first=strikesM.Source install() assert(strikesM.Source==first,"twice")
_G.ThiefUndo=true install() assert(not strikesM.Source:find("ElysiumThieves") and not SSS:FindFirstChild("LampThiefService")) install()
print("F2 rows:",select(2,SSS.BelowServer.Source:gsub("thief:","")),select(2,RS.Below.Source:gsub("thief:",""))) assert(loadstring(RS.Below.Source))
-- the ship
local st={x=9000,y=-2999,z=-3000,yaw=1.1,pitch=0,roll=0}
local ship={id=3,hull=HULL,state=st,damage={},owner=PLAYER,lit=true} local book={lamp=true,hold={oil=5}}
local LOG={} local function log(s) table.insert(LOG,string.format("%.1f %s",NOW-1000,s)) end
local deck,sayer=nil,{} function sayer.say(_,a) log('"'..a..'"') end function sayer.share(_,i) local o={} for k,v in i do table.insert(o,k.." "..v) end log("loot "..table.concat(o,", ")) end
loaded[shipM]={get=function(i) return i==3 and ship or nil end,world=function() return {ships={[3]=ship}} end,riderAt=function() if deck then return 3,deck end end,muster=sayer}
loaded[compM]={state=function() return book end,push=function() end}
loaded[clientM]={byId=function() return {predict={pose=st}} end}
-- CombatServer
local fight={state="idle"} local struck=new("BindableEvent","CreatureStruck",SS) local hits=0 local strikesOf
local hook=new("BindableFunction","CombatNPC",SS) local thief
hook.OnInvoke=function(a,m,o) if a=="register" then thief=m strikesOf=env(shipM).require(strikesM).of(o.strikes) fight.bodies=o.bodies return true elseif a=="state" then return fight.state elseif a=="attack" then if fight.state=="idle" then fight.c=strikesOf.start("Strike") fight.t0=NOW fight.last=0 fight.hit=false fight.state="windup" end return fight.state end end
local function combat() if not fight.c then return end local fr=(NOW-fight.t0)*60 local c=fight.c.clip local a,b=math.max(fight.last,c.marks.HitStart),math.min(fr,c.marks.HitEnd)
	if b>a and not fight.hit and deck then local p=root.Position local f=strikesOf.touch("Strike",a,b,nil,p-Vector3.new(0,1.6,0),p+Vector3.new(0,1.6,0),1.35,1,thief) if f then fight.hit=true hits+=1 log(string.format("HIT, frame %.1f",f)) struck:Fire(thief,char,"Strike","hit") end end
	fight.last=fr if fr>c.len then fight.c=nil fight.state="idle" end end
-- start both sides
local function boot(parent,name) local s=parent:FindFirstChild(name) local f,err=loadstring(s.Source,name) assert(f,err) setfenv(f,env(s)) f() end
boot(SSS,"LampThiefServer") boot(G("StarterPlayer").StarterPlayerScripts,"LampThiefClient")
local Data=env(shipM).require(RS.LampThieves.LampThiefData)
RS.LampThiefRemote.OnClientEvent:Connect(function(w,_,n) log(w.." "..tostring(n)) end)
print(SS.LampThiefAdmin:Invoke(KIND,PLAYER).msg) deck=Vector3.new(6,HULL=="Jaeger" and 26.1 or 2.2,HULL=="Jaeger" and 20 or -10)
print(SS.LampThiefAdmin:Invoke(KIND,PLAYER).msg) if not SS.LampThiefAdmin then return end
local Road=env(shipM).require(RS.LampThieves.LampThiefRoad)
local worst,seen,shown,tserver,tclient,nframes=0,0,{},0,0,0 local dt=1/60
local lineLamp=Road.of(HULL).lamp
local function bonesWorld(part,bone) local chain={} local b=bone while b~=part do table.insert(chain,1,b) b=b.Parent end local c=part.CFrame for _,q in chain do c=c*q.CFrame if q.Transform then c=c*q.Transform end end return c end
local ended,hurtAt=false,HURT
for i=1,60*170 do if i>120 and not (thief and thief.Parent) then dt=.1 end NOW+=dt if NOW>1300 then break end
	st.x+=math.sin(1.1)*-.4 st.z-=math.cos(1.1)*.4 st.yaw+=.0005 st.y=-2999+.9*math.sin(NOW*.8) st.pitch=.04*math.sin(NOW*.8+1) st.roll=.05*math.sin(NOW)
	if GUARD>0 and NOW-1000>GUARD then deck=HULL=="Jaeger" and Vector3.new(11,26.1,80) or Vector3.new(2,2.2,37) end
	local fr=Road.frame(st.x,st.y,st.z,st.yaw,st.pitch,st.roll) local w=Road.at(fr,Road.fromGame(deck.X,deck.Y+3,deck.Z)) root.CFrame=CFrame.new(Road.toGame(w))
	local far=(GUARD==0 and KIND=="Stalk" and NOW-1000>45 and NOW-1000<50) and 900 or 60 local L=Road.at(fr,lineLamp) workspace.CurrentCamera.CFrame=CFrame.new(Vector3.new(Road.toGame(L))+Vector3.new(far,20,0))
	combat()
	local a=realClock() G("RunService").Heartbeat:Fire(dt) local b=realClock() G("RunService").PreRender:Fire(dt) local c=realClock() tserver+=b-a tclient+=c-b nframes+=1
	for k,x in table.clone(waits) do if NOW>=x[2] then table.remove(waits,table.find(waits,x)) local ok,wt=coroutine.resume(x[1]) assert(ok,wt) table.insert(waits,{x[1],NOW+wt}) end end
	if hurtAt>0 and NOW-1000>hurtAt and thief and thief.Parent then hurtAt+=4 local h=thief.Humanoid h.Health=math.max(0,h.Health-HURT*2) end
	if i%30==0 then local f=workspace:FindFirstChild("LampThief3") if f then local n=0 for _,p in f:GetChildren() do if p._c=="MeshPart" then n+=1 shown[p.Name]=(shown[p.Name] or 0)+1 end end end end
	-- two ways to the same place: the body on the client's bones against the server's body for blades
	if i%60==0 and fight.bodies and thief and thief.Parent then local f=workspace:FindFirstChild("LampThief3") local body=f and (f:FindFirstChild("StalkBody") or f:FindFirstChild("SnufferFront")) if body then
		local bone; for _,d in body:GetDescendants() do if d.Name==(KIND=="Stalk" and "P5" or "S41") then bone=d end end
		if bone then local at=bonesWorld(body,bone).Position local want=thief.HumanoidRootPart.CFrame.Position+(KIND=="Stalk" and fight.bodies[1].to or fight.bodies[#fight.bodies].from) local d=(at-want).Magnitude seen+=1 if d>worst then worst=d WHEN=NOW-1000 end end end end
end
print(table.concat(LOG,"\n")) print("hits",hits,"lamp now",ship.lit,book.lamp)
print(string.format("client's bones against the server's body: worst %.2f studs at %.1f s, looked %d times",worst,WHEN or 0,seen))
local o={} for k,v in shown do table.insert(o,k.." "..v) end table.sort(o) print("shown (half seconds): "..table.concat(o,", "))
o={} for k,v in PLAYED do table.insert(o,k.." "..v) end print("sounds: "..table.concat(o,", "))
print(string.format("ms a frame: server %.3f client %.3f",tserver/nframes*1000,tclient/nframes*1000))
