local Sea=require("./Sea")
for z=-24000,20600,50 do local o={} for x=-29000,28000,50 do table.insert(o, math.floor(Sea.shore(x,z))..":"..math.floor(Sea.deepness(x,z)*99)) end print(table.concat(o," ")) end
