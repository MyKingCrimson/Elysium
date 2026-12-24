-- the moray of the film: the game's own MorayMotion, asked for every picture; its space is that of the opening
local MO, RIG = require({ __mod = "MorayMotion" }), require({ __mod = "MorayRig" })
local names = {} for n in pairs(RIG.Parts) do table.insert(names, n) end table.sort(names)
local from, warn, till = tonumber(ARGS[1]), tonumber(ARGS[2]), tonumber(ARGS[3])
local aim = Vector3.new(tonumber(ARGS[4]), tonumber(ARGS[5]), tonumber(ARGS[6]))
local state, out = MO.new(RIG.Parts, 3), {}
local DT = 1 / 120
for i = 0, math.floor((till - from) / DT) do
	local t = from + i * DT
	local since = t - warn
	local pose = MO.update(state, DT, { since = if since >= 0 then since else nil, aim = aim.Unit, reach = aim.Magnitude, look = aim, lamp = false })
	if i % 5 == 0 then
		local world, row = {}, {}
		local function at(n) if world[n] then return world[n] end local p = RIG.Parts[n] local up = p.parent and RIG.Parts[p.parent] world[n] = (up and at(p.parent) * CFrame.new(p.pivot - up.pivot) or CFrame.new(p.pivot)) * pose[n] return world[n] end
		for _, n in ipairs(names) do local c = at(n) local w, x, y, z = QuatOf(c) for _, v in ipairs({ c.X, c.Y, c.Z, x, y, z, w }) do table.insert(row, string.format("%.4f", v)) end end
		table.insert(out, "[" .. table.concat(row, ",") .. "]")
	end
end
print('{"from":' .. from .. ',"names":["' .. table.concat(names, '","') .. '"],"frames":[' .. table.concat(out, ",") .. "]}")
