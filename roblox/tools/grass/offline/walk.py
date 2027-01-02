"""walk.py <dir> : counts in motion what vanishes or appears in one frame within sight. Uses dump's world."""
import sys,re,subprocess
d=sys.argv[1]
src=open('/tmp/q/b.json.lua' if d=='new' else '/tmp/q/a.json.lua').read()
i=src.index('local n=0\nfor i=1,1500')
src=src[:i]+'''
local X0,Z0=-3600,2600
local function go(x,z) root._.CFrame=CFrame.new(x,groundY(x,z)+3,z) workspace._.CurrentCamera.CFrame=CFrame.new(x,groundY(x,z)+8,z) end
local function tick() clock+=1/60 for fn in table.clone(beats) do fn(1/60) end stepFn(1/60) end
for i=1,1200 do tick() end
local function snap(x,z) local t={} for _,p in all do local q=p._ local P=q.CFrame.p if q.Parent and not q.gone and q.Mesh and P.Y>-1000 then
 local dx,dz=P.X-x,P.Z-z local d=math.sqrt(dx*dx+dz*dz) if d<280 then t[p]={P.Y,q.Size.Y,d,P.X,P.Z} end end end return t end
local function hit(t,v) local a,b=math.floor(v[4]*2+.5),math.floor(v[5]*2+.5) for i=-2,2 do for j=-2,2 do if t[(a+i).." "..(b+j)] then return true end end end return false end
local function kind(m) return if m:sub(1,5)=="Clump" or m:sub(1,4)=="Tuft" then "tuft" elseif m:sub(1,5)=="Sward" or m:sub(1,4)=="Lawn" then "sward" elseif m:sub(1,5)=="Broad" then "broad" elseif m:sub(1,7)=="Horizon" then "horizon" else "plant" end
local function measure(label,frames,move,each)
 local x,z=X0,Z0
 local pops={} local worst=0 local ms,mx=0,0
 local last=snap(x,z)
 for f=1,frames do
  if each then each(f) end
  x,z=move(f,x,z) go(x,z)
  local t=real() tick() t=(real()-t)*1000 ms+=t mx=math.max(mx,t)
  local now=snap(x,z) local n=0
  -- a thing pops when a part that showed more than 0.5 stud is gone or a new one shows at once, and no part took the same place
  local at={} for p,v in now do if not last[p] or math.abs(last[p][4]-v[4])+math.abs(last[p][5]-v[5])>1 then at[math.floor(v[4]*2+.5).." "..math.floor(v[5]*2+.5)]=true end end
  local was={} for p,v in last do local w=now[p] if not w or math.abs(w[4]-v[4])+math.abs(w[5]-v[5])>1 then was[math.floor(v[4]*2+.5).." "..math.floor(v[5]*2+.5)]=true end end
  local function up(v) return v[1]+v[2]/2-groundY(v[4],v[5])>0.45*v[2] end
  for p,v in last do local w=now[p] if (not w or math.abs(w[4]-v[4])+math.abs(w[5]-v[5])>1) and up(v) and v[3]<200 and not hit(at,v) then local k=kind(p._.Mesh).." gone" pops[k]=(pops[k] or 0)+1 n+=1 end end
  for p,v in now do local w=last[p] if (not w or math.abs(w[4]-v[4])+math.abs(w[5]-v[5])>1) and up(v) and v[3]<200 and not hit(was,v) then local k=kind(p._.Mesh).." new" pops[k]=(pops[k] or 0)+1 n+=1 end end
  if n>60 then local near,m=1e9,0 for p,v in now do if not last[p] and up(v) then near=math.min(near,v[3]) m=math.max(m,v[3]) end end print('    frame',f,n,'from',near//1,'to',m//1,'moving',#(COV and COV.moving or {})) end worst=math.max(worst,n) last=now
 end
 local l={} for k,v in pops do table.insert(l,k.." "..v) end table.sort(l)
 print(label,"worst frame",worst,"ms mean",string.format("%.2f max %.2f",ms/frames,mx),table.concat(l,", "))
 X0,Z0=x,z
end
measure("still   ",120,function(f,x,z) return x,z end)
measure("walk 16 ",480,function(f,x,z) return x+16/60,z end)
measure("to & fro",360,function(f,x,z) return x+(if f//45%2==0 then 1 else -1)*16/60,z end)
measure("ride 55 ",300,function(f,x,z) return x+55/60,z end)
for i=1,600 do tick() end
measure("late land",300,function(f,x,z) return x,z end,function(f) if f==10 then loadedTo=math.huge end if f%40==0 then local p=inst("Part","Late",land) p._.Size=v3(60,4,60) p._.CFrame=CFrame.new(X0+20,groundY(X0+20,Z0),Z0) p._.Color=ground._.Color p._.attributes.Ground="Grass" if arrive then arrive(p) end if Arr then Arr(p) end end end)
measure("quality ",240,function(f,x,z) return x,z end,function(f) if f==5 then me._.attributes.Quality=2 require(ReplicatedStorage.GrassSystem).setQuality("Medium") end end)
end
'''
src=src.replace('Cover.moving, Cover.still = {}, false','Cover.moving, Cover.still = {}, false COV=Cover',1)
src=src.replace('return { parts = function(_, m, fn) return','return { parts = function(_, m, fn) Arr = fn return',1)

if len(sys.argv)>2:
    src=src.replace('function Cover.sink(b)','function Cover.sink(b) WHY=WHY or {} local w=(not b.sprig and "nosprig" or not b.cf0 and "nocf" or Cover.still and "still" or #Cover.moving>=Cover.MOST and "cap" or "ok") WHY[w]=(WHY[w] or 0)+1',1)
    src=src.replace('function Cover.rise(b)','function Cover.rise(b) WHY=WHY or {} local w="rise "..(Cover.still and "still" or #Cover.moving>=Cover.MOST and "cap" or "ok") WHY[w]=(WHY[w] or 0)+1',1)
    src=src.replace('#rising >= CFG.RiseMost or not entry.cf then','#rising >= CFG.RiseMost or not entry.cf then WHY=WHY or {} WHY.ringcap=(WHY.ringcap or 0)+1',1)
    src=src.replace('	if new and not instant and #rising < CFG.RiseMost then','	if new then WHY=WHY or {} local w="ring "..(instant and "instant" or #rising>=CFG.RiseMost and "cap" or "ok") WHY[w]=(WHY[w] or 0)+1 end\n	if new and not instant and #rising < CFG.RiseMost then',1)
    src=src.replace(' X0,Z0=x,z\nend',' X0,Z0=x,z local q="" for k,v in WHY or {} do q..=k.." "..v.."; " end print("   why",q) WHY={}\nend',1)
open(f'/tmp/q/w_{d}.lua','w').write(src)
r=subprocess.run(['/tmp/lt/luau','-O2',f'/tmp/q/w_{d}.lua'],capture_output=True,text=True)
print('==',d); print('\n'.join(l for l in r.stdout.splitlines()),r.stderr[-900:])
