--!strict
-- Purpose: what the character creator offers, as plain data: the sections of each tab, a surprise look, and undo.
-- Dependencies: RaceBodies (RaceLookData, the one list of options), HairData and FaceItems. No instances, so it runs offline.
-- Public API: TABS, tab(id, raceId, look, hairGroup) -> { Section }, hairGroup(look), surprise(raceId, look, rng), key(raceId, look, view), PeopleLooks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RB = require(ReplicatedStorage:WaitForChild("RaceBodies")) :: any
local HAIR = require(ReplicatedStorage:WaitForChild("HairData")) :: any
local FACE = require(ReplicatedStorage:WaitForChild("FaceItems")) :: any

-- One choice. look = the whole look after picking it, so a click and a picture tile use the same value.
export type Item = { name: string, on: boolean, look: any?, color: Color3?, view: string?, group: string?, swatch: Color3? }
-- kind: "swatch" (colours), "chips" (words), "tiles" (pictures), "groups" (hair filter), "face" (the rolled face), "note" (a line)
export type Section = { id: string, label: string, value: string, kind: string, items: { Item }, columns: number? }

local Options = {}

Options.TABS = { "Body", "Face", "Hair" }
Options.OWN = "Your own" -- the avatar's own Roblox hair
Options.BEARDS = "Beards" -- the group of the Hair tab that holds the facial hair

-- which picture shows a part best: the head, the whole figure from behind, or the left forearm
Options.VIEWS = { Head = "part", Neck = "part", Waist = "back", LowerArms = "arm", LeftLowerArm = "arm" } :: { [string]: string }

Options.CFG = {
	HairColumns = 3,
	PartColumns = 4,
	ExtraColumns = 4,
	SurpriseExtra = 0.3, -- chance of a scar, paint or piercing in a surprise look
	SurpriseBeard = 0.25,
	SurpriseWear = 0.25, -- chance of one of the free face items
	SurpriseOwnDye = 0.6, -- chance that the hair follows the brows
}

-- How each people looks in the list on the left: a face and a haircut that suit it.
Options.PeopleLooks = {
	Human = { skin = 4, hair = "SidePart", hairDye = 3 },
	Dwarf = { hair = "Raider", hairDye = 5, beard = "Smith", beardDye = 5 },
	Vampire = { hair = "LongWaves", hairDye = 13 },
	Werewolf = { hair = "WolfCut", hairDye = 10 },
	HighElf = { hair = "LongStraight", hairDye = 9 },
	WoodElf = { hair = "HighTail", hairDye = 12 },
	Tiefling = { hair = "SweptUndercut", hairDye = 2 },
	Orc = { hair = "Topknot", hairDye = 2 },
	Aesir = { hair = "LongLocs", hairDye = 10 },
	Vanir = { hair = "ChinBob", hairDye = 19 },
} :: { [string]: any }

-- Only white pictures take a dye; the others keep their own colours. RaceLookData says which (dyed = true);
-- this list serves the data from before that field existed.
local DYED = { EyeStripes = true, WarPaint = true, Tear = true, Runes = true }

local WHITE = "#ffffff"
local function isPlain(c: any): boolean -- white dye = the picture's own colours, which no swatch can show
	return type(c) == "table" and c.hex == WHITE or typeof(c) == "Color3" and c == Color3.new(1, 1, 1)
end

local function copy(look: any): any
	local out = table.clone(look)
	out.parts = table.clone(look.parts or {})
	out.extras = {}
	for i, e in ipairs(look.extras or {}) do out.extras[i] = table.clone(e) end
	out.wears = table.clone(look.wears or {})
	out.earned = table.clone(look.earned or {})
	return out
end

local function with(look: any, key: string, value: any): any
	local out = copy(look)
	out[key] = value
	return out
end

local function readable(shape: any): string
	return shape.name or string.match(shape.shape, "_(.+)$") or shape.shape
end

