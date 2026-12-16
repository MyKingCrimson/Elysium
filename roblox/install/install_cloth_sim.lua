-- Elysium: flowing cloth (capes, coat skirts). Run once in Studio, edit mode. Safe to run again.
local RS = game:GetService("ReplicatedStorage")
local SS = game:GetService("ServerStorage")
local lines = {}
local function note(text) table.insert(lines, text) end
local function script(class, parent, name, source)
	local s = parent:FindFirstChild(name)
	if s and not s:IsA(class) then s = nil end
	s = s or Instance.new(class)
	s.Name = name
	s.Source = source
	s.Parent = parent
	note(name .. ": written")
end

-- 1. The imported meshes: a skinned MeshPart named Cape / CoatSkirt / SaddleDrape / Pennant / Tabard / BackTabard / SplitSkirt* anywhere in the workspace goes to ReplicatedStorage.ClothMeshes.
local folder = RS:FindFirstChild("ClothMeshes") or Instance.new("Folder")
folder.Name = "ClothMeshes"
folder.Parent = RS
for _, name in ipairs({ "Cape", "CoatSkirt", "SaddleDrape", "Pennant", "Tabard", "BackTabard", "SplitSkirtKnee", "SplitSkirt", "SplitSkirtLong" }) do
	local found
	for _, d in ipairs(workspace:GetDescendants()) do
		if d:IsA("MeshPart") and d.Name == name and d:FindFirstChildWhichIsA("Bone", true) then found = d break end
	end
	if found then
		local old = folder:FindFirstChild(name)
		if old then old.Parent = nil end
		local top = found
		while top.Parent ~= workspace do top = top.Parent end
		found.Anchored = true
		found.Parent = folder
		if top ~= found then top.Parent = nil end
		note(name .. ": mesh filed (" .. #found:GetDescendants() .. " descendants)")
	elseif folder:FindFirstChild(name) then
		note(name .. ": mesh already filed")
	else
		note(name .. ": MESH NOT FOUND, import " .. name .. ".fbx first (cloth of this kind will not show)")
	end
	-- An imported mesh carries its colour map in TextureID, which Color does not tint; a SurfaceAppearance does.
	local filed = folder:FindFirstChild(name)
	if filed and filed.TextureID ~= "" and not filed:FindFirstChildOfClass("SurfaceAppearance") then
		local look = Instance.new("SurfaceAppearance")
		look.ColorMap = filed.TextureID
		look.Parent = filed
		filed.TextureID = ""
		note(name .. ": colour map moved to a SurfaceAppearance")
	end
end

local function patch(target, label, find, replace, marker)
	if not target then note(label .. ": SCRIPT MISSING") return end
	local source = target.Source
	if string.find(source, marker, 1, true) then note(label .. ": already patched") return end
	local a, b = string.find(source, find, 1, true)
	if not a then note(label .. ": ANCHOR NOT FOUND, left alone") return end
	target.Source = string.sub(source, 1, a - 1) .. replace .. string.sub(source, b + 1)
	note(label .. ": patched")
end

-- 2. Modules and the client bootstrap.
script("ModuleScript", RS, "ClothData", [==[--!strict
-- ClothData: every number and name of the flowing cloth (capes, coat skirts). Static data, no logic.
-- Dependencies: none. Read by ClothWear (attaching) and ClothSim (simulating).
-- Public API: the table itself.

local ClothData = {
	Folder = "ClothMeshes", -- ReplicatedStorage folder of skinned MeshParts, one per Kinds[..].Mesh
	Tag = "ElysiumCloth", -- CollectionService tag on every worn cloth part
	KindAttribute = "ClothKind",
	BonePattern = "^C(%d+)_(%d+)$", -- bone C<column>_<row>; row 1 is pinned to the body
	HumanTorsoHeight = 1.6, -- the meshes are built for this UpperTorso height; other races scale from it

	-- A kind of cloth: its mesh, the body part it hangs from, and which parts push it away.
	-- Outward: the side of the body the cloth must stay on. "Back" = behind the anchor part; "Front" = in front of it; "Ring" = each column outside its own hip point.
	Kinds = {
		-- Blocks: body parts the cloth may never be inside or in front of, taken as solid boxes with their armour.
		-- Over: a cloth kind worn under this one on the same body; this one is kept outside it.
		Cape = { Mesh = "Cape", Anchor = "UpperTorso", Torso = true, Legs = true, Arms = true, Outward = "Back", Over = "CoatSkirt",
			Blocks = { "UpperTorso", "LowerTorso", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		CoatSkirt = { Mesh = "CoatSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Hunters' coat skirts (hide sets): split at the back and both sides to clear a saddle; knee, mid-calf and ankle length.
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		SplitSkirt = { Mesh = "SplitSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Armour drapes (look.drapes on an armour item): a panel pinned along the belt, in front of or behind the legs.
		Tabard = { Mesh = "Tabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		BackTabard = { Mesh = "BackTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		-- Hung on anything by ClothWear.attachTo (saddles, banners): no Anchor name, the caller gives the part, the place and
		-- the parts that push the cloth away. Outward "Side" = the cloth stays on the outer side of where it hangs.
		SaddleDrape = { Mesh = "SaddleDrape", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "Side" },
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None" },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Over: string? } },
	OutwardAttribute = "ClothOutward", -- Vector3 on a hung cloth: the outer side, in its anchor part's space
	AnchorName = "ClothAnchor", -- ObjectValue under a hung cloth: the part it hangs from
	ColliderName = "ClothCollider", -- ObjectValues under a hung cloth: parts that push it away (as capsules along their longest side)
	MaxColliders = 4,
	RacePartsModel = "ElysiumRaceParts", -- RaceBodies' model of race parts under a character
	RaceSlotAttribute = "RaceSlot", -- set by RaceBodies on every race part
	TailSlot = "Tail", -- race parts in this slot push cloth away

	Solver = {
		Gravity = 70,
		Damping = 1.4,
		Drag = 1.7,
		Iterations = 3,
		Stretch = 1,
		Bend = 0.4,
		Step = 1 / 60,
		MaxSteps = 3,
		Teleport = 12,
		MaxStretch = 1.08,
	},
	WindScale = 0.8, -- share of WindField's speed the cloth feels
	Flutter = 0.35, -- unevenness of the air across the cloth (ripples)
	InwardSlack = 0.08, -- studs a point may cross to the body's side of its pin (see Outward)
	BodyMargin = 1.12, -- body capsules are this much wider than the limb, so cloth rides just off it
	BlockMargin = 0.07, -- studs a block is larger than its limb all round
	ArmorModel = "ElysiumArmor", -- ArmorVisuals' model of worn pieces under a character
	ArmorPartAttribute = "BodyPart", -- on each worn piece: the limb it sits on
	MaxArmorMargin = 0.6, -- studs of armour thickness counted at most (a pauldron's crest is not a wall)
	OverRadius = 0.24, -- studs an outer cloth keeps from each point of the cloth under it

	-- Pay only for what can be seen: distances from the camera, in studs.
	FullRange = 45, -- simulated every frame
	SlowRange = 100, -- simulated at SlowRate
	SlowRate = 1 / 20,
	SortEvery = 0.5, -- seconds between re-ranking cloths by distance
	-- Most cloths simulated at once, by the player's Quality attribute (0..3). At 0 cloth hangs still.
	MaxSimulated = { [0] = 0, [1] = 4, [2] = 8, [3] = 14 } :: { [number]: number },
	DefaultQuality = 2,
	QualityAttribute = "Quality",
}

return ClothData
]==])
script("ModuleScript", RS, "ClothShapeData", [==[--!strict
-- ClothShapeData: where each cloth's pinned edge sits on its body part. GENERATED by roblox/models/cloth/cloth_meshes.py.
-- Dependencies: none. Read by ClothWear to place a mesh whatever axes the importer gave it.
-- Public API: [kind] = { PinMid = middle of the pinned edge, Across = unit vector from its first to its last column } in the body part's space, in studs for a Human; Width and Length of the cloth at scale 1.

return {
	Cape = { PinMid = Vector3.new(0.0000, 0.7000, 0.6000), Across = Vector3.new(-1.0000, 0.0000, 0.0000), Columns = 5, Rows = 7, Width = 1.680, Length = 3.372 },
	CoatSkirt = { PinMid = Vector3.new(0.0000, 0.0500, -0.5941), Across = Vector3.new(1.0000, 0.0000, 0.0000), Columns = 9, Rows = 5, Width = 1.046, Length = 2.257 },
	Tabard = { PinMid = Vector3.new(0.0000, 0.1200, -0.5600), Across = Vector3.new(-1.0000, 0.0000, 0.0000), Columns = 3, Rows = 5, Width = 0.840, Length = 1.683 },
	BackTabard = { PinMid = Vector3.new(0.0000, 0.1200, 0.5600), Across = Vector3.new(1.0000, 0.0000, 0.0000), Columns = 3, Rows = 5, Width = 0.840, Length = 1.683 },
	SaddleDrape = { PinMid = Vector3.new(0.0000, -0.0000, 0.0000), Across = Vector3.new(-1.0000, 0.0000, 0.0000), Columns = 4, Rows = 4, Width = 1.800, Length = 1.502 },
	Pennant = { PinMid = Vector3.new(0.0000, -0.0000, 0.0000), Across = Vector3.new(-1.0000, 0.0000, 0.0000), Columns = 3, Rows = 5, Width = 0.700, Length = 2.200 },
	SplitSkirtKnee = { PinMid = Vector3.new(0.0000, 0.0500, -0.5941), Across = Vector3.new(1.0000, 0.0000, 0.0000), Columns = 12, Rows = 4, Width = 1.046, Length = 1.553 },
	SplitSkirt = { PinMid = Vector3.new(0.0000, 0.0500, -0.5941), Across = Vector3.new(1.0000, 0.0000, 0.0000), Columns = 12, Rows = 5, Width = 1.046, Length = 2.276 },
	SplitSkirtLong = { PinMid = Vector3.new(0.0000, 0.0500, -0.5941), Across = Vector3.new(1.0000, 0.0000, 0.0000), Columns = 12, Rows = 6, Width = 1.046, Length = 2.730 },
}
]==])
script("ModuleScript", RS, "ClothSetDrapes", [==[--!strict
-- ClothSetDrapes: the real cloth (ClothData kinds) each armour set's chest piece wears, by look.set.
-- Dependencies: none (data). Generated by roblox/tools/make_armour_items.py from DRAPES in the armour model files: do not edit by hand.
-- Public API: the table { [set] = { { kind = string, color = Color3 } } }, read by ClothWear.drapesFor.

local function hex(h: string): Color3 return Color3.fromHex(h) end

return {
	Adamantine = {  },
	AdamantineArcane = { { kind = "BackTabard", color = hex("#3E5A46") } },
	AdamantineDex = {  },
	Aesir = { { kind = "Cape", color = hex("#34466A") }, { kind = "Tabard", color = hex("#4A3A2A") } },
	AlphaWolf = { { kind = "SplitSkirtLong", color = hex("#221E20") } },
	Arrendell = { { kind = "Tabard", color = hex("#4A5E34") }, { kind = "BackTabard", color = hex("#3E4A2C") } },
	Astorre = { { kind = "Tabard", color = hex("#5A4030") } },
	Bear = { { kind = "SplitSkirt", color = hex("#3E2E22") } },
	Boar = { { kind = "SplitSkirt", color = hex("#5E1F1F") } },
	ColdIron = {  },
	ColdIronArcane = { { kind = "Cape", color = hex("#D8DCE0") } },
	ColdIronDex = {  },
	Copper = {  },
	CopperArcane = {  },
	CopperDex = {  },
	CrimsonSteel = {  },
	CrimsonSteelArcane = { { kind = "Cape", color = hex("#3A0E12") } },
	CrimsonSteelDex = {  },
	Deer = { { kind = "SplitSkirtKnee", color = hex("#A07850") } },
	FellLegion = { { kind = "Cape", color = hex("#1E2622") }, { kind = "Tabard", color = hex("#1A1E1C") } },
	Gladiator = { { kind = "Tabard", color = hex("#8A2A22") }, { kind = "Cape", color = hex("#7A221C") } },
	Gold = { { kind = "Tabard", color = hex("#E8E0C8") } },
	GoldArcane = { { kind = "Tabard", color = hex("#E8E0C8") }, { kind = "Cape", color = hex("#A07820") } },
	GoldDex = {  },
	Hare = {  },
	Inquisitor = { { kind = "CoatSkirt", color = hex("#2A2624") } },
	Iron = {  },
	IronArcane = { { kind = "Tabard", color = hex("#5A5248") }, { kind = "BackTabard", color = hex("#5A5248") } },
	IronDex = {  },
	Leviathan = { { kind = "Tabard", color = hex("#B8B09A") }, { kind = "BackTabard", color = hex("#5E6A64") } },
	Mithral = {  },
	MithralArcane = { { kind = "Cape", color = hex("#E4E0D8") } },
	MithralDex = {  },
	Moonmarked = { { kind = "SplitSkirtLong", color = hex("#5E6A7A") } },
	Obsidian = {  },
	ObsidianArcane = { { kind = "BackTabard", color = hex("#4A2A6A") } },
	ObsidianDex = {  },
	Platinum = {  },
	PlatinumArcane = { { kind = "Cape", color = hex("#D8D0C0") } },
	PlatinumDex = {  },
	Silver = {  },
	SilverArcane = { { kind = "CoatSkirt", color = hex("#1A1A1E") }, { kind = "Cape", color = hex("#C8CCD0") } },
	SilverDex = {  },
	Steel = { { kind = "Tabard", color = hex("#2A3A5A") } },
	SteelArcane = { { kind = "CoatSkirt", color = hex("#2A3A5A") } },
	SteelDex = {  },
	StormWall = { { kind = "Tabard", color = hex("#3E5A50") }, { kind = "BackTabard", color = hex("#3E5A50") } },
	Vessina = { { kind = "CoatSkirt", color = hex("#5A1A24") }, { kind = "Cape", color = hex("#1A1416") } },
	Viatic = { { kind = "Tabard", color = hex("#B08A58") }, { kind = "BackTabard", color = hex("#8A6E4A") } },
	WallPaladin = { { kind = "Tabard", color = hex("#E8E0C8") }, { kind = "BackTabard", color = hex("#E8E0C8") } },
	Wolf = { { kind = "SplitSkirt", color = hex("#5E5C5A") } },
} :: { [string]: { { kind: string, color: Color3 } } }
]==])
script("ModuleScript", RS, "ClothSolver", [==[--!strict
-- ClothSolver: the cloth mathematics, free of any instance: a grid of points hung from a pinned top row.
-- Dependencies: the Luau vector library only (so it also runs in the offline tests).
-- Public API: ClothSolver.new(rest, cols, rows, cfg) -> Cloth, ClothSolver.step(cloth, pins, dt, env), ClothSolver.hang(cloth, pins)

local ClothSolver = {}

export type Config = {
	Gravity: number, -- studs/s^2, downward
	Damping: number, -- share of velocity lost per second
	Drag: number, -- how hard the air drags the cloth along (per second)
	Iterations: number, -- constraint passes per substep
	Stretch: number, -- 0..1 how fully a link is pulled back to its length per pass
	Bend: number, -- 0..1 how strongly a point is kept from folding onto the one two rows up
	Step: number, -- fixed substep, seconds
	MaxSteps: number, -- substeps per frame at most; the rest of the time is dropped
	Teleport: number, -- studs a pin may jump in one frame before the cloth is re-hung
	MaxStretch: number, -- a link is never left longer than this many times its length
}
export type Capsule = { a: vector, b: vector, radius: number }
-- outward: optional, one unit vector per column pointing away from the body; no point may go further than `inward` studs
-- to the body's side of its own pin. This is what stops a cape wrapping round to the chest in a hard sidestep.
-- boxes: optional solid blocks (limbs with their armour). A point whose outward line runs through a block is moved out
-- of its far face, so a sheet can never end up inside a leg or on the body's side of it. Needs `outward`.
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
-- Blocks are also a last-pass check: they have the final word, the capsules shape the drape on the way there.
export type Box = { centre: vector, x: vector, y: vector, z: vector, half: vector }
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }? }
export type Cloth = {
	cols: number,
	rows: number,
	pos: { vector },
	prev: { vector },
	down: { number }, -- rest length to the point above
	across: { number }, -- rest length to the point to the right
	offset: { vector }, -- rest position relative to its column's pin
	cfg: Config,
	carry: number,
	clock: number,
}

local UP = vector.create(0, 1, 0)

local function at(cloth: Cloth, col: number, row: number): number
	return (row - 1) * cloth.cols + col
end

-- rest: positions in any one frame, row by row (row 1 is the pinned edge).
function ClothSolver.new(rest: { vector }, cols: number, rows: number, cfg: Config): Cloth
	local cloth: Cloth = {
		cols = cols, rows = rows, pos = table.clone(rest), prev = table.clone(rest),
		down = {}, across = {}, offset = {}, cfg = cfg, carry = 0, clock = 0,
	}
	for row = 1, rows do
		for col = 1, cols do
			local i = at(cloth, col, row)
			cloth.down[i] = row > 1 and vector.magnitude(rest[i] - rest[i - cols]) or 0
			-- a split (coat vent): two columns pinned at one point are never tied across, however far apart they hang
			local split = col < cols and vector.magnitude(rest[col + 1] - rest[col]) < 1e-4
			cloth.across[i] = (col < cols and not split) and vector.magnitude(rest[i + 1] - rest[i]) or 0
			cloth.offset[i] = rest[i] - rest[col]
		end
	end
	return cloth
end

-- Puts the cloth back in its rest shape under the pins, at rest (after a teleport or a respawn).
function ClothSolver.hang(cloth: Cloth, pins: { vector })
	for row = 1, cloth.rows do
		for col = 1, cloth.cols do
			local i = at(cloth, col, row)
			local p = pins[col] + cloth.offset[i]
			cloth.pos[i], cloth.prev[i] = p, p
		end
	end
end

local function link(pos: { vector }, i: number, j: number, length: number, share: number, iPinned: boolean)
	local delta = pos[j] - pos[i]
	local dist = vector.magnitude(delta)
	if dist < 1e-5 then return end
	local fix = delta * ((dist - length) / dist * share)
	if iPinned then
		pos[j] -= fix
	else
		pos[i] += fix * 0.5
		pos[j] -= fix * 0.5
	end
end

local function pushOut(p: vector, capsule: Capsule): vector
	local axis = capsule.b - capsule.a
	local len2 = vector.dot(axis, axis)
	local t = len2 > 0 and math.clamp(vector.dot(p - capsule.a, axis) / len2, 0, 1) or 0
	local nearest = capsule.a + axis * t
	local away = p - nearest
	local dist = vector.magnitude(away)
	if dist >= capsule.radius then return p end
	if dist < 1e-4 then return nearest + UP * capsule.radius end
	return nearest + away * (capsule.radius / dist)
end

-- How far along `dir` from `p` the far face of the box lies, or nil when the line misses the box or the box is wholly behind.
local function exitDistance(p: vector, dir: vector, box: Box): number?
	local rel = p - box.centre
	local near, far = -math.huge, math.huge
	local half = box.half
	for axis = 1, 3 do
		local unit = (axis == 1 and box.x) or (axis == 2 and box.y) or box.z
		local extent = (axis == 1 and half.x) or (axis == 2 and half.y) or half.z
		local offset, slope = vector.dot(rel, unit), vector.dot(dir, unit)
		if math.abs(slope) < 1e-5 then
			if math.abs(offset) > extent then return nil end
		else
			local t1, t2 = (-extent - offset) / slope, (extent - offset) / slope
			if t1 > t2 then t1, t2 = t2, t1 end
			near, far = math.max(near, t1), math.min(far, t2)
			if near > far then return nil end
		end
	end
	if far <= 0 or far == math.huge then return nil end
	return far
end

local function substep(cloth: Cloth, pins: { vector }, h: number, env: Env)
	local cfg, cols, rows, pos, prev = cloth.cfg, cloth.cols, cloth.rows, cloth.pos, cloth.prev
	local keep = math.max(0, 1 - cfg.Damping * h)
	local fall = vector.create(0, -cfg.Gravity * h * h, 0)
	cloth.clock += h
	local outward, slack = env.outward, env.inward or 0
	local boxes = env.boxes
	for col = 1, cols do
		pos[col], prev[col] = pins[col], pins[col]
	end
	for i = cols + 1, cols * rows do
		local p = pos[i]
		local velocity = (p - prev[i]) * keep
		-- the air: cloth is dragged toward the wind's own speed, a little unevenly so it ripples
		local ripple = 1 + env.flutter * math.sin(cloth.clock * 7.3 + i * 1.7)
		local air = (env.wind * ripple - velocity / h) * math.min(1, cfg.Drag * h)
		prev[i] = p
		pos[i] = p + velocity + fall + air * h
	end
	local late = env.late
	for pass = 1, cfg.Iterations do
		local last = pass == cfg.Iterations
		for row = 2, rows do
			for col = 1, cols do
				local i = at(cloth, col, row)
				link(pos, i - cols, i, cloth.down[i], cfg.Stretch, row == 2)
				if col < cols and cloth.across[i] > 0 then link(pos, i, i + 1, cloth.across[i], cfg.Stretch, false) end -- 0 = a split (coat vents)
				if row > 2 and cfg.Bend > 0 then
					-- keep some distance to the point two rows up, so the cloth does not fold flat on itself
					local top = i - 2 * cols
					local delta = pos[i] - pos[top]
					local dist = vector.magnitude(delta)
					local least = (cloth.down[i] + cloth.down[i - cols]) * 0.8
					if dist > 1e-5 and dist < least then
						pos[i] += delta * ((least - dist) / dist * cfg.Bend)
					end
				end
			end
		end
		for i = cols + 1, cols * rows do
			local p = pos[i]
			for _, capsule in ipairs(env.capsules) do
				p = pushOut(p, capsule)
			end
			if outward then
				local col = (i - 1) % cols + 1
				local depth = vector.dot(p - pos[col], outward[col]) + slack
				if depth < 0 then p -= outward[col] * depth end
				if last and late then
					for _, capsule in ipairs(late) do
						p = pushOut(p, capsule)
					end
				end
				if last and boxes then
					for _, box in ipairs(boxes) do
						local out = exitDistance(p, outward[col], box)
						if out then p += outward[col] * out end
					end
				end
			end
			pos[i] = p
		end
	end
end

-- Advances the cloth by dt. pins: where the top row is now (one per column). Returns the substeps taken.
function ClothSolver.step(cloth: Cloth, pins: { vector }, dt: number, env: Env): number
	local cfg = cloth.cfg
	local jump = vector.magnitude(pins[1] - cloth.pos[1])
	if jump > cfg.Teleport then
		ClothSolver.hang(cloth, pins)
		cloth.carry = 0
		return 0
	end
	cloth.carry = math.min(cloth.carry + dt, cfg.Step * cfg.MaxSteps)
	local steps = 0
	local from = table.clone(cloth.pos)
	local total = math.floor(cloth.carry / cfg.Step)
	for n = 1, total do
		-- pins glide from where they were to where they are, so a fast swing does not snap the top row
		local share = n / total
		local moving: { vector } = table.create(cloth.cols)
		for col = 1, cloth.cols do
			moving[col] = from[col] + (pins[col] - from[col]) * share
		end
		substep(cloth, moving, cfg.Step, env)
		cloth.carry -= cfg.Step
		steps += 1
	end
	-- last word, top down: no link may end a frame longer than it is, however hard the body moved
	local pos, cols = cloth.pos, cloth.cols
	for i = cols + 1, cols * cloth.rows do
		local delta = pos[i] - pos[i - cols]
		local dist, most = vector.magnitude(delta), cloth.down[i] * cfg.MaxStretch
		if dist > most then pos[i] = pos[i - cols] + delta * (most / dist) end
	end
	return steps
end

return ClothSolver
]==])
script("ModuleScript", RS, "ClothWear", [==[--!strict
-- ClothWear: puts a flowing cloth (cape, coat skirt, armour tabard) on a character. It only attaches; ClothSim moves it.
-- Dependencies: ClothData, ClothSetDrapes (each armour set's cloth), EquipmentData (slots and item looks). Called by ArmorVisuals.apply (server and previews).
-- Public API: ClothWear.available(kind), ClothWear.kindsFor(def) -> { kind }, ClothWear.drapesFor(def) -> { {kind, color} }, ClothWear.attach(parent, char, kind, color, shadows), ClothWear.dress(parent, char, equipment, shadows),
-- ClothWear.attachTo(parent, anchor, kind, place) for cloth on anything else (saddle drapes, pennants), ClothWear.size(kind)

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Shapes = require(script.Parent:WaitForChild("ClothShapeData")) :: { [string]: { PinMid: Vector3, Across: Vector3, Columns: number, Rows: number, Width: number, Length: number } }
local EQ = require(script.Parent:WaitForChild("EquipmentData")) :: any
local SetDrapes = require(script.Parent:WaitForChild("ClothSetDrapes")) :: { [string]: { { kind: string, color: Color3 } } }

local ClothWear = {}

-- drapes: armour cloth that really flows, e.g. { { kind = "Tabard", color = Color3 }, { kind = "Cape", color = Color3 } }
type Drape = { kind: string, color: Color3? }
type Look = { kind: string?, set: string?, color: Color3?, clothColor: Color3?, coat: boolean?, cape: boolean?, drapes: { Drape }? }
type ItemDef = { slot: string?, look: Look? }

local function template(kind: string): MeshPart?
	local spec = Data.Kinds[kind]
	local folder = ReplicatedStorage:FindFirstChild(Data.Folder)
	local mesh = spec and folder and folder:FindFirstChild(spec.Mesh)
	return (mesh and mesh:IsA("MeshPart")) and mesh or nil
end

function ClothWear.available(kind: string): boolean
	return template(kind) ~= nil
end

-- Which cloths an item brings: cloaks and caped pieces a cape, coats a skirt.
function ClothWear.kindsFor(def: ItemDef?): { string }
	local look = def and def.look
	local kinds = {}
	if look then
		if look.kind == "cloak" or look.cape then table.insert(kinds, "Cape") end
		if look.coat then table.insert(kinds, "CoatSkirt") end
	end
	return kinds
end

-- Every cloth an item brings with its colour: its cape or coat skirt, then its armour drapes (tabards, capes):
-- the item's own look.drapes, else, on a chest piece, its armour set's cloth (forged chests come from smithing with only look.set).
function ClothWear.drapesFor(def: ItemDef?): { Drape }
	local look = def and def.look
	local list: { Drape } = {}
	if not look then return list end
	for _, kind in ipairs(ClothWear.kindsFor(def)) do
		table.insert(list, { kind = kind, color = look.clothColor or look.color })
	end
	local drapes = look.drapes or (def and def.slot == "Chest" and look.set and SetDrapes[look.set]) or {}
	for _, drape in ipairs(drapes) do
		if Data.Kinds[drape.kind] then table.insert(list, drape) end
	end
	return list
end

-- The frame of the mesh's pinned edge in the part's own space: origin at its middle, X along it, Y up from the cloth.
local function pinFrame(cloth: MeshPart, shape: { Columns: number }): CFrame?
	local first, last, below = cloth:FindFirstChild("C1_1", true), cloth:FindFirstChild("C" .. shape.Columns .. "_1", true), cloth:FindFirstChild("C1_2", true)
	if not (first and last and below and first:IsA("Bone") and last:IsA("Bone") and below:IsA("Bone")) then return nil end
	local function inPart(bone: Bone): Vector3
		local point = cloth.CFrame:PointToObjectSpace(bone.WorldPosition)
		return point
	end
	local a, b = inPart(first), inPart(last)
	local across = (b - a).Unit
	local up = a - inPart(below)
	up = (up - across * up:Dot(across)).Unit
	return CFrame.fromMatrix((a + b) / 2, across, up)
end

-- Clones the cloth and welds it to `anchor` with its pinned edge at `edge` (anchor space: X along the edge, Y up from the cloth).
local function place(parent: Instance, anchor: BasePart, kind: string, edge: CFrame, scale: number, color: Color3?, shadows: boolean): MeshPart?
	local source, shape = template(kind), Shapes[kind]
	if not (source and shape) then return nil end
	local holder = Instance.new("Model")
	holder.Name = "Cloth" .. kind
	local cloth = source:Clone()
	cloth.Anchored, cloth.CanCollide, cloth.CanTouch, cloth.CanQuery, cloth.Massless = false, false, false, false, true
	cloth.CastShadow = shadows
	cloth.DoubleSided = true
	local surface = cloth:FindFirstChildOfClass("SurfaceAppearance")
	if color and surface then
		surface.Color = color
	elseif color then
		cloth.Color = color
	end
	cloth:SetAttribute(Data.KindAttribute, kind)
	cloth.Parent = holder
	holder.PrimaryPart = cloth
	holder:ScaleTo(scale) -- ScaleTo moves the bones with the mesh
	local seat = pinFrame(cloth, shape)
	if not seat then
		holder:Destroy()
		return nil
	end
	-- lay the mesh's pinned edge on its place, whatever axes the importer gave the mesh
	cloth.CFrame = anchor.CFrame * edge * seat:Inverse() -- not PivotTo: an imported mesh has its own pivot offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = anchor, cloth
	weld.Parent = cloth
	holder.Parent = parent
	return cloth
end

-- Puts a cape or coat skirt on a character, scaled to the wearer. Returns nil when the mesh or the body part is missing.
function ClothWear.attach(parent: Instance, char: Model, kind: string, color: Color3?, shadows: boolean): MeshPart?
	local spec, shape = Data.Kinds[kind], Shapes[kind]
	local anchor = spec and char:FindFirstChild(spec.Anchor)
	local torso = char:FindFirstChild("UpperTorso")
	if not (shape and anchor and anchor:IsA("BasePart") and torso and torso:IsA("BasePart")) then return nil end
	local scale = torso.Size.Y / Data.HumanTorsoHeight
	local cloth = place(parent, anchor, kind, CFrame.fromMatrix(shape.PinMid * scale, shape.Across, Vector3.yAxis), scale, color, shadows)
	if cloth then CollectionService:AddTag(cloth, Data.Tag) end
	return cloth
end

export type Place = {
	edge: CFrame, -- the pinned edge in the anchor part's space: position = its middle, X along it, Y up (the cloth hangs toward -Y)
	outward: Vector3?, -- anchor space: the side the cloth must stay on (for a saddle drape, away from the horse's flank)
	scale: number?, -- 1 = the size ClothWear.size(kind) reports
	color: Color3?,
	shadows: boolean?,
	colliders: { BasePart }?, -- parts that push the cloth away (a horse's barrel, its upper legs); at most ClothData.MaxColliders
}

-- Width and length in studs of a cloth kind at scale 1, so a caller can fit it to its saddle.
function ClothWear.size(kind: string): (number, number)
	local shape = Shapes[kind]
	if not shape then return 0, 0 end
	return shape.Width, shape.Length
end

-- Hangs a cloth on any part (a saddle, a banner pole). Returns nil when the mesh is not in the place.
function ClothWear.attachTo(parent: Instance, anchor: BasePart, kind: string, at: Place): MeshPart?
	if not Data.Kinds[kind] then return nil end
	local cloth = place(parent, anchor, kind, at.edge, at.scale or 1, at.color, at.shadows ~= false)
	if not cloth then return nil end
	local link = Instance.new("ObjectValue")
	link.Name, link.Value, link.Parent = Data.AnchorName, anchor, cloth
	if at.outward and at.outward.Magnitude > 1e-3 then
		cloth:SetAttribute(Data.OutwardAttribute, at.outward.Unit)
	end
	for index, part in ipairs(at.colliders or {}) do
		if index > Data.MaxColliders then break end
		local value = Instance.new("ObjectValue")
		value.Name, value.Value, value.Parent = Data.ColliderName, part, cloth
	end
	CollectionService:AddTag(cloth, Data.Tag)
	return cloth
end

-- Adds every cloth the worn equipment calls for.
function ClothWear.dress(parent: Instance, char: Model, equipment: any, shadows: boolean)
	local worn: { [string]: boolean } = {}
	for _, slot in ipairs(EQ.Slots) do
		local def = EQ.itemAt(equipment, slot.id) :: ItemDef?
		for _, drape in ipairs(ClothWear.drapesFor(def)) do
			if not worn[drape.kind] then -- one of each kind at most (one cape, one skirt, one tabard front and back)
				worn[drape.kind] = ClothWear.attach(parent, char, drape.kind, drape.color, shadows) ~= nil
			end
		end
	end
end

return ClothWear
]==])
script("ModuleScript", RS, "ClothSim", [==[--!strict
-- ClothSim: moves every worn cloth near the camera (client). One loop for all of them; far cloth is slowed, then left hanging.
-- Dependencies: ClothData, ClothSolver, WindField (the one source of wind). Started by the ClothClient bootstrap.
-- Public API: ClothSim.start(), ClothSim.stop(), ClothSim.count() -> tracked, simulated

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Data = require(script.Parent:WaitForChild("ClothData"))
local Solver = require(script.Parent:WaitForChild("ClothSolver"))

local ClothSim = {}

type Entry = {
	part: MeshPart,
	kind: string,
	char: Model?,
	cloth: Solver.Cloth,
	bones: { Bone },
	restLocal: { CFrame }, -- each bone's rest CFrame in the part's space
	offset: { CFrame }, -- from the frame the solver gives a point to the bone's own frame
	pins: { vector },
	outward: { vector },
	anchor: BasePart?, -- hung cloths only (ClothWear.attachTo): the part they hang from,
	side: Vector3?, -- their outer side in that part's space,
	colliders: { BasePart }, -- and the parts that push them away
	armor: { [string]: number }, -- studs of worn armour on each limb, measured when cloths are re-ranked
	under: Entry?, -- the cloth worn under this one on the same body (a coat skirt under a cape)
	distance: number,
	wait: number, -- seconds since this cloth was last stepped
	hanging: boolean, -- left in its rest shape (out of range or over the cap)
}

local entries: { [MeshPart]: Entry } = {}
local order: { Entry } = {}
local connections: { RBXScriptConnection } = {}
local sortClock = 0
local simulated = 0
local windField: any = nil

-- The frame of a cloth point: Y up along the cloth toward the pin, X across it.
local function frameAt(pos: { vector }, cols: number, rows: number, col: number, row: number): CFrame
	local i = (row - 1) * cols + col
	local p = pos[i]
	local up = (row > 1) and (pos[i - cols] - p) or (p - pos[i + cols])
	local right = pos[(row - 1) * cols + math.min(cols, col + 1)] - pos[(row - 1) * cols + math.max(1, col - 1)]
	if vector.magnitude(up) < 1e-4 or vector.magnitude(right) < 1e-4 then return CFrame.new(p :: any) end
	return CFrame.fromMatrix(p :: any, right :: any, up :: any)
end

local function characterOf(part: Instance): Model?
	local node = part.Parent
	while node and node ~= workspace do
		if node:IsA("Model") and node:FindFirstChildOfClass("Humanoid") then return node end
		node = node.Parent
	end
	return nil
end

local function bind(part: Instance)
	if not part:IsA("MeshPart") or entries[part] or not part:IsDescendantOf(workspace) then return end
	local kind = part:GetAttribute(Data.KindAttribute)
	if type(kind) ~= "string" or not Data.Kinds[kind] then return end
	local grid: { [number]: { [number]: Bone } } = {}
	local cols: number, rows: number = 0, 0
	for _, child in ipairs(part:GetDescendants()) do -- the importer may nest bones under a root bone
		if child:IsA("Bone") then
			local c, r = string.match(child.Name, Data.BonePattern)
			local col: number, row: number = tonumber(c) or 0, tonumber(r) or 0
			if col > 0 and row > 0 then
				grid[row] = grid[row] or {}
				grid[row][col] = child
				cols, rows = math.max(cols, col), math.max(rows, row)
			end
		end
	end
	if cols < 2 or rows < 2 then return end
	local bones: { Bone }, restLocal: { CFrame }, rest: { vector } = {}, {}, {}
	for row = 1, rows do
		for col = 1, cols do
			local bone = grid[row] and grid[row][col]
			if not bone then return end -- an incomplete grid cannot be simulated; it stays as imported
			local i = (row - 1) * cols + col
			bones[i], restLocal[i] = bone, part.CFrame:ToObjectSpace(bone.WorldCFrame)
			rest[i] = bone.WorldCFrame.Position :: any
		end
	end
	local cloth = Solver.new(rest, cols, rows, Data.Solver)
	local offset = {}
	for row = 1, rows do
		for col = 1, cols do
			local i = (row - 1) * cols + col
			offset[i] = frameAt(rest, cols, rows, col, row):ToObjectSpace(part.CFrame * restLocal[i])
		end
	end
	local anchorValue = part:FindFirstChild(Data.AnchorName)
	local anchor = anchorValue and anchorValue:IsA("ObjectValue") and anchorValue.Value
	local side = part:GetAttribute(Data.OutwardAttribute)
	local colliders: { BasePart } = {}
	for _, child in ipairs(part:GetChildren()) do
		local target = (child.Name == Data.ColliderName and child:IsA("ObjectValue")) and child.Value or nil
		if target and target:IsA("BasePart") then table.insert(colliders, target) end
	end
	local entry: Entry = {
		part = part, kind = kind, char = characterOf(part), cloth = cloth,
		anchor = (anchor and anchor:IsA("BasePart")) and anchor or nil, side = (typeof(side) == "Vector3") and side or nil, colliders = colliders, bones = bones, restLocal = restLocal,
		offset = offset, pins = table.create(cols), outward = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {},
	}
	entries[part] = entry
	table.insert(order, entry)
end

local function unbind(part: Instance)
	local entry = entries[part :: MeshPart]
	if not entry then return end
	entries[part :: MeshPart] = nil
	local at = table.find(order, entry)
	if at then table.remove(order, at) end
end

local function capsule(part: Instance?, lower: Instance?, side: number, list: { Solver.Capsule }, armor: { [string]: number })
	if not (part and part:IsA("BasePart")) then return end
	local bottom = (lower and lower:IsA("BasePart")) and lower or part
	local radius = math.min(part.Size.X, part.Size.Z) * 0.5 * Data.BodyMargin + math.max(armor[part.Name] or 0, armor[bottom.Name] or 0)
	local x = side * math.max(0, part.Size.X * 0.5 - math.min(part.Size.X, part.Size.Z) * 0.5)
	local a = part.CFrame * Vector3.new(x, part.Size.Y * 0.5 - radius * 0.6, 0)
	local b = bottom.CFrame * Vector3.new(side == 0 and 0 or x * (bottom.Size.X / part.Size.X), -bottom.Size.Y * 0.5, 0)
	table.insert(list, { a = a :: any, b = b :: any, radius = radius })
end

-- A capsule along a part's longest side: good enough for a horse's barrel or a leg.
local function capsuleAlong(part: BasePart, list: { Solver.Capsule })
	local size = part.Size
	local axis: Vector3, length: number, radius: number = Vector3.zAxis, size.Z, math.min(size.X, size.Y)
	if size.X >= size.Y and size.X >= size.Z then
		axis, length, radius = Vector3.xAxis, size.X, math.min(size.Y, size.Z)
	elseif size.Y >= size.X and size.Y >= size.Z then
		axis, length, radius = Vector3.yAxis, size.Y, math.min(size.X, size.Z)
	end
	radius *= 0.5 * Data.BodyMargin
	local half = math.max(0, length * 0.5 - radius * 0.6)
	table.insert(list, { a = (part.CFrame * (axis * half)) :: any, b = (part.CFrame * (axis * -half)) :: any, radius = radius })
end

local function bodyOf(entry: Entry): { Solver.Capsule }
	local list: { Solver.Capsule } = {}
	local char, spec = entry.char, Data.Kinds[entry.kind]
	for _, part in ipairs(entry.colliders) do -- a hung cloth names its own colliders
		if part.Parent then capsuleAlong(part, list) end
	end
	if not char or spec.Anchor == "" then return list end
	if spec.Torso then -- a torso is a slab: two capsules side by side
		local upper, lower = char:FindFirstChild("UpperTorso"), char:FindFirstChild("LowerTorso")
		capsule(upper, lower, -1, list, entry.armor)
		capsule(upper, lower, 1, list, entry.armor)
	end
	if spec.Legs then
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperLeg"), char:FindFirstChild(side .. "LowerLeg"), 0, list, entry.armor)
		end
	end
	local raceParts = char:FindFirstChild(Data.RacePartsModel)
	if raceParts then -- a tail comes out of the back of the waist: cloth drapes over it
		for _, part in ipairs(raceParts:GetChildren()) do
			-- a tail is several meshes of one shape (one per colour): one capsule is enough
			if part:IsA("BasePart") and part:GetAttribute(Data.RaceSlotAttribute) == Data.TailSlot then
				capsuleAlong(part, list)
				break
			end
		end
	end
	if spec.Arms then -- so a cape blown sideways drapes over the arm, not through it
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), 0, list, entry.armor)
		end
	end
	return list
end

-- The points of the cloth worn underneath that face this cloth's side, as small balls to stay outside of.
local function underOf(entry: Entry, outward: { vector }?): { Solver.Capsule }?
	local under = entry.under
	if not (under and outward and not under.hanging and under.part.Parent) then return nil end
	local inner, facing = under.cloth, under.outward
	local list: { Solver.Capsule } = {}
	for i = inner.cols + 1, inner.cols * inner.rows do
		local normal = facing[(i - 1) % inner.cols + 1]
		if normal and (normal :: any):Dot(outward[1]) > 0.3 then
			local at = inner.pos[i]
			table.insert(list, { a = at, b = at, radius = Data.OverRadius })
		end
	end
	return list
end

-- How far worn armour stands off each limb, in studs: so cloth rides over a greave or a backplate, not through it.
local function measureArmor(entry: Entry)
	table.clear(entry.armor)
	local char = entry.char
	local worn = char and char:FindFirstChild(Data.ArmorModel)
	if not (char and worn) then return end
	for _, piece in ipairs(worn:GetDescendants()) do
		local limbName = piece:IsA("BasePart") and piece:GetAttribute(Data.ArmorPartAttribute)
		local limb = (typeof(limbName) == "string") and char:FindFirstChild(limbName) or nil
		if piece:IsA("BasePart") and limb and limb:IsA("BasePart") then
			local rel = limb.CFrame:ToObjectSpace(piece.CFrame)
			local half = piece.Size * 0.5
			local right, up, look = rel.RightVector, rel.UpVector, rel.LookVector
			-- the piece's reach along the limb's X and Z (its thickness, not its length)
			local reachX = math.abs(rel.X) + math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z - limb.Size.X * 0.5
			local reachZ = math.abs(rel.Z) + math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z - limb.Size.Z * 0.5
			local reach = math.clamp(math.max(reachX, reachZ), 0, Data.MaxArmorMargin)
			if reach > (entry.armor[limb.Name] or 0) then entry.armor[limb.Name] = reach end
		end
	end
end

-- The solid blocks of this cloth's body: each named limb as a box, grown by its armour.
local function blocksOf(entry: Entry): { Solver.Box }?
	local names, char = Data.Kinds[entry.kind].Blocks, entry.char
	if not (names and char) then return nil end
	local list: { Solver.Box } = {}
	for _, name in ipairs(names) do
		local limb = char:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local frame, grow = limb.CFrame, Data.BlockMargin + (entry.armor[name] or 0)
			table.insert(list, {
				centre = frame.Position :: any, x = frame.RightVector :: any, y = frame.UpVector :: any, z = frame.LookVector :: any,
				half = (limb.Size * 0.5 + Vector3.new(grow, 0, grow)) :: any,
			})
		end
	end
	return list
end

-- One unit vector per column pointing away from the body, or nil when the anchor part is not there (streamed out).
local function outwardOf(entry: Entry): { vector }?
	local spec = Data.Kinds[entry.kind]
	if spec.Outward == "None" then return nil end
	local anchor: Instance? = entry.anchor or (entry.char and entry.char:FindFirstChild(spec.Anchor))
	if not (anchor and anchor:IsA("BasePart") and anchor.Parent) then return nil end
	local frame = anchor.CFrame
	local list = entry.outward
	local back = -frame.LookVector
	if spec.Outward == "Side" then
		if not entry.side then return nil end
		back = frame:VectorToWorldSpace(entry.side)
	elseif spec.Outward == "Front" then
		back = frame.LookVector
	end
	for col = 1, entry.cloth.cols do
		local normal = back
		if spec.Outward == "Ring" then
			local at = frame:PointToObjectSpace(entry.pins[col] :: any)
			local flat = Vector3.new(at.X, 0, at.Z)
			if flat.Magnitude > 1e-3 then normal = frame:VectorToWorldSpace(flat.Unit) end
		end
		list[col] = normal :: any
	end
	return list
end

local function hang(entry: Entry)
	if entry.hanging then return end
	entry.hanging = true
	local partCFrame = entry.part.CFrame
	for i, bone in ipairs(entry.bones) do
		bone.WorldCFrame = partCFrame * entry.restLocal[i]
	end
end

local function advance(entry: Entry, dt: number)
	local part, cloth = entry.part, entry.cloth
	local cols, rows = cloth.cols, cloth.rows
	local partCFrame = part.CFrame
	for col = 1, cols do
		entry.pins[col] = (partCFrame * entry.restLocal[col]).Position :: any
	end
	if entry.hanging then
		Solver.hang(cloth, entry.pins)
		entry.hanging = false
	end
	local here = partCFrame.Position
	local wind = windField and (windField.vector(here.X, here.Z) * Data.WindScale) or Vector3.zero
	local outward = outwardOf(entry)
	Solver.step(cloth, entry.pins, dt, {
		wind = wind :: any, capsules = bodyOf(entry), flutter = Data.Flutter,
		outward = outward, inward = Data.InwardSlack,
		boxes = blocksOf(entry), late = underOf(entry, outward),
	})
	for row = 2, rows do
		for col = 1, cols do
			local i = (row - 1) * cols + col
			entry.bones[i].WorldCFrame = frameAt(cloth.pos, cols, rows, col, row) * entry.offset[i]
		end
	end
end

local function quality(): number
	local player = Players.LocalPlayer
	local value = player and player:GetAttribute(Data.QualityAttribute)
	return (type(value) == "number") and math.clamp(math.floor(value), 0, 3) or Data.DefaultQuality
end

local function frame(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	sortClock += dt
	if sortClock >= Data.SortEvery then
		sortClock = 0
		for _, entry in ipairs(order) do
			entry.distance = (entry.part.Position - eye).Magnitude
		end
		table.sort(order, function(a: Entry, b: Entry) return a.distance < b.distance end)
		for _, entry in ipairs(order) do
			if entry.distance <= Data.SlowRange then measureArmor(entry) end
			local inner = Data.Kinds[entry.kind].Over
			entry.under = nil
			if inner and entry.char then
				for _, other in ipairs(order) do
					if other.kind == inner and other.char == entry.char then entry.under = other break end
				end
			end
		end
		-- a cloth is tagged before its character reaches the workspace (or streams in), so look again for unbound ones
		for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
			bind(part)
		end
	end
	local budget = Data.MaxSimulated[quality()] or 0
	simulated = 0
	for rank, entry in ipairs(order) do
		if rank > budget or entry.distance > Data.SlowRange or not entry.part:IsDescendantOf(workspace) then
			hang(entry)
		else
			entry.wait += dt
			if entry.distance <= Data.FullRange or entry.wait >= Data.SlowRate then
				advance(entry, entry.wait)
				entry.wait = 0
			end
			simulated += 1
		end
	end
end

function ClothSim.count(): (number, number)
	return #order, simulated
end

function ClothSim.start()
	if #connections > 0 then return end
	local module = ReplicatedStorage:FindFirstChild("WindField")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		windField = ok and result or nil
	end
	table.insert(connections, CollectionService:GetInstanceAddedSignal(Data.Tag):Connect(bind))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(Data.Tag):Connect(unbind))
	for _, part in ipairs(CollectionService:GetTagged(Data.Tag)) do
		bind(part)
	end
	-- after animation and physics, before the frame is drawn, so the cloth hangs from this frame's pose
	table.insert(connections, RunService.PreRender:Connect(frame))
end

function ClothSim.stop()
	for _, connection in ipairs(connections) do
		connection:Disconnect()
	end
	table.clear(connections)
	for _, entry in ipairs(order) do
		hang(entry)
	end
	table.clear(entries)
	table.clear(order)
end

return ClothSim
]==])
script("LocalScript", game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts"), "ClothClient", [==[-- ClothClient: starts the cloth simulation on this player's machine. Logic lives in ReplicatedStorage.ClothSim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
require(ReplicatedStorage:WaitForChild("ClothSim")).start()
]==])

-- 3. Coats, in front of the belts.
patch(RS:FindFirstChild("EquipmentData"), "EquipmentData coats", "\t-- Belts\n", [==[	-- [ClothWear] coats: a cloth body with a flowing skirt (look.coat). Stats are first proposals.
	RoadTrenchcoat = {
		name = "Road Trenchcoat", kind = "armor", slot = "Chest", rarity = "uncommon", stack = 1, weight = 4,
		caption = "Chestpiece · coat",
		desc = "Waxed against rain and dust, long enough to sleep in.",
		stats = { Armor = 4, Speed = 0.1 },
		look = { style = "leather", color = hex("#8a7052"), trim = hex("#4a3a2c"), coat = true, sheet = "LeatherJack" },
	},
	InquisitorGreatcoat = {
		name = "Inquisitor's Greatcoat", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 5,
		caption = "Chestpiece · coat",
		desc = "Black to the shin. It is meant to be seen arriving.",
		stats = { Armor = 5, Ward = 4 },
		look = { style = "leather", color = hex("#ffffff"), clothColor = hex("#3a3438"), trim = hex("#96282a"), coat = true, sheet = "InquisitorCassock" },
	},
	CaptainsGreatcoat = {
		name = "Captain's Greatcoat", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 5,
		caption = "Chestpiece · coat",
		desc = "StormWall navy, heavy with salt. It snaps in any wind worth the name.",
		stats = { Armor = 4, Resolve = 3 },
		look = { style = "leather", color = hex("#ffffff"), clothColor = hex("#3a4a6e"), trim = hex("#ceaa5c"), coat = true, sheet = "CaptainsCoat" },
	},
	SunlessDuster = {
		name = "Sunless Duster", kind = "armor", slot = "Chest", rarity = "rare", stack = 1, weight = 3,
		caption = "Chestpiece · coat",
		desc = "Ash grey, and it never comes clean.",
		stats = { Ward = 5, Speed = 0.2 },
		look = { style = "leather", color = hex("#9a9690"), trim = hex("#56524e"), coat = true, sheet = "Shroud" },
	},
]==] .. "\n\t-- Belts\n", "RoadTrenchcoat = {")

-- 4. ArmorVisuals: the rigid cloak gives way to the flowing cape, and coats get their skirt.
local AV = RS:FindFirstChild("ArmorVisuals")
patch(AV, "ArmorVisuals require",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n",
	"local EQ = require(script.Parent:WaitForChild(\"EquipmentData\"))\n"
	.. "-- [ClothWear] flowing capes and coat skirts\n"
	.. "local CLOTHWEAR_MODULE = script.Parent:FindFirstChild(\"ClothWear\")\n"
	.. "local CLOTHWEAR = CLOTHWEAR_MODULE and require(CLOTHWEAR_MODULE)\n",
	"local CLOTHWEAR = ")
patch(AV, "ArmorVisuals cloak",
	"\tif look.kind == \"cloak\" then\n",
	"\tif look.kind == \"cloak\" and CLOTHWEAR and CLOTHWEAR.available(\"Cape\") then\n"
	.. "\t\treturn -- [ClothWear] the flowing cape is added by CLOTHWEAR.dress\n"
	.. "\telseif look.kind == \"cloak\" then\n",
	"CLOTHWEAR.available(\"Cape\")")
patch(AV, "ArmorVisuals dress",
	"\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"\tif CLOTHWEAR then CLOTHWEAR.dress(model, char, equipment, ctx.shadows) end -- [ClothWear]\n"
	.. "\tlocal headCovered = ArmorVisuals.hairHidden(equipment, look) == true -- [ClothWear] horns, ears and antlers go under a hood or helm\n"
	.. "\tchar:SetAttribute(\"ElysiumHeadCovered\", headCovered) -- RaceBodies.decorate reads this when it rebuilds the parts\n"
	.. "\tlocal raceParts = char:FindFirstChild(\"ElysiumRaceParts\")\n"
	.. "\tfor _, racePart in ipairs(raceParts and raceParts:GetChildren() or {}) do\n"
	.. "\t\tif racePart:IsA(\"BasePart\") and racePart:GetAttribute(\"HideUnderHelm\") then racePart.Transparency = headCovered and 1 or 0 end\n"
	.. "\tend\n"
	.. "\tmodel.Parent = char\n\tArmorVisuals.setHairHidden",
	"CLOTHWEAR.dress(")

local report = SS:FindFirstChild("ClothInstallReport") or Instance.new("StringValue")
report.Name = "ClothInstallReport"
report.Value = table.concat(lines, "\n")
report.Parent = SS
print(report.Value)
