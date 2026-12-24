local face
-- a dive in the Pearl Gardens: through the arch, down to the open clam, and away with what it held; y = 0 is the still water
local FLOOR=-62
local d=Diver.new(33,FLOOR+15,64,0) d.move.yaw=math.atan2(33-24,64-37)
local WP={{24.5,8.5,37,4},{20.5,5.5,24,3,"near"},{18.2,4.6,17.6,6,"hold"},{26,9,24,4,"leave"},{40,18,22,4,"up"},{60,34,20,2}}
local DT,out,marks,i,hold,breath=1/48,{},{},1,0,47
for n=0,48*13 do
	local w=WP[i] local to=Vector3.new(w[1],FLOOR+w[2],w[3])-d.pos local l=to.Magnitude
	if l<w[4] and i<#WP and hold<=0 then if w[5]=="hold" then hold=4.4 end if w[5] then table.insert(marks,string.format('"%s":%.3f',w[5],n*DT)) end i+=1 end
	local u=to/math.max(l,.1) local inp={x=u.X,y=u.Y,z=u.Z,strong=i>=5,kick=false,down=false}
	if hold>0 then hold-=DT local find=Vector3.new(18,FLOOR+2.1,12.7) face=face or MOVE.facing(d.pos,find,d.move.yaw,Vector3.new(0,0,1)) d.lift=math.clamp((1.9-hold)/0.7,0,1) MOVE.take(d.move,inp,d.pos,find,face,d.lift) else d.lift=nil end
	breath-=DT
	d:step(inp,{surface=0,level=0,slope=0,slopeX=0,slopeZ=-1,hx=0,hz=0,cx=0,cz=0,load=.2,armour=0,extra=0,speed=1,stone=false,floor=FLOOR+.2},DT,0)
	if n%2==0 then table.insert(out,string.format('{"b":%s,"m":"%s","br":%.2f}',d.body:record(),d.move.mode,breath)) end
end
print('{"marks":{'..table.concat(marks,",")..'},"frames":['..table.concat(out,",").."]}")