local function colours(id: string, label: string, list: { any }, current: number, set: (number) -> any): Section
	local items: { Item } = {}
	for i, c in ipairs(list) do
		table.insert(items, { name = c.name, color = if isPlain(c.color) then nil else c.color, on = i == current, look = set(i) })
	end
	return { id = id, label = label, value = list[current] and list[current].name or "", kind = "swatch", items = items }
end

local function field(id: string, label: string, list: { any }, look: any, key: string): Section
	return colours(id, label, list, look[key], function(i) return with(look, key, i) end)
end

---------------------------------------------------------------------------
-- Body: skin, build, the people's own parts, their colour, markings
---------------------------------------------------------------------------
local function markings(r: any, look: any): Section
	local hidden = look.marks == false
	local s = colours("mark", "Markings", r.marks, look.mark, function(i)
		local out = with(look, "mark", i)
		out.marks = nil
		return out
	end)
	if hidden then
		s.value = "None"
		for _, item in ipairs(s.items) do item.on = false end
	end
	table.insert(s.items, { name = "None", on = hidden, look = with(look, "marks", false) })
	return s
end

local function bodyTab(raceId: string, look: any): { Section }
	local r = RB.get(raceId)
	local bodies: { Item } = {}
	for _, bt in ipairs(RB.CFG.BodyTypes) do
		table.insert(bodies, { name = bt.name, on = bt.id == look.body, look = with(look, "body", bt.id) })
	end
	local out: { Section } = {
		{ id = "body", label = "Body", value = "", kind = "chips", items = bodies },
		field("skin", "Skin", r.skins, look, "skin"),
	}
	for i, slot in ipairs(r.slots or {}) do
		if #slot.shapes > 1 or slot.optional then
			local items: { Item } = {}
			local value = "None"
			for k, shape in ipairs(slot.shapes) do
				local to = copy(look)
				to.parts[i] = k
				local on = look.parts[i] == k
				if on then value = readable(shape) end
				table.insert(items, { name = readable(shape), on = on, look = to, view = Options.VIEWS[slot.anchor or "Head"] or "figure" })
			end
			if slot.optional then
				local to = copy(look)
				to.parts[i] = 0
				table.insert(items, { name = "None", on = look.parts[i] == 0, look = to, view = Options.VIEWS[slot.anchor or "Head"] or "figure" })
			end
			table.insert(out, { id = "slot" .. i, label = slot.name or slot.slot, value = value, kind = "tiles", items = items, columns = Options.CFG.PartColumns })
		end
	end
	if r.partDyes and #r.partDyes > 1 then
		local first = r.slots and r.slots[1]
		local label = if r.partLabel then r.partLabel elseif first then "Colour of the " .. string.lower(first.name or first.slot) else "Colour"
		table.insert(out, field("part", label, r.partDyes, look, "part"))
	end
	-- a people whose only marking is its beard (Dwarf): a woman has none, so the row would do nothing
	local none = raceId == "Human" or look.body == "Female" and r.marks[1].name == "Beard"
	if not none then table.insert(out, markings(r, look)) end
	return out
end

---------------------------------------------------------------------------
-- Face: the roll, eyes, brows, extras and the colour of each extra
---------------------------------------------------------------------------
local function extraAt(look: any, id: string): number?
	for i, e in ipairs(look.extras) do
		if e.id == id then return i end
	end
	return nil
end

