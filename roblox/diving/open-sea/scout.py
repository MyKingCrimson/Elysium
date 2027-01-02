"""Where does a piece stand, and from where is it seen well: python3 scout.py KIND REGION [n] -> lines for view.py (X Z YAW HEIGHT): the diver 34 studs before it, 12 over the ground."""
import sys,math
from spot import run
kind,reg=sys.argv[1:3]; n=int(sys.argv[3]) if len(sys.argv)>3 else 3; back=float(sys.argv[4]) if len(sys.argv)>4 else 34
B=dict(orchard=(-15500,-4500,-8500,8000),wine=(-13000,-600,-9600,5600),storm=(-24000,-9000,-16500,9000),north=(-12000,-19000,12000,-14500),reefs=(15500,-9000,24000,8000),south=(-10000,13500,14000,18000),cradle=(4000,-4200,6500,6000),bay=(0,-5500,4500,-3000),sunless=(6200,-2600,13500,4500))[reg]
o=run('''local n=0 for k=1,4000 do local i,j=math.floor((%d+Ground.hash(k,1,1)*%d)/Ground.Scene),math.floor((%d+Ground.hash(k,2,1)*%d)/Ground.Scene)
for _,t in Ground.scene(i,j,land) do if t.kind=="%s" and (%s) then local a=Ground.hash(k,3,1)*6.28 local best,w=1e9,0 for q=0,7 do local b=a+q*.785 local x,z=t.x-math.cos(b)*%d,t.z+math.sin(b)*%d local h=0 for s=0,1,.25 do h=math.max(h,land.floor(x+(t.x-x)*s,z+(t.z-z)*s)-t.y) end h+=math.abs(land.floor(x,z)-t.y) if h<best then best,w=h,b end end
print(string.format("%%d %%d %%d 12 ground %%d",t.x-math.cos(w)*%d,t.z+math.sin(w)*%d,math.deg(w)%%360,t.y)) n+=1 end if n>=%d then return end end end'''%(B[0],B[2]-B[0],B[1],B[3]-B[1],kind,'land.region(t.x,t.z)=="%s"'%('orchard' if reg=='wine' else reg),back,back,back,back,n)); print(o,end='')
