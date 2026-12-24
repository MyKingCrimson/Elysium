-- a swimmer at the Toll Fleet while Lotan keeps it: the stream of DiveSites carries them out again
local S={x=0,z=0,radius=180}
local HELD={Edge=0.78,Soft=30,Push=40}
local function stream(x,z) local far=math.sqrt(x*x+z*z) local edge=S.radius*HELD.Edge if far>edge or far<.01 then return 0,0 end local k=HELD.Push*math.clamp((edge-far)/HELD.Soft,0,1)/far return x*k,z*k end
local a=math.rad(-28)
local p0=Vector3.new(math.cos(a)*172,-72,math.sin(a)*172)
local d=Diver.new(p0.X,p0.Y,p0.Z,0)
local DT=1/48 d.move.yaw=math.atan2(p0.X,p0.Z) d.move.vx=-p0.X/172*14 d.move.vz=-p0.Z/172*14
local out,marks={}, {}
local breath=44
for i=0,48*12 do
	local t=i*DT local p=d.pos
	local to=(Vector3.new(30,-94,-10)-p).Unit
	local hx,hz=stream(p.X,p.Z)
	local push=math.sqrt(hx*hx+hz*hz)
	if push>1 and not marks.p then marks.p=true table.insert(marks,string.format('"push":%.2f',t)) end
	local strong=push>5 and t<8
	local k=(t>8.2) and 0.15 or 1
	d:step({x=to.X*k,y=to.Y*k,z=to.Z*k,strong=strong,kick=(strong and i%53==0),down=false},{surface=0,level=0,slope=0,slopeX=0,slopeZ=-1,hx=hx,hz=hz,cx=0,cz=0,load=.2,armour=0,extra=0,speed=1,stone=false,floor=-112},DT,0)
	breath-=DT*(strong and 2.1 or 1)
	if i%2==0 then table.insert(out,string.format('{"b":%s,"m":"%s","br":%.2f,"push":%.1f}',d.body:record(),d.move.mode,breath,push)) end
end
print('{"marks":{'..table.concat(marks,",")..'},"frames":['..table.concat(out,",").."]}")
