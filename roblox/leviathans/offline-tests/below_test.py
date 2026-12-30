"""What the sea is told to paint: at most 16 spots, lights one after another, the eye last. python3 below_test.py path/to/luau"""
import pathlib,subprocess,sys,tempfile
src=(pathlib.Path(__file__).parent.parent/"LeviathanBelow.lua").read_text()
t='local Below=(function()\n'+src.replace('--!strict','').replace('export type','type')+'\nend)()\n'+'''
local back={} for i=0,20 do back[i+1]={X=i*176+88,Y=-30,Z=math.sin(i/3)*40} end
local z={lantern1L={X=100,Y=-9,Z=0},lantern1R={X=-100,Y=-9,Z=0},throat={X=0,Y=-40,Z=0}} for i=1,8 do z["stone"..i]={X=math.cos(i/2)*520,Y=-20,Z=math.sin(i/2)*520} end for i=1,5 do z["feeler"..i]={X=-400,Y=-20,Z=i*190} end for i=1,3 do z["arm"..i.."L"]={X=i*90,Y=-9,Z=300}; z["arm"..i.."R"]={X=i*90,Y=-9,Z=-300} end
for _,k in {"Lotan","Kishar","Shaqum","Nuru","Labbu"} do local line=k; local most=0
 for w=0,1.001,0.1 do local s=Below.spots(k,back,z,3,w); local n,lamps=0,0; for _,q in s do if q.lamp then lamps+=1 end; if q.light then n+=1 end; assert(q.x==q.x and q.radius>0); if q.to then assert(q.to.x==q.to.x and q.to.radius>0 and (q.to.x-q.x)^2+(q.to.z-q.z)^2<300^2,"a stroke is too long") end end; line..=string.format("  %d/%d",#s-n,n); most=math.max(most,#s-lamps) end
 print(line,"most",most); assert(most<=16) 
 local s=Below.spots(k,back,z,3,1); if k~="Nuru" then assert(s[#s].light and s[#s].radius>=24,"the eye must come last") end end
print(#Below.spots("Lotan",{back[1]},{},0,1), #Below.spots("Lotan",{},{},0,1), #Below.spots("Labbu",{},{},0,1))
'''
f=tempfile.NamedTemporaryFile("w",suffix=".luau",delete=False);f.write(t);f.close();r=subprocess.run([sys.argv[1],f.name],capture_output=True,text=True);print(r.stdout+r.stderr);sys.exit(r.returncode)
