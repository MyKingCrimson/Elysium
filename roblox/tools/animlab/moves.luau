-- Records every move of a weapon one after the other: ARGS weapon, grade (1 beginner, 2 adept, 3 master), [fist moveset].
-- The JSON is what clip.py and render.cjs read; marks name the moves.
local MV = require({ __mod = "Movesets" })
local b = Body.new(ARGS[1], ARGS[3])
b.grade = tonumber(ARGS[2] or "1")
local frames, marks, info = {}, {}, {}
for _ = 1, 30 do b:step(1 / 60, Vector3.zero) end
table.insert(marks, '[0,"guard"]')
for _ = 1, 20 do b:step(1 / 60, Vector3.zero) table.insert(frames, b:record()) end
for _, m in ipairs(MV.moves(b.set)) do
	table.insert(marks, string.format('[%d,"%s"]', #frames, m.id))
	b:attack(m.slot, m.index)
	table.insert(info, string.format('"%s":[%.1f,%.1f,"%s","%s","%s"]', m.id, b.clip.marks.HitStart or 0, b.clip.marks.HitEnd or 0, b.clip.type or "", m.src or "", m.kind or ""))
	for _ = 1, b.clip.len do b:step(1 / 60, Vector3.zero) table.insert(frames, b:record()) end
	for _ = 1, 14 do b:step(1 / 60, Vector3.zero) end
end
local w = b.wdef or {}
local o = w.OffHand
print(string.format('{"weapon":"%s","off":"%s","kind":"%s","two":%s,"edge":"%s","marks":[%s],"info":{%s},"frames":[%s]}', w.Model or "", o and o.Model or "", o and o.Kind or "", tostring(w.TwoHanded == true and w.LeftHand ~= nil), w.EdgeMode or "", table.concat(marks, ","), table.concat(info, ","), table.concat(frames, ",")))
