-- args: t ex ey ez -> binary: joints, strokes, then x y z a per corner
local v = {} for i, s in { ... } do v[i] = tonumber(s) end
local Sea, SC, St = require("./run/Sea"), require("./run/SeaConfig"), require("./run/SeaStrokes")
Sea.setClock(0, 1)
local look = SC.Strokes local s = St.new(SC.Whirls.upper, look)
s:update(v[1], v[2], v[3], v[4], 1, look.count)
local n = look.count * look.joints * 2
-- the clean foam lines along the arms, cut into strokes of the same length: x y z a at the end, their corners first
local ex, ey, ez, ea = {}, {}, {}, {} s:edges(v[1], ex, ey, ez, ea)
local e = #ex
local b = buffer.create(16 + (n + e) * 16) buffer.writeu32(b, 8 + n * 16, look.edgeJoints) buffer.writeu32(b, 12 + n * 16, e / 2 / look.edgeJoints)
for i = 1, e do local o = 16 + (n + i - 1) * 16 buffer.writef32(b, o, ex[i]) buffer.writef32(b, o + 4, ey[i]) buffer.writef32(b, o + 8, ez[i]) buffer.writef32(b, o + 12, ea[i]) end
buffer.writeu32(b, 0, look.joints) buffer.writeu32(b, 4, look.count)
for i = 1, n do buffer.writef32(b, 8 + (i - 1) * 16, s.x[i]) buffer.writef32(b, 12 + (i - 1) * 16, s.y[i]) buffer.writef32(b, 16 + (i - 1) * 16, s.z[i]) buffer.writef32(b, 20 + (i - 1) * 16, s.alpha[i]) end
print(buffer.tostring(b))
