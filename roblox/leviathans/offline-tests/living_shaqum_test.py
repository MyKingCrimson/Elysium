"""LeviathanLivingShaqum through long hunts: no jumps, no folds, rings that keep their distance, blows that land where they were told, nothing left standing when he is gone. python3 living_shaqum_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); mod=lambda n,pre='':'(function()\n'+pre+strip((H/f'{n}.lua').read_text())+'\nend)()\n'
t='local L0='+mod('LeviathanLiving')+'local Living='+mod('LeviathanLivingShaqum','local require=function() return L0 end\n')+'local Rig='+mod('LeviathanRigShaqum')+'''
local U=30 local worst={} local function most(k,v,t) if v>(worst[k] or {-1e9})[1] then worst[k]={v,t,WHERE} end end
for seed=FROM,FROM+1 do
 local a=Living.new(Rig,seed*17) a:stage("measure",0) local last,name,told,holes={}, nil,nil,0 local blows={sickles=0,breach=0,feelers=0} local seen,down={},nil local N=a.joints local hole=vector.create(0,0,0) local next_=14 local k=0 local still,move=0,0
 for f=0,60*200 do local t=f/60 local ship=vector.create(1000*math.cos(t*.09+seed),0,-1000*math.sin(t*.09+seed))+hole
  if told and told.id=="breach" and t>told.at then hole=told.p end
  if told and t>told.at+4 and told.id~="breach" and not told.moved then told.moved=true hole=ship+vector.create(700,0,800) end
  if t>185 then a:stage("shadow",t) elseif t>next_ and a:ready() then k+=1 local id=({"sickles","breach","feelers"})[k%3+1] local wind=({sickles=3,breach=3.6,feelers=2.6})[id] told={id=id,at=t+wind,p=ship} a:windup(id,ship.x,ship.z,wind,t) assert(a.blow,"a told blow is taken") next_=t+wind+11 end
  local was=a.mode local s=a:step(t,hole.x,hole.z,.3,0,ship)
  if s.hidden then if t>186 then down=t break end if was=="yank" then for i=1,5 do most("high when gone",a.p[i].y/U,t) end end last={} else
   for i=1,N do WHERE=seed..' '..a.mode..' '..i..' '..string.format('%.1f',a.clock-a.since)..(told and ' '..told.id..string.format(' %.1f',t-told.at) or '') local p=a.p[i] assert(p.x==p.x,"nan") if last[i] and a.holes==holes and p.y>-6*U then most("speed",vector.magnitude(p-last[i])*60/U,t) end last[i]=p
    if i>1 then most("apart %",(vector.magnitude(p-a.p[i-1])/Rig.step-1)*100,t) most("squeezed %",(1-vector.magnitude(p-a.p[i-1])/Rig.step)*100,t) end
    if i>2 then most("bend",math.deg(math.acos(math.clamp(vector.dot(a.b[i-1],a.b[i]),-1,1))),t) most("roll",math.deg(math.acos(math.clamp(vector.dot(vector.normalize(a.r[i-1]-a.b[i]*vector.dot(a.b[i],a.r[i-1])),a.r[i]),-1,1))),t) end end
   holes=a.holes
   if told and math.abs(t-told.at)<1/120 then blows[told.id]+=1 local h=a.p[1] if told.id=="sickles" then if a.blow.far<52 then local g=h+a.head*(9*U) most("miss",math.sqrt((g.x-told.p.x)^2+(g.z-told.p.z)^2),t) most("grip high",math.abs(g.y),t) end else most("miss "..told.id,math.sqrt((h.x-told.p.x)^2+(h.z-told.p.z)^2),t) most("head "..told.id,h.y/U,t) end end
   if a.mode=="stand" and not a.blow and last.h then local v=vector.magnitude(a.node[1]-last.h)*60/U if v<1.6 then still+=1 else move+=1 end end last.h=a.node[1]
   if f%30==0 and a.mode=="stand" and not a.blow then table.insert(seen,{a.p[1]-a.hole,a.head,t,a.heading[1]}) end end
  if f%600==0 then for i=1,5 do local o={} a:pose(o,i) for _,v in o do assert(v==v,"nan pose") end end end end
 for id,n in blows do assert(n>=2,id..n) end assert(down,"goes down when told") print("still share",still/(still+move),"holes",holes)
end
for k,v in worst do print(string.format("      most %s %.2f at %.1f s  %s",k,v[1],v[2],v[3] or "")) end
assert(worst.speed[1]<200 and worst.bend[1]<32 and worst.roll[1]<18 and worst["apart %"][1]<40 and worst["squeezed %"][1]<40 and worst.miss[1]<95 and worst["high when gone"][1]<-3,"out of bounds")
local a=Living.new(Rig,5) a:stage("hunt",0) local c=os.clock() local o={{},{},{},{},{}} local n=0 for f=0,3600 do local s=a:step(f/60,0,0,0,0,vector.create(0,0,-1100)) if not s.hidden then n+=1 for i=1,5 do if a:shown(i) then a:pose(o[i],i) end end end end print(string.format("      %.2f ms a picture",(os.clock()-c)/n*1000))
print("ALL OK")
'''
P=[]                                                                       # four hunts, two at a time
for a in (1,3):
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(f'local FROM={a}\n'+t)
    P.append(subprocess.Popen([sys.argv[1],f.name],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True))
for q in P: print(q.communicate()[0][-2500:])
sys.exit(max(abs(q.returncode) for q in P))
