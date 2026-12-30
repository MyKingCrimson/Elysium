--!strict
-- Purpose: a broken arm or leg mending in view (client): it turns see-through, bone and cords of light grow inside, three gold bands wind round and pull it straight, skin closes, it turns solid. The hand or foot stays, so a held weapon does too.
-- Dependencies: ElysiumTheme, ObjectPool, SpellData (Fx.Regrow.Glass), MendPieceData, the MeshParts in ReplicatedStorage.MendPieceMeshes (made by the installer), the GoldRing of WoundPieces. SpellFX owns the frame loop.
-- Public: ready() -> boolean, warm(later), new(options) -> Limb { draw(t), bend(t) -> degrees, cleanup(), outline, parts }, loose(name) -> MeshPart, keep(part), pooled().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = (require :: any)(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SpellData = (require :: any)(ReplicatedStorage:WaitForChild("SpellData"))
local Wounds: { [string]: any } = (require :: any)(ReplicatedStorage:WaitForChild("WoundPieceData"))
local Data: { [string]: any } = (require :: any)(ReplicatedStorage:WaitForChild("MendPieceData"))

local CFG = SpellData.Fx.Regrow.Glass
local TIME = CFG.Time

export type Options = {
	character: Model,
	limbs: { BasePart }, -- upper and lower part, then the hand or foot, which stays as it is
	quality: number,
	parent: Instance,
}
export type Limb = {
	draw: (t: number) -> (), -- seconds since the strands reached it
	bend: (t: number) -> number, -- how crooked the lower part stands, 1 broken .. 0 straight (it gives a little past it on the snap)
	cleanup: () -> (),
	outline: Model, -- the see-through limb, for a Highlight
	parts: number,
}
type Piece = { part: BasePart, weld: Weld, name: string }
type Segment = { host: BasePart, top: number, low: number, inner: number } -- heights on its host between which the skin runs; bone and cords start at `inner`
type Bone = { from: number, to: number, x: number, z: number, wide: number, knob: number, host: BasePart, first: number, last: number, head: Piece, shaft: Piece, foot: Piece }
type Cord = { host: BasePart, a: Vector3, b: Vector3, first: number, last: number, piece: Piece }
type Side = { piece: Piece, turn: number, wide: number, deep: number }
type Band = { host: BasePart, y: number, lean: number, starts: number, flip: number, sides: { Side }, lock: Piece }
type Veil = { inst: any, base: number, last: number }

local Limbs = {}
local pools: { [string]: any } = {}
local looseSet: { [BasePart]: string } = {}
local folder: Instance? = nil
local RING = "GoldRing"
local ringMesh: Instance? = nil
local alive, lampsLit = 0, 0
-- What is worn goes to just short of gone, so a camera that hides it for good (exactly 1) can be told apart from this
local SAME, GONE = 0.0005, 0.998
local HALF_TURN = CFrame.Angles(math.pi, 0, 0)

local function span(t: number, range: { number }): number
	return math.clamp((t - range[1]) / (range[2] - range[1]), 0, 1)
end

local function ease(u: number): number
	return u * u * (3 - 2 * u)
end

local function easeOut(u: number): number
	local v = 1 - math.clamp(u, 0, 1)
	return 1 - v * v * v
end

local function colour(key: string | Color3): Color3
	return if type(key) == "string" then Theme.Color[key] else key
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
-- True once every mesh is in the place; until then SpellFX plays the older regrowth.
function Limbs.ready(): boolean
	if folder and folder.Parent then return true end
	local found = ReplicatedStorage:FindFirstChild(CFG.Folder)
	if not found then return false end
	for name in Data do
		if not found:FindFirstChild(name) then return false end
	end
	local others = ReplicatedStorage:FindFirstChild(CFG.RingFolder)
	ringMesh = if others then others:FindFirstChild(RING) else nil
	if not ringMesh then return false end
	folder = found
	return true
end

local function plain(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
end

local function poolOf(name: string): any
	local pool = pools[name]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part: BasePart
			if name == RING then
				part = (ringMesh :: MeshPart):Clone()
			elseif Data[name] then
				part = ((folder :: Instance):FindFirstChild(name) :: MeshPart):Clone()
			else
				part = Instance.new("Part")
				part.Name = name
				if name == "MendLamp" then
					local light = Instance.new("PointLight")
					light.Name = "Light"
					light.Shadows = false
					light.Parent = part
				end
			end
			plain(part)
			part.Material = Enum.Material.SmoothPlastic
			return part
		end, CFG.Spare)
		pools[name] = pool
	end
	return pool
end

local function take(name: string, host: BasePart, parent: Instance, tint: Color3, material: Enum.Material?): Piece
	local part = poolOf(name):take() :: BasePart
	part.Anchored = false
	part.Color = tint
	part.Material = material or Enum.Material.SmoothPlastic
	part.Transparency = 1
	-- the pool's parts keep their weld: it moves with the body inside the engine's own step, so nothing trails a moving arm
	local weld = part:FindFirstChild("Hold") :: Weld?
	if not weld then
		local made = Instance.new("Weld")
		made.Name = "Hold"
		made.Parent = part
		weld = made
	end
	(weld :: Weld).Part0 = host;
	(weld :: Weld).Part1 = part
	part.Parent = parent
	return { part = part, weld = weld :: Weld, name = name }
end

local function give(piece: Piece)
	piece.weld.Part0 = nil
	piece.part.LocalTransparencyModifier = 0
	poolOf(piece.name):give(piece.part)
end

-- One mesh without a weld, for the flat marks SpellFX lays on the trunk (the same bands and wedges).
function Limbs.loose(name: string): BasePart
	local part = poolOf(name):take() :: BasePart
	local weld = part:FindFirstChild("Hold")
	if weld then weld:Destroy() end
	part.Anchored = true
	part.Transparency = 1
	looseSet[part] = name
	return part
end

-- Takes a loose piece back; false when the part is not one of them.
function Limbs.keep(part: BasePart): boolean
	local name = looseSet[part]
	if not name then return false end
	looseSet[part] = nil
	poolOf(name):give(part)
	return true
end

-- Fills the pools ahead of the first Mend, one piece at a time: later(make) runs make whenever there is time for it.
function Limbs.warm(later: (() -> ()) -> ())
	if not Limbs.ready() then return end
	for name, count in CFG.Warm do
		for _ = 1, count do
			later(function()
				poolOf(name):fill(1)
			end)
		end
	end
end

function Limbs.pooled(): number
	local total = 0
	for _, pool in pools do
		total += pool:size()
	end
	return total
end

---------------------------------------------------------------------------
-- The limb itself turning see-through
---------------------------------------------------------------------------
-- LocalTransparencyModifier belongs to this client alone and the server never writes it, so nothing can be left hidden for
-- others. The camera uses it too (first person): what it sets is kept as the base, and given back.
local function veilOf(inst: any): Veil
	local now = inst.LocalTransparencyModifier
	return { inst = inst, base = now, last = now }
end

local function veil(v: Veil, amount: number)
	local now = v.inst.LocalTransparencyModifier
	if math.abs(now - v.last) > SAME then v.base = now end
	local want = 1 - (1 - v.base) * (1 - amount)
	if math.abs(want - now) > SAME or (amount == 0 and want ~= now) then v.inst.LocalTransparencyModifier = want end
	v.last = v.inst.LocalTransparencyModifier
end

local function unveil(v: Veil)
	local now = v.inst.LocalTransparencyModifier
	if math.abs(now - v.last) <= SAME then v.inst.LocalTransparencyModifier = v.base end
end

-- What is worn on the hand or foot goes as well (a gauntlet reaches up the forearm, a boot up the shin); the hand itself stays.
local function collect(character: Model, limbs: { BasePart }, last: BasePart?): ({ Veil }, { Veil })
	local own: { Veil }, worn: { Veil } = {}, {}
	local names: { [string]: boolean } = {}
	local function add(list: { Veil }, part: BasePart)
		table.insert(list, veilOf(part))
		for _, child in part:GetDescendants() do
			if child:IsA("Decal") then table.insert(worn, veilOf(child)) end
		end
	end
	for _, limb in limbs do
		names[limb.Name] = true
		add(own, limb)
	end
	local hung = table.clone(names) -- a cloak over the arm hangs from the arm itself and says so only by its weld
	if last then names[last.Name] = true end
	for _, item in character:GetDescendants() do
		if not item:IsA("BasePart") then continue end
		if item:GetAttribute(CFG.ClothKind) ~= nil then
			local weld = item:FindFirstChildOfClass("WeldConstraint")
			if weld and weld.Part0 and hung[weld.Part0.Name] then add(worn, item) end
			continue
		end
		local name = item:GetAttribute("BodyPart")
		if type(name) == "string" and names[name] then add(worn, item) end
	end
	return own, worn
end

---------------------------------------------------------------------------
-- One limb
---------------------------------------------------------------------------
-- Where `child` turns on `parent`, in each one's own space: the elbow, the wrist, the knee, the ankle.
local function hinge(parent: BasePart, child: BasePart): (Vector3, Vector3)
	for _, joint in child:GetChildren() do
		if joint:IsA("Motor6D") and joint.Part0 == parent then return joint.C0.Position, joint.C1.Position end
		-- the newer bodies are jointed with constraints between two attachments
		if joint:IsA("AnimationConstraint") then
			local on, own = joint.Attachment0, joint.Attachment1
			if on and own and on.Parent == parent and own.Parent == child then return on.Position, own.Position end
		end
	end
	return Vector3.new(0, -parent.Size.Y / 2, 0), Vector3.new(0, child.Size.Y / 2, 0)
end

-- A point on the square the cords stand on, at an angle round the limb.
local function onSquare(angle: number, size: Vector3, y: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	local k = (math.abs(c) ^ 4 + math.abs(s) ^ 4) ^ -0.25 / 2 * CFG.CordOut
	return Vector3.new(c * k * size.X, y, s * k * size.Z)
end

function Limbs.new(options: Options): Limb
	local character, limbs, parent = options.character, options.limbs, options.parent
	local upper, lower, last = limbs[1], limbs[2], limbs[3]
	local full = alive < (CFG.Most[options.quality] or 0)
	local quality = if full then options.quality else 0
	alive += 1

	local gold, hot, cool = colour(CFG.Gold), colour(CFG.Hot), colour(CFG.Settle)
	local cordTint = gold:Lerp(Color3.new(0, 0, 0), CFG.CordDim)
	local bend0, bend1 = hinge(upper, lower)
	local wrist = if last then (hinge(lower, last)) else Vector3.new(0, -lower.Size.Y / 2, 0)
	local segments: { Segment } = {
		{ host = upper, top = upper.Size.Y / 2 - 0.02, low = bend0.Y, inner = upper.Size.Y / 2 - CFG.InnerTop },
		{ host = lower, top = bend1.Y, low = wrist.Y, inner = bend1.Y },
	}
	local own, worn = collect(character, { upper, lower }, last)

	local outline = Instance.new("Model")
	outline.Name = "MendLimb"
	outline.Parent = parent
	local pieces: { Piece } = {}
	local function add(name: string, host: BasePart, tint: Color3, material: Enum.Material?): Piece
		local piece = take(name, host, parent, tint, material)
		table.insert(pieces, piece)
		return piece
	end

	local walls: { Piece } = {}
	local panes: { Piece } = {}
	for _, segment in segments do
		local wall = add("MendLimbWalls", segment.host, CFG.Dark)
		local size = segment.host.Size
		wall.part.Size = Vector3.new(size.X * 0.99, size.Y, size.Z * 0.99)
		wall.weld.C0 = CFrame.identity
		wall.part.Parent = outline
		-- the near sides: a faint dark pane, so the limb reads as glass and not as an open box
		if quality >= 1 then
			local pane = add("MendLimbPane", segment.host, CFG.Dark)
			pane.part.Size = Vector3.new(size.X * 1.004, size.Y, size.Z * 1.004)
			pane.weld.C0 = CFrame.identity
			pane.part.Parent = outline
			table.insert(panes, pane)
		end
		table.insert(walls, wall)
	end

	local bones: { Bone } = {}
	local function bone(segment: Segment, x: number, z: number, share: number, first: number, ends: number)
		local thick = math.min(segment.host.Size.X, segment.host.Size.Z)
		table.insert(bones, { from = segment.inner, to = segment.low, x = x * segment.host.Size.X, z = z * segment.host.Size.Z, wide = thick * CFG.BoneWide * share, knob = thick * CFG.KnobWide * share,
			host = segment.host, first = first, last = ends,
			head = add("MendBoneEnd", segment.host, CFG.Bone, CFG.BoneMaterial), shaft = add("MendBoneShaft", segment.host, CFG.Bone, CFG.BoneMaterial), foot = add("MendBoneEnd", segment.host, CFG.Bone, CFG.BoneMaterial) })
	end
	if quality >= 1 then
		bone(segments[1], 0, 0, 1, 0, 0.55)
		if quality >= 2 then
			bone(segments[2], -0.13, 0, 0.72, 0.4, 0.94)
			bone(segments[2], 0.14, 0, 0.62, 0.46, 1)
		else
			bone(segments[2], 0, 0, 0.9, 0.4, 1)
		end
	end

	local cords: { Cord } = {}
	local count = CFG.Cords[quality] or 0
	for index = 1, count do
		local angle = (index - 0.5) / count * math.pi * 2 + 0.3
		local first = ((index * 3) % count) / count * CFG.CordStagger
		for order, segment in segments do
			local size = segment.host.Size
			local a = angle + (order - 1) * CFG.CordTurn
			local half = (1 - CFG.CordStagger) / 2
			table.insert(cords, { host = segment.host, a = onSquare(a, size, segment.inner), b = onSquare(a + CFG.CordTurn, size, segment.low),
				first = first + (order - 1) * half, last = first + order * half, piece = add("MendCord", segment.host, cordTint, CFG.CordMaterial) })
		end
	end

	local function sidesFor(name: string, host: BasePart, tint: Color3, material: Enum.Material?): { Side }
		local sides: { Side } = {}
		for index = 0, 3 do
			-- the front first (a character looks along -Z), then on round the limb
			local across = index % 2 == 0
			table.insert(sides, { piece = add(name, host, tint, material), turn = math.pi + index * math.pi / 2, wide = if across then host.Size.X else host.Size.Z, deep = (if across then host.Size.Z else host.Size.X) / 2 })
		end
		return sides
	end
	local bands: { Band } = {}
	-- the gaps are the same number of studs on both parts, or they would look uneven
	local least = math.min(segments[1].top - segments[1].low, segments[2].top - segments[2].low)
	for index, def in CFG.Bands do
		if quality == 0 and index ~= #CFG.Bands then continue end
		local above = def.At >= 0
		local segment = segments[if above then 1 else 2]
		local joint = if above then segment.low else segment.top
		table.insert(bands, { host = segment.host, y = joint + def.At * least, lean = math.rad(def.Lean), starts = def.Starts, flip = def.Flip,
			sides = sidesFor("MendBand", segment.host, gold, Enum.Material.Neon), lock = add("MendWedge", segment.host, gold, Enum.Material.Neon) })
	end

	local skins: { Piece } = {}
	local hems: { { Side } } = {}
	for _, segment in segments do
		if quality == 0 then break end
		table.insert(skins, add("MendSkin", segment.host, upper.Color))
		table.insert(hems, sidesFor("MendSkinEdge", segment.host, gold, Enum.Material.Neon))
	end

	local ring = add(RING, lower, gold, Enum.Material.Neon)

	local lamp: Piece? = nil
	if quality >= CFG.LampFrom and lampsLit < CFG.Lamps then
		lampsLit += 1
		local made = add("MendLamp", upper, gold)
		made.part.Size = Vector3.one * 0.05
		made.weld.C0 = CFrame.new(0, bend0.Y, -upper.Size.Z / 2 - 0.8)
		local light = made.part:FindFirstChild("Light") :: PointLight
		light.Color, light.Range, light.Brightness = gold, CFG.LampRange, 0
		lamp = made
	end

	local function drawBone(b: Bone, k: number, shown: boolean)
		local see = if shown and k > 0.01 then 0 else 1
		b.head.part.Transparency, b.shaft.part.Transparency, b.foot.part.Transparency = see, see, see
		if see == 1 then return end
		-- the two ends keep their shape; the shaft between them grows
		local grown = math.min(1, k * 5)
		local tall = math.min(b.knob * CFG.KnobTall, (b.from - b.to) * 0.32)
		local now = math.max(tall * 2, (b.from - b.to) * k)
		local size = Vector3.new(b.knob * grown, tall, b.knob * grown) * Data.MendBoneEnd.Size
		b.head.part.Size, b.foot.part.Size = size, size
		b.head.weld.C0 = CFrame.new(b.x, b.from - tall / 2, b.z)
		b.foot.weld.C0 = CFrame.new(b.x, b.from - now + tall / 2, b.z) * HALF_TURN
		local length = math.max(0.02, now - tall * 1.7)
		b.shaft.part.Size = Vector3.new(b.wide * grown, length, b.wide * grown)
		b.shaft.weld.C0 = CFrame.new(b.x, b.from - now / 2, b.z)
	end

	local function drawCord(c: Cord, k: number, shown: boolean)
		if not shown or k <= 0.01 then
			c.piece.part.Transparency = 1
			return
		end
		c.piece.part.Transparency = 0
		local tip = c.a:Lerp(c.b, k)
		local up = (c.a - c.b).Unit
		c.piece.part.Size = Vector3.new(CFG.CordWide, (c.a - tip).Magnitude, CFG.CordWide)
		c.piece.weld.C0 = CFrame.fromMatrix((c.a + tip) / 2, up:Cross(Vector3.zAxis).Unit, up)
	end

	-- Sides of a ring round the limb. run = how far it has come round, 0 to 1; off = studs off the surface.
	local function drawRound(sides: { Side }, name: string, frame: CFrame, run: number, off: number, tall: number, clear: number, tint: Color3?, material: Enum.Material?)
		local size: Vector3, middle: Vector3 = Data[name].Size, Data[name].Middle
		for index, side in sides do
			local k = math.clamp(run * 4 - (index - 1), 0, 1)
			local part = side.piece.part
			part.Transparency = if k <= 0.02 then 1 else clear
			if k <= 0.02 or clear >= 1 then continue end
			local wide = side.wide + 2 * off + (size.X - 1)
			part.Size = Vector3.new(wide * k, size.Y * tall, size.Z)
			if tint then part.Color = tint end
			if material then part.Material = material end
			side.piece.weld.C0 = frame * CFrame.Angles(0, side.turn, 0) * CFrame.new(-wide / 2 * (1 - k), middle.Y * tall, side.deep + off + middle.Z)
		end
	end

	-- The turn that lays a ring on the forearm (or shin) parallel to those above the joint. A limb held in a real bend is left
	-- alone: there a ring lies square on its own part.
	local function levelled(): CFrame
		local up = lower.CFrame:VectorToObjectSpace(upper.CFrame.YVector)
		local angle = math.acos(math.clamp(up.Y, -1, 1))
		local share = 1 - span(math.deg(angle), CFG.LevelTo)
		local axis = Vector3.yAxis:Cross(up)
		if share <= 0 or axis.Magnitude < 1e-3 then return CFrame.identity end
		return CFrame.fromAxisAngle(axis.Unit, angle * share)
	end

	local function drawBand(b: Band, t: number, level: CFrame, straight: number)
		local ends = b.starts + TIME.Wind
		local run = easeOut(span(t, { b.starts, ends }))
		local tight = ease(span(t, { ends - TIME.Wind / 4, ends + TIME.Pull }))
		local sunk = ease(span(t, TIME.Sink))
		local cooled = span(t, TIME.Cool)
		local clear = span(sunk, { 0.1, 1 })
		local flash = math.max(1 - tight, 1 - math.abs(t - TIME.Snapped) / 0.14, 0)
		local tint = gold:Lerp(hot, math.min(1, flash)):Lerp(cool, cooled)
		local material = if cooled < 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		local off = CFG.BandOff + CFG.BandLoose * (1 - tight) - CFG.SinkDeep * sunk
		-- once the limb is straight the three lie parallel
		local frame = CFrame.new(0, b.y, 0) * (if b.host == lower then CFrame.identity:Lerp(level, straight) else CFrame.identity) * CFrame.Angles(0, 0, b.lean * (1 - straight))
		if b.host == lower then off += b.sides[1].deep * (1 / math.max(0.8, level.YVector.Y) - 1) * straight end -- a tilted ring needs more room
		drawRound(b.sides, "MendBand", frame, run, off, 1, clear, tint, material)
		local lock = b.lock.part
		lock.Transparency = if tight <= 0.02 then 1 else clear
		if tight <= 0.02 then return end
		local scale = (0.6 + 0.4 * tight) * CFG.WedgeSize
		lock.Size = Data.MendWedge.Size * Vector3.new(scale, scale, 1)
		lock.Color, lock.Material = tint, material
		-- pressed in where the two ends meet, on the front
		b.lock.weld.C0 = frame * CFrame.new(0, 0, -(b.sides[1].deep + off + CFG.WedgeOver + 0.25 * (1 - tight))) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.pi / 2 * b.flip) * CFrame.new(Data.MendWedge.Middle * scale)
	end

	local limb = { outline = outline, parts = #pieces } :: any
	local hiddenBy = 0

	function limb.draw(t: number)
		local back = ease(span(t, TIME.Limb))
		local glass = ease(span(t, TIME.Away)) * (1 - back)
		for _, v in own do
			veil(v, CFG.Front * glass)
		end
		for _, v in worn do
			veil(v, GONE * glass)
		end
		-- in first person the camera hides the arm: what is drawn in and round it goes too
		local base = own[1].base
		if base ~= hiddenBy then
			hiddenBy = base
			for _, piece in pieces do
				piece.part.LocalTransparencyModifier = base
			end
		end

		local skin = ease(span(t, TIME.Skin))
		local open = skin < 1
		for _, wall in walls do
			wall.part.Transparency = if t < TIME.Away[1] or back >= 1 then 1 else 1 - (1 - CFG.Walls) * glass
		end
		for _, pane in panes do
			pane.part.Transparency = if t < TIME.Away[1] or back >= 1 then 1 else 1 - (1 - CFG.Pane) * glass
		end
		local grown, corded = span(t, TIME.Bone), span(t, TIME.Cord)
		for _, b in bones do
			drawBone(b, easeOut(span(grown, { b.first, b.last })), open)
		end
		for _, c in cords do
			drawCord(c, span(corded, { c.first, c.last }), open)
		end
		local straight = ease(span(t, { TIME.Snap, TIME.Snapped }))
		local level = if straight > 0 and t < TIME.Sink[2] then levelled() else CFrame.identity
		for _, band in bands do
			drawBand(band, t, level, straight)
		end

		local reach = (segments[1].top - segments[1].low + segments[2].top - segments[2].low) * skin
		local drawnIn = 2 * CFG.SkinIn * span(t, TIME.SkinIn) -- it draws back before the sleeve comes over it, so its border is never seen through the cloth
		for index, piece in skins do
			local segment = segments[index]
			local long = segment.top - segment.low
			local mine = math.clamp(reach, 0, long)
			reach -= mine
			local size = segment.host.Size
			local shown = mine > 0.01 and back < 1
			piece.part.Transparency = if shown then 0 else 1
			if shown then
				piece.part.Size = Vector3.new(size.X * CFG.SkinWide - drawnIn, mine, size.Z * CFG.SkinWide - drawnIn)
				piece.weld.C0 = CFrame.new(0, segment.top - mine / 2, 0)
			end
			local leading = open and mine > 0.01 and mine < long - 0.001
			drawRound(hems[index], "MendSkinEdge", CFrame.new(0, segment.top - mine, 0), 1, 0.004, 1, if leading then 0 else 1)
		end

		-- the snap, seen from afar: one thin ring opens round the joint
		local opening = span(t, TIME.Ring)
		ring.part.Transparency = if opening <= 0 or opening >= 1 then 1 else opening * opening
		if opening > 0 and opening < 1 then
			local wide = CFG.RingFrom + (CFG.RingTo - CFG.RingFrom) * easeOut(opening)
			local size: Vector3 = Wounds[RING].Size
			ring.part.Size = Vector3.new(lower.Size.X * wide, lower.Size.Z * wide, size.Z * CFG.RingThick)
			ring.weld.C0 = CFrame.new(0, bend1.Y, 0) * CFrame.Angles(math.rad(-90 + CFG.RingLean), 0, 0)
		end

		if lamp then
			local light = lamp.part:FindFirstChild("Light") :: PointLight
			local flash = math.max(0, 1 - math.abs(t - TIME.Snapped) / 0.3)
			light.Brightness = CFG.LampLight * (0.4 * span(t, { 0, 0.2 }) * (1 - span(t, { TIME.Snapped + 0.1, TIME.Snapped + 0.7 })) + 0.6 * flash)
		end
	end

	function limb.bend(t: number): number
		if t <= 0 or t >= TIME.All then return 0 end
		local straight = 0
		for _, band in bands do
			local ends = band.starts + TIME.Wind
			straight += ease(span(t, { ends - TIME.Wind / 4, ends + TIME.Pull })) * 0.6 / #bands
		end
		straight = math.min(1, straight + 0.4 * ease(span(t, { TIME.Snap, TIME.Snapped })))
		local past = math.max(0, 1 - math.abs(t - TIME.Snapped - 0.03) / 0.09) * CFG.Past
		return ease(span(t, TIME.Away)) * (1 - straight) - past
	end

	function limb.cleanup()
		if not limb.parts then return end
		limb.parts = nil
		alive -= 1
		for _, list in { own, worn } do
			for _, v in list do
				unveil(v)
			end
		end
		if lamp then
			(lamp.part:FindFirstChild("Light") :: PointLight).Brightness = 0
			lampsLit -= 1
		end
		for _, piece in pieces do
			give(piece)
		end
		table.clear(pieces)
		outline:Destroy()
	end

	return limb
end

return Limbs
