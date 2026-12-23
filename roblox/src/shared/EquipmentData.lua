-- Elysium: Ringbearers — equipment: slots, armor, rings, accessories, sets (shared)
-- Put this ModuleScript in ReplicatedStorage, named "EquipmentData".
--
-- ItemData merges Items below into its own table, so armor sits in the pack
-- like any other item and the inventory draws it. Equipping moves the item
-- from the pack into its slot (EquipmentService on the server).
--
-- Item fields on top of ItemData's (name, rarity, weight, desc, caption):
--   kind   "armor" | "ring" | "accessory"
--   slot   the slot type it goes in (see SlotTypes); rings fit any free ring
--          slot but the first, accessories any accessory slot
--   stats  { Armor =, Poise =, Health =, Resolve =, Speed =, Ward = } (see Stats)
--   set    key in Sets: wearing several pieces of a set gives its bonuses
--   look   how ArmorVisuals draws it: style (cloth | leather | mail | plate),
--          color, trim, and per-slot extras (hood, crest, visor, cape ...)
--   hidesHair  helmets: hide hair by default (the player can override it)
-- Stats are shown and totalled (character attributes Gear<Stat>) but not
-- wired into combat yet: balance comes later, by the owner's call.

local function hex(s) return Color3.fromHex(s) end

local E = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
E.CFG = {
	RingSlots = 5, -- ring slot 1 always holds the Ringbearer Ring
	AccessorySlots = 4,
	LockedRing = "RingbearerRing",
}

-- Slot types and the slots the menu draws, in order. Ids are saved, so
-- don't rename them.
E.SlotTypes = {
	Helmet = { name = "Helmet" },
	Chest = { name = "Chestpiece" },
	Underarmor = { name = "Underarmour", note = "Worn beneath the chestpiece" },
	Belt = { name = "Belt" },
	Gloves = { name = "Gloves" },
	Pants = { name = "Pants" },
	Boots = { name = "Boots" },
	Ring = { name = "Ring" },
	Accessory = { name = "Accessory" },
}

E.Slots = {} -- { id =, type =, index = } in display order
E.SlotById = {}
local function addSlot(id, type, index)
	local s = { id = id, type = type, index = index }
	table.insert(E.Slots, s)
	E.SlotById[id] = s
end
for _, t in ipairs({ "Helmet", "Chest", "Underarmor", "Belt", "Gloves", "Pants", "Boots" }) do addSlot(t, t) end
for i = 1, E.CFG.RingSlots do addSlot("Ring" .. i, "Ring", i) end
for i = 1, E.CFG.AccessorySlots do addSlot("Accessory" .. i, "Accessory", i) end

-- Stats in display order. fmt: how a value reads; better: higher is better.
E.Stats = {
	{ id = "Armor", name = "Armour", fmt = "%d" },
	{ id = "Poise", name = "Poise", fmt = "%d" },
	{ id = "Health", name = "Health", fmt = "%d" },
	{ id = "Resolve", name = "Resolve", fmt = "%d" },
	{ id = "Ward", name = "Ward", fmt = "%d" },
	{ id = "Speed", name = "Speed", fmt = "%+.1f" },
}

