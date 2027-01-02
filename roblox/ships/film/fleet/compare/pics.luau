local P=require("./ships/WaterPictures") local n=(...) local b=buffer.create(P[n]*P[n]*4) for y=0,P[n]-1 do P.paint(n,b,y) end io=nil
local t=table.create(1) print(buffer.tostring(b))
