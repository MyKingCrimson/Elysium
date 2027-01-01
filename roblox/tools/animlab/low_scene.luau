-- Records the low clips for stills: node run.cjs RUNTIME ROOT low_scene.luau Weapon what
-- what: sit (down, hold, up), lie (down, hold, two crawl cycles)
local DT = 1 / 60
local LOW = require({ __mod = "LowStances" })
local weapon, what = ARGS[1], ARGS[2]
local b = Body.new(weapon ~= "none" and weapon or nil)
b.stance = "Idle"
local frames, marks = {}, {}
local function run(n) for _ = 1, n do b:step(DT, Vector3.zero) table.insert(frames, b:record()) end end
local function play(name) table.insert(marks, string.format('[%d,"%s"]', #frames, name)) local c = LOW.clip(name, b:stancePose()) b:play(c, nil, 6) return c end
for _ = 1, 40 do b:step(DT, Vector3.zero) end
if what == "sit" then
	run(6) run(play("sitdown").len + 30) run(play("situp").len + 10)
else
	run(6) run(play("liedown").len + 20)
	for _ = 1, 2 do run(play("crawl").len) end
	run(play("lie").len + 20)
end
local wd = weapon ~= "none" and require({ __mod = "WeaponData" })[weapon] or {}
print(string.format('{"weapon":"%s","reach":%g,"butt":%g,"floor":%g,"marks":[%s],"frames":[%s]}', weapon, wd.Reach or 0, wd.Butt or 0.5, 0, table.concat(marks, ","), table.concat(frames, ",")))
