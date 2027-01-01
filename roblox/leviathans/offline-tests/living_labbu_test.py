"""LeviathanLivingLabbu through long hunts, told as LeviathanHunt tells it (ten places a second): stones first, never through each other, opens with the time that runs out, no jumps, legs land where they were told, goes down and comes up elsewhere. python3 living_labbu_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); mod=lambda n,pre='':'(function()\n'+pre+strip((H/f'{n}.lua').read_text())+'\nend)()\n'
t='local L0='+mod('LeviathanLiving')+'local Living='+mod('LeviathanLivingLabbu','local require=function() return L0 end\n')+'local Rig='+mod('LeviathanRigLabbu')+'''
local U=30 local WHERE="" local worst={} local function most(k,v,t) if v>(worst[k] or {-1e9})[1] then worst[k]={v,t,WHERE} end end
local V=vector.create local function gap(a,b) return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
for seed=FROM,FROM+1 do
 local a=Living.new(Rig,seed*17) a:stage("measure",0) local told local blows={stones=0,feeler=0,drink=0} local k,next_=0,46 local spot=V(0,0,0) local ship=V(0,0,-900) local moved,here,down=nil,nil,nil local wasF,wasS,wasP,wasDeep,wasOpen=nil,nil,nil,nil,0
 local stoneUp,rimUp=nil,nil local yaw=seed
 for f=0,60*190 do local t=f/60 WHERE=seed..' '..a.mode..' '..(told and told.id..string.format(' %.1f',t-told.at) or '')
  if f==60*36 then a:stage("hunt",t) end
  if t>36 then local w=t*.07+seed ship=spot+V(math.cos(w),0,math.sin(w))*(695+45*math.sin(t*.3)) end
  if t>175 then a:stage("shadow",t)
  elseif t>100 and not moved and (not told or t>told.at+2.5) then spot=V(1700,0,-600) moved=t next_=t+13
  elseif t>next_ and t<162 then k+=1 local id=({"stones","feeler","drink"})[k%3+1] local wind=({stones=2.8,feeler=2.6,drink=6.5})[id] local p=id=="feeler" and ship or spot told={id=id,at=t+wind,p=p} a:windup(id,p.x,p.z,wind,t) assert(a.blow,"a told blow is taken") next_=t+wind+5 end
  local s=a:step(t,spot.x,spot.z,yaw,0,ship)
  if s.hidden then if t>176 then down=t break end else
   assert(a.p.x==a.p.x,"nan") if moved and not here and s.x==spot.x then here=t wasF,wasS=nil,nil assert(a.deep>29,"comes up from below") end
   for i,q in a.stone do local top=q.top.y/U+q.lift-a.deep if top>0 and not stoneUp then stoneUp=t end most("stone in (deg)",q.lean,t) most("stone out (deg)",-q.lean,t) if wasS and math.abs(a.clock-t)<.02 then most("stone deg/s",math.abs(q.lean-wasS[i])*60,t) end end
   most("stones 2 and 3 apart (deg)",math.abs(a.stone[2].lean-a.stone[3].lean),t) most("stones 2 and 3 apart (lengths)",math.abs(a.stone[2].lift-a.stone[3].lift),t)
   if a.leg[1].root.y/U-a.deep>-3 and not rimUp then rimUp=t end
   if wasDeep and a.deep<26 then most("ring lengths/s",math.abs(a.deep-wasDeep)*60,t) end most("ring tips (deg)",a.angle,t)
   if t<34 then most("opens too early",a.open-.05-math.max(0,(t-6)/30),t) most("shuts again",wasOpen-a.open,t) wasOpen=a.open end
   if wasF and t>1 then for i=1,16 do most(a.blow and "leg tip in a blow lengths/s" or "leg tip lengths/s",vector.magnitude(a:foot(i)-wasF[i])*60/U,t) end end
   if a.mode=="stand" and not a.blow then for i=1,16 do local g=a:foot(i) if g.y>-60 and g.y<90 then most("idle leg near the hull (studs short of 90)",90-gap(g,ship),t) end end end
   wasF,wasS,wasDeep={},{},a.deep for i=1,16 do wasF[i]=a:foot(i) end for i,q in a.stone do wasS[i]=q.lean end
   local o={} a:pose(o) if f%5==0 then assert(#o==#Rig.names*7,"joints") for _,v in o do assert(v==v,"nan pose") end end
   if told and math.abs(t-told.at-.12)<1/120 then blows[told.id]+=1 if told.id=="feeler" then local n,low=1e9,1e9 for i in a.blow.pair do local g=a:foot(i) n=math.min(n,gap(g,told.p)) low=math.min(low,g.y) most("leg beside the told place (studs)",gap(g,told.p),t) most("leg above the sea (studs)",g.y,t) end end end
   if told and told.id=="feeler" and math.abs(t-told.at+.6)<1/120 then for i in a.blow.pair do most("warning too low (studs short of 240)",240-a:foot(i).y,t) end end
  end end
 for id,n in blows do assert(n>=3,id..n) end assert(down and down<180.5,"goes down when told") assert(here and here-moved<5,"comes up elsewhere "..tostring(here)) assert(stoneUp and rimUp and rimUp>stoneUp+6,"first only rocks "..tostring(stoneUp).." "..tostring(rimUp).." "..a.mouthAt.y) print(string.format("      first stone at %.1f s, rim at %.1f s",stoneUp,rimUp))
end
for k,v in worst do print(string.format("      most %s %.2f at %.1f s  %s",k,v[1],v[2],v[3] or "")) end
local function lim(k,v) assert((worst[k] or {0})[1]<=v,k.." "..tostring((worst[k] or {0})[1])) end
lim("stone in (deg)",36.5) lim("stone out (deg)",25) lim("stones 2 and 3 apart (deg)",1.5) lim("stones 2 and 3 apart (lengths)",.1) lim("ring tips (deg)",11) lim("opens too early",0) lim("shuts again",.01) lim("leg beside the told place (studs)",90) lim("leg above the sea (studs)",45) lim("warning too low (studs short of 240)",0) lim("idle leg near the hull (studs short of 90)",15) lim("leg tip lengths/s",50) lim("leg tip in a blow lengths/s",130) lim("ring lengths/s",25)
local a=Living.new(Rig,5) a:stage("hunt",0) local c=os.clock() local o={} local n=0 for f=0,3600 do local s=a:step(f/60,0,0,0,0,V(0,0,-640)) if not s.hidden then n+=1 a:pose(o) end end print(string.format("      %.2f ms a picture",(os.clock()-c)/n*1000))
print("ALL OK")
'''
P=[]
for a in (1,3):
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(f'local FROM={a}\n'+t)
    P.append(subprocess.Popen([sys.argv[1],f.name],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True))
for q in P: print(q.communicate()[0][-2800:])
sys.exit(max(abs(q.returncode) for q in P))
