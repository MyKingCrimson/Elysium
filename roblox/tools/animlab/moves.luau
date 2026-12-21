-- Records every move of a weapon one after the other: ARGS weapon, grade (1 beginner, 2 adept, 3 master), [fist moveset].
-- The JSON is what clip.py and render.cjs read; marks name the moves.
local MV = require({ __mod = "Movesets" })
local b = Body.new(ARGS[1] ~= "Fists" and ARGS[1] or nil, ARGS[3])
b.grade = tonumber(ARGS[2] or "1")
local frames, marks = {}, {}
for _ = 1, 30 do b:step(1 / 60, Vector3.zero) end
table.insert(marks, '[0,"guard"]')
for _ = 1, 20 do b:step(1 / 60, Vector3.zero) table.insert(frames, b:record()) end
for _, m in ipairs(MV.moves(b.set)) do
	table.insert(marks, string.format('[%d,"%s"]', #frames, m.id))
	b:attack(m.slot, m.index)
	for _ = 1, b.clip.len do b:step(1 / 60, Vector3.zero) table.insert(frames, b:record()) end
	for _ = 1, 14 do b:step(1 / 60, Vector3.zero) end
end
local w = b.wdef or {}
local o = w.OffHand
print(string.format('{"weapon":"%s","off":"%s","kind":"%s","two":%s,"marks":[%s],"frames":[%s]}', w.Model or "", o and o.Model or "", o and o.Kind or "", tostring(w.TwoHanded == true and w.LeftHand ~= nil), table.concat(marks, ","), table.concat(frames, ",")))
