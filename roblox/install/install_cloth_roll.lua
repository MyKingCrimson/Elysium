-- Elysium: ClothRoll installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[ClothRollInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothData', hunks = { { [=[
		CoatSkirt = { Mesh = "CoatSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
]=], [=[
		CoatSkirt = { Mesh = "CoatSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
]=] }, { [=[
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
]=], [=[
		SplitSkirtKnee = { Mesh = "SplitSkirtKnee", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
]=] }, { [=[
		SplitSkirt = { Mesh = "SplitSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
]=], [=[
		SplitSkirt = { Mesh = "SplitSkirt", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
]=] }, { [=[
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
]=], [=[
		SplitSkirtLong = { Mesh = "SplitSkirtLong", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Ring",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
]=] }, { [=[
		Tabard = { Mesh = "Tabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
		BackTabard = { Mesh = "BackTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back",
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } },
]=], [=[
		Tabard = { Mesh = "Tabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Front", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
		BackTabard = { Mesh = "BackTabard", Anchor = "LowerTorso", Torso = false, Legs = true, Arms = false, Outward = "Back", Thin = true,
			Blocks = { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg", "LeftFoot", "RightFoot" } },
]=] }, { [=[
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None" },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Over: string? } },
]=], [=[
		Pennant = { Mesh = "Pennant", Anchor = "", Torso = false, Legs = false, Arms = false, Outward = "None", Thin = true },
	} :: { [string]: { Mesh: string, Anchor: string, Torso: boolean, Legs: boolean, Arms: boolean, Outward: string, Blocks: { string }?, Over: string?, Thin: boolean? } },
]=] }, { [=[
		Gravity = 70,
		Damping = 1.4,
		Drag = 1.7,
]=], [=[
		-- Thick wool and leather (user, Dec 22: the cloaks were too flowy). Lift in a run is Drag x speed / Gravity: about 9 degrees.
		Gravity = 125,
		Damping = 7, -- against the body it hangs from, so it settles at once and is not held back by the air
		Drag = 0.9,
]=] }, { [=[
		Bend = 0.4,
]=], [=[
		Bend = 0.85, -- stiff: it hangs in broad folds and does not crumple
		Fold = 0.93, -- share of its flat length two links in a row keep at least
]=] }, { [=[
	},
]=], [=[
	},
	-- Thinner stuff (Kinds[..].Thin): banners and the narrow panels on armour. Only what differs.
	Thin = { Gravity = 95, Damping = 4, Drag = 1.2 } :: { [string]: number },
	-- How much of the body's own movement the cloth shares: nothing below the first number, CarryMost from the second.
	CarrySpin = { 4, 11 }, -- radians a second (a turn on the spot is about 3, a roll 12)
	CarrySpeed = { 34, 70 }, -- studs a second (a gallop is 33, a dash 70 to 126)
	CarryMost = 0.95,
	CarryCalm = 12, -- share of its own swing it loses a second meanwhile
	CarryFade = 0.12, -- seconds the last of it takes to go when the body is still again
	CarryDown = 0.4, -- and while it does, the cloth falls along the body (this share of gravity, all of it when upright)...
	CarryCling = 1.2, -- ...and against it
]=] }, { [=[
	Flutter = 0.35, -- unevenness of the air across the cloth (ripples)
]=], [=[
	Flutter = 0.12, -- unevenness of the air across the cloth (ripples)
]=] }, { [=[
	BlockMargin = 0.07, -- studs a block is larger than its limb all round
]=], [=[
	BlockMargin = 0.15, -- studs a block is larger than its limb all round
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothSolver', hunks = { { [=[
	Damping: number, -- share of velocity lost per second
]=], [=[
	Damping: number, -- share of its velocity against its own pin lost per second (its swing, not the body's walk)
]=] }, { [=[
	Step: number, -- fixed substep, seconds
]=], [=[
	Fold: number?, -- 0..1 the length two links in a row keep at least, against folding (Bend)
	Step: number, -- about how long a substep is, seconds; every frame gets at least one
]=] }, { [=[
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
]=], [=[
-- late: capsules checked on the last pass only (many small ones, such as the points of a cloth worn underneath).
-- fall: optional, one vector per column: which way it falls and how hard (1 = Gravity), instead of straight down.
]=] }, { [=[
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }? }
]=], [=[
export type Env = { wind: vector, capsules: { Capsule }, flutter: number, outward: { vector }?, inward: number?, boxes: { Box }?, late: { Capsule }?, fall: { vector }? }
]=] }, { [=[
	carry: number,
]=], [=[
	last: number, -- how long the last substep was, seconds
]=] }, { [=[
		down = {}, across = {}, offset = {}, cfg = cfg, carry = 0, clock = 0,
]=], [=[
		down = {}, across = {}, offset = {}, cfg = cfg, last = cfg.Step, clock = 0,
]=] }, { [=[
	local rel = p - box.centre
]=], [=[
	local rel = p - box.centre
	local beside = rel - dir * vector.dot(rel, dir)
	if vector.dot(beside, beside) > vector.dot(box.half, box.half) then return nil end -- the line passes well clear of it
]=] }, { [=[
	local keep = math.max(0, 1 - cfg.Damping * h)
	local fall = vector.create(0, -cfg.Gravity * h * h, 0)
]=], [=[
	local pace, calm = h / cloth.last, math.min(1, cfg.Damping * h)
	cloth.last = h
	local pull = cfg.Gravity * h * h
	local down, falls = vector.create(0, -pull, 0), env.fall
]=] }, { [=[
	local boxes = env.boxes
	for col = 1, cols do
]=], [=[
	local boxes = env.boxes
	local with: { vector } = table.create(cols) -- how far each column's pin moves in this substep
	for col = 1, cols do
		with[col] = pins[col] - pos[col]
]=] }, { [=[
		local velocity = (p - prev[i]) * keep
]=], [=[
		local velocity = (p - prev[i]) * pace
		velocity += (with[(i - 1) % cols + 1] - velocity) * calm
]=] }, { [=[
		pos[i] = p + velocity + fall + air * h
]=], [=[
		pos[i] = p + velocity + (if falls then falls[(i - 1) % cols + 1] * pull else down) + air * h
]=] }, { [=[
					local least = (cloth.down[i] + cloth.down[i - cols]) * 0.8
]=], [=[
					local least = (cloth.down[i] + cloth.down[i - cols]) * (cfg.Fold or 0.8)
]=] }, { [=[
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
]=], [=[
			pos[i] = p
		end
		if last and boxes and outward then
			-- the sheet between the points: a knee or a boot smaller than a cell must not come through its middle either
			for row = 2, rows - 1 do
				for col = 1, cols - 1 do
					local i = at(cloth, col, row)
					if cloth.across[i] > 0 then
						local middle = (pos[i] + pos[i + 1] + pos[i + cols] + pos[i + cols + 1]) * 0.25
						local dir, most = vector.normalize(outward[col] + outward[col + 1]), 0
						for _, box in ipairs(boxes) do
							most = math.max(most, exitDistance(middle, dir, box) or 0)
						end
						if most > 0 then
							local out = dir * most
							pos[i] += out
							pos[i + 1] += out
							pos[i + cols] += out
							pos[i + cols + 1] += out
						end
					end
				end
			end
		end
	end
end

-- Advances the cloth by dt. pins: where the top row is now (one per column). Returns the substeps taken.
function ClothSolver.step(cloth: Cloth, pins: { vector }, dt: number, env: Env): number
	local cfg = cloth.cfg
	local jump = vector.magnitude(pins[1] - cloth.pos[1])
	if jump > cfg.Teleport then
		ClothSolver.hang(cloth, pins)
]=] }, { [=[
	cloth.carry = math.min(cloth.carry + dt, cfg.Step * cfg.MaxSteps)
	local steps = 0
]=], [=[
	if dt <= 0 then return 0 end
	-- a whole number of substeps in every frame: a frame without one leaves the sheet behind its own pinned edge, which
	-- shows as a tear and a tremble at 60 frames a second
]=] }, { [=[
	local total = math.floor(cloth.carry / cfg.Step)
]=], [=[
	local total = math.clamp(math.ceil(dt / cfg.Step - 0.25), 1, cfg.MaxSteps)
	local h = math.min(dt / total, cfg.Step * 1.25)
]=] }, { [=[
		substep(cloth, moving, cfg.Step, env)
		cloth.carry -= cfg.Step
		steps += 1
]=], [=[
		substep(cloth, moving, h, env)
]=] }, { [=[
	return steps
]=], [=[
	return total
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ClothSim', hunks = { { [=[
local ClothSim = {}
]=], [=[
local ClothSim = {}
local THIN = table.clone(Data.Solver)
for key, value in pairs(Data.Thin) do (THIN :: any)[key] = value end
]=] }, { [=[
	outward: { vector },
]=], [=[
	outward: { vector },
	fall: { vector }, -- which way each column falls while the body rolls
]=] }, { [=[
	under: Entry?, -- the cloth worn under this one on the same body (a coat skirt under a cape)
]=], [=[
	under: Entry?, -- the cloth worn under this one on the same body (a coat skirt under a cape)
	from: CFrame?, -- where the part was when this cloth was last stepped
	share: number, -- 0..1 how much of the body's movement it shares now
]=] }, { [=[
-- The frame of a cloth point: Y up along the cloth toward the pin, X across it.
]=], [=[
-- The frame of a cloth point: Y up along the cloth toward the pin, X across it. The axes must be made square and one long here:
-- CFrame.fromMatrix takes them as they are, and a bone with other axes shrinks and shears the mesh round it.
]=] }, { [=[
	if vector.magnitude(up) < 1e-4 or vector.magnitude(right) < 1e-4 then return CFrame.new(p :: any) end
	return CFrame.fromMatrix(p :: any, right :: any, up :: any)
]=], [=[
	local y = (up :: any) :: Vector3
	local out = ((right :: any) :: Vector3):Cross(y)
	if out.Magnitude < 1e-4 then return CFrame.new(p :: any) end
	y, out = y.Unit, out.Unit
	return CFrame.fromMatrix(p :: any, y:Cross(out), y, out)
]=] }, { [=[
	local cloth = Solver.new(rest, cols, rows, Data.Solver)
]=], [=[
	local cloth = Solver.new(rest, cols, rows, Data.Kinds[kind].Thin and THIN or Data.Solver)
]=] }, { [=[
		offset = offset, pins = table.create(cols), outward = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {},
]=], [=[
		offset = offset, pins = table.create(cols), outward = table.create(cols), share = 0, fall = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {},
]=] }, { [=[
				half = (limb.Size * 0.5 + Vector3.new(grow, 0, grow)) :: any,
]=], [=[
				-- a foot is thinner than two rows of the cloth lie apart, so it is made as tall as it is caught
				half = (limb.Size * 0.5 + Vector3.new(grow, if limb.Size.Y < limb.Size.X * 0.5 then grow else 0, grow)) :: any,
]=] }, { [=[
		list[col] = normal :: any
	end
	return list
end

]=], [=[
		list[col] = normal :: any
	end
	return list
end

-- While the body rolls, down is not the ground: the cloth falls along the body and against it, so it wraps round the tucked legs.
local function fallOf(entry: Entry, outward: { vector }?): { vector }?
	if entry.share <= 0 or not outward then return nil end
	local along = entry.part.CFrame * entry.restLocal[#entry.restLocal]
	local body = (entry.part.CFrame * entry.restLocal[1]).Position
	local down = along.Position - body
	if Data.Kinds[entry.kind].Anchor == "LowerTorso" and entry.char then -- a coat goes with the thighs, however far they are drawn up
		local left, right = entry.char:FindFirstChild("LeftLowerLeg"), entry.char:FindFirstChild("RightLowerLeg")
		if left and right and left:IsA("BasePart") and right:IsA("BasePart") then down = (left.Position + right.Position) / 2 - entry.part.Position end
	end
	down = down.Magnitude > 1e-3 and down.Unit or -Vector3.yAxis
	-- the more upright the body is, the more this is plain weight, so after a dash the cloth drops at once
	local weight = Data.CarryDown + (1 - Data.CarryDown) * math.max(0, -down.Y)
	for col = 1, entry.cloth.cols do
		local lean = down * weight - (outward[col] :: any) * Data.CarryCling
		entry.fall[col] = (Vector3.yAxis * -(1 - entry.share) + lean * entry.share) :: any
	end
	return entry.fall
end

]=] }, { [=[
		bone.WorldCFrame = partCFrame * entry.restLocal[i]
]=], [=[
		bone.WorldCFrame = partCFrame * entry.restLocal[i]
	end
end

-- In a roll, a flip or a dash the body turns and moves far faster than cloth can follow: left to itself it stands out in
-- spikes or flies over the head. So the faster the body goes, the more of its movement the cloth simply shares.
local function carry(entry: Entry, to: CFrame, dt: number)
	local from = entry.from
	entry.from = to
	if not from or dt <= 0 then return end
	local move = to * from:Inverse()
	local _, turned = move:ToAxisAngle()
	local spin, speed = math.abs(turned) / dt, (to.Position - from.Position).Magnitude / dt
	local share = math.max(
		math.clamp((spin - Data.CarrySpin[1]) / (Data.CarrySpin[2] - Data.CarrySpin[1]), 0, 1),
		math.clamp((speed - Data.CarrySpeed[1]) / (Data.CarrySpeed[2] - Data.CarrySpeed[1]), 0, 1)
	) * Data.CarryMost
	share = math.max(share, entry.share - dt / Data.CarryFade)
	entry.share = math.max(share, 0)
	if share <= 0 then return end
	local cloth = entry.cloth
	local calm = math.min(1, share * Data.CarryCalm * dt)
	for i = cloth.cols + 1, cloth.cols * cloth.rows do
		local p, was = cloth.pos[i], cloth.prev[i]
		p += ((move * (p :: any)) - p) * share
		was += ((move * (was :: any)) - was) * share
		cloth.pos[i], cloth.prev[i] = p, was + (p - was) * calm
]=] }, { [=[
		entry.hanging = false
	end
]=], [=[
		entry.hanging, entry.from, entry.share = false, nil, 0
	end
	carry(entry, partCFrame, dt)
]=] }, { [=[
		boxes = blocksOf(entry), late = underOf(entry, outward),
]=], [=[
		fall = fallOf(entry, outward), boxes = blocksOf(entry), late = underOf(entry, outward),
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("ClothRollInstallBackup") or Instance.new("Folder")
backup.Name = "ClothRollInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("ClothRollInstallReport") or Instance.new("StringValue")
rv.Name = "ClothRollInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[ClothRollInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

