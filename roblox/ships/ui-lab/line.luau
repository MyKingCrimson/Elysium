-- The harpoon's line and the hands who hold on. Run: python3 ui-lab/run.py ui-lab/line.luau <out>
local storage = game:GetService("ReplicatedStorage"):FindFirstChild("Ships") or game:GetService("ReplicatedStorage")
local Line, Pose = require(storage.ShipLine), require(storage.SailorPose)
local s, jerks, low, high = { sag = 30, hum = 0, at = -10 }, 0, 99, 0
for i = 1, 60 * 12 do -- two ships that work apart and together, 60 to 100 studs
	local t = i / 60
	local sag, side, jerked = Line.hang(s, 80 + 20 * math.sin(t * 1.2), t, 1 / 60)
	assert(sag == sag and math.abs(side) <= 2.4)
	if jerked then jerks += 1 end
	if t > 3 then low, high = math.min(low, sag), math.max(high, sag) end
end
assert(jerks >= 2 and jerks <= 4, "one jerk each time it draws taut, not " .. jerks)
assert(low < 2.5 and high > 15, ("hangs %.1f to %.1f"):format(low, high))
for _, hole in { -3, -1, 0, 1, 3 } do for i = 0, 200 do
	local j = Pose.joints(Pose.at("cling", i * 0.07, 0.37, { { hole } }), 1, 1, 0.1, 0.1)
	for name, cf in j do assert(cf.Position.Y == cf.Position.Y and cf.Position.Y > -0.5 and cf.Position.Y < 7, name) end
end end
print("ok    line " .. jerks .. " jerks, hangs " .. string.format("%.1f to %.1f", low, high) .. "; the crew holds on")
