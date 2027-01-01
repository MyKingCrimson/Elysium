"""LeviathanLivingKishar through long hunts, led as LeviathanHunt leads her (ten places a second): feet that stand do not slide, legs reach them, no jumps, blows land where they were told, nothing left standing when she is gone. python3 living_kishar_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); mod=lambda n,pre='':'(function()\n'+pre+strip((H/f'{n}.lua').read_text())+'\nend)()\n'
t='local L0='+mod('LeviathanLiving')+'local Living='+mod('LeviathanLivingKishar','local require=function() return L0 end\n')+'local Rig='+mod('LeviathanRigKishar')+'''
local U=30 local WHERE="" local worst={} local function most(k,v,t) if v>(worst[k] or {-1e9})[1] then worst[k]={v,t,WHERE} end end
local sin,cos=math.sin,math.cos local function gap(a,b) return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
for seed=FROM,FROM+1 do
 local a=Living.new(Rig,seed*17) a:stage("measure",0) local told local blows={claw=0,stamp=0,tilt=0} local k,next_,low=0,13,-9 local walked,still,down=0,0,nil local lastP,lastQ,lastArm,feet=nil,nil,nil,{}
 local pos,yaw=vector.create(0,0,0),0 local sent,sentYaw=pos,yaw local ship=vector.create(0,0,-1700) local head=seed
 for f=0,60*200 do local t=f/60 WHERE=seed..' '..a.mode..' '..(told and told.id..string.format(' %.1f',t-told.at) or '')
  head+=.04/60 ship+=vector.create(-sin(head),0,-cos(head))*(24/60)
  local face=math.atan2(-(ship.x-pos.x),-(ship.z-pos.z)) local function turn(y,s) local d=(y-yaw+math.pi)%(2*math.pi)-math.pi yaw+=math.clamp(d,-s/60,s/60) end
  if told and t<told.at-.7 then local d=told.stand-pos pos+=d*math.min(1,255/60/math.max(1,vector.magnitude(d))) turn(told.yaw,.7)
  elseif (not told or t>told.at) and t>low and t>9.5 then local b=math.atan2(pos.z-ship.z,pos.x-ship.x)+.1 local g=ship+vector.create(cos(b),0,sin(b))*1700 local d=g-pos pos+=d*math.min(1,162/60/math.max(1,vector.magnitude(d))) turn(face,.34) end
  if t>185 then a:stage("shadow",t) elseif t>next_ and a:ready() then k+=1 local id=({"claw","stamp","tilt"})[k%3+1] local wind=({claw=3.8,stamp=3.4,tilt=4.2})[id] local p=ship+vector.create(-sin(head),0,-cos(head))*(24*.8*wind) local l=a.land[id] local y=math.atan2(-(p.x-pos.x),-(p.z-pos.z)) local st=pos
   if l then y-=math.atan2(l[2],l[1]) st=vector.create(p.x+sin(y)*l[1]+cos(y)*l[2],0,p.z+cos(y)*l[1]-sin(y)*l[2]) else y=yaw end
   told={id=id,at=t+wind,p=p,stand=st,yaw=y} a:windup(id,p.x,p.z,wind,t) assert(a.blow,"a told blow is taken") next_=t+wind+7.5 low=t+wind+3.5 end
  if f%6==0 then sent,sentYaw=pos,yaw end
  local s=a:step(t,sent.x,sent.z,sentYaw,0,ship)
  if s.hidden then if t>186 then down=t break end else
   assert(a.p.x==a.p.x,"nan") local b=a.body
   if lastP and t>1 then most("shell speed",vector.magnitude(a.p-lastP)*60/U,t) most("shell turns deg/s",math.deg(math.acos(math.clamp(vector.dot(b.b,lastQ),-1,1)))*60,t) end lastP,lastQ=a.p,b.b
   local air=0 for i,g in a.foot do if g.air then air+=1 if i%4~=1 and a.foot[i-1].air and not g.stamp and not a.foot[i-1].stamp then most("neighbours in the air",1,t) end else if feet[i] and not feet.air[i] then most("a standing foot slides",vector.magnitude(g.at-feet[i]),t) end end
    if feet[i] then most("foot speed",vector.magnitude(g.at-feet[i])*60/U,t) end feet[i]=g.at feet.air=feet.air or {} feet.air[i]=g.air end most("feet in the air",air,t)
   local o={} a:pose(o) if f%5==0 then for _,v in o do assert(v==v,"nan pose") end end
   if a.mode=="stand" then for i,g in a.foot do if not g.air then most("leg too short",g.short/U,t) end most("low shell",-(a.p.y/U),t) end end
   for s1,arm in a.arm do for q=1,6 do if lastArm then most(s1==1 and (a.blow and "great arm in a blow deg/s" or "great arm deg/s") or "small arm deg/s",math.abs(arm.a[q]-lastArm[s1][q])*60,t) end end end lastArm={table.clone(a.arm[1].a),table.clone(a.arm[2].a)}
   if a.mode=="stand" and not a.blow then if a.walking then walked+=1 else still+=1 end if t>low+4 then most("behind the server",gap(a.p,pos)/U,t) end end
   if told and math.abs(t-told.at)<1/120 then blows[told.id]+=1 if told.id=="stamp" then most("foot misses",gap(a.foot[5].at,told.p),t) end if told.id~="tilt" then most("shell off its stand",gap(a.plan,told.stand),t) end end
   if told and t>told.at-1.1 and t<told.at-.5 then most("restless before a blow",vector.magnitude(a.v)/U,t) end
  end end
 for id,n in blows do assert(n>=3,id..n) end assert(down,"goes down when told") print("walks",walked/(walked+still))
end
for k,v in worst do print(string.format("      most %s %.2f at %.1f s  %s",k,v[1],v[2],v[3] or "")) end
local function lim(k,v) assert((worst[k] or {0})[1]<=v,k.." "..tostring((worst[k] or {0})[1])) end
lim("a standing foot slides",.01) lim("neighbours in the air",0) lim("leg too short",3) lim("foot misses",5) lim("shell off its stand",40) lim("behind the server",12) lim("feet in the air",5)
local a=Living.new(Rig,5) a:stage("hunt",0) local c=os.clock() local o={} local n=0 for f=0,3600 do local s=a:step(f/60,0,0,0,0,vector.create(0,0,-1700)) if not s.hidden then n+=1 a:pose(o) end end print(string.format("      %.2f ms a picture",(os.clock()-c)/n*1000))
print("ALL OK")
'''
P=[]
for a in (1,3):
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(f'local FROM={a}\n'+t)
    P.append(subprocess.Popen([sys.argv[1],f.name],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True))
for q in P: print(q.communicate()[0][-2800:])
sys.exit(max(abs(q.returncode) for q in P))
