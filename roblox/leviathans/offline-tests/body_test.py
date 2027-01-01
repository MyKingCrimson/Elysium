"""Puts each leviathan together from stand-in pieces an importer has turned at random and checks every joint on screen against the clip. python3 body_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); WHO=['Lotan','Kishar','Shaqum','Nuru','Labbu']; fn=lambda f:'function(script)\n'+strip((H/f).read_text())+'\nend'
t='''
local V={}; V.__index=function(a,k) if k=="Magnitude" then return math.sqrt(a.X^2+a.Y^2+a.Z^2) end end; local function vec(x,y,z) return setmetatable({X=x or 0,Y=y or 0,Z=z or 0},V) end; V.__add=function(a,b) return vec(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end; V.__sub=function(a,b) return vec(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
V.__mul=function(a,k) return vec(a.X*k,a.Y*k,a.Z*k) end; V.__div=function(a,k) return vec(a.X/k,a.Y/k,a.Z/k) end; local Vector3={new=vec,zero=vec(),yAxis=vec(0,1,0)}
local C={}; local function cf(p,m) return setmetatable({Position=p,m=m},C) end; local ID={1,0,0,0,1,0,0,0,1}
local function ap(m,v) return vec(m[1]*v.X+m[2]*v.Y+m[3]*v.Z,m[4]*v.X+m[5]*v.Y+m[6]*v.Z,m[7]*v.X+m[8]*v.Y+m[9]*v.Z) end
local function mm(a,b) local o={} for r=0,2 do for c=1,3 do o[r*3+c]=a[r*3+1]*b[c]+a[r*3+2]*b[3+c]+a[r*3+3]*b[6+c] end end return o end
C.__index=function(a,k) if k=="Rotation" then return cf(vec(),a.m) elseif k=="Inverse" then return function(s) local m=s.m; local n={m[1],m[4],m[7],m[2],m[5],m[8],m[3],m[6],m[9]}; local p=ap(n,s.Position); return cf(vec(-p.X,-p.Y,-p.Z),n) end end end
C.__mul=function(a,b) if getmetatable(b)==V then return ap(a.m,b)+a.Position end return cf(ap(a.m,b.Position)+a.Position,mm(a.m,b.m)) end
local CFrame={Angles=function(x,y,z) local cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z); return cf(vec(),mm(mm({1,0,0,0,cx,-sx,0,sx,cx},{cy,0,sy,0,1,0,-sy,0,cy}),{cz,-sz,0,sz,cz,0,0,0,1})) end}
CFrame.new=function(x,y,z,a,b,c,w) if type(x)=="table" then return cf(x,ID) end; if not a then return cf(vec(x,y,z),ID) end return cf(vec(x,y,z),{1-2*(b*b+c*c),2*(a*b-c*w),2*(a*c+b*w),2*(a*b+c*w),1-2*(a*a+c*c),2*(b*c-a*w),2*(a*c-b*w),2*(b*c+a*w),1-2*(a*a+b*b)}) end
local Enum=setmetatable({},{__index=function(_,k) return setmetatable({},{__index=function(_,j) return j end}) end}); local any1={new=function(...) return ... end}; local NumberRange,Vector2,ColorSequence,NumberSequence,NumberSequenceKeypoint=any1,any1,any1,any1,any1; local function colour(r,g,b) return {R=r,G=g,B=b,Lerp=function(a,c,k) return colour(a.R+(c.R-a.R)*k,a.G+(c.G-a.G)*k,a.B+(c.B-a.B)*k) end} end; local Color3={new=function(r,g,b) return colour(r or 0,g or 0,b or 0) end,fromRGB=function(r,g,b) return colour(r/255,g/255,b/255) end}
local I={}; I.__index=I; function I:Emit(n) if EMITS then table.insert(EMITS,n) end end; function I:GetChildren() return self.kids end; function I:IsA(k) return self.Class==k end; function I:GetAttribute(k) return self.at[k] end; function I:FindFirstChild(n,deep) for _,k in self.kids do if k.Name==n then return k end; local f=deep and k:FindFirstChild(n,true); if f then return f end end end; function I:WaitForChild(n) return self:FindFirstChild(n) end; function I:Destroy() self.dead=true end
local BONE={__index=function(b,k) if k=="TransformedWorldCFrame" then return {Position={X=0,Y=rawget(b,"Wet") and -50 or 50,Z=0}} end return I[k] end}
local function inst(class,name,kids,at) return setmetatable({Class=class,Name=name,kids=kids or {},at=at or {}},class=="Bone" and BONE or I) end; function I:Clone() local k={} for _,c in self.kids do table.insert(k,c:Clone()) end; local o=inst(self.Class,self.Name,k,self.at); o.CFrame=self.CFrame; return o end
local TINTS={}; local Instance={new=function(c) local o=inst(c,""); if c=="Highlight" then table.insert(TINTS,o) elseif c=="PointLight" then LIGHTS=LIGHTS or {}; table.insert(LIGHTS,o) end return o end}; local beat; local clock=100; local MODS={}; local MOVED={}
local meshes=inst("Folder","LeviathanMeshes"); local RS=inst("RS","RS",{meshes,inst("M","Sea")}); local world=inst("Folder","Leviathans"); local eye=vec(0,60,0)
local workspace=inst("W","W",{world}); workspace.CurrentCamera={CFrame={Position=eye}}; function workspace:GetServerTimeNow() return clock end; function workspace:BulkMoveTo(p,f) for i,x in p do x.CFrame=f[i] end end
local game={GetService=function(_,n) return n=="ReplicatedStorage" and RS or n=="Lighting" and {ClockTime=22,FindFirstChildOfClass=function() end} or {PreRender={Connect=function(_,f) beat=f return {Disconnect=function() beat=nil end} end}} end}
'''
t+='local clipMods={}\n'
for w in WHO:
    for i in range(1,9):
        f=H/'clips'/f'Clip{w}{i if i>1 else ""}.lua'
        if f.exists(): t+=f'do local m=inst("M","{f.stem}"); m.run={fn("clips/"+f.name)}; table.insert(clipMods,m) end\n'
t+='''local P=inst("F","L",{inst("M","LeviathanMotion"),inst("F","Clips",clipMods)}); local cache={}
for _,n in {"LeviathanLiving","LeviathanRigLotan","LeviathanLivingShaqum","LeviathanRigShaqum","LeviathanLivingKishar","LeviathanRigKishar","LeviathanLivingNuru","LeviathanRigNuru","LeviathanLivingLabbu","LeviathanRigLabbu"} do table.insert(P.kids,inst("M",n)) end
P:FindFirstChild("LeviathanLiving").run='''+fn('LeviathanLiving.lua')+'''
P:FindFirstChild("LeviathanRigLotan").run='''+fn('LeviathanRigLotan.lua')+'''
P:FindFirstChild("LeviathanRigShaqum").run='''+fn('LeviathanRigShaqum.lua')+'''
P:FindFirstChild("LeviathanLivingShaqum").run='''+fn('LeviathanLivingShaqum.lua').replace('require("./LeviathanLiving")','P:FindFirstChild("LeviathanLiving").run()')+'''
P:FindFirstChild("LeviathanRigKishar").run='''+fn('LeviathanRigKishar.lua')+'''
P:FindFirstChild("LeviathanLivingKishar").run='''+fn('LeviathanLivingKishar.lua').replace('require("./LeviathanLiving")','P:FindFirstChild("LeviathanLiving").run()')+'''
P:FindFirstChild("LeviathanRigNuru").run='''+fn('LeviathanRigNuru.lua')+'''
P:FindFirstChild("LeviathanLivingNuru").run='''+fn('LeviathanLivingNuru.lua').replace('require("./LeviathanLiving")','P:FindFirstChild("LeviathanLiving").run()')+'''
P:FindFirstChild("LeviathanRigLabbu").run='''+fn('LeviathanRigLabbu.lua')+'''
P:FindFirstChild("LeviathanLivingLabbu").run='''+fn('LeviathanLivingLabbu.lua').replace('require("./LeviathanLiving")','P:FindFirstChild("LeviathanLiving").run()')+'''
P:FindFirstChild("LeviathanMotion").run='''+fn('LeviathanMotion.lua')+'''
local function require(m) if m.Name=="Sea" then return {level=function() return 3 end} end; if not cache[m] then cache[m]=m.run(m) end return cache[m] end
local Body=('''+fn('LeviathanBody.lua')+''')({Parent=P}); local Motion=require(P:FindFirstChild("LeviathanMotion")); local rnd=Random and Random.new(1)
local seed=7; local function r24() seed=seed*16807%2147483647; return CFrame.Angles(seed%4*math.pi/2,0,0)*CFrame.Angles(0,seed//4%4*math.pi/2,0)*CFrame.Angles(0,0,seed//16%4*math.pi/2) end
for wi,w in {"Lotan","Kishar","Shaqum","Nuru","Labbu"} do
 local books={}; for i=1,3 do local m=P:FindFirstChild("Clips"):FindFirstChild("Clip"..w..(i>1 and i or "")); if m then table.insert(books,require(m)) end end; local clip=Motion.read(books); local store=inst("Folder",w); table.insert(meshes.kids,store)
 for ti,tr in clip.tracks do if ti<=2 then for _,d in {"Near","Mid","Far"} do local S,r0=r24(),r24(); local off=vec(seed%90,40,-seed%70); local part=inst("MeshPart","Lev",nil,{Piece=ti==2 and "Middle" or "Front",Detail=d}); local made={}; local root=inst("Bone","Root"); root.CFrame=CFrame.new(off)*S*r0; table.insert(part.kids,root)
  for n,name in tr.names do if n%3~=0 or true then local h=tr.rest[n]; local k=tr.parent[n]; local g=k>0 and tr.rest[k] or {0,0,0}; local b=inst("Bone",name); local rel=vec(h[1]-g[1],h[2]-g[2],h[3]-g[3]); b.CFrame=cf(r0:Inverse()*rel,ID); made[n]=b; table.insert((k>0 and made[k] or root).kids,b) end end; table.insert(store.kids,part) end end end
 local model=inst("Folder",w..wi,nil,{At=vec(500,.7,-900)}); table.insert(world.kids,model); clock=100; Body.stage(wi,"measure",w); for _=1,60*7 do clock+=1/60; beat(1/60) end; if w~="Labbu" then Body.windup(wi,({Lotan="ram",Kishar="claw",Shaqum="sickles",Nuru="arms"})[w],500,300,3) end; for _=1,110 do clock+=1/60; beat(1/60) end
 local worst,count,shown=0,0,nil
 for _,f in workspace.kids do end
 -- the joints on screen: part, rest frames with the bend of this moment
 local dir=Motion.new(w,clip); dir:stage("measure",100); local s; local t=100; for _=1,60*7 do t+=1/60; s=dir:step(t,500,-900,.7,0) end; if w~="Labbu" then dir:windup(({Lotan="ram",Kishar="claw",Shaqum="sickles",Nuru="arms"})[w],500,300,3,t) end; for _=1,110 do t+=1/60; s=dir:step(t,500,-900,.7,0) end
 local origin=CFrame.new(s.x,3-s.lower,s.z)*CFrame.Angles(0,s.yaw,0)
 for _,part in BUILT do if part.Parent then shown=part.at.Detail; local tr=clip.tracks[part.at.Piece=="Middle" and 2 or 1]; if part.at.Piece~="Middle" or not SEEN then
   local p,q={}, {}; Motion.pose(clip,tr,s.at,p); if s.k<1 then Motion.pose(clip,tr,s.from,q); Motion.mix(p,q,s.k) end; local at={}; for n,name in tr.names do local o=(n-1)*7; local h=tr.rest[n]; local k=tr.parent[n]; local g=k>0 and tr.rest[k] or {0,0,0}; at[n]=(k>0 and at[k] or origin)*CFrame.new(h[1]-g[1],h[2]-g[2],h[3]-g[3])*CFrame.new(p[o+5],p[o+6],p[o+7],p[o+1],p[o+2],p[o+3],p[o+4]) end
   local num={}; for n,name in tr.names do num[name]=n end
   local function walk(node,f) for _,b in node.kids do local x=f*b.CFrame*(b.Transform or CFrame.new(0,0,0)); if num[b.Name] then worst=math.max(worst,(x.Position-at[num[b.Name]].Position).Magnitude); count+=1 end; walk(b,x) end end; walk(part,part.CFrame); if part.at.Piece=="Middle" then SEEN=true end end end end
 SEEN=nil; print(string.format("ok    %s: %d joints on screen (%s) lie where the clip puts them, worst %.3f studs",w,count,tostring(shown),worst)); assert(count>40 and worst<.05,w)
 Body.ended(wi); for _=1,600 do clock+=1/60; if beat then beat(1/60) end end; assert(beat==nil,"not cleaned up"); table.clear(BUILT)
end
-- the one who lives: same way of putting together, moved by LeviathanLiving
do local Rig=require(P:FindFirstChild("LeviathanRigLotan")); local Living=require(P:FindFirstChild("LeviathanLiving")); local store=inst("Folder","Lotan",nil,{Living=true}); for i,k in meshes.kids do if k.Name=="Lotan" then meshes.kids[i]=store end end
 local S,r0=r24(),r24(); local part=inst("MeshPart","Lev",nil,{Piece="Front",Detail="Near"}); local made={}; local root=inst("Bone","Root"); root.CFrame=CFrame.new(vec(20,40,-30))*S*r0; table.insert(part.kids,root)
 for n,name in Rig.names do local h=Rig.rest[n]; local k=Rig.parent[n]; local g=k>0 and Rig.rest[k] or {0,0,0}; local b=inst("Bone",name); b.CFrame=cf(r0:Inverse()*vec(h[1]-g[1],h[2]-g[2],h[3]-g[3]),ID); made[n]=b; table.insert((k>0 and made[k] or root).kids,b) end; for _,d in {"Near","Mid","Far"} do local c=part:Clone(); c.at={Piece="Front",Detail=d}; table.insert(store.kids,c) end; table.clear(BUILT)
 table.insert(world.kids,inst("Folder","Lotan77",nil,{At=vec(500,.7,-900),Prey=vec(900,0,-1900)})); clock=100; Body.stage(77,"measure","Lotan"); local a=Living.new(Rig,77); a:stage("measure",100); local look=vector.create(900,0,-1900); local s
 for f=1,60*16 do clock+=1/60; if f==60*12 then Body.windup(77,"ram",900,-1900,3.4); a:windup("ram",900,-1900,3.4,clock) end; beat(1/60); s=a:step(clock,500,-900,.7,0,look) end
 local out={}; a:pose(out); local worst,count=0,0; local at={}; for n in Rig.names do local o=(n-1)*7; local h=Rig.rest[n]; local k=Rig.parent[n]; local g=k>0 and Rig.rest[k] or {0,0,0}; at[n]=(k>0 and at[k] or CFrame.new(s.x,3,s.z))*CFrame.new(h[1]-g[1],h[2]-g[2],h[3]-g[3])*CFrame.new(out[o+5],out[o+6],out[o+7],out[o+1],out[o+2],out[o+3],out[o+4]) end
 for i=1,#Rig.spine do local p=a.p[i]; worst=math.max(worst,(at[i].Position-vec(p.x,p.y+3,p.z)).Magnitude) end; assert(worst<.05,"the spine lies on her line "..worst)
 local num={}; for n,name in Rig.names do num[name]=n end
 for _,q in BUILT do if q.Parent then local function walk(node,f) for _,b in node.kids do local x=f*b.CFrame*(b.Transform or CFrame.new(0,0,0)); if num[b.Name] then worst=math.max(worst,(x.Position-at[num[b.Name]].Position).Magnitude); count+=1 end; walk(b,x) end end; walk(q,q.CFrame) end end
 print(string.format("ok    Lotan alive: %d joints on screen lie where LeviathanLiving puts them, worst %.3f studs",count,worst)); assert(count==#Rig.names and worst<.05)
 local shown,jump=0,0; local was={}; for f=1,120 do clock+=1/60; eye.X=500+f*12; beat(1/60); for _,h in TINTS do if h.Adornee.Parent and h.Parent==h.Adornee then local k=h.Enabled and 1-h.FillTransparency or 0; if was[h] then jump=math.max(jump,math.abs(k-was[h])) end; was[h]=k; shown=math.max(shown,k) end end end
 assert(shown>.1 and shown<.75 and jump<.02,"outline "..shown.." jumps "..jump); print(string.format("ok    Lotan alive: outline against the haze up to %.2f, never more than %.3f from picture to picture",shown,jump))
 Body.ended(77); for _=1,60*25 do clock+=1/60; if beat then beat(1/60) end end; assert(beat==nil,"not cleaned up") end
-- the worm: five lengths, a brain of his own; what lies deep is put aside and not worked on
do local Rig=require(P:FindFirstChild("LeviathanRigShaqum")); local Living=require(P:FindFirstChild("LeviathanLivingShaqum")); local store=inst("Folder","Shaqum",nil,{Living=true}); for i,k in meshes.kids do if k.Name=="Shaqum" then meshes.kids[i]=store end end
 for ti=1,2 do local tr=Rig.tracks[ti]; local S,r0=r24(),r24(); local part=inst("MeshPart","Lev",nil,{Piece=ti==2 and "Middle" or "Front",Detail="Near"}); local made={}; local root=inst("Bone","Root"); root.CFrame=CFrame.new(vec(20,40,-30))*S*r0; table.insert(part.kids,root)
  for n,name in tr.names do local h=tr.rest[n]; local k=tr.parent[n]; local g=k>0 and tr.rest[k] or {0,0,0}; local b=inst("Bone",name); b.CFrame=cf(r0:Inverse()*vec(h[1]-g[1],h[2]-g[2],h[3]-g[3]),ID); made[n]=b; table.insert((k>0 and made[k] or root).kids,b) end; for _,d in {"Near","Mid","Far"} do local c=part:Clone(); c.at={Piece=part.at.Piece,Detail=d}; table.insert(store.kids,c) end end; table.clear(BUILT)
 table.insert(world.kids,inst("Folder","Shaqum88",nil,{At=vec(500,.7,-900),Prey=vec(900,0,-1900)})); clock=100; Body.stage(88,"measure","Shaqum"); local a=Living.new(Rig,88); a:stage("measure",100); local look=vector.create(900,0,-1900); local s; local aside,most=0,0
 for f=1,60*16 do clock+=1/60; if f==60*13 then Body.windup(88,"sickles",900,-1900,3.0); a:windup("sickles",900,-1900,3.0,clock) end; beat(1/60); s=a:step(clock,500,-900,.7,0,look); if f==60*2 then for _,q in BUILT do if q.Parent and q.CFrame.Position.Y>20000 then aside+=1 end end end end
 local worst,count=0,0; for track=1,5 do if a:shown(track) then local tr=Rig.tracks[track]; local out={}; a:pose(out,track); local at,num={},{}; for n,name in tr.names do num[name]=n; local o=(n-1)*7; local h=tr.rest[n]; local k=tr.parent[n]; local g=k>0 and tr.rest[k] or {0,0,0}; at[n]=(k>0 and at[k] or CFrame.new(s.x,3-s.lower,s.z)*CFrame.Angles(0,s.yaw,0))*CFrame.new(h[1]-g[1],h[2]-g[2],h[3]-g[3])*CFrame.new(out[o+5],out[o+6],out[o+7],out[o+1],out[o+2],out[o+3],out[o+4]) end
   local near,hits=1e9,0; for _,q in BUILT do if q.Parent and (q.at.Piece=="Middle")==(track>1) and q.CFrame.Position.Y<20000 then local sum,c=0,0; local function walk(node,f) for _,b in node.kids do local x=f*b.CFrame*(b.Transform or CFrame.new(0,0,0)); if num[b.Name] then sum=math.max(sum,(x.Position-at[num[b.Name]].Position).Magnitude); c+=1 end; walk(b,x) end end; walk(q,q.CFrame); if sum<near then near,hits=sum,c end end end; worst=math.max(worst,near); count+=hits end end
 print(string.format("ok    Shaqum alive: %d joints on screen lie where LeviathanLivingShaqum puts them, worst %.3f studs; %d lengths put aside while he waits",count,worst,aside)); assert(count>98 and worst<.05 and aside>=1)
 Body.ended(88); for _=1,60*40 do clock+=1/60; if beat then beat(1/60) end end; assert(beat==nil,"not cleaned up") end
 for _,who in {{"Kishar",66,"claw",1900,3.8,"measure"},{"Nuru",67,"arms",1450,2.8,"hunt"},{"Labbu",68,"feeler",700,2.6,"hunt"}} do local W,ID_,blow,far,wind=who[1],who[2],who[3],who[4],who[5]; local Rig=require(P:FindFirstChild("LeviathanRig"..W)); local Living=require(P:FindFirstChild("LeviathanLiving"..W)); local store=inst("Folder",W,nil,{Living=true}); for i,k in meshes.kids do if k.Name==W then meshes.kids[i]=store end end
 local S,r0=r24(),r24(); local part=inst("MeshPart","Lev",nil,{Piece="Shell",Detail="Near"}); local made={}; local root=inst("Bone","Root"); root.CFrame=CFrame.new(vec(20,40,-30))*S*r0; table.insert(part.kids,root)
 for n,name in Rig.names do local h=Rig.rest[n]; local k=Rig.parent[n]; local g=k>0 and Rig.rest[k] or {0,0,0}; local b=inst("Bone",name); b.CFrame=cf(r0:Inverse()*vec(h[1]-g[1],h[2]-g[2],h[3]-g[3]),ID); made[n]=b; table.insert((k>0 and made[k] or root).kids,b) end; for _,d in {"Near","Mid","Far"} do local c=part:Clone(); c.at={Piece="Shell",Detail=d}; table.insert(store.kids,c) end; if W=="Nuru" then local c=part:Clone(); c.at={Piece="Lamps",Detail="Glow",Colour=Color3.fromRGB(90,220,180)}; table.insert(store.kids,c) end; table.clear(BUILT); EMITS={}
 table.insert(world.kids,inst("Folder",W..ID_,nil,{At=vec(0,.7,0),Prey=vec(0,0,-far)})); clock=100; Body.stage(ID_,who[6],W); local a=Living.new(Rig,ID_); a:stage(who[6],100); local look=vector.create(0,0,-far); local s
 for f=1,60*19 do clock+=1/60; if f==60*13 then Body.windup(ID_,blow,0,-far,wind); a:windup(blow,0,-far,wind,clock) end; beat(1/60); s=a:step(clock,0,0,W=="Labbu" and .7 or 0,0,look) end
 local out,at,num={},{},{}; a:pose(out); for n,name in Rig.names do num[name]=n; local o=(n-1)*7; local h=Rig.rest[n]; local k=Rig.parent[n]; local g=k>0 and Rig.rest[k] or {0,0,0}; at[n]=(k>0 and at[k] or CFrame.new(s.x,3-s.lower,s.z)*CFrame.Angles(0,s.yaw,0))*CFrame.new(h[1]-g[1],h[2]-g[2],h[3]-g[3])*CFrame.new(out[o+5],out[o+6],out[o+7],out[o+1],out[o+2],out[o+3],out[o+4]) end
 local near,hits=1e9,0; for _,q in BUILT do if q.Parent and q.CFrame.Position.Y<20000 then local sum,c=0,0; local function walk(node,f) for _,b in node.kids do local x=f*b.CFrame*(b.Transform or CFrame.new(0,0,0)); if num[b.Name] then sum=math.max(sum,(x.Position-at[num[b.Name]].Position).Magnitude); c+=1 end; walk(b,x) end end; walk(q,q.CFrame); if sum<near then near,hits=sum,c end end end
 if W=="Nuru" then local n=0; for _,l in LIGHTS or {} do if l.Brightness>.1 and (l.Parent.Name=="LampR7" or l.Parent.Name=="LampL7") then n+=1 end end; assert(n==2,"both lanterns have a light: "..n); print("ok    Nuru alive: a light on each lantern") end
 print(string.format("ok    %s alive: %d joints on screen lie where her own brain puts them, worst %.3f studs; one blow, %d bursts of %s drops",W,hits,near,#EMITS,table.concat(EMITS," and "))); assert(hits==#Rig.names and near<.05 and #EMITS==2)
 Body.ended(ID_); for _=1,60*40 do clock+=1/60; if beat then beat(1/60) end end; assert(beat==nil,"not cleaned up") end
print("ALL OK")
'''
t=t.replace('function I:Clone()','BUILT={}; SEEN=nil; function I:Clone()').replace('o.CFrame=self.CFrame; return o end','o.CFrame=self.CFrame; if self.Class=="MeshPart" then table.insert(BUILT,o) end return o end')
with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(t)
r=subprocess.run([sys.argv[1],f.name],capture_output=True,text=True); print((r.stdout+r.stderr)[-2500:]); sys.exit(r.returncode)
