-- Elysium: Ringbearers — Alchemy: picking flowers (shared rules and numbers)
-- Put this ModuleScript in ReplicatedStorage.Alchemy, named "AlchemyData".
--
-- Alchemy is a skill (SkillService, 1-99, the Mining curve). It is levelled by picking the
-- flowers that grow in the grass of their own biome (AlchemyFlowers: one entry per flower).
-- Flowers grow at "sites": a small cluster of one flower. Sites are worked out by the server
-- from the map (the same biome mix the grass uses, GrassBiomes), one 256-stud cell at a time,
-- the first time any client asks for the cell; the same map always gives the same sites.
-- A picked site is gone for the player who picked it only, until it regrows.
--
-- Every flower is an item (kind "material", stackable) registered into ItemData.Items by
-- AlchemyData.install, so the F2 admin menu, the pack, drops and loot sacks know it.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local A = {}
A.Flowers = require(script.Parent:WaitForChild("AlchemyFlowers"))

A.CFG = {
	Skill = "Alchemy",
	-- sites
	Cell = 256, -- studs per site cell (clients ask for the cells around them)
	Spacing = 44, -- one candidate spot per Spacing x Spacing studs of ground
	SiteChance = 0.2, -- share of candidate spots that grow a flower site (before the flower's own weight)
	Cluster = { Min = 3, Max = 6, Radius = 3.2 }, -- plants per site, spread
	Ground = { Grass = true, Earth = true, Sand = true, Ash = true }, -- facet Ground kinds flowers grow on
	MaxSlope = 0.82, -- ground normal Y below this is too steep
	MaxPerCell = 14,
	-- picking
	PickRange = 11, -- studs from the site centre to the picker's root
	HoldSeconds = 0.8, -- the prompt's hold
	PickSeconds = 1.1, -- the kneel-and-pick animation (the server locks the next pick for this long)
	Regrow = { Mult = 1 }, -- x each flower's regrow seconds
	-- level bonuses (also shown in the Skills window through SkillConfig.Curves.Alchemy)
	Yield = { Max = 1.0 }, -- extra flowers per pick at 99 (fractions are a chance)
	Double = { Base = 0.04, Max = 0.2 }, -- chance to pick the whole cluster's worth twice (a "fine bloom")
	-- view (client)
	ViewRadius = 170, -- studs: plants nearer than this are drawn
	CellReach = 1, -- cells around the player's cell kept loaded (1 = a 3 x 3 block)
	Scale = { Min = 0.85, Max = 1.2 },
	Night = { From = 0.0, To = 1.0 }, -- "night" flowers: open while WorldTime says it is not day
	-- rare lore blooms (AlchemyFlowers rare = true): one roll per cell, only sent to players at their level
	Rare = {
		CellChance = 0.14, -- share of cells that hold a rare bloom (if one fits the biome there)
		Tries = 6, -- spots tried in a cell to find ground for it
		Cluster = { Min = 1, Max = 2 }, -- plants per rare site (Horseman's Step: Prints)
		Prints = 5, -- Horseman's Step: footprints in the trail
		PrintStep = 1.6, -- studs between prints
		UnstillSeconds = 600, -- Unstill Rose: seen for this long after any Alchemy XP
		InquisitionCost = 150, -- standing lost with the Inquisition for picking an Amaria-touched bloom
	},
}

-- Item ids are the flower ids (WaysideMarigold, Duskrose ...).
local function itemDef(id, f)
	return {
		name = f.name,
		kind = "material",
		rarity = f.rarity,
		stack = 20,
		weight = 0.05,
		value = math.max(2, math.floor(f.level * 1.6 + 2)),
		icon = "flower",
		flower = id,
		desc = f.desc,
		category = "Alchemy",
	}
end

-- Called from ItemData ([ElysiumAlchemy] block): adds every flower as an item.
function A.install(Items)
	for _, id in ipairs(A.Flowers.Order) do
		if not Items[id] then Items[id] = itemDef(id, A.Flowers[id]) end
	end
end

-- Is the flower open now? state = WorldTime.state() (or nil: always open).
function A.isOpen(f, state)
	if not state then return true end
	if f.when == "night" and state.isDay then return false end
	if f.when == "fullmoon" and (state.isDay or not state.fullMoon) then return false end
	if f.season and state.seasonName ~= f.season then return false end
	if f.opens and (state.seasonProgress or 0) > f.opens then return false end
	return true
end

-- Picks per pick: yield range + level bonus (fraction = chance of one more).
function A.yieldFor(f, level, rng)
	local lo, hi = f.yield[1], f.yield[2]
	local n = rng:NextInteger(lo, hi)
	local extra = A.CFG.Yield.Max * math.clamp((level - f.level) / math.max(1, 99 - f.level), 0, 1)
	n += math.floor(extra)
	if rng:NextNumber() < extra % 1 then n += 1 end
	local double = A.CFG.Double.Base + (A.CFG.Double.Max - A.CFG.Double.Base) * math.clamp((level - 1) / 98, 0, 1)
	local fine = rng:NextNumber() < double
	if fine then n *= 2 end
	return n, fine
end

-- Site cells: key and the cell a position is in.
function A.cellOf(x, z)
	local C = A.CFG.Cell
	return math.floor(x / C), math.floor(z / C)
end
function A.cellKey(cx, cz)
	return cx .. ":" .. cz
end

-- A cheap integer hash -> 0..1, the same on server and client (sites, scatter inside a site).
local bxor, rshift = bit32.bxor, bit32.rshift
function A.hash01(a, b, c)
	local h = bxor(a * 73856093, b * 19349663, (c or 0) * 83492791)
	h = bxor(h, rshift(h, 13)) * 1274126177
	h = bxor(h, rshift(h, 16))
	return (h % 1000003) / 1000003
end

-- The plants of one site: offsets (studs), yaw and scale, the same everywhere.
function A.plantsOf(site)
	local CFG = A.CFG
	local out = {}
	local n = site.n
	local f = A.Flowers[site.f]
	if f and f.vfx == "Step" then
		-- a walking trail: prints left and right of a line, each turned along it
		local dir = A.hash01(site.seed, 0, 9) * math.pi * 2
		local cx, cz = math.cos(dir), math.sin(dir)
		for i = 1, n do
			local along = (i - (n + 1) / 2) * CFG.Rare.PrintStep
			local side = ((i % 2 == 0) and 0.45 or -0.45)
			table.insert(out, {
				dx = cx * along - cz * side,
				dz = cz * along + cx * side,
				yaw = -dir + math.pi / 2,
				scale = 1,
			})
		end
		return out
	end
	for i = 1, n do
		local r1, r2, r3 = A.hash01(site.seed, i, 1), A.hash01(site.seed, i, 2), A.hash01(site.seed, i, 3)
		local ang = r1 * math.pi * 2
		local rad = (i == 1) and 0 or CFG.Cluster.Radius * math.sqrt(r2)
		table.insert(out, {
			dx = math.cos(ang) * rad,
			dz = math.sin(ang) * rad,
			yaw = r3 * math.pi * 2,
			scale = CFG.Scale.Min + (CFG.Scale.Max - CFG.Scale.Min) * A.hash01(site.seed, i, 4),
		})
	end
	return out
end

-- One flower plant as a Model at the origin (root on the ground at 0,0,0, facing +Z).
-- Parts come from ReplicatedStorage.Alchemy.FlowerParts (<Id>_Stem/_Bloom/_Heart MeshParts,
-- imported from roblox/assets/flowers); without them a plain part stand-in is built.
-- Used by AlchemyClient (the plants) and ElysiumUI (item icons).
local PART_ORDER = { "Stem", "Bloom", "Heart" }
A.PartOrder = PART_ORDER

function A.partTemplate(id, partName)
	local folder = script.Parent:FindFirstChild("FlowerParts")
	return folder and folder:FindFirstChild(id .. "_" .. partName)
end

-- A single part of a flower, unparented and anchored, sized for `scale`.
function A.newPart(id, partName, scale)
	local f = A.Flowers[id]
	local spec = f and f.parts[partName]
	if not spec then return nil end
	local tpl = A.partTemplate(id, partName)
	local p
	if tpl then
		p = tpl:Clone()
	else
		p = Instance.new("Part")
		p.Shape = (partName == "Stem") and Enum.PartType.Block or Enum.PartType.Ball
	end
	p.Name = partName
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Color = spec.color
	if spec.glow > 0 and not f.rare then -- rare blooms glow through their VFX, never Neon (VFX critic)
		p.Material = Enum.Material.Neon
	elseif not tpl then
		p.Material = Enum.Material.SmoothPlastic
	end
	local size = spec.size * (scale or 1)
	if not tpl and partName == "Stem" then size = Vector3.new(0.12, size.Y, 0.12) * (scale or 1) end
	p.Size = size
	return p
end

-- CFrame of a part for a plant standing at `root` (a CFrame on the ground, yaw applied).
function A.partCFrame(id, partName, root, scale)
	local spec = A.Flowers[id].parts[partName]
	return root * CFrame.new(spec.offset * (scale or 1))
end

function A.buildFlower(id, scale)
	if not A.Flowers[id] then return nil end
	local m = Instance.new("Model")
	m.Name = id
	for _, name in ipairs(PART_ORDER) do
		local p = A.newPart(id, name, scale)
		if p then
			p.CFrame = A.partCFrame(id, name, CFrame.new(), scale)
			p.Parent = m
			if name == "Stem" then m.PrimaryPart = p end
		end
	end
	return m
end

return A
