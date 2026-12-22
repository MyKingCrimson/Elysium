--!strict
-- Purpose: underarmour as a permanent part of the character: owned pieces wait in a wardrobe (never in the pack, never dropped or lost), the worn one wears out from damage taken and is repaired at a station.
-- Dependencies: WardrobeConfig, ItemData, ReplicatedStorage.Craft.Recipes (repair costs; optional). EquipmentService calls it with the character table.
-- Public API: isUnder(id), claim(c, id, n) -> left, migrate(c), pack(c), unpack(c, raw), list(c, wornOnly?), wear(c, damage) -> event?, atStation(player, part), swap(c, index) -> ok, msg, repairCost(c, which), repair(c, which) -> ok, msg

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CFG = require(ReplicatedStorage:WaitForChild("WardrobeConfig")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local DEF = ITEMS.Items

local Wardrobe = {}

type Piece = { id: string, dur: number }
type Char = { [string]: any }

local recipes: any = nil -- ReplicatedStorage.Craft.Recipes, found on first use
local function recipesModule(): any
	if recipes == nil then
		local craft = ReplicatedStorage:FindFirstChild("Craft")
		local m = craft and craft:FindFirstChild("Recipes")
		local ok, r = false, nil
		if m and m:IsA("ModuleScript") then ok, r = pcall(require, m) end
		recipes = ok and r or false
	end
	return recipes or nil
end

function Wardrobe.isUnder(id: string): boolean
	local def = type(id) == "string" and DEF[id]
	return def ~= nil and def ~= false and def.slot == CFG.Slot
end

local function clampDur(v: any): number
	return type(v) == "number" and math.clamp(math.floor(v + 0.5), 0, CFG.MaxDurability) or CFG.MaxDurability
end

local function ensure(c: Char): { Piece }
	if type(c.wardrobe) ~= "table" then c.wardrobe = {} end
	local worn = c.equipment and c.equipment[CFG.Slot]
	if worn and worn.dur == nil then worn.dur = CFG.MaxDurability end
	return c.wardrobe
end

-- Puts n of an underarmour into the wardrobe. Returns how many did not fit (0 when all went in).
function Wardrobe.claim(c: Char, id: string, n: number): number
	if not Wardrobe.isUnder(id) then return n end
	local list = ensure(c)
	while n > 0 and #list < CFG.WardrobeSize do
		table.insert(list, { id = id, dur = CFG.MaxDurability })
		n -= 1
	end
	return n
end

-- Old saves kept underarmour in the pack: move it to the wardrobe (what does not fit stays put).
function Wardrobe.migrate(c: Char)
	ensure(c)
	if not c.inv then return end
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if s and Wardrobe.isUnder(s.id) then
				local left = Wardrobe.claim(c, s.id, s.count)
				if left > 0 then s.count = left else list[i] = false end
			end
		end
	end
end

-- Saved inside the equipment table under its own key, so GameServer's save needs no change.
function Wardrobe.pack(c: Char): { { id: string, dur: number } }
	local out = {}
	for _, p in ipairs(ensure(c)) do table.insert(out, { id = p.id, dur = p.dur }) end
	return out
end

function Wardrobe.unpack(c: Char, raw: any)
	local list = {}
	if type(raw) == "table" then
		for _, p in ipairs(raw) do
			if type(p) == "table" and Wardrobe.isUnder(p.id) and #list < CFG.WardrobeSize then
				table.insert(list, { id = p.id, dur = clampDur(p.dur) })
			end
		end
	end
	c.wardrobe = list
	Wardrobe.migrate(c)
end

-- What the client shows: the worn piece (index 0), then the wardrobe, each with what mending it costs.
-- wornOnly leaves the wardrobe out: wear in a fight is sent often, and the owned pieces do not change by it.
function Wardrobe.list(c: Char, wornOnly: boolean?): { worn: any, owned: { any }?, max: number, size: number }
	local list = ensure(c)
	local worn = c.equipment and c.equipment[CFG.Slot]
	local owned: { any }? = if wornOnly then nil else {}
	for i, p in ipairs(if owned then list else {}) do
		(owned :: { any })[i] = { id = p.id, dur = p.dur, cost = Wardrobe.repairCost(c, i) }
	end
	return {
		worn = worn and { id = worn.id, dur = worn.dur or CFG.MaxDurability, cost = Wardrobe.repairCost(c, 0) } or nil,
		owned = owned,
		max = CFG.MaxDurability,
		size = CFG.WardrobeSize,
	}
end

-- Damage taken wears the worn piece. Returns "broke", "thin", "step" (crossed a sync step) or nil.
function Wardrobe.wear(c: Char, damage: number): string?
	local worn = c.equipment and c.equipment[CFG.Slot]
	if not worn or damage <= 0 then return nil end
	local before = worn.dur or CFG.MaxDurability
	if before <= 0 then return nil end
	local after = math.max(0, before - damage * CFG.WearPerDamage)
	worn.dur = after
	if after <= 0 then
		worn.dur = 0
		return "broke"
	end
	if before > CFG.WarnAt and after <= CFG.WarnAt then return "thin" end
	if math.floor(before / CFG.SyncStep) ~= math.floor(after / CFG.SyncStep) then return "step" end
	return nil
end

-- The station kind a part is, if the player stands close enough to change there.
function Wardrobe.atStation(player: Player, part: any): boolean
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") then return false end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then return false end
	local station, teacher = prompt:GetAttribute("Station"), prompt:GetAttribute("Teacher")
	if not ((station and CFG.Stations[station]) or (teacher and CFG.Teachers[teacher])) then return false end
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and hum and hum.Health > 0) then return false end
	return (root.Position - part.Position).Magnitude <= CFG.Reach
