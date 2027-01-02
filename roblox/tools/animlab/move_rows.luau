-- Looks for a better arm of a long weapon in one move, in and out of every pace: run.py LUAU SRC move_rows.luau spear|staff MOVE 330 (two minutes)
local DT=1/60
local LOCO,WD=require({__mod="Locomotion"}),require({__mod="WeaponData"})
local H={R=Vector3.new(1,.2,.5),W=Vector3.new(1,.8,.5),N=Vector3.new(.6,.6,.6),LS=Vector3.new(.5,.6,.5),LE=Vector3.new(.5,.6,.5),RH=Vector3.new(.5,.6,.5),RK=Vector3.new(.5,.6,.5),RA=Vector3.new(.5,.15,.5),LH=Vector3.new(.5,.6,.5),LK=Vector3.new(.5,.6,.5),LA=Vector3.new(.5,.15,.5)}
local function one(weapon,move,stance,v,secs)
	local b=Body.new(weapon) b.stance,b.loco.seed="Idle",3 b.stance=stance
	local wd=WD[weapon]
	b.sprinting=stance=="Idle" for _=1,60 do b:step(DT,Vector3.new(0,0,-22)) end
	b.parkour=move local low,deep,bad=9,0,0
	local n=math.floor(secs*60)
	for f=1,n+30 do
		if f>n then b.parkour=nil b.sprinting=v>20 end
		b:step(DT,Vector3.new(0,0,-(f>n and v or 26)))
		local below=false
		for i=0,10 do local a=-(wd.Butt or .5)+((wd.Reach or 3)+(wd.Butt or .5))*i/10
			if math.abs(a)>.45 then local p=b.grip.CFrame*Vector3.new(0,a,0)
				local y=p.Y-(b.pos.Y-3) low=math.min(low,y) below=below or y<-.15
				for k,h in H do local l=b.parts[k].CFrame:PointToObjectSpace(p) local d=math.min(h.X-math.abs(l.X),h.Y-math.abs(l.Y),h.Z-math.abs(l.Z)) if d>.12 then deep+=d end end
			end end
		if below then bad+=1 end
	end
	return low,bad,deep
end
local function all(weapon,move,secs,say)
	local l,b,d=9,0,0
	for _,s in {"Idle","Guard"} do for _,v in {0,16,25} do local x,y,z=one(weapon,move,s,v,secs) l=math.min(l,x) b+=y d+=z if say then print("   ",s,v,string.format("%.2f %d %.1f",x,y,z)) end end end
	return l,b,d
end
local S={vaultstep=.22,vaultside=.3,vault=.36,slide=.6,roll=.45,airdash=.35,climb=.6}

local class,move=ARGS[1],ARGS[2]
local W=({spear={"Spear","Qiang","Moonglaive"},staff={"Bo"}})[class]
local function score(row) LOCO.LongArm[move][class]=row local t,l,bb,dd=0,9,0,0 for _,w in W do local x,b,d=all(w,move,S[move]) t+=b+math.max(0,-x)*6+d*3 l=math.min(l,x) bb+=b dd+=d end return t,l,bb,dd end
local starts={table.clone(LOCO.LongArm[move][class])}
for _,m in {"vaultstep","vaultside","vault","slide","climb","airdash"} do table.insert(starts,table.clone(LOCO.LongArm[m][class])) end
local function say(t,r,s,l,b,d) print(string.format("%s %s %s {%s} score %.1f lowest %.2f below %d body %.1f",class,move,t,table.concat(r,", "),s,l,b,d)) end
local best,bs for i,r in starts do local s,l,b,d=score(r) if i==1 then say("now",r,s,l,b,d) end if not bs or s<bs then best,bs=r,s end end
math.randomseed(5)
local step=40
for n=1,tonumber(ARGS[3]) do
	local r=table.clone(best) step=40*(1-n/tonumber(ARGS[3]))+5
	for _,i in {1,3,4,5,7} do if math.random()<.5 then r[i]+=math.round((math.random()*2-1)*step/5)*5 end end
	r[3]=math.clamp(r[3],0,90) r[4]=math.clamp(r[4],0,130) r[7]=math.clamp(r[7],-35,35) r[1]=math.clamp(r[1],-95,165)
	local s=score(r) if s<bs then best,bs=r,s end
end
local s,l,b,d=score(best) say("best",best,s,l,b,d)
