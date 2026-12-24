local SEA=require({__mod="Sea"}) SEA.setClock(0,1) SEA.setRough(1,1,0,1)
local T0=102
local d=Diver.new(-14838,0,1850,0) local DT=1/48
local hd=2.6 local dir=Vector3.new(-math.sin(hd),0,-math.cos(hd)) d.move.yaw=hd d.move.vx=dir.X*17 d.move.vz=dir.Z*17
d.pos=Vector3.new(-14838,SEA.height(-14838,1850,T0)-1,1850)
local out={}
for i=0,48*7-1 do local t=i*DT local p=d.pos local h=SEA.height(p.X,p.Z,T0+t)
 local e=1.5 local sx=(SEA.height(p.X+e,p.Z,T0+t)-SEA.height(p.X-e,p.Z,T0+t))/(2*e) local sz=(SEA.height(p.X,p.Z+e,T0+t)-SEA.height(p.X,p.Z-e,T0+t))/(2*e)
 local ax,az=p.X+dir.X*11-dir.Z*5.5,p.Z+dir.Z*11+dir.X*5.5 local ch=SEA.height(ax,az,T0+t)
 local dive=t>4.9
 d:step({x=dir.X*(dive and .25 or 1),y=dive and -.95 or 0,z=dir.Z*(dive and .25 or 1),strong=not dive,kick=false,down=dive},{surface=h,level=0,slope=math.sqrt(sx*sx+sz*sz),slopeX=-sx,slopeZ=-sz,hx=0,hz=0,cx=0,cz=0,load=.1,armour=0,extra=0,speed=1,stone=false,floor=-300},DT,0)
 if i%2==0 then table.insert(out,string.format('{"b":%s,"m":"%s","br":55,"h":%.2f,"c":[%.2f,%.2f,%.2f]}',d.body:record(),d.move.mode,h,ax,ch,az)) end end
print('{"marks":{},"frames":['..table.concat(out,",").."]}")
