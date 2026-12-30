local Sea=require("./Sea"); local R=require("./Realms")
for _,id in R.Order do local n,ok,land,bad=0,0,0,{} for x=-30000,28000,200 do for z=-26000,20000,200 do if R.inside(id,x,z)>0 then n+=1; if Sea.deepness(x,z)>=.3 then ok+=1 end; if Sea.shore(x,z)<=0 then land+=1 end; local r=Sea.region(x,z); bad[r]=(bad[r] or 0)+1 end end end
local s="" for k,v in bad do s..=k.."="..v.." " end
print(id,n,ok/n,"land",land,s) end