---------------------------------------------------------------------------
-- Palettes for the drawn armor
---------------------------------------------------------------------------
local LINEN, WOOL, LEATHER, DARKLEATHER = hex("#d9cdb4"), hex("#6b5a46"), hex("#7a5434"), hex("#4a3424")
local IRON, STEEL, BRASS, GILT = hex("#6d6a66"), hex("#9aa0a6"), hex("#b08d48"), hex("#c9a14a")
local SAGE, CRIMSON = hex("#55705c"), hex("#7e2421")

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------
E.Items = {
	-- The Ringbearer Ring: in ring slot 1 for good. Not a pack item.
	RingbearerRing = {
		name = "Ringbearer Ring", kind = "ring", slot = "Ring", rarity = "unique", stack = 1, weight = 0,
		locked = true, icon = "ring", iconColor = GILT,
		caption = "Ring · bound",
		desc = "Given by the Carriage to every soul it brings back. It cracks each time you are executed; on the fifth crack it shatters. It cannot be taken off.",
		stats = {},
		look = { color = GILT, gem = hex("#f4ecdc"), glow = true },
	},

	-- Wayfarer: light leather, for the road
	WayfarerHood = {
		name = "Wayfarer Headgear", kind = "armor", slot = "Helmet", set = "Wayfarer", rarity = "common", stack = 1, weight = 1,
		caption = "Helmet · leather", hidesHair = true,
		desc = "Oiled leather and a wool lining. Keeps the Orchard rain off and the wind out of your ears.",
		stats = { Armor = 2, Resolve = 2 },
		look = { set = "Wayfarer", helm = "WayfarerHelm", style = "leather", color = LEATHER, trim = DARKLEATHER, hood = true },
	},
	WayfarerJerkin = {
		name = "Wayfarer Jerkin", kind = "armor", slot = "Chest", set = "Wayfarer", rarity = "common", stack = 1, weight = 4,
		caption = "Chestpiece · leather",
		desc = "Boiled leather over the chest and back, laced at the sides so it fits anyone the Carriage brings.",
		stats = { Armor = 6, Poise = 2 },
		look = { set = "Wayfarer", helm = "WayfarerHelm", style = "leather", color = LEATHER, trim = DARKLEATHER },
	},
	WayfarerGloves = {
		name = "Wayfarer Gloves", kind = "armor", slot = "Gloves", set = "Wayfarer", rarity = "common", stack = 1, weight = 0.5,
		caption = "Gloves · leather",
		desc = "Soft enough to string a bow, stiff enough to catch a rope.",
		stats = { Armor = 1 },
		look = { set = "Wayfarer", helm = "WayfarerHelm", style = "leather", color = DARKLEATHER, trim = LEATHER },
	},
	WayfarerTrousers = {
		name = "Wayfarer Trousers", kind = "armor", slot = "Pants", set = "Wayfarer", rarity = "common", stack = 1, weight = 2,
		caption = "Pants · cloth",
		desc = "Heavy wool with leather knees.",
		stats = { Armor = 3 },
		look = { set = "Wayfarer", helm = "WayfarerHelm", style = "cloth", color = WOOL, trim = LEATHER },
	},
	WayfarerBoots = {
		name = "Wayfarer Boots", kind = "armor", slot = "Boots", set = "Wayfarer", rarity = "common", stack = 1, weight = 1.5,
		caption = "Boots · leather",
		desc = "Resoled more times than anyone remembers.",
		stats = { Armor = 2, Speed = 0.5 },
		look = { set = "Wayfarer", helm = "WayfarerHelm", style = "leather", color = DARKLEATHER, trim = LEATHER },
	},

	-- Orchard Warden: mail, the road wardens' issue
	WardenCoif = {
		name = "Warden Coif", kind = "armor", slot = "Helmet", set = "Warden", rarity = "uncommon", stack = 1, weight = 2.5,
		caption = "Helmet · mail", hidesHair = true,
		desc = "A mail hood over an arming cap, as the wardens of the Gilded Path wear it.",
		stats = { Armor = 4, Poise = 2 },
		look = { set = "Warden", helm = "WardenHelm", style = "mail", color = IRON, trim = SAGE, coif = true },
	},
	WardenHauberk = {
		name = "Warden Hauberk", kind = "armor", slot = "Chest", set = "Warden", rarity = "uncommon", stack = 1, weight = 9,
		caption = "Chestpiece · mail",
		desc = "Riveted rings to the thigh, a sage surcoat over it. Heavy on the shoulders, light on the conscience.",
		stats = { Armor = 12, Poise = 6, Speed = -0.5 },
		look = { set = "Warden", helm = "WardenHelm", style = "mail", color = IRON, trim = SAGE, surcoat = SAGE, pauldrons = true },
	},
	WardenGauntlets = {
		name = "Warden Gauntlets", kind = "armor", slot = "Gloves", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		caption = "Gloves · mail",
		desc = "Mail mittens on leather gloves, with a steel plate over the knuckles.",
		stats = { Armor = 3, Poise = 1 },
		look = { set = "Warden", helm = "WardenHelm", style = "mail", color = IRON, trim = LEATHER },
	},
	WardenChausses = {
		name = "Warden Chausses", kind = "armor", slot = "Pants", set = "Warden", rarity = "uncommon", stack = 1, weight = 5,
		caption = "Pants · mail",
		desc = "Mail leggings laced to a belt under the hauberk.",
		stats = { Armor = 6, Poise = 2 },
		look = { set = "Warden", helm = "WardenHelm", style = "mail", color = IRON, trim = LEATHER },
	},
	WardenSabatons = {
		name = "Warden Boots", kind = "armor", slot = "Boots", set = "Warden", rarity = "uncommon", stack = 1, weight = 2,
		caption = "Boots · leather and steel",
		desc = "Riding boots with steel shin plates.",
		stats = { Armor = 3, Poise = 1 },
		look = { set = "Warden", helm = "WardenHelm", style = "leather", color = DARKLEATHER, trim = STEEL, greaves = true },
	},

	-- Gilded Vanguard: plate, rare and heavy
	VanguardHelm = {
		name = "Vanguard Helm", kind = "armor", slot = "Helmet", set = "Vanguard", rarity = "legendary", stack = 1, weight = 5,
		caption = "Helmet · plate", hidesHair = true,
		desc = "A closed helm with a gilt crest, from the armouries of Auramvale.",
		stats = { Armor = 8, Poise = 5, Ward = 2 },
		look = { set = "Vanguard", helm = "VanguardHelm", style = "plate", color = STEEL, trim = GILT, visor = true, crest = CRIMSON },
	},
	VanguardCuirass = {
		name = "Vanguard Cuirass", kind = "armor", slot = "Chest", set = "Vanguard", rarity = "legendary", stack = 1, weight = 16,
		caption = "Chestpiece · plate",
		desc = "Breastplate, backplate and pauldrons, edged in gilt. Every Ringbearer who has worn it has died in it at least once.",
		stats = { Armor = 22, Poise = 12, Speed = -1 },
		look = { set = "Vanguard", helm = "VanguardHelm", style = "plate", color = STEEL, trim = GILT, pauldrons = true },
	},
	VanguardGauntlets = {
		name = "Vanguard Gauntlets", kind = "armor", slot = "Gloves", set = "Vanguard", rarity = "legendary", stack = 1, weight = 2.5,
		caption = "Gloves · plate",
		desc = "Fingered plate gauntlets with gilt cuffs.",
		stats = { Armor = 5, Poise = 2 },
		look = { set = "Vanguard", helm = "VanguardHelm", style = "plate", color = STEEL, trim = GILT },
	},
	VanguardGreaves = {
		name = "Vanguard Greaves", kind = "armor", slot = "Pants", set = "Vanguard", rarity = "legendary", stack = 1, weight = 9,
		caption = "Pants · plate",
		desc = "Cuisses, poleyns and greaves over padded hose.",
		stats = { Armor = 10, Poise = 6, Speed = -0.5 },
		look = { set = "Vanguard", helm = "VanguardHelm", style = "plate", color = STEEL, trim = GILT },
	},
	VanguardSabatons = {
		name = "Vanguard Sabatons", kind = "armor", slot = "Boots", set = "Vanguard", rarity = "legendary", stack = 1, weight = 3,
		caption = "Boots · plate",
		desc = "Articulated steel shoes. Loud on cobbles.",
		stats = { Armor = 5, Poise = 2 },
		look = { set = "Vanguard", helm = "VanguardHelm", style = "plate", color = STEEL, trim = GILT },
	},

	-- Underarmor, worn beneath the chestpiece
	LinenShirt = {
		name = "Linen Undershirt", kind = "armor", slot = "Underarmor", rarity = "common", stack = 1, weight = 0.5,
		caption = "Underarmour · cloth",
		desc = "A long-sleeved shirt of undyed linen. Everyone starts somewhere.",
		stats = { Resolve = 2 },
		look = { style = "cloth", color = LINEN, trim = LINEN },
	},
	Gambeson = {
		name = "Quilted Gambeson", kind = "armor", slot = "Underarmor", rarity = "uncommon", stack = 1, weight = 3,
		caption = "Underarmour · padded",
		desc = "Layers of quilted linen. Under mail it stops the rings from being driven into you.",
		stats = { Armor = 4, Poise = 3 },
		look = { style = "cloth", color = hex("#b9a27c"), trim = hex("#8c7655"), quilted = true },
	},

	-- Belts
	LeatherBelt = {
		name = "Leather Belt", kind = "armor", slot = "Belt", rarity = "common", stack = 1, weight = 0.5,
		caption = "Belt",
		desc = "Brass buckle, room for a pouch.",
		stats = { Resolve = 1 },
		look = { style = "leather", color = DARKLEATHER, trim = BRASS },
	},
	WardenBelt = {
		name = "Warden's Sword Belt", kind = "armor", slot = "Belt", set = "Warden", rarity = "uncommon", stack = 1, weight = 1,
		caption = "Belt",
		desc = "A broad belt with a sage-dyed tassel, the mark of a road warden.",
		stats = { Poise = 2, Resolve = 2 },
		look = { style = "leather", color = DARKLEATHER, trim = SAGE, tassel = SAGE },
	},

	-- Rings (slots 2-5)
	IronBand = {
		name = "Iron Band", kind = "ring", slot = "Ring", rarity = "common", stack = 1, weight = 0.05,
		icon = "ring", iconColor = IRON, caption = "Ring",
		desc = "Plain iron. Some say it keeps the fey honest.",
		stats = { Ward = 1 },
		look = { color = IRON },
	},
	OrchardRing = {
		name = "Ring of the Orchard", kind = "ring", slot = "Ring", rarity = "uncommon", stack = 1, weight = 0.05,
		icon = "ring", iconColor = SAGE, caption = "Ring",
		desc = "A copper ring set with a green stone, cut like an apple seed.",
		stats = { Health = 5 },
		look = { color = BRASS, gem = hex("#5f9a6a") },
	},
	SangrataSignet = {
		name = "Sangrata Signet", kind = "ring", slot = "Ring", rarity = "rare", stack = 1, weight = 0.05,
		icon = "ring", iconColor = CRIMSON, caption = "Ring",
		desc = "The seal of one of the ten Houses of Vessina Sangrata. Which one is scratched off.",
		stats = { Resolve = 4, Ward = 2 },
		look = { color = hex("#2c2624"), gem = CRIMSON },
	},

	-- Accessories (4 slots)
	TravelCloak = {
		name = "Traveler's Cloak", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = WOOL, caption = "Accessory · cloak",
		desc = "A hooded wool cloak, pinned at the shoulder.",
		stats = { Ward = 1 },
		look = { kind = "cloak", color = WOOL, trim = BRASS },
	},
	WardenCloak = {
		name = "Warden's Cloak", kind = "accessory", slot = "Accessory", set = "Warden", rarity = "uncommon", stack = 1, weight = 1.5,
		icon = "cloak", iconColor = SAGE, caption = "Accessory · cloak",
		desc = "Sage wool with an iron clasp: the Gilded Path is under watch.",
		stats = { Ward = 2, Poise = 1 },
		look = { kind = "cloak", color = SAGE, trim = IRON },
	},
	AshPendant = {
		name = "Ash Pendant", kind = "accessory", slot = "Accessory", rarity = "rare", stack = 1, weight = 0.1,
		icon = "pendant", iconColor = hex("#9a8f86"), caption = "Accessory · amulet",
		desc = "A sliver of the ash that buried the old city, sealed in glass.",
		stats = { Ward = 3, Health = 3 },
		look = { kind = "pendant", color = hex("#9a8f86"), trim = GILT },
	},
	HuntersCharm = {
		name = "Hunter's Charm", kind = "accessory", slot = "Accessory", rarity = "common", stack = 1, weight = 0.1,
		icon = "charm", iconColor = hex("#d9cdb4"), caption = "Accessory · charm",
		desc = "A wolf's tooth on a thong, hung from the belt.",
		stats = { Speed = 0.5 },
		look = { kind = "charm", color = hex("#e8ddc8"), trim = LEATHER },
	},
}

