-- Walks over every half stud of every hull with the shapes the game has: gravity pulls, walls stop, a ramp carries. Nobody may fall through a ship. luau walk_test.lua
local Deck = require("../ShipDeck")
local Config = require("../ShipConfig")
local SHAPES = require("./walk_shapes")
local G, CLIMB, LEGS, TALL, WIDE = 0.5, 2.4, 2.4, 5, 0.9 -- grid, a step one walks up, what of a body does not bump, height, half its breadth
local function top(s, z) -- of a shape at z
	if not s[8] then return s[5] end
	local k = math.clamp((z - s[6]) / (s[7] - s[6]), 0, 1)
	return s[4] + (s[5] - s[4]) * (s[8] == "+" and k or 1 - k)
end
-- every place somebody can get to from the wheel, and those from which they fall out of her
local function walk(hullId, shapes)
	local bow, stern = math.huge, -math.huge
	for _, s in shapes do if s[1] == "Floor" then bow, stern = math.min(bow, s[6]), math.max(stern, s[7]) end end
	local w = Deck.wheel(hullId)
	local seen, holes, over, n = {}, {}, 0, 0
	local queue = { { math.round(w.x / G), math.round(w.z / G), w.y } }
	while #queue > 0 do
		local c = table.remove(queue)
		for _, d in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local i, j = c[1] + d[1], c[2] + d[2]
			local x, z, y = i * G, j * G, c[3]
			local stand, free = nil, true
			for _, s in shapes do
				if x >= s[2] and x <= s[3] and z >= s[6] and z <= s[7] then
					local t = top(s, z)
					if t <= y + CLIMB and (not stand or t > stand) then stand = t end
				end
			end
			local feet = math.max(stand or y, y)
			for _, s in shapes do
				if x > s[2] - WIDE and x < s[3] + WIDE and z > s[6] - WIDE and z < s[7] + WIDE and (s[8] and top(s, z) or s[5]) > feet + LEGS and s[4] < feet + TALL then free = false break end
			end
			if free then
				if not stand then
					if z > bow and z < stern and Deck.within(hullId, x, -1, z) then table.insert(holes, { x, y, z }) else over += 1 end
				else
					local key = i .. " " .. j .. " " .. math.round(stand * 2)
					if not seen[key] then seen[key] = true n += 1 table.insert(queue, { i, j, stand }) end
				end
			end
		end
	end
	return n, holes, over
end
local bad = 0
local function say(what, ok) print((ok and "ok    " or "FAULT ") .. what) if not ok then bad += 1 end end
local function closed(id, shapes)
	local floors, out = {}, table.clone(shapes)
	if id == "Bulwark" or id == "Deepmaw" then return out, 0 end -- their own walls stand there already
	for _, s in shapes do if s[1] == "Floor" then table.insert(floors, { x0 = s[2], x1 = s[3], z0 = s[6], z1 = s[7], top = s[5], bottom = s[4] }) end end
	for _, g in Deck.gaps(floors) do table.insert(out, { "Gap", table.unpack(g) }) end
	return out, #out - #shapes
end
for _, id in Config.HullOrder do
	local shapes = SHAPES[id]
	if not shapes then print("no shapes for " .. id) continue end
	local was, before = walk(id, shapes)
	local all, more = closed(id, shapes)
	local n, holes, over = walk(id, all)
	local h, b = holes[1], before[1]
	say(("%-11s %5d places walked (before %d), %d walls added, holes %d (before %d%s)%s"):format(id, n, was, more, #holes, #before, b and (" from %.0f %.1f %.0f"):format(b[1], b[2], b[3]) or "", h and (" FIRST %.1f %.1f %.1f"):format(h[1], h[2], h[3]) or ""), #holes == 0)
	local w = Deck.wheel(id)
	say(id .. ": the net does not catch who stands on deck, and catches who is under it", not Deck.within(id, w.x, w.y, w.z) and (h == nil))
end
-- the walk of Jan 2 in Studio: back along the main deck of the Ironside
say("the Ironside's hole of Jan 2 is caught by the net", Deck.within("Ironside", -3, 5, 45) and Deck.within("Ironside", 0, -8, 70) and not Deck.within("Ironside", 30, 2, 45) and not Deck.within("Ironside", 0, 9.9, 20))
say("between the two hulls of the Lifter one may fall into the sea", not Deck.within("Lifter", 0, 0, 0))
print(bad == 0 and "ALL OK" or bad .. " FAULTS")
