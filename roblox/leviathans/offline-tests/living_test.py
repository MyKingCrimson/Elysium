"""LeviathanLiving through a long hunt: no jumps, no folds, blows that land where they were told, hitboxes on the body, nothing repeated. python3 living_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); mod=lambda n:'(function()\n'+strip((H/f'{n}.lua').read_text())+'\nend)()\n'
t='local Living='+mod('LeviathanLiving')+'local Rig='+mod('LeviathanRigLotan')+'local Boxes='+mod('LeviathanBoxesLive')+'''
local U,N=30,#Rig.spine local worst={} local function most(k,v,t) if v>(worst[k] or {-1})[1] then worst[k]={v,t} end end
for seed=1,4 do
 local a=Living.new(Rig,seed*17) a:stage("measure",0) local sx,sz=330,-1500 local told,blows,ready,down=nil,0,0,nil local last,rate={}, {} local seen={} local out={}
 for f=0,60*150 do local t=f/60 local place=vector.create(200*math.sin(t*.05),0,-t*12)
  sx,sz=place.x+900*math.cos(t*.16),place.z-900*math.sin(t*.16)-300
  if t>10 and a:ready() then ready+=1 if ready%600==599 then told={x=sx,z=sz,at=t+3.4,px=place.x,pz=place.z} a:windup("ram",sx,sz,3.4,t) assert(a.blow,"a told blow is taken") end end
  if t>130 then a:stage("shadow",t) end
  local s=a:step(t,place.x,place.z,.3,20,vector.create(sx,0,sz)) if s.hidden then assert(t>130,"gone too early") down=t break end
  for i=1,N do local p=a.p[i] assert(p.x==p.x) if last[i] then most("speed",vector.magnitude(p-last[i])*60/U,t) end last[i]=p
   if i>1 and i<N then most("bend",math.deg(math.acos(math.clamp(vector.dot(a.b[i-1],a.b[i]),-1,1)))/((Rig.spine[i+1]-Rig.spine[i-1])/2/U),t) end
   if i>1 then local long=(Rig.spine[i]-Rig.spine[i-1]) most("stretch",math.abs(vector.magnitude(a.p[i]-a.p[i-1])/long-1),t) end end
  if told and math.abs(t-told.at)<1/120 then blows+=1 local h=a.p[1]+a.head*220 most("miss",math.sqrt((h.x-told.x)^2+(h.z-told.z)^2),t) assert(h.y<120,"the head is down") end
  if told and t>told.at-.3 and t<told.at+.4 then -- the baked boxes lie on her
   local d=vector.normalize(vector.create(told.x-told.px,0,told.z-told.pz)) local o=vector.create(told.x,0,told.z)-d*Boxes.Lotan.reach local r=vector.create(-d.z,0,d.x) local e=(t-told.at+.3)*30 local i=math.floor(e) local A,B=Boxes.Lotan.frames[i+1],Boxes.Lotan.frames[math.min(i+2,#Boxes.Lotan.frames)] local k=e-i
   local g=function(q) return A[q]+(B[q]-A[q])*k end local w=o+r*g(1)+vector.create(0,g(2),0)-d*g(3) most("box",vector.magnitude(w-a.p[1]),t) end
  if f%30==0 and a.mode=="stand" and not a.blow then table.insert(seen,{a.p[1]-a.root,a.head,t}) end
  if f%600==0 then a:pose(out) assert(#out==#Rig.names*7) end end
 assert(blows>=3,"blows "..blows) assert(down,"goes down when told") -- the same picture a few seconds later?
 local same,n=0,0 for i,p in seen do for j=i+1,#seen do local q=seen[j] local dt=q[3]-p[3] if dt>2 and dt<12 then n+=1 if vector.magnitude(p[1]-q[1])<45 and vector.dot(p[2],q[2])>.995 then same+=1 end end end end most("repeats %",same/n*100,0)
end
for k,v in worst do print(string.format("      most %s %.2f at %.1f s",k,v[1],v[2])) end
assert(worst.speed[1]<170 and worst.bend[1]<45 and worst.stretch[1]<.2 and worst.miss[1]<60 and worst.box[1]<80 and worst["repeats %"][1]<12,"out of bounds")
print("ALL OK")
'''
with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(t)
r=subprocess.run([sys.argv[1],f.name],capture_output=True,text=True); print((r.stdout+r.stderr)[-2500:]); sys.exit(r.returncode)