-- every equippable item takes one pack slot and never stacks
for id, def in pairs(E.Items) do
	def.id = id
	def.stack = 1
	def.icon = def.icon or ("armor_" .. string.lower(def.slot))
	def.iconColor = def.iconColor or (def.look and def.look.color)
end

---------------------------------------------------------------------------
-- Sets: bonuses by pieces worn
---------------------------------------------------------------------------
E.Sets = {
	Wayfarer = {
		name = "Wayfarer",
		bonuses = {
			{ pieces = 2, stats = { Resolve = 5 }, text = "+5 Resolve" },
			{ pieces = 4, stats = { Speed = 1 }, text = "+1 Speed" },
		},
	},
	Warden = {
		name = "Orchard Warden",
		bonuses = {
			{ pieces = 2, stats = { Poise = 5 }, text = "+5 Poise" },
			{ pieces = 4, stats = { Armor = 10 }, text = "+10 Armour" },
			{ pieces = 6, stats = { Ward = 4, Health = 10 }, text = "+4 Ward, +10 Health" },
		},
	},
	Vanguard = {
		name = "Gilded Vanguard",
		bonuses = {
			{ pieces = 3, stats = { Poise = 15 }, text = "+15 Poise" },
			{ pieces = 5, stats = { Health = 20, Ward = 5 }, text = "+20 Health, +5 Ward" },
		},
	},
}
-- how many pieces each set has (for "2 / 5")
for id, set in pairs(E.Sets) do
	set.id = id
	set.size = 0
	for _, def in pairs(E.Items) do
		if def.set == id then set.size += 1 end
	end
