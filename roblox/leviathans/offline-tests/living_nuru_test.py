"""LeviathanLivingNuru through long hunts, led as LeviathanHunt leads her (ten places a second): only lanterns until the hunt, the face before the shell, no jumps, no broken arms, blows land where they were told, no idle arm on the ship. python3 living_nuru_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
H=pathlib.Path(__file__).parent.parent; strip=lambda s:s.replace('--!strict','').replace('export type','type'); mod=lambda n,pre='':'(function()\n'+pre+strip((H/f'{n}.lua').read_text())+'\nend)()\n'
t='local L0='+mod('LeviathanLiving')+'local Living='+mod('LeviathanLivingNuru','local require=function() return L0 end\n')+'local Rig='+mod('LeviathanRigNuru')+'''
local U=30 local ROOM=1450 local WHERE="" local worst={} local function most(k,v,t) if v>(worst[k] or {-1e9})[1] then worst[k]={v,t,WHERE} end end
local sin,cos=math.sin,math.cos local function gap(a,b) return math.sqrt((a.x-b.x)^2+(a.z-b.z)^2) end
local function rest(n) local h=Rig.rest[n] return vector.create(h[1],h[2],h[3]) end
for seed=FROM,FROM+1 do
 local a=Living.new(Rig,seed*17) a:stage("measure",0) local told local blows={arms=0,lure=0,drown=0} local k,next_,low=0,24,-9 local down,was,last=nil,nil,nil local face,shell
 local pos,yaw=vector.create(0,0,0),0 local sent,sentYaw=pos,yaw local ship=vector.create(0,0,-ROOM) local head=seed
 for f=0,60*190 do local t=f/60 WHERE=seed..' '..a.mode..' '..(told and told.id..string.format(' %.1f',t-told.at) or '')
  if f==60*11 then a:stage("hunt",t) end
  if t>11 then head+=.04/60 ship+=vector.create(-sin(head),0,-cos(head))*(24/60) end
  local to=math.atan2(-(ship.x-pos.x),-(ship.z-pos.z)) local function turn(y,s) local d=(y-yaw+math.pi)%(2*math.pi)-math.pi yaw+=math.clamp(d,-s/60,s/60) end
  if told and t<told.at-.6 then local d=told.stand-pos pos+=d*math.min(1,250/60/math.max(1,vector.magnitude(d))) turn(told.yaw,.7)
  elseif (not told or t>told.at) and t>low and t>20.5 then local b=math.atan2(pos.z-ship.z,pos.x-ship.x)+.14 local g=ship+vector.create(cos(b),0,sin(b))*ROOM local d=g-pos pos+=d*math.min(1,110/60/math.max(1,vector.magnitude(d))) turn(to,.3) end
  if t>172 then a:stage("shadow",t) elseif t>next_ and a:ready() then k+=1 local id=({"arms","lure","drown"})[k%3+1] local wind=({arms=2.8,lure=2.6,drown=3.8})[id] local p=ship+vector.create(-sin(head),0,-cos(head))*(24*.8*wind) local l=a.land[id] local y=math.atan2(-(p.x-pos.x),-(p.z-pos.z)) local st=pos
   if l then y-=math.atan2(l[2],l[1]) st=vector.create(p.x+sin(y)*l[1]+cos(y)*l[2],0,p.z+cos(y)*l[1]-sin(y)*l[2]) else y=yaw end
   told={id=id,at=t+wind,p=p,stand=st,yaw=y} a:windup(id,p.x,p.z,wind,t) assert(a.blow,"a told blow is taken") next_=t+wind+7.5 low=t+wind+2.6 end
  if f%6==0 then sent,sentYaw=pos,yaw end
  local s=a:step(t,sent.x,sent.z,sentYaw,0,ship)
  if s.hidden then if t>173 then down=t break end else
   assert(a.p.x==a.p.x,"nan") local eye=a.headPos+a.head.r*(rest(a.index.EyeL)-a.headAt).x+a.head.u*(rest(a.index.EyeL)-a.headAt).y+a.head.b*(rest(a.index.EyeL)-a.headAt).z
   local top=a.shellPos.y+450*math.abs(a.shell.u.y)
   if a.mode=="lights" then most("face out of the water while only lights show",eye.y/U,t) if t>6 then most("lantern too low",-a.limb[8].node[8].y/U,t) most("lantern too low",-a.limb[9].node[8].y/U,t) end end
   if a.mode=="rise" then if eye.y>0 and not face then face=t end if top>0 and not shell then shell=t end end
   if was and t>1 then most("shell lengths/s",vector.magnitude(a.p-was)*60/U,t) end was=a.p
   for i,l in a.limb do for q=2,#l.n do local b=math.deg(math.acos(math.clamp(vector.dot(l.dir[q],l.dir[q-1]),-1,1))) most("one joint bent",b,t) end
     if last and t>1 then local v=vector.magnitude(l.node[#l.node]-last[i])*60/U most(a.blow and "tip in a blow lengths/s" or "tip lengths/s",v,t) end
     if a.mode=="stand" and i<=7 and not a.blow and t>low+3 then for q=6,10 do local n=l.node[q] if n.y<90 and n.y>-60 then most("idle arm near the hull (studs short of 130)",130-gap(n,ship),t) end end end end
   last={} for i,l in a.limb do last[i]=l.node[#l.node] end
   if a.mode=="stand" and f%15==0 then local n,bad=0,0 for i=1,7 do for j=1,i-1 do for q=4,10 do for r=4,10 do n+=1 if vector.magnitude(a.limb[i].node[q]-a.limb[j].node[r])<75 then bad+=1 end end end end end TOUCH=(TOUCH or 0)+(bad>0 and 1 or 0) SEEN=(SEEN or 0)+1 end
   local o={} a:pose(o) if f%5==0 then assert(#o==#Rig.names*7,"joints") for _,v in o do assert(v==v,"nan pose") end end
   if a.mode=="stand" and not a.blow and t>low+5 then most("behind the server",gap(a.p,pos)/U,t) end
   if told and math.abs(t-told.at)<1/120 then blows[told.id]+=1 if told.id~="drown" then most("off her stand (studs)",gap(a.p,told.stand),t) end end
   if told and t>told.at-.95 and t<told.at-.66 then for i,l in a.limb do if i<=7 then most("tip moves in the warning lengths/s",vector.magnitude(a.v)/U,t) end end end
  end end
 for id,n in blows do assert(n>=3,id..n) end assert(down,"goes down when told") assert(face and shell and face<=shell+.25,"the face comes first "..tostring(face).." "..tostring(shell)) print(string.format("      face out at %.1f s, shell at %.1f s",face-11,shell-11))
end
for k,v in worst do print(string.format("      most %s %.2f at %.1f s  %s",k,v[1],v[2],v[3] or "")) end print(string.format("      two arms touch in %.0f%% of the pictures",100*TOUCH/SEEN))
local function lim(k,v) assert((worst[k] or {0})[1]<=v,k.." "..tostring((worst[k] or {0})[1])) end
lim("one joint bent",66) lim("off her stand (studs)",30) lim("behind the server",12) lim("face out of the water while only lights show",-1) lim("lantern too low",0) lim("tip lengths/s",90) lim("tip in a blow lengths/s",450) lim("idle arm near the hull (studs short of 130)",0)
local a=Living.new(Rig,5) a:stage("hunt",0) local c=os.clock() local o={} local n=0 for f=0,3600 do local s=a:step(f/60,0,0,0,0,vector.create(0,0,-ROOM)) if not s.hidden then n+=1 a:pose(o) end end print(string.format("      %.2f ms a picture",(os.clock()-c)/n*1000))
print("ALL OK")
'''
P=[]
for a in (1,3):
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write(f'local FROM={a}\n'+t)
    P.append(subprocess.Popen([sys.argv[1],f.name],stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True))
for q in P: print(q.communicate()[0][-2800:])
sys.exit(max(abs(q.returncode) for q in P))
