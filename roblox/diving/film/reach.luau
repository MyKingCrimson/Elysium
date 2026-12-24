local out={}
for _,lift in {0,1} do
 local d=Diver.new(0,-40,6,0) d.move.yaw=0
 local find=Vector3.new(0,-44,0)
 local face=0
 for n=1,48*5 do local inp={x=0,y=0,z=0,strong=false,kick=false,down=false} d.lift=lift MOVE.take(d.move,inp,d.pos,find,face,lift)
  d:step(inp,{surface=0,level=0,slope=0,slopeX=0,slopeZ=-1,hx=0,hz=0,cx=0,cz=0,load=.2,armour=0,extra=0,speed=1,stone=false,floor=-60},1/48,0)
  if n>48*3 and n%12==0 then table.insert(out,string.format('{"l":%d,"b":%s}',lift,d.body:record())) end end
end
print("["..table.concat(out,",").."]")