end

---------------------------------------------------------------------------
-- What a new character wears, and the test kit given in Studio
---------------------------------------------------------------------------
E.Starter = { Underarmor = "LinenShirt", Pants = "WayfarerTrousers", Boots = "WayfarerBoots", Belt = "LeatherBelt" }
E.DevKit = {
	"WayfarerHood", "WayfarerJerkin", "WayfarerGloves",
	"WardenCoif", "WardenHauberk", "WardenGauntlets", "WardenChausses", "WardenSabatons", "WardenBelt", "WardenCloak",
	"VanguardHelm", "VanguardCuirass", "VanguardGauntlets", "VanguardGreaves", "VanguardSabatons",
	"Gambeson", "IronBand", "OrchardRing", "SangrataSignet", "TravelCloak", "AshPendant", "HuntersCharm",
}

---------------------------------------------------------------------------
-- Helpers (server and client)
---------------------------------------------------------------------------
function E.isEquipment(def)
	return type(def) == "table" and (def.kind == "armor" or def.kind == "ring" or def.kind == "accessory") and def.slot ~= nil
end

-- Does item def fit in slot id?
function E.fits(def, slotId)
	local slot = E.SlotById[slotId]
	if not (slot and E.isEquipment(def)) then return false end
	if slotId == "Ring1" then return def.id == E.CFG.LockedRing end
	if def.locked then return false end
	return def.slot == slot.type
