-- One who answers a blow: defence_records.py runs it through the combat branch's tools/animlab/run.py.
-- ARGS: weapon, kind (block|break|dodge), contact frame, frames, x, z of the struck one, push studs, push frames
local b = Body.new(ARGS[1]) b.head = math.pi
local K, C, N, X, Z, PS, PF = ARGS[2], tonumber(ARGS[3]), tonumber(ARGS[4]), tonumber(ARGS[5]), tonumber(ARGS[6]), tonumber(ARGS[7]), tonumber(ARGS[8])
b.pos = Vector3.new(X, 3, Z)
local out = {}
if K ~= "dodge" then b:setStance("Block") end
for _ = 1, 30 do b:step(1 / 60, Vector3.zero) end
local last = 0
for f = 1, N do
	local vel = Vector3.zero
	if K == "dodge" and f == C - 9 then require({ __mod = "Locomotion" }).dash(b.loco, 26 / 60, "roll", 0, 1) end
	if K == "dodge" and f >= C - 9 and f < C + 17 then
		local s = require({ __mod = "Clips" }).track(require({ __mod = "AnimConfig" }).Dash.Curve, (f - C + 10) / 26)
		vel = Vector3.new(-(s - last) * 9 * 60, 0, 0) last = s
	end
	if K == "break" and f == C + 2 then b:react("stagger", 1.2) end
	if K ~= "dodge" and f > C + 2 and f <= C + 2 + PF then
		local u = (f - C - 2) / PF local s = 1 - (1 - u) ^ 2
		b.pos += Vector3.new(0, 0, -(s - last) * PS) last = s
	end
	b:step(1 / 60, vel)
	table.insert(out, b:record())
end
print("[" .. table.concat(out, ",") .. "]")
