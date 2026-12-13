-- Elysium: Ringbearers — body regions and body upgrades (shared)
-- Put this ModuleScript in ReplicatedStorage, named "BodyData".
--
-- The Body tab of the equipment menu shows the character in X-ray and lets
-- the player pick a region. Each region has upgrade slots: places where a
-- body modification (a graft, a rune, a fey bargain, a prosthetic...) can
-- be installed later. The upgrades themselves come later; this file is the
-- data structure they plug into.
--
-- Saved per character as  body = { [regionId] = { [slotId] = { id =, rank = } } }
-- (empty slots are left out). EquipmentService validates every install
-- against this file, so adding an upgrade is: add an entry to Upgrades,
-- then call ServerStorage.InstallBodyUpgrade:Invoke(player, region, slot, id).
--
-- Upgrade fields:
--   name, desc, rarity          as items
--   regions = { "Head", ... }   where it can go (any slot of a matching kind)
--   kind                        must match the slot's kind
--   stats = { Stat = n }        per rank, same stat ids as EquipmentData.Stats
--   maxRank                     ranks it can be raised to (default 1)
--   requires = { Race = {...} } optional: only these peoples
--   tint                        colour the region glows in the X-ray view
--   enabled = false             listed but not installable yet

local function hex(s) return Color3.fromHex(s) end

local B = {}

---------------------------------------------------------------------------
-- CONFIG
---------------------------------------------------------------------------
B.CFG = {
	XrayBody = { color = hex("#7fa7c8"), transparency = 0.72 },
	XrayBone = { color = hex("#efe6d4"), transparency = 0.05 },
	XrayJoint = { color = hex("#c9a14a"), transparency = 0.1 },
	Hover = hex("#e6c46e"),
	Selected = hex("#c9a14a"),
	Installed = hex("#7c9c84"),
}

-- Slot kinds: what sort of upgrade fits (names shown in the menu).
B.SlotKinds = {
	Graft = { name = "Graft", desc = "Flesh and bone, changed or replaced." },
	Rune = { name = "Rune", desc = "A mark cut or burned into the body." },
	Sense = { name = "Sense", desc = "Sight, hearing, and what lies past them." },
	Core = { name = "Core", desc = "The heart, the breath, and the ring's hold on you." },
}

---------------------------------------------------------------------------
-- Regions, in menu order. parts = R15 parts that belong to the region (the
-- X-ray view highlights them); the Eyes region uses the drawn eye parts.
---------------------------------------------------------------------------
B.Regions = {
	{ id = "Head", name = "Head", parts = { "Head" },
		desc = "Skull and mind.",
		slots = { { id = "Crown", kind = "Rune" }, { id = "Mind", kind = "Graft" } } },
	{ id = "Eyes", name = "Eyes", parts = { "EyeL", "EyeR" },
		desc = "What you see, and what sees you back.",
		slots = { { id = "Sight", kind = "Sense" } } },
	{ id = "Torso", name = "Torso", parts = { "UpperTorso" },
		desc = "Ribs, lungs and the ring-mark over the heart.",
		slots = { { id = "Chest", kind = "Graft" }, { id = "Back", kind = "Rune" } } },
	{ id = "Core", name = "Core", parts = { "LowerTorso" },
		desc = "Gut and spine: where a body keeps its balance.",
		slots = { { id = "Heart", kind = "Core" }, { id = "Spine", kind = "Graft" } } },
	{ id = "LeftArm", name = "Left arm", parts = { "LeftUpperArm", "LeftLowerArm", "LeftHand" },
		desc = "The off hand.",
		slots = { { id = "Arm", kind = "Graft" }, { id = "Hand", kind = "Rune" } } },
	{ id = "RightArm", name = "Right arm", parts = { "RightUpperArm", "RightLowerArm", "RightHand" },
		desc = "The sword hand, and the ring's.",
		slots = { { id = "Arm", kind = "Graft" }, { id = "Hand", kind = "Rune" } } },
	{ id = "LeftLeg", name = "Left leg", parts = { "LeftUpperLeg", "LeftLowerLeg", "LeftFoot" },
		desc = "",
		slots = { { id = "Leg", kind = "Graft" } } },
	{ id = "RightLeg", name = "Right leg", parts = { "RightUpperLeg", "RightLowerLeg", "RightFoot" },
		desc = "",
		slots = { { id = "Leg", kind = "Graft" } } },
}
B.RegionById = {}
B.RegionOfPart = {} -- R15 part name -> region id
for _, r in ipairs(B.Regions) do
	B.RegionById[r.id] = r
	r.slotById = {}
	for _, s in ipairs(r.slots) do r.slotById[s.id] = s end
	for _, p in ipairs(r.parts) do B.RegionOfPart[p] = r.id end