end

-- The slots an item could go in, in order (first free one is picked on click).
function E.slotsFor(def)
	local out = {}
	for _, s in ipairs(E.Slots) do
		if E.fits(def, s.id) then table.insert(out, s.id) end
	end
	return out
end

-- equipment = { [slotId] = { id = itemId } or false }
local function itemAt(equipment, slotId)
	if slotId == "Ring1" then return E.Items[E.CFG.LockedRing] end
	local e = equipment and equipment[slotId]
	return e and E.Items[e.id] or nil
end
E.itemAt = itemAt

-- Pieces worn per set, and the bonuses that are active.
function E.setsWorn(equipment)
	local count = {}
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def and def.set then count[def.set] = (count[def.set] or 0) + 1 end
	end
	local out = {}
	for setId, n in pairs(count) do
		local set = E.Sets[setId]
		if set then
			local active = {}
			for _, b in ipairs(set.bonuses) do
				table.insert(active, { pieces = b.pieces, text = b.text, on = n >= b.pieces, stats = b.stats })
			end
			table.insert(out, { id = setId, name = set.name, worn = n, size = set.size, bonuses = active })
		end
	end
	table.sort(out, function(a, b) return a.worn > b.worn end)
	return out
end

-- Total stats from every worn item plus active set bonuses.
function E.totals(equipment)
	local t = {}
	for _, st in ipairs(E.Stats) do t[st.id] = 0 end
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		local worn = equipment and equipment[s.id]
		if worn and worn.dur == 0 then def = nil end -- [Wardrobe] broken underarmour gives nothing until it is repaired
		if def and def.stats then
			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + v end
		end
	end
	for _, set in ipairs(E.setsWorn(equipment)) do
		for _, b in ipairs(set.bonuses) do
			if b.on then
				for k, v in pairs(b.stats) do t[k] = (t[k] or 0) + v end
			end
		end
	end
	return t
end

-- Totals if item def were put in slotId (nil def = slot emptied).
function E.totalsWith(equipment, slotId, def)
	local copy = {}
	for k, v in pairs(equipment or {}) do copy[k] = v end
	copy[slotId] = def and { id = def.id } or false
	return E.totals(copy)
end

-- Weight of everything worn (counts toward the carry limit).
function E.weight(equipment)
	local w = 0
	for _, s in ipairs(E.Slots) do
		local def = itemAt(equipment, s.id)
		if def then w += def.weight or 0 end
	end
	return w
end

function E.newEquipment()
	local eq = {}
	for _, s in ipairs(E.Slots) do eq[s.id] = false end
	for slotId, id in pairs(E.Starter) do
		if E.Items[id] then eq[slotId] = { id = id } end
	end
	return eq
end

-- DataStore-safe copies (no holes: empty = 0)
function E.pack(equipment)
	local out = {}
	for _, s in ipairs(E.Slots) do
		local e = equipment and equipment[s.id]
		out[s.id] = (e and s.id ~= "Ring1") and { id = e.id, dur = e.dur } or 0 -- [Wardrobe] dur: underarmour wear
	end
	return out
end
function E.unpack(raw)
	if type(raw) ~= "table" then return E.newEquipment() end
	local eq = {}
	for _, s in ipairs(E.Slots) do
		local e = raw[s.id]
		local def = type(e) == "table" and E.Items[e.id]
		eq[s.id] = (def and s.id ~= "Ring1" and E.fits(def, s.id)) and { id = e.id, dur = type(e.dur) == "number" and e.dur or nil } or false -- [Wardrobe]
	end
	return eq
end

return E
