--!strict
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
ClothSim.After = {} :: { () -> () } -- [ElysiumAmariaLife] called each frame once every cloth is laid: for what lies on a cloth
local THIN, SKIRT = table.clone(Data.Solver), table.clone(Data.Solver)
for key, value in pairs(Data.Thin) do (THIN :: any)[key] = value end
for key, value in pairs(Data.Skirt) do (SKIRT :: any)[key] = value end

type Reach = { left: number, right: number, front: number, back: number }
type Entry = {
	part: MeshPart,
	kind: string,
	char: Model?,
	cloth: Solver.Cloth,
	bones: { Bone },
	restLocal: { CFrame }, -- each bone's rest CFrame in the part's space
	shown: { vector }, -- where each point is drawn, from the middle of the part (see Data.Follow)
	drawn: { vector }, -- and where that is in the world
	lift: { number }, -- how far out each point is laid over the skirt below
	offset: { CFrame }, -- from the frame the solver gives a point to the bone's own frame
	pins: { vector },
	outward: { vector },
	away: { Vector3 }, -- the same in the anchor's own axes
	shape: { vector }, -- each point's place from its pin in the cut shape: away from the body, down, along
	snug: { number }, -- how far the body reaches past each pin where it stands
	swung: CFrame?, -- a cloak on an arm: the way it hangs now, beside the body
	hang: Solver.Hang?, -- how it fell over the limbs a frame ago
	aim: { [number]: number }, -- which way each corner column goes now, as an angle from the side to the front or back
	gap: { [number]: number }, -- how far each column of an open front has parted, 0 to 1
	speed: number, -- studs/s the wearer moves, evened out
	down: Vector3, -- the body's own down while it rolls
	fall: { vector }, -- which way each column falls while the body rolls
	anchor: BasePart?, -- hung cloths only (ClothWear.attachTo): the part they hang from,
	side: Vector3?, -- their outer side in that part's space,
	colliders: { BasePart }, -- and the parts that push them away
	armor: { [string]: Reach }, -- studs worn armour stands off each limb, measured when cloths are re-ranked
	under: Entry?, -- the skirt worn under this one on the same body (Data.Kinds[..].Over)
	from: CFrame?, -- where the part was when this cloth was last stepped
	share: number, -- 0..1 how much of the body's movement it shares now
	tumble: number, -- the part of that which comes from tipping over (a roll, a flip), not from speed
	wet: number, -- 0..1 how far water has taken hold of it
	dry: Solver.Config, -- how it hangs in air, and
	soaked: Solver.Config, -- the same with as much of Data.Water as there is now
	sunk: number, -- studs the ground lies lower for the sheet than it is: a roll drops it away, afterwards it comes back up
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
local groundRay = RaycastParams.new()
groundRay.RespectCanCollide, groundRay.IgnoreWater = true, true

-- The frame of a cloth point: Y up along the cloth toward the pin, X across it. The axes must be made square and one long here:
-- CFrame.fromMatrix takes them as they are, and a bone with other axes shrinks and shears the mesh round it.
local function frameAt(pos: { vector }, cols: number, rows: number, col: number, row: number): CFrame
	local i = (row - 1) * cols + col
	local p = pos[i]
	local up = (row > 1) and (pos[i - cols] - p) or (p - pos[i + cols])
	local right = pos[(row - 1) * cols + math.min(cols, col + 1)] - pos[(row - 1) * cols + math.max(1, col - 1)]
	local y = (up :: any) :: Vector3
	local out = ((right :: any) :: Vector3):Cross(y)
	if out.Magnitude < 1e-4 then return CFrame.new(p :: any) end
	y, out = y.Unit, out.Unit
	return CFrame.fromMatrix(p :: any, y:Cross(out), y, out)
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
	local cloth = Solver.new(rest, cols, rows, Data.Kinds[kind].Thin and THIN or (Data.Kinds[kind].Open or Data.Kinds[kind].Lean) and SKIRT or Data.Solver)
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
		offset = offset, shown = {}, drawn = {}, lift = {}, aim = {}, gap = {}, speed = 0, pins = table.create(cols), outward = table.create(cols), away = {}, shape = {}, snug = {}, down = -Vector3.yAxis, share = 0, tumble = 0, sunk = 0, fall = table.create(cols), distance = math.huge, wait = 0, hanging = true, armor = {}, wet = 0, dry = cloth.cfg, soaked = table.clone(cloth.cfg),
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

local NO_ARMOR: Reach = { left = 0, right = 0, front = 0, back = 0 }

-- How far armour on a limb stands off it toward the side this cloth hangs on. A deep breastplate must not push a cape off the back.
local function reachOf(entry: Entry, limb: string): number
	local reach = entry.armor[limb]
	if not reach then return 0 end
	local side = Data.Kinds[entry.kind].Outward
	if side == "Back" then return reach.back elseif side == "Front" then return reach.front end
	return math.min(reach.left, reach.right, reach.front, reach.back) -- a ring: the blocks know each side
end

local function capsule(part: Instance?, lower: Instance?, side: number, list: { Solver.Capsule }, entry: Entry)
	if not (part and part:IsA("BasePart")) then return end
	local bottom = (lower and lower:IsA("BasePart")) and lower or part
	local radius = math.min(part.Size.X, part.Size.Z) * 0.5 * Data.BodyMargin + math.max(reachOf(entry, part.Name), reachOf(entry, bottom.Name))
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

-- The tail of a race that has one. It is several meshes of one shape (one per colour): the first is enough.
local function tailOf(char: Instance): BasePart?
	local raceParts = char:FindFirstChild(Data.RacePartsModel)
	for _, part in ipairs(raceParts and raceParts:GetChildren() or {}) do
		if part:IsA("BasePart") and part:GetAttribute(Data.RaceSlotAttribute) == Data.TailSlot then return part end
	end
	return nil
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
		capsule(upper, lower, -1, list, entry)
		capsule(upper, lower, 1, list, entry)
	end
	if spec.Legs and not spec.Hold then -- a coat hangs over the legs themselves, see Solver.drape
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperLeg"), char:FindFirstChild(side .. "LowerLeg"), 0, list, entry)
		end
	end
	local tail = tailOf(char)
	if tail and not spec.Blocks then capsuleAlong(tail, list) end -- cloth with blocks gets the tail as blocks, see blocksOf
	if spec.Arms then -- so a cape blown sideways drapes over the arm, not through it
		for _, side in ipairs({ "Left", "Right" }) do
			capsule(char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), 0, list, entry)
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
			-- the piece's half extents along the limb's X and Z, then how far it stands off each side
			local spanX = math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z
			local spanZ = math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
			local reach = entry.armor[limb.Name]
			if not reach then
				reach = { left = 0, right = 0, front = 0, back = 0 }
				entry.armor[limb.Name] = reach
			end
			local function off(value: number, before: number, size: number): number
				return math.max(before, math.min(value - size * 0.5, Data.MaxArmorMargin))
			end
			reach.right, reach.left = off(rel.X + spanX, reach.right, limb.Size.X), off(spanX - rel.X, reach.left, limb.Size.X)
			reach.back, reach.front = off(rel.Z + spanZ, reach.back, limb.Size.Z), off(spanZ - rel.Z, reach.front, limb.Size.Z)
		end
	end
