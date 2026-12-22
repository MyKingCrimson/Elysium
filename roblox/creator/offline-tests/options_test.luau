-- Every option of every people can be picked, survives the server's cleaning, and shows up as chosen.
local RB, HAIR, O, RACES = require("RaceBodies"), require("HairData"), require("CreatorOptions"), nil
local rng = { state = 7 }
function rng:NextNumber() self.state = (self.state * 1103515245 + 12345) % 2147483648 return self.state / 2147483648 end
function rng:NextInteger(a, b) return a + math.floor(self:NextNumber() * (b - a + 1)) end

local function same(a, b, path)
	if type(a) ~= "table" then assert(a == b, path .. ": " .. tostring(a) .. " / " .. tostring(b)) return end
	for k, v in pairs(a) do same(v, b[k], path .. "." .. k) end
	for k in pairs(b) do assert(a[k] ~= nil, path .. " lost " .. k) end
end

local peoples, picked = 0, 0
for id in pairs(RB.Races) do
	peoples += 1
	assert(O.PeopleLooks[id] and HAIR.isStyle(O.PeopleLooks[id].hair), "no list picture for " .. id)
	local base = RB.cleanLook(id, O.PeopleLooks[id])
	for _, tab in ipairs(O.TABS) do
		local groups = tab == "Hair" and table.clone(HAIR.Groups) or { false }
		if tab == "Hair" then table.insert(groups, O.OWN) table.insert(groups, HAIR.BALD) table.insert(groups, O.BEARDS) end
		for _, group in ipairs(groups) do
			for si, section in ipairs(O.tab(tab, id, base, group or nil)) do
				local on = 0
				for ii, item in ipairs(section.items) do
					if item.on then on += 1 end
					if item.look then
						same(item.look, RB.cleanLook(id, item.look, true), id .. " " .. section.id .. " " .. item.name)
						if section.kind ~= "groups" and section.id ~= "extras" and not (section.id == "wears" and item.on) then
							local again = O.tab(tab, id, item.look, group or nil)[si]
							assert(again.items[ii].on, ("%s %s: %s does not show as chosen"):format(id, section.id, item.name))
							assert(again.value == item.name or section.kind == "chips" or section.id == "style" or section.id == "beard" or section.id == "wears", section.id .. " value " .. again.value .. " for " .. item.name)
						end
						if item.view then assert(O.key(id, item.look, item.view) ~= "") end
						picked += 1
					end
				end
				if section.kind == "swatch" or section.kind == "chips" or section.id:match("^slot") then assert(on == 1, id .. " " .. section.id .. ": " .. on .. " chosen") end
			end
		end
	end
	-- extras: never more than the limit, the oldest makes room, a second click takes one off
	local look = base
	for n = 1, RB.CFG.MaxExtras + 1 do
		local s
		for _, x in ipairs(O.tab("Face", id, look)) do if x.id == "extras" then s = x end end
		look = s.items[n].look
	end
	assert(#look.extras == RB.CFG.MaxExtras and look.extras[1].id == RB.FaceExtras[2].id, "extras limit")
	for _, x in ipairs(O.tab("Face", id, look)) do if x.id == "extras" then look = x.items[2].look end end
	assert(#look.extras == RB.CFG.MaxExtras - 1, "extra taken off")
	for _ = 1, 60 do
		local s = O.surprise(id, base, rng)
		assert(s.face == base.face, "a surprise never changes the face")
		same(s, RB.cleanLook(id, s, true), id .. " surprise")
	end
	-- another body does not redraw a head picture, another skin does
	assert(base.body == "Male" and RB.cleanLook(id, { body = 3 }).body == "Male", "an old save keeps a body")
	local other = table.clone(base) other.body = "Female"
	assert(O.key(id, base, "figure") ~= O.key(id, other, "figure"), "the figure picture follows the body")
	assert(O.key(id, base, "hair") == O.key(id, other, "hair"))
	local pale = table.clone(base) pale.skin = 2
	assert(O.key(id, base, "hair") ~= O.key(id, pale, "hair"))
end
assert(peoples == 10)
print(("creator tests passed: %d peoples, %d choices"):format(peoples, picked))