end

-- Puts on the wardrobe piece at index; the one worn takes its place. Never leaves the slot empty.
function Wardrobe.swap(c: Char, index: any): (boolean, string?)
	local list = ensure(c)
	if typeof(index) ~= "number" or index ~= math.floor(index) or not list[index] then return false, nil end
	local piece = list[index]
	local worn = c.equipment[CFG.Slot]
	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur }
	if worn then list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability } else table.remove(list, index) end
	local def = DEF[piece.id]
	return true, ("You change into the %s."):format(def and def.name or piece.id)
end

local function pieceAt(c: Char, which: any): Piece?
	if which == 0 then return c.equipment and c.equipment[CFG.Slot] or nil end
	local list = ensure(c)
	if typeof(which) == "number" and which == math.floor(which) then return list[which] end
	return nil
end

-- Materials to mend a piece: a share of its recipe, scaled by the wear. { { item, qty } } or nil when whole.
function Wardrobe.repairCost(c: Char, which: any): { { any } }?
	local piece = pieceAt(c, which)
	if not piece or (piece.dur or CFG.MaxDurability) >= CFG.MaxDurability then return nil end
	local worn = 1 - (piece.dur or 0) / CFG.MaxDurability
	local base = string.match(piece.id, "^([%w]+)@") or piece.id
	local r = recipesModule()
	local rec = r and r.get and r.get("Crafting:" .. base)
	local cost = {}
	if rec and rec.materials then
		for _, m in ipairs(rec.materials) do
			table.insert(cost, { m.item, math.max(1, math.ceil(m.qty * CFG.RepairShare * worn)) })
		end
	else
		for _, m in ipairs(CFG.RepairFallback) do
			table.insert(cost, { m[1], math.max(1, math.ceil(m[2] * worn)) })
		end
	end
	return cost
end

local function countOf(c: Char, id: string): number
	local n = 0
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for _, s in ipairs(list) do
			if s and s.id == id then n += s.count end
		end
	end
	return n
end

local function take(c: Char, id: string, n: number)
	for _, list in ipairs({ c.inv.bag, c.inv.bar }) do
		for i, s in ipairs(list) do
			if n == 0 then return end
			if s and s.id == id then
				local m = math.min(n, s.count)
				s.count -= m
				n -= m
				if s.count <= 0 then list[i] = false end
			end
		end
	end
end

-- Mends a piece fully, paying from the pack in one step (all or nothing).
function Wardrobe.repair(c: Char, which: any): (boolean, string?)
	local piece = pieceAt(c, which)
	if not piece then return false, nil end
	local cost = Wardrobe.repairCost(c, which)
	if not cost then return false, "It needs no mending." end
	for _, m in ipairs(cost) do
		if countOf(c, m[1]) < m[2] then
			local def = DEF[m[1]]
			return false, ("You need %d %s to mend it."):format(m[2], def and def.name or m[1])
		end
	end
	for _, m in ipairs(cost) do take(c, m[1], m[2]) end
	piece.dur = CFG.MaxDurability
	local def = DEF[piece.id]
	return true, ("The %s is mended."):format(def and def.name or piece.id)
end

return Wardrobe
