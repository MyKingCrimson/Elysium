-- How often a long weapon dips into the ground or passes through its carrier in each parkour move, without and with Locomotion.LongArm: run.py LUAU SRC move_ground.luau table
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
if ARGS[1]=="table" then
	for _,w in {"Greatsword","Longsword","Spear","Qiang","Moonglaive","Bo","Hoplite"} do for m,s in S do
		local l,b,d=all(w,m,s)
		local keep=LOCO.LongArm[m] and table.clone(LOCO.LongArm[m]) if keep then table.clear(LOCO.LongArm[m]) end
		local l0,b0,d0=all(w,m,s) if keep then for k,v in keep do LOCO.LongArm[m][k]=v end end
		print(string.format("%-11s %-9s below ground %3d>%3d frames, lowest %5.2f>%5.2f, through the body %5.1f>%5.1f",w,m,b0,b,l0,l,d0,d))
	end end
end