end

---------------------------------------------------------------------------
-- Upgrades catalog. Placeholders only (enabled = false): they show the
-- shape of the data and appear greyed out in the menu.
---------------------------------------------------------------------------
B.Upgrades = {
	AshSight = {
		name = "Ash-Sight", rarity = "rare", kind = "Sense", regions = { "Eyes" },
		desc = "Eyes washed in the ash of the old city. See footprints in the dark.",
		stats = { Ward = 2 }, maxRank = 3, tint = hex("#9a8f86"), enabled = false,
	},
	IronMarrow = {
		name = "Iron Marrow", rarity = "uncommon", kind = "Graft", regions = { "LeftLeg", "RightLeg", "LeftArm", "RightArm" },
		desc = "Dwarf smiths can set iron in a bone so it never breaks the same way twice.",
		stats = { Poise = 3 }, maxRank = 2, tint = hex("#9aa0a6"), enabled = false,
	},
	RingwardRune = {
		name = "Ringward Rune", rarity = "legendary", kind = "Core", regions = { "Core" },
		desc = "A rune that holds the ring's cracks together a little longer.",
		stats = { Health = 10 }, maxRank = 1, tint = hex("#c9a14a"), enabled = false,
	},
}
for id, u in pairs(B.Upgrades) do u.id = id end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
function B.newBody()
	return {}
end

-- Can upgrade id go in region/slot for this race? Returns ok, reason.
function B.canInstall(upgradeId, regionId, slotId, race)
	local u = B.Upgrades[upgradeId]
	local r = B.RegionById[regionId]
	local s = r and r.slotById[slotId]
	if not (u and r and s) then return false, "No such upgrade or slot." end
	if u.enabled == false then return false, "Not available yet." end
	if u.kind ~= s.kind then return false, "That does not fit there." end
	if not table.find(u.regions, regionId) then return false, "That does not fit there." end
	if u.requires and u.requires.Race and not table.find(u.requires.Race, race) then
		return false, "Not for your people."
	end
	return true
end

-- Total stats from installed upgrades.
function B.totals(body)
	local t = {}
	for regionId, slots in pairs(body or {}) do
		if B.RegionById[regionId] then
			for _, e in pairs(slots) do
				local u = type(e) == "table" and B.Upgrades[e.id]
				if u and u.stats then
					for k, v in pairs(u.stats) do t[k] = (t[k] or 0) + v * (e.rank or 1) end
				end
			end
		end
	end
	return t
end

-- Clean a saved body table (drops unknown regions, slots and upgrades).
function B.unpack(raw)
	local out = {}
	if type(raw) ~= "table" then return out end
	for _, r in ipairs(B.Regions) do
		local slots = raw[r.id]
		if type(slots) == "table" then
			for _, s in ipairs(r.slots) do
				local e = slots[s.id]
				local u = type(e) == "table" and B.Upgrades[e.id]
				if u then
					out[r.id] = out[r.id] or {}
					out[r.id][s.id] = { id = e.id, rank = math.clamp(tonumber(e.rank) or 1, 1, u.maxRank or 1) }
				end
			end
		end
	end
	return out
end

return B
