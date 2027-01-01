-- Offline check of SpellData.Fx.Mend.Anatomy (plain Luau, Roblox types stubbed):
-- every region group has all 15 looks, every drawing a look names is in the Images table (with its stages),
-- and each look shows something on bare skin and on each armour material.
--   python3 roblox/tools/injuries_v2/test/run_check.py   (splices SpellData in where --@DATA stands; the CLI has no file reading)
Color3 = { fromRGB = function(r, g, b) return { r, g, b } end, new = function(r, g, b) return { r, g, b } end }
Enum = setmetatable({}, { __index = function(_, k) return setmetatable({}, { __index = function(_, v) return k .. "." .. v end }) end })
Vector3 = { new = function(x, y, z) return { x, y, z } end }
local data = (function()
--@DATA
end)()
local MEND = data.Fx.Mend
local fails = 0
local function fail(msg) fails += 1; print("FAIL " .. msg) end
local covers = { "bare", "garment", "plate", "mail", "leather", "cloth" }
local function shows(def, cover, built)
	if (def.flat and built) or (def.piece and not built) or def.healing then return false end
	local material = if cover == "garment" then "cloth" elseif cover == "bare" then nil else cover
	local piece = cover ~= "bare" and cover ~= "garment"
	if def.wear and def.wear ~= material then return false end
	if def.on == "bare" and cover ~= "bare" then return false end
	if def.on == "open" and piece then return false end
	return true
end
local looks = 0
-- built = the pieces with real depth are in the place; without them the drawings stand in
for _, built in { false, true } do
for _, group in { "Head", "Eyes", "Torso", "Core", "Arm", "Leg" } do
	local set = MEND.Anatomy[group]
	if not set then fail("no group " .. group) continue end
	for _, cause in { "cut", "pierce", "blunt", "claw", "bite" } do
		for tier = 1, 3 do
			local key = cause .. tier
			local recipe = set[key]
			if not recipe then fail(group .. " " .. key .. " missing") continue end
			if not built and MEND.Creature[cause] then continue end -- claws and teeth are meshes only; without them the look of another cause is shown
			looks += 1
			for _, def in recipe.Marks do
				if def.piece then
					if not MEND.Pieces.Kinds[def.piece] then fail(group .. " " .. key .. ": no piece " .. def.piece) end
					if not (def.long > 0.05 and def.long < 1.5) then fail(group .. " " .. key .. ": length " .. def.long) end
					continue
				end
				local name = def.draw .. tostring(def.variant or 1)
				if def.single then
					if not MEND.Images[name] then fail(group .. " " .. key .. ": no image " .. name) end
				else
					for _, stage in { "Fresh", "Closing", "Healed" } do
						if not MEND.Images[name .. "_" .. stage] then fail(group .. " " .. key .. ": no image " .. name .. "_" .. stage) end
					end
				end
				if not (def.t[1] <= MEND.HoldAt and MEND.HoldAt < def.t[3]) then fail(group .. " " .. key .. ": " .. name .. " is not held") end
			end
			for _, cover in covers do
				local n = 0
				for _, def in recipe.Marks do
					if shows(def, cover, built) and (def.min or 0) == 0 then n += 1 end
				end
				if n == 0 then fail(group .. " " .. key .. " shows nothing at quality 0 on " .. cover) end
			end
		end
	end
end
end
local sheets = 0
for _, cell in MEND.Images do sheets = math.max(sheets, cell[1]) end
if #MEND.Sheets < sheets then fail("Sheets has " .. #MEND.Sheets .. " ids for " .. sheets .. " sheets") end
print(string.format("%d looks checked, %d sheets, %d failures", looks, sheets, fails))