end

-- The solid blocks of this cloth's body: each named limb as a box, grown by its armour.
local function blocksOf(entry: Entry): { Solver.Box }?
	local spec, char = Data.Kinds[entry.kind], entry.char
	local names = spec.Blocks
	if not (names and char) then return nil end
	local list: { Solver.Box } = {}
	for _, name in ipairs(names) do
		local limb = char:FindFirstChild(name)
		if limb and limb:IsA("BasePart") then
			local bare = spec.Bare and spec.Bare[name]
			local frame, grow = limb.CFrame, bare or (spec.Grow and spec.Grow[name]) or Data.BlockMargin
			local side = (grow + (bare or Data.BlockMargin)) * 0.5
			local reach = (not bare and entry.armor[name]) or NO_ARMOR
			-- thin armour lies inside the room the cloth already keeps from the limb; only what sticks out of it pushes further
			local over = if bare then 0 else Data.ArmorGap
			local right, left = math.max(side, reach.right + over), math.max(side, reach.left + over)
			local back, front = grow + reach.back, grow + reach.front
			table.insert(list, {
				room = grow,
				centre = (frame * Vector3.new((right - left) * 0.5, 0, (back - front) * 0.5)) :: any, x = frame.RightVector :: any, y = frame.UpVector :: any, z = frame.LookVector :: any,
				-- a foot is thinner than two rows of the cloth lie apart, so it is made as tall as it is caught
				half = (limb.Size * 0.5 + Vector3.new((right + left) * 0.5, if limb.Size.Y < limb.Size.X * 0.5 then grow else 0, (back + front) * 0.5)) :: any,
			})
		end
	end
	local tail, hips = tailOf(char), char:FindFirstChild("LowerTorso")
	if tail and hips and hips:IsA("BasePart") and spec.Legs and spec.Outward ~= "Front" then
		local rel, half = hips.CFrame:ToObjectSpace(tail.CFrame), tail.Size * 0.5
		local right, up, look = rel.RightVector, rel.UpVector, rel.LookVector
		local span = Vector3.new(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		local frame = hips.CFrame
		for _, box in ipairs(Solver.tailBlocks(frame.Position :: any, frame.RightVector :: any, frame.UpVector :: any, -frame.LookVector :: any, (rel.Position - span) :: any, (rel.Position + span) :: any)) do
			table.insert(list, box)
		end
	end
	return list
end

-- Once per cloth: which way is out for each column, and the cut of the cloth seen from there. Round a body the sheet lies flat
-- along the front, the back and the sides, and only the columns near a corner of the body look out over that corner.
local function cutOf(entry: Entry, anchor: BasePart, back: Vector3)
	local ring = Data.Kinds[entry.kind].Outward == "Ring"
	local place, wide, deep = anchor.CFrame:ToObjectSpace(entry.part.CFrame), 1e-3, 1e-3
	local pins: { Vector3 } = {}
	for col = 1, entry.cloth.cols do
		local at = place * entry.restLocal[col].Position
		pins[col], wide, deep = at, math.max(wide, math.abs(at.X)), math.max(deep, math.abs(at.Z))
	end
	for col, at in ipairs(pins) do
		local away = back
		if ring then
			local x, z = (math.abs(at.X) / wide) ^ Data.CornerSharp, (math.abs(at.Z) / deep) ^ Data.CornerSharp
			away = Vector3.new(math.sign(at.X) * x, 0, math.sign(at.Z) * z).Unit
		end
		entry.away[col] = away
		entry.snug[col] = math.max(0, math.abs(away.X) * anchor.Size.X * 0.5 + math.abs(away.Z) * anchor.Size.Z * 0.5 - at:Dot(away))
	end
	for i, rest in ipairs(entry.restLocal) do
		local col = (i - 1) % entry.cloth.cols + 1
		local from, away = place * rest.Position - pins[col], entry.away[col]
		entry.shape[i] = Vector3.new(from:Dot(away), -from.Y, from:Dot((-Vector3.yAxis):Cross(away))) :: any
	end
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
	if not entry.away[1] then cutOf(entry, anchor, frame:VectorToObjectSpace(back)) end
	for col, away in ipairs(entry.away) do
		list[col] = frame:VectorToWorldSpace(away) :: any
	end
	return list
end

-- At the corners of the body a skirt goes the way the legs push it: a knee swung forward takes it forward, not sideways as
-- well, or a runner's skirt blows up round. An open front parts: a knee comes out between the two edges, and they hang
-- beside the thighs until the legs are still.
local function aimCorners(entry: Entry, outward: { vector }, boxes: { Solver.Box }, frame: CFrame, dt: number)
	local follow, part, close = 1 - math.exp(-dt / Data.CornerTime), 1 - math.exp(-dt / Data.PartTime), math.exp(-dt / Data.CloseTime)
	local open = Data.Kinds[entry.kind].Open
	for col, away in ipairs(entry.away) do
		local parts = open and away.Z < -0.25
		if parts or math.min(math.abs(away.X), math.abs(away.Z)) > 0.25 then
			local x: vector, z: vector = (frame.RightVector * math.sign(entry.restLocal[col].X)) :: any, (frame.LookVector * -math.sign(away.Z)) :: any
			local side, front = Data.CornerLeast, Data.CornerLeast
			for _, box in ipairs(boxes) do
				local to = box.centre - entry.pins[col]
				local a, b, c = box.x * box.half.x, box.y * box.half.y, box.z * box.half.z
				local overX = vector.dot(to, x) + math.abs(vector.dot(a, x)) + math.abs(vector.dot(b, x)) + math.abs(vector.dot(c, x))
				local overZ = vector.dot(to, z) + math.abs(vector.dot(a, z)) + math.abs(vector.dot(b, z)) + math.abs(vector.dot(c, z))
				-- only the leg on its own side counts
				side = math.max(side, overX * math.clamp(1 + overZ / Data.LimbFade, 0, 1))
				front = math.max(front, overZ * math.clamp(1 + overX / Data.LimbFade, 0, 1))
			end
			local gap = 0
			if parts then
				gap = entry.gap[col] or 0
				local wide = math.clamp((front - Data.PartFrom) / Data.PartOver, 0, 1)
				gap = math.max(gap + (math.max(wide, gap) - gap) * part, wide + (gap - wide) * close)
				entry.gap[col] = gap
			end
			local angle = entry.aim[col] or math.atan2(math.abs(away.Z), math.abs(away.X))
			angle += ((if parts and math.abs(away.X) < 0.25 then math.pi / 2 else math.atan2(front, side)) * (1 - gap) - angle) * follow
			entry.aim[col] = angle
			outward[col] = x * math.cos(angle) + z * math.sin(angle)
		end
	end
end

-- While the body rolls or swims, down is not the ground: the cloth falls along the body and against it, so it wraps round the tucked legs.
local function fallOf(entry: Entry, outward: { vector }?): { vector }?
	local share = math.max(entry.share, entry.wet)
	if share <= 0 or not outward then return nil end
	local along = entry.part.CFrame * entry.restLocal[#entry.restLocal]
	local body = (entry.part.CFrame * entry.restLocal[1]).Position
	local down = along.Position - body
	if Data.Kinds[entry.kind].Anchor == "LowerTorso" and entry.char then -- a coat goes with the thighs, however far they are drawn up
		local left, right = entry.char:FindFirstChild("LeftLowerLeg"), entry.char:FindFirstChild("RightLowerLeg")
		if left and right and left:IsA("BasePart") and right:IsA("BasePart") then down = (left.Position + right.Position) / 2 - entry.part.Position end
	end
	down = down.Magnitude > 1e-3 and down.Unit or -Vector3.yAxis
	entry.down = down
	-- the more upright the body is, the more this is plain weight, so after a dash the cloth drops at once
	local weight = Data.CarryDown + (1 - Data.CarryDown) * math.max(0, -down.Y)
	for col = 1, entry.cloth.cols do
		local lean = down * weight - (outward[col] :: any) * Data.CarryCling
		entry.fall[col] = (Vector3.yAxis * -(1 - share) + lean * share) :: any
	end
	return entry.fall
end

-- A cloak on an arm goes with the arm only so far and only so fast: it hangs as it does at rest in a frame of its own, which leans after
-- the arm (at most `Lean` degrees from the body's down) and takes its time. So a strike does not throw it over the shoulder.
local function limbHang(entry: Entry, outward: { vector }, frame: CFrame, lean: number, hold: number, dt: number): Solver.Hang
	local body = entry.char and entry.char:FindFirstChild("UpperTorso")
	local down = if body and body:IsA("BasePart") then -body.CFrame.UpVector else -Vector3.yAxis
	local arm = -frame.UpVector
	local axis, angle = down:Cross(arm), math.acos(math.clamp(down:Dot(arm), -1, 1))
	local goal = frame.Rotation
	local over = angle - math.rad(lean)
	if over > 0 and axis.Magnitude > 1e-3 then goal = CFrame.fromAxisAngle(axis.Unit, -over) * goal end
	local shoulder = if body and body:IsA("BasePart") then body.CFrame.Rotation else CFrame.new()
	local want = shoulder:Inverse() * goal -- kept beside the body, so turning round costs it nothing
	local swung = (entry.swung or want):Lerp(want, 1 - math.exp(-Data.LimbFollow * dt))
	entry.swung = swung
	local at = shoulder * swung
	local cloth = entry.cloth
	local list: Solver.Hang = { out = {}, down = -at.UpVector :: any, along = {}, far = {}, bare = {}, low = {}, aside = {}, hold = hold }
	for col, away in ipairs(entry.away) do
		outward[col] = at:VectorToWorldSpace(away) :: any
		list.out[col] = outward[col]
		list.along[col] = vector.cross(list.down, outward[col])
	end
	for i = cloth.cols + 1, cloth.cols * cloth.rows do
		local rest = entry.shape[i]
		list.far[i], list.bare[i], list.low[i], list.aside[i] = rest.x, rest.x, rest.y, rest.z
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

-- In a roll, a flip or a dash the body turns and moves far faster than cloth can follow: left to itself it stands out in
-- spikes or flies over the head. So the faster the body goes, the more of its movement the cloth simply shares.
local function carry(entry: Entry, to: CFrame, dt: number)
	local from = entry.from
	entry.from = to
	if not from or dt <= 0 then return end
	local move = to * from:Inverse()
	local _, turned = move:ToAxisAngle()
	-- tipping over is what throws cloth about; turning on the feet only swings it round, which looks right
	local up = to.UpVector
	local tipped = math.acos(math.clamp(up:Dot(from.UpVector), -1, 1))
	local spin, speed = math.max(tipped, math.abs(turned) * Data.CarryTurn) / dt, (to.Position - from.Position).Magnitude / dt
	local function ease(was: number, by: number, range: { number }): number -- never at once: that shows as a jerk
		local to = math.clamp((by - range[1]) / (range[2] - range[1]), 0, 1) * Data.CarryMost
		return math.max(math.clamp(to, was - dt / Data.CarryFade, was + dt / Data.CarryRise), 0)
	end
	entry.tumble = ease(entry.tumble, spin, Data.CarrySpin)
	local share = math.max(entry.tumble, ease(entry.share, speed, Data.CarrySpeed))
	entry.share = share
	if share <= 0 then return end
	local cloth = entry.cloth
	local calm = math.min(1, share * Data.CarryCalm * dt)
	for i = cloth.cols + 1, cloth.cols * cloth.rows do
		local p, was = cloth.pos[i], cloth.prev[i]
		p += ((move * (p :: any)) - p) * share
		was += ((move * (was :: any)) - was) * share
		cloth.pos[i], cloth.prev[i] = p, was + (p - was) * calm
	end
end

-- The ground under the wearer, when their cloth is long enough to reach it (a slide, a crouch, a train). Not in the saddle: there the horse is under them.
local function floorOf(entry: Entry): Solver.Floor?
	local char, cloth = entry.char, entry.cloth
	local body = char and char:FindFirstChild("LowerTorso")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (char and body and body:IsA("BasePart") and hum) or hum.SeatPart then return nil end
	local top, long = math.huge, 0
	for col = 1, cloth.cols do top = math.min(top, (entry.pins[col] :: any).Y) end
	for row = 2, cloth.rows do long += cloth.down[(row - 1) * cloth.cols + 1] end
	local reach = body.Position.Y - top + long + Data.GroundGap
	if reach <= 0 then return nil end
	groundRay.FilterDescendantsInstances = { char }
	local hit = workspace:Raycast(body.Position, Vector3.new(0, -reach, 0), groundRay)
	if not hit or hit.Normal.Y < Data.GroundSteep then return nil end
	return { at = (hit.Position + hit.Normal * Data.GroundGap) :: any, up = hit.Normal :: any, spread = Data.GroundSpread }
end

-- Water takes hold of the cloth of a swimmer, and lets go of it again: never at once. Returns how the water itself moves there.
local function soak(entry: Entry, dt: number): Vector3
	local char = entry.char
	local goal = if char and char:GetAttribute(Data.WaterAttribute) then 1 else 0
	if goal == entry.wet and goal == 0 then return Vector3.zero end
	local wet = math.clamp(goal, entry.wet - dt / Data.WaterTime, entry.wet + dt / Data.WaterTime)
	entry.wet = wet
	for key, value in pairs(Data.Water) do
		(entry.soaked :: any)[key] = (entry.dry :: any)[key] + (value - (entry.dry :: any)[key]) * wet
	end
	entry.cloth.cfg = if wet > 0 then entry.soaked else entry.dry
	local t = entry.cloth.clock
	return Vector3.new(math.sin(t * 0.9), 0.5 * math.sin(t * 0.63 + 1), math.sin(t * 0.74 + 2)) * Data.WaterSway * wet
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
		entry.hanging, entry.from, entry.share, entry.tumble, entry.sunk, entry.hang, entry.swung = false, nil, 0, 0, 0, nil, nil
		table.clear(entry.shown)
		table.clear(entry.lift)
	end
	local spun = entry.from and (partCFrame * entry.from:Inverse()).Rotation
	if entry.from and dt > 0 then entry.speed += ((partCFrame.Position - entry.from.Position).Magnitude / dt - entry.speed) * (1 - math.exp(-20 * dt)) end
	carry(entry, partCFrame, dt)
	local with = math.max(entry.share, Data.FollowTurn)
	local here = partCFrame.Position
	local sway, wet = soak(entry, dt), entry.wet
	local wind = sway + (windField and (windField.vector(here.X, here.Z) * Data.WindScale * (1 - wet)) or Vector3.zero)
	local outward = outwardOf(entry)
	local fall, hold, boxes = fallOf(entry, outward), Data.Kinds[entry.kind].Hold, blocksOf(entry)
	if hold then hold *= 1 + (Data.WaterHold - 1) * wet end
	local hang, ground = nil, floorOf(entry)
	-- in a roll the body carries the sheet round: lying on the ground it would be left behind and whipped over the head after it,
	-- so there the ground only holds back what is drawn, and it lifts the sheet again when the roll is over
	entry.sunk = if entry.tumble > Data.GroundTumble then Data.GroundSink else math.max(entry.sunk - Data.GroundSink * dt / Data.GroundRise, 0)
	local floor: Solver.Floor? = if ground then { at = ground.at - ground.up * entry.sunk, up = ground.up, spread = ground.spread } else nil
	local spec = Data.Kinds[entry.kind]
	if outward and hold and spec.Lean then
		-- (under water the arms reach ahead of the body for a long time: there it goes all the way with the arm, or it would lie through it)
		hang = limbHang(entry, outward, partCFrame, spec.Lean + (Data.WaterLean - spec.Lean) * wet, spec.Hold * (1 + (Data.WaterLimbHold - 1) * wet), dt)
	elseif outward and boxes and hold then
		-- the way it falls: the ground's, or the body's own while it rolls
		local down = -Vector3.yAxis:Lerp(-entry.down, math.max(entry.share, wet))
		down = if down.Magnitude > 0.05 then down.Unit else entry.down
		aimCorners(entry, outward, boxes, partCFrame, dt)
		-- standing still it sinks at once; in a run it stays out from stride to stride
		local sink = Data.SinkStill + (Data.SinkTime - Data.SinkStill) * math.clamp(entry.speed / Data.SinkSpeed, 0, 1)
		hang = Solver.drape(cloth, entry.pins, outward, down :: any, boxes, entry.shape, entry.snug, Data.LimbFade, hold, entry.hang, math.exp(-dt / sink), math.exp(-dt / Data.LiftTime), floor)
		entry.hang = hang
	end
	Solver.step(cloth, entry.pins, dt, {
		wind = wind :: any, capsules = bodyOf(entry), flutter = Data.Flutter,
		outward = outward, inward = Data.InwardSlack, fall = fall,
		hang = hang, boxes = if hang and not spec.Lean then nil else boxes, floor = floor,
	})
	-- A knee or a heel that strikes the sheet moves a point a long way in one frame, which shows as a jerk. So the points are
	-- drawn a moment behind the simulated ones, seen from the body: the swing stays, the jerks go. In a roll they turn with the
	-- body, but not when it only turns on its feet: the hem would be flung round with it.
	local shown, drawn, follow, middle = entry.shown, entry.drawn, 1 - math.exp(-(Data.Follow + (Data.WaterFollow - Data.Follow) * wet) * dt), here :: any
	for i, p in ipairs(cloth.pos) do
		local to = p - middle
		local was = i > cols and shown[i] or to
		if spun then was += ((spun * (was :: any)) - was) * with end
		shown[i] = was + (to - was) * follow
		drawn[i] = middle + shown[i]
		if outward and i > cols then -- late, but never through the back
			local col = (i - 1) % cols + 1
			local short = -Data.InwardSlack - vector.dot(drawn[i] - entry.pins[col], outward[col])
			if short > 0 then drawn[i] += outward[col] * short end
			if hang and Data.Kinds[entry.kind].Open then -- nor so late that a foot comes through
				local least = hang.bare[i] - Data.LateMost - vector.dot(drawn[i] - entry.pins[col], hang.out[col])
				if least > 0 then drawn[i] += hang.out[col] * least end
			end
		end
	end
	local under = entry.under
	if under and outward and not under.hanging and under.part.Parent then
		local out = outward[1]
		local along: vector = -partCFrame.UpVector :: any
		local gap = Data.OverGap + (Data.Kinds[under.kind].Thick or 0)
		Solver.lay(drawn, cols, rows, under.drawn, under.cloth.cols, under.cloth.rows, vector.cross(along, out), along, out, gap, entry.lift, math.exp(-dt / Data.OverSink))
	end
	if ground then
		for i = cols + 1, cols * rows do
			local deep = vector.dot(ground.at - drawn[i], ground.up)
			if deep > 0 then drawn[i] += ground.up * deep end
		end
	end
	for row = 2, rows do
		for col = 1, cols do
			local i = (row - 1) * cols + col
			entry.bones[i].WorldCFrame = frameAt(drawn, cols, rows, col, row) * entry.offset[i]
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
		local skirts: { [Model]: Entry } = {}
		for _, entry in ipairs(order) do
			entry.distance = (entry.part.Position - eye).Magnitude
			local spec = Data.Kinds[entry.kind]
			if entry.char and spec.Outward == "Ring" and spec.Legs then skirts[entry.char] = entry end
		end
		for _, entry in ipairs(order) do
			entry.under = if entry.char and Data.Kinds[entry.kind].Over then skirts[entry.char] else nil
			if entry.under then entry.distance = math.max(entry.distance, entry.under.distance + 0.01) end -- its turn comes after the skirt's
		end
		table.sort(order, function(a: Entry, b: Entry) return a.distance < b.distance end)
		for _, entry in ipairs(order) do
			if entry.distance <= Data.SlowRange then measureArmor(entry) end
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
	for _, after in ClothSim.After do after() end -- [ElysiumAmariaLife]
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
