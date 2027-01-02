local face
local CHEST = 0.55 -- the way it stands
-- one dive to the Broken Jaeger, in the site's own space; y = 0 is the still water
local FLOOR=-89
local d = Diver.new(74, -1.2, 66, 0)
local DT = 1/48
local out = {}
local WP = { -- x y z  within  strong
 {60,-1.2,52,3,false,"surface"},{54,-22,42,5,false,"down"},{44,-46,28,5,false},{34,-66,10,5,false},{26,-74,-9,5,false,"along"},{15,-79,-8,4,false,"mast"},{5,-81,5,3.5,false,"in"},{2.4,-83.5,17,2.5,false,"chest"},{2.2,-84.6,23.2,6,false,"hold"},
 {-2,-82,20,3,false,"leave"},{-10.4,-83.4,21.2,1.6,false,"hole"},{-16.5,-83.4,15.2,2.2,false,"out"},{-24,-79.5,12,3,false},{-34,-60,15,6,true,"up"},{-36,-30,14,6,true},{-37,-10,10,5,true,"last"},{-37,4,8,2,true,"air"}}
local i, holdT, ticks, strain, marks = 1, 0, 0, 0, {}
local yaw0 = math.atan2(14,14)
d.move.yaw = yaw0
local under=0
local breath=55
while ticks < 48*34 do
	local w = WP[i]
	local t = Vector3.new(w[1],w[2],w[3]) - d.pos
	local l = t.Magnitude
	if l < w[4] and i < #WP and holdT<=0 then
		i += 1
		if WP[i][6] then table.insert(marks, string.format('"%s":%.3f', WP[i][6], ticks*DT)) end
		if WP[i-1][6]=="hold" then holdT=5.0 end
		w = WP[i] t = Vector3.new(w[1],w[2],w[3]) - d.pos l=t.Magnitude
	end
	local u = t / math.max(l,0.1)
	local inp = { x=u.X, y=u.Y, z=u.Z, strong=w[5], kick=false, down=i==2 }
	if i==1 then inp.y=0 end
	if holdT>0 then holdT-=DT local find=Vector3.new(2,FLOOR+1.95,27) face=face or MOVE.facing(d.pos,find,d.move.yaw,Vector3.new(-math.sin(CHEST),0,-math.cos(CHEST))) d.lift=math.clamp((1.9-holdT)/0.7,0,1) MOVE.take(d.move,inp,d.pos,find,face,d.lift) else d.lift=nil end
	if w[6]=="up" and ticks%60==0 then inp.kick=true end
	if d.pos.Y < -3 then under+=DT breath-=DT*(w[5] and 2.1 or 1)*1.65 end
	strain = math.clamp(1-breath/18,0,1)
	local p=d.pos
	local surf=math.sin(p.X*.043+ticks*DT*.62)*2.1+math.sin(p.Z*.061-p.X*.02+ticks*DT*.8)*1.2
	d:step(inp, {surface=surf,level=0,slope=0.1,slopeX=0,slopeZ=-1,hx=0,hz=0,cx=0,cz=0,load=0.2,armour=0,extra=0,speed=1,stone=false,floor=FLOOR+0.2}, DT, strain)
	if ticks%2==0 then table.insert(out, string.format('{"b":%s,"m":"%s","br":%.2f,"st":%.2f}', d.body:record(), d.move.mode, breath, strain)) end
	ticks += 1
	if w[6]=="air" and d.pos.Y>-1.0 then i=#WP if not marks.done then marks.done=true table.insert(marks,string.format('"breach":%.3f',ticks*DT)) end end
end
print('{"marks":{'..table.concat(marks,",")..'},"frames":['..table.concat(out,",").."]}")