local function faceTab(raceId: string, look: any): { Section }
	local r = RB.get(raceId)
	local out: { Section } = { { id = "roll", label = "", value = "", kind = "face", items = {} } }
	table.insert(out, field("eye", "Eyes", r.eyes, look, "eye"))
	table.insert(out, field("brow", if r.furFromBrow then "Fur and brows" elseif raceId == "Dwarf" then "Brows and beard" else "Brows", r.brows, look, "brow"))
	-- the colours come before the pictures, where they are seen the moment an extra is picked
	for i, chosen in ipairs(look.extras) do
		local extra: any
		for _, e in ipairs(RB.FaceExtras) do
			if e.id == chosen.id then extra = e end
		end
		if not (extra.dyed or DYED[extra.id]) then continue end
		table.insert(out, colours("extra" .. i, "Colour: " .. string.lower(extra.name), RB.ExtraColors, chosen.color, function(k)
			local to = copy(look)
			to.extras[i].color = k
			return to
		end))
	end
	local max = RB.CFG.MaxExtras
	local items: { Item } = {}
	for _, e in ipairs(RB.FaceExtras) do
		local at = extraAt(look, e.id)
		local to = copy(look)
		if at then
			table.remove(to.extras, at)
		else
			if #to.extras >= max then table.remove(to.extras, 1) end -- the oldest makes room
			table.insert(to.extras, { id = e.id, color = 1 })
		end
		table.insert(items, { name = e.name, on = at ~= nil, look = to, view = "extra", group = e.id })
	end
	table.insert(out, { id = "extras", label = "Extras", value = ("%d of %d chosen"):format(#look.extras, max), kind = "tiles", items = items, columns = Options.CFG.ExtraColumns })
	-- face items: the free ones are here; the others are earned in play and listed in the equipment menu
	local worn: { Item } = {}
	for _, w in ipairs(FACE.Wears) do
		if w.free then
			table.insert(worn, { name = w.name, on = table.find(look.wears, w.id) ~= nil, look = with(look, "wears", FACE.toggle(look, w.id)), view = "wear" })
		end
	end
	table.insert(out, { id = "wears", label = "Face items", value = "More are earned", kind = "tiles", items = worn, columns = Options.CFG.ExtraColumns })
	return out
end

---------------------------------------------------------------------------
-- Hair: group, style, dye
---------------------------------------------------------------------------
function Options.hairGroup(look: any): string
	if look.hair == nil then return Options.OWN end
	if look.hair == HAIR.BALD then return HAIR.BALD end
	return HAIR.ById[look.hair].group
end

-- The dyes for hair or beard (key = the look field). The first one follows the brows: it says so in words.
local function dyes(raceId: string, look: any, key: string): Section
	local out = colours("dye", if key == "beardDye" then "Beard dye" else "Dye", HAIR.Dyes, look[key], function(i) return with(look, key, i) end)
	local first = out.items[HAIR.MATCH_BROWS]
	first.color, first.name = nil, "As the brows"
	first.swatch = RB.get(raceId).brows[look.brow].color
	if look[key] == HAIR.MATCH_BROWS then out.value = "As the brows" end
	return out
end

-- The facial hair and its dye, as one group of the Hair tab.
local function beards(raceId: string, look: any, out: { Section }): { Section }
	local items: { Item } = { { name = if raceId == "Dwarf" then "Painted" else "None", on = look.beard == nil, look = with(look, "beard", nil), view = "beard" } }
	for _, b in ipairs(FACE.Beards) do
		table.insert(items, { name = b.name, on = look.beard == b.id, look = with(look, "beard", b.id), view = "beard" })
	end
	table.insert(out, { id = "beard", label = "", value = "", kind = "tiles", items = items, columns = Options.CFG.HairColumns })
	if look.beard and look.beard ~= "Stubble" then table.insert(out, dyes(raceId, look, "beardDye")) end
	return out
end

local function hairTab(raceId: string, look: any, open: string): { Section }
	local worn = Options.hairGroup(look)
	local groups: { Item } = {
		{ name = Options.OWN, on = open == Options.OWN, look = with(look, "hair", nil), group = Options.OWN },
		{ name = HAIR.BALD, on = open == HAIR.BALD, look = with(look, "hair", HAIR.BALD), group = HAIR.BALD },
		{ name = Options.BEARDS, on = open == Options.BEARDS, group = Options.BEARDS },
	}
	for _, g in ipairs(HAIR.Groups) do table.insert(groups, { name = g, on = open == g, group = g }) end
	local out: { Section } = { { id = "group", label = "", value = "", kind = "groups", items = groups } }
	if open == Options.BEARDS then return beards(raceId, look, out) end
	local list = HAIR.InGroup[open]
	if list then
		local items: { Item } = {}
		for _, style in ipairs(list) do
			table.insert(items, { name = style.name, on = look.hair == style.id, look = with(look, "hair", style.id), view = "hair" })
		end
		table.insert(out, { id = "style", label = "", value = "", kind = "tiles", items = items, columns = Options.CFG.HairColumns })
	else
		local text = if open == HAIR.BALD then "No hair at all." else "The hair your Roblox avatar wears. It shows once you wake."
		table.insert(out, { id = "note", label = "", value = text, kind = "note", items = {} })
	end
	if worn ~= Options.OWN and worn ~= HAIR.BALD or list then
		table.insert(out, dyes(raceId, look, "hairDye"))
	end
	return out
end

function Options.tab(id: string, raceId: string, look: any, hairGroup: string?): { Section }
	if id == "Face" then return faceTab(raceId, look) end
	if id == "Hair" then return hairTab(raceId, look, hairGroup or Options.hairGroup(look)) end
	return bodyTab(raceId, look)
end

---------------------------------------------------------------------------
-- A surprise look for the same people. The face stays: only the server rolls it.
---------------------------------------------------------------------------
function Options.surprise(raceId: string, look: any, rng: Random): any
	local r = RB.get(raceId)
	local cfg = Options.CFG
	local out = copy(look)
	local function any(list: { any }): number return rng:NextInteger(1, #list) end
	out.skin, out.eye, out.brow, out.mark = any(r.skins), any(r.eyes), any(r.brows), any(r.marks)
	out.body = RB.CFG.BodyTypes[any(RB.CFG.BodyTypes)].id
	out.part = if r.partDyes then any(r.partDyes) else 1
	out.marks = nil
	for i, slot in ipairs(r.slots or {}) do
		out.parts[i] = rng:NextInteger(if slot.optional then 0 else 1, #slot.shapes)
	end
	out.hair = HAIR.Styles[any(HAIR.Styles)].id
	out.hairDye = if rng:NextNumber() < cfg.SurpriseOwnDye then HAIR.MATCH_BROWS else any(HAIR.Dyes)
	-- a surprise gives women no beard; anyone can still pick one
	out.beard = if out.body ~= "Female" and rng:NextNumber() < cfg.SurpriseBeard then FACE.Beards[any(FACE.Beards)].id else nil
	out.beardDye = FACE.CFG.MatchBrows
	out.wears = {}
	if rng:NextNumber() < cfg.SurpriseWear then
		local free = {}
		for _, w in ipairs(FACE.Wears) do
			if w.free then table.insert(free, w.id) end
		end
		out.wears = { free[any(free)] }
	end
	out.extras = {}
	if rng:NextNumber() < cfg.SurpriseExtra then
		out.extras[1] = { id = RB.FaceExtras[any(RB.FaceExtras)].id, color = 1 }
	end
	return out
end

-- Names a picture by everything that shows in it, so a tile is only drawn again when it would look different.
function Options.key(raceId: string, look: any, view: string): string
	local extras = {}
	for _, e in ipairs(look.extras or {}) do table.insert(extras, e.id .. e.color) end
	local dye = if look.hair then look.hairDye else 0
	local body = if view == "figure" or view == "back" then look.body else "" -- a head picture does not show it
	return table.concat({ view, raceId, body, look.face, look.skin, look.eye, look.brow, look.mark, look.part, tostring(look.marks), tostring(look.hair), dye,
		tostring(look.beard), if look.beard then look.beardDye else 0,
		table.concat(look.parts or {}, "."), table.concat(extras, "."), table.concat(look.wears or {}, ".") }, "|")
end

return Options
