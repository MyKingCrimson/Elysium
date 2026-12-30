--!strict
-- Purpose: damage with real depth on hurt bodies (torn cloth and leather, split plate, a flat ink line on skin) and the golden thread that sews it shut (client).
-- Dependencies: ElysiumTheme, ObjectPool, SpellData (Fx.Mend.Pieces), WoundPieceData, the MeshParts in ReplicatedStorage.WoundPieceMeshes (made by the installer).
-- Public: ready(set?) -> boolean, has(kind) -> boolean, tall(kind) -> share of its length, warm(later), new(options) -> Wound { place(rel), draw(since?), light(color, settle), hide(amount), cleanup(), parts }, pooled().

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Theme = (require :: any)(ReplicatedStorage:WaitForChild("ElysiumTheme"))
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool"))
local SpellData = (require :: any)(ReplicatedStorage:WaitForChild("SpellData"))
local Data = (require :: any)(ReplicatedStorage:WaitForChild("WoundPieceData"))

local CFG = SpellData.Fx.Mend.Pieces
local TIME = CFG.Time

-- Curve: how the surface under the piece falls away to the sides, for round armour. (offset across, offset up) -> studs further in.
type Curve = (number, number) -> number
export type Options = {
	kind: string, -- a key of CFG.Kinds
	length: number, -- studs along the damage
	host: BasePart, -- what it is welded to
	parent: Instance,
	tint: Color3, -- the worn material's colour
	inside: Color3?, -- what shows through a hole in a known piece of armour
	skin: Color3, -- what shows through the hole
	quality: number,
	turn: number, -- degrees, as placed: only read to follow a Curve
	healing: boolean, -- false = it is only shown open: no thread is taken from the pool
	curve: Curve?,
	wet: string?, -- a key of CFG.Wet; nil = dry
}
export type Wound = {
	place: (rel: CFrame) -> (),
	draw: (since: number?) -> (), -- seconds since the thread reached it; nil = open
	light: (color: Color3, settle: Color3) -> (), -- a spell heals it: the thread glows in the spell's colour, then cools. Without it the thread is plain
	hide: (amount: number) -> (), -- 0 shown .. 1 hidden on this client, with the body part it sits on (first person)
	cleanup: () -> (),
	parts: number,
}
type Rest = { bone: Bone, x: number, y: number, shut: number, high: number, back: CFrame } -- back: from the piece's axes into the bone's own
type Piece = { part: MeshPart, weld: Weld, name: string, middle: Vector3, rests: { Rest } }

local Wounds = {}
local pools: { [string]: any } = {}
local lampPool: any = nil
local lampsLit = 0
local folder: Instance? = nil

local function ease(u: number): number
	return u * u * (3 - 2 * u)
end

local function span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

-- Hand sewing is never even: -1 to 1, the same for a stitch every frame.
local function uneven(index: number, salt: number): number
	return math.sin(index * 12.9898 + salt * 78.233)
end

local function lit(key: string | Color3): Color3
	return if type(key) == "string" then Theme.Color[key] else key
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------
local complete: { [string]: boolean } = {}
-- True once every mesh of a set is in the place (WoundPieceData: Set; none = the first set). Until then the drawn sheets of
-- SpellData stand in for the first set, and cuts and stabs for the marks of creatures.
function Wounds.ready(set: string?): boolean
	if not folder or not folder.Parent then
		table.clear(complete)
		folder = ReplicatedStorage:FindFirstChild(CFG.Folder)
		if not folder then return false end
	end
	local key = set or "First"
	if complete[key] then return true end
	for name, data in Data do
		if data.Set == set and not (folder :: Instance):FindFirstChild(name) then return false end
	end
	complete[key] = true
	return true
end

-- Whether the pieces of one kind of damage (a key of CFG.Kinds) are there.
function Wounds.has(kindName: string): boolean
	return Wounds.ready(CFG.Kinds[kindName].Set)
end

local function poolOf(name: string): any
	local pool = pools[name]
	if not pool then
		pool = ObjectPool.new(function(): Instance
			local part = ((folder :: Instance):FindFirstChild(name) :: MeshPart):Clone()
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
			part.CastShadow = false
			local weld = Instance.new("Weld")
			weld.Name = "Hold"
			weld.Parent = part
			return part
		end, CFG.Spare)
		pools[name] = pool
	end
	return pool
end

-- A piece at `scale`. Bones do not follow a part's size by themselves, so their resting places are scaled with it.
-- They keep the rotation they were imported with: the mesh is bound to it.
local function take(name: string, scale: Vector3, options: Options, tint: Color3, material: Enum.Material): Piece
	local data = Data[name]
	local part = poolOf(name):take() :: MeshPart
	part.Size = data.Size * scale
	part.Color = tint
	part.Material = material
	part.Transparency = 0
	local rests: { Rest } = {}
	local template = (folder :: Instance):FindFirstChild(name) :: MeshPart
	for _, entry in data.Bones or {} do
		local bone = part:FindFirstChild(entry[1]) :: Bone?
		local still = template:FindFirstChild(entry[1]) :: Bone?
		if bone and still then
			local turned = still.CFrame.Rotation
			bone.CFrame = CFrame.new((Vector3.new(entry[2], entry[3], 0) - data.Middle) * scale) * turned
			bone.Transform = CFrame.identity
			table.insert(rests, { bone = bone, x = entry[2], y = entry[3], shut = entry[4] * scale.Y, high = entry[5] * scale.Z, back = turned:Inverse() })
		end
	end
	local weld = part:FindFirstChild("Hold") :: Weld
	weld.Part0 = options.host
	weld.Part1 = part
	part.Parent = options.parent
	return { part = part, weld = weld, name = name, middle = data.Middle * scale, rests = rests }
end

local function give(piece: Piece)
	piece.weld.Part0 = nil
	piece.part.LocalTransparencyModifier = 0
	poolOf(piece.name):give(piece.part)
end

---------------------------------------------------------------------------
-- The light at the needle
---------------------------------------------------------------------------
local function takeLamp(options: Options): (Part?, Weld?)
	if options.quality < CFG.LampFrom or lampsLit >= CFG.Lamps then return nil, nil end
	lampPool = lampPool or ObjectPool.new(function(): Instance
		local part = Instance.new("Part")
		part.Name = "Needle"
		part.Shape = Enum.PartType.Ball
		part.Material = Enum.Material.Neon
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Size = Vector3.one * CFG.Needle
		local light = Instance.new("PointLight")
		light.Name = "Light"
		light.Shadows = false
		light.Range = CFG.LampRange
		light.Parent = part
		local weld = Instance.new("Weld")
		weld.Name = "Hold"
		weld.Parent = part
		return part
	end, CFG.Lamps)
	lampsLit += 1
	local part = lampPool:take() :: Part
	local weld = part:FindFirstChild("Hold") :: Weld
	weld.Part0 = options.host
	weld.Part1 = part
	part.Transparency = 1
	part.Parent = options.parent
	return part, weld
end

---------------------------------------------------------------------------
-- One wound
---------------------------------------------------------------------------
-- The seam's place and its open height above and below, at x (shares of the length) along it.
local function seamAt(seam: { { number } }, x: number): (number, number, number)
	for index = 2, #seam do
		local a, b = seam[index - 1], seam[index]
		if x <= b[1] or index == #seam then
			local k = math.clamp((x - a[1]) / (b[1] - a[1]), 0, 1)
			return a[2] + (b[2] - a[2]) * k, a[3] + (b[3] - a[3]) * k, a[4] + (b[4] - a[4]) * k
		end
	end
	return 0, 0, 0
end

-- How tall a kind of damage is, as a share of its length.
function Wounds.tall(kindName: string): number
	local kind = CFG.Kinds[kindName]
	local shape = kind and Data[kind.Edge or kind.Hole or kind.Ink]
	return if shape then shape.Size.Y / shape.Size.X else 0
end

function Wounds.new(options: Options): Wound
	local kind = CFG.Kinds[options.kind]
	local length, quality = options.length, options.quality
	local even = Vector3.one * length
	local turn = math.rad(options.turn)
	local curve: Curve = options.curve or function(): number
		return 0
	end
	-- how far the surface has fallen away under a point of the damage's own plane
	local function fall(x: number, y: number): number
		return -curve(x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
	end
	local settle: Color3 = lit(CFG.Settle)
	local color, hot, glows = settle, settle, false -- gold light belongs to Mend: a wound that heals by itself gets the plain thread
	local material: Enum.Material = kind.Material or Enum.Material.SmoothPlastic
	local wet = if options.wet then CFG.Wet[options.wet] else nil
	local inkDark = if kind.Edge then 1 else CFG.InkDark * (if wet then wet.Ink else 1)
	local skin = options.skin
	local light = 0.299 * skin.R + 0.587 * skin.G + 0.114 * skin.B
	local inkColour: Color3 = lit(CFG.Ink):Lerp(Color3.new(0, 0, 0), CFG.InkBlack.Share * math.clamp(1 - light / CFG.InkBlack.Below, 0, 0.5) * 2)
	local worn: Color3 = if wet and not kind.Material then options.tint:Lerp(Color3.new(0, 0, 0), 1 - wet.Cloth) else options.tint -- metal does not darken
	local floats: number = if wet then wet.Float else 0
	local shine: number = if wet and not kind.Material then wet.Shine else 0

	local bent: { Piece } = {} -- pieces with bones: edge and hole
	local edge = if kind.Edge then take(kind.Edge, even, options, worn:Lerp(Color3.new(1, 1, 1), kind.Lighten or 0), material) else nil
	if edge then table.insert(bent, edge) end
	if kind.Hole then table.insert(bent, take(kind.Hole, even, options, options.inside or kind.Inside or options.skin:Lerp(options.tint, CFG.HoleCloth):Lerp(Color3.new(0, 0, 0), CFG.HoleShade), Enum.Material.SmoothPlastic)) end
	local flap = if kind.Flap and quality >= CFG.FlapFrom then take(kind.Flap, even, options, worn, material) else nil
	local seam: { { number } }? = if kind.Edge then Data[kind.Edge].Seam else nil
	local rows: { { { number } } }? = if kind.Edge or kind.Ink then Data[kind.Edge or kind.Ink].Rows else nil -- several seams: one per claw or jaw
	local flapAt: { number }? = if kind.Edge then Data[kind.Edge].Flap else nil

	-- shared pieces keep nothing of the last body they were on
	for _, piece in { edge or false, flap or false } do
		if piece then piece.part.Reflectance = shine end
	end

	-- the flat ink on skin, bare or seen through the hole
	local ink: Piece? = nil
	local inkRel = CFrame.identity
	if kind.Ink and quality >= (if kind.Edge then CFG.FlapFrom else 0) then
		local share: number = kind.InkShare or 1
		ink = take(kind.Ink, Vector3.new(length * share, length * share * (kind.InkTall or 1), 1), options, if kind.Edge then CFG.InkBehindTear else skin:Lerp(inkColour, inkDark), Enum.Material.SmoothPlastic)
		if kind.Edge and not flapAt then inkRel = CFrame.new(0, 0, CFG.InkBehind * length) end -- the same claws or teeth, seen through the holes they tore
		if kind.Edge and flapAt then inkRel = CFrame.new(flapAt[1] * length, (flapAt[2] + kind.InkUp) * length, CFG.InkLift) * CFrame.Angles(0, 0, math.rad(8)) end
	end

	-- on dark skin the dark ink alone is lost a few steps away: the same marks, lighter, show under their lower side
	local rim: Piece? = nil
	if ink and kind.Set and not kind.Edge and light < CFG.InkBlack.Below and quality >= 1 then
		inkRel = CFrame.new(0, 0, CFG.RimUnder) -- the ink moves up, so the two layers never share a depth
		rim = take(kind.Ink, even, options, skin:Lerp(Color3.new(1, 1, 1), CFG.RimLight), Enum.Material.SmoothPlastic)
	end

	local stitches: { Piece } = {}
	local count = if options.healing and kind.Stitches then math.ceil((CFG.Stitches[quality] or 0) * (kind.Stitch or 1)) else 0
	if kind.Stitches then count = math.min(count, math.max(2, math.ceil(length * (kind.Stitch or 1) / CFG.StitchGap))) end
	local thin = math.clamp(length / 0.8, 0.55, 1.25) -- a small cut is sewn with a finer thread
	for _ = 1, count do
		local stitch = take("GoldStitch", even, options, color, Enum.Material.SmoothPlastic)
		stitch.part.Transparency = 1
		table.insert(stitches, stitch)
	end
	local ring = if options.healing and kind.Ring then take("GoldRing", even, options, color, Enum.Material.SmoothPlastic) else nil
	if ring then ring.part.Transparency = 1 end
	local lamp: Part?, lampWeld: Weld? = nil, nil

	local base = CFrame.identity
	local wound = { parts = #bent + #stitches + (if flap then 1 else 0) + (if ink then 1 else 0) + (if ring then 1 else 0) + (if rim then 1 else 0) } :: any

	local function bend(shut: (x: number) -> number)
		for _, piece in bent do
			for _, rest in piece.rests do
				local k = shut(rest.x)
				local moved = rest.shut * k
				-- a raised edge sinks into the surface as it meets the other one, so a closed seam is a thin line
				rest.bone.Transform = CFrame.new(rest.back * Vector3.new(0, moved, fall(rest.x * length, rest.y * length + moved) - (kind.Sink or CFG.EdgeSink) * rest.high * k))
			end
			if #piece.rests == 0 then
				-- a mesh that came in without bones still closes, all at once
				local data = Data[piece.name]
				piece.part.Size = data.Size * Vector3.new(length, length * math.max(0.04, 1 - shut(0)), length)
			end
		end
	end

	-- flat ink with bones lies down on a round head or chest; it never moves again
	for _, rest in if ink then ink.rests else {} do
		rest.bone.Transform = CFrame.new(rest.back * Vector3.new(0, 0, fall(rest.x * length, rest.y * length)))
	end
	for _, rest in if rim then rim.rests else {} do
		rest.bone.Transform = CFrame.new(rest.back * Vector3.new(0, 0, fall(rest.x * length, rest.y * length)))
	end

	local function fold(shut: number)
		if not flap or not flapAt then return end
		local x, y = flapAt[1] * length, (flapAt[2] + flapAt[3] * shut) * length
		local hinge = CFrame.new(x, y, fall(x, y) + CFG.FlapLift * length * shut) * CFrame.Angles(-CFG.FlapTurn * shut - floats * (1 - shut), 0, 0)
		flap.weld.C0 = base * hinge * CFrame.new(flap.middle)
	end

	local function open()
		bend(function(): number
			return 0
		end)
		fold(0)
		for _, piece in bent do
			piece.part.Transparency = 0
		end
		if flap then flap.part.Transparency = 0 end
		if ink then ink.part.Transparency = 0 end
		if rim then rim.part.Transparency = 0 end
		for _, stitch in stitches do
			stitch.part.Transparency = 1
		end
		if ring then ring.part.Transparency = 1 end
		if lamp then
			lamp.Transparency = 1;
			(lamp:FindFirstChild("Light") :: PointLight).Brightness = 0
		end
	end

	function wound.place(rel: CFrame)
		base = rel
		for _, piece in bent do
			piece.weld.C0 = base * CFrame.new(piece.middle)
		end
		if ink then ink.weld.C0 = base * inkRel * CFrame.new(ink.middle) end
		if rim then
			-- "down" is the body's down, whatever way the marks are turned
			rim.weld.C0 = base * CFrame.new(-math.sin(turn) * CFG.RimDown, -math.cos(turn) * CFG.RimDown, 0) * CFrame.new(rim.middle)
		end
		if ring then ring.weld.C0 = base * CFrame.new(0, 0, CFG.InkLift) end
		fold(0)
	end

	function wound.light(shine: Color3, cooled: Color3)
		if not options.healing or glows then return end
		color, settle, glows = shine, cooled, true
		hot = color:Lerp(Color3.new(1, 1, 1), CFG.HotWhite)
		lamp, lampWeld = takeLamp(options)
		if ring then ring.part.Material = Enum.Material.Neon end
	end

	function wound.draw(since: number?)
		if not since or since < 0 then
			open()
			return
		end
		local front = -0.65 + 1.3 * ease(span(since, TIME.Shut[1], TIME.Shut[2])) -- runs along the seam from one end to the other
		local function shut(x: number): number
			return ease(span(front - x, -0.025, 0.21))
		end
		bend(shut)
		if flapAt then fold(shut(flapAt[1])) end
		local gone = span(since, TIME.Gone[1], TIME.Gone[2])
		for index, piece in bent do
			-- the layer behind goes as soon as the seam is shut, or a speck of it shows between the edges
			piece.part.Transparency = if index == 2 then span(since, TIME.HoleGone[1], TIME.HoleGone[2]) else gone
		end
		if flap then flap.part.Transparency = span(since, TIME.FlapGone[1], TIME.FlapGone[2]) end
		if rim then rim.part.Transparency = span(since, 0, TIME.Shut[1] + 0.1) end
		if ink then
			local closed = span(since, TIME.Shut[1], TIME.Shut[2])
			if kind.Edge then
				ink.part.Transparency = span(since, 0, TIME.Shut[2] / 2)
			else
				-- bare skin: the line pales into a faint scar, then nothing
				ink.part.Color = skin:Lerp(inkColour, inkDark * (1 - closed)):Lerp(Color3.new(1, 1, 1), CFG.Scar * closed)
				ink.part.Transparency = 0.45 * closed + 0.55 * span(since, TIME.Sink[1], TIME.Sink[2])
			end
		end

		local cooled, sunk = span(since, TIME.Cool[1], TIME.Cool[2]), ease(span(since, TIME.Sink[1], TIME.Sink[2]))
		local flash = math.max(0, 1 - math.abs(since - TIME.Flash) / TIME.FlashWide)
		-- it cools from the pale peak: straight from gold to verdigris would pass through olive
		local shade = color:Lerp(hot, if since > TIME.Flash then 1 else math.max(flash, 0.3 * (1 - span(since, 0.5, TIME.Flash)))):Lerp(settle, cooled)
		local head = 1 - (1 - span(since, 0, TIME.Run)) ^ 3
		local tipX, tipY = 0, 0
		for index, stitch in stitches do
			local at = (index - 0.5) / count
			local x = (at - 0.5) * CFG.StitchSpread
			local y, up, down = 0, kind.Reach or 0.05, kind.Reach or 0.05
			if rows then
				-- the needle goes from seam to seam as it runs along; each holds its own share of the stitches
				local row = rows[(index - 1) % #rows + 1]
				x = row[1][1] + (row[#row][1] - row[1][1]) * (math.floor((index - 1) / #rows) + 0.5) / math.ceil(count / #rows)
				y, up, down = seamAt(row, x)
			elseif seam then
				y, up, down = seamAt(seam, x)
			end
			local k = shut(x)
			local over: number = kind.Over or CFG.StitchOver
			local top, bottom = up * (1 - k) + over, down * (1 - k) + over
			local tall = (top + bottom) * length * (1 + CFG.StitchVary * uneven(index, 1))
			local middle = (y + (top - bottom) / 2) * length
			if head * count >= index - 1 then tipX, tipY = x * length, middle + tall * (0.5 - (head * count - index + 1)) * (if index % 2 == 0 then -1 else 1) end
			local laid = span(head * count, index - 1, index)
			local part = stitch.part
			part.Transparency = if laid <= 0 then 1 else sunk
			if laid > 0 and sunk < 1 then
				local size = Data.GoldStitch.Size
				-- it grows over the gap behind the needle, stands loose, then lies tight on the closed seam
				local proud = (0.35 + 0.65 * (1 - k)) * (1 - 0.7 * sunk)
				local high = math.max(size.Z * tall * proud, CFG.StitchThick)
				part.Size = Vector3.new(CFG.StitchWide * thin, size.Y * tall * laid, high)
				part.Color = shade
				part.Material = if glows and cooled < 0.6 then Enum.Material.Neon else Enum.Material.SmoothPlastic
				stitch.weld.C0 = base * CFrame.new(x * length, middle, fall(x * length, middle) + high / 2 - CFG.SinkDeep * sunk) * CFrame.Angles(0, 0, -math.rad(CFG.StitchLean * (1 + uneven(index, 2))))
			end
		end

		if ring then
			-- drawn together over a bruise: the dark goes with it
			local pull = ease(span(since, TIME.Ring[1], TIME.Ring[2]))
			local wide = length * (if kind.RingTo then kind.RingFrom + (kind.RingTo - kind.RingFrom) * pull else math.max(0.06, 1.1 * (1 - pull)))
			local size = Data.GoldRing.Size
			ring.part.Size = Vector3.new(size.X * wide, size.Y * wide, size.Z * length * 0.5)
			ring.part.Color = shade
			ring.part.Transparency = 1 - span(since, 0, 0.12) * (1 - span(since, TIME.Ring[2] - 0.1, TIME.Ring[2] + 0.05))
		end

		if lamp and lampWeld then
			local sewing = since < TIME.Run and #stitches > 0
			lamp.Color = hot
			lamp.Transparency = if sewing then CFG.NeedleSoft else 1
			lampWeld.C0 = base * CFrame.new(tipX, tipY, fall(tipX, tipY) + CFG.NeedleUp)
			local light = lamp:FindFirstChild("Light") :: PointLight
			light.Color = color
			-- one soft swell as it closes, no flicker
			light.Brightness = CFG.LampLight * (span(since, 0, 0.1) * (1 - span(since, TIME.Flash - 0.05, TIME.Flash + 0.3)) * 0.5 + flash * 0.5)
		end
	end

	function wound.hide(amount: number)
		for _, list in { bent, stitches } do
			for _, piece in list do
				piece.part.LocalTransparencyModifier = amount
			end
		end
		for _, piece in { flap or false, ink or false, rim or false, ring or false } do
			if piece then piece.part.LocalTransparencyModifier = amount end
		end
	end

	function wound.cleanup()
		for _, piece in bent do
			give(piece)
		end
		for _, stitch in stitches do
			give(stitch)
		end
		if flap then give(flap) end
		if ink then give(ink) end
		if rim then give(rim) end
		if ring then give(ring) end
		if lamp and lampWeld then
			lampWeld.Part0 = nil
			lampPool:give(lamp)
			lampsLit -= 1
			lamp = nil
		end
		table.clear(bent)
		table.clear(stitches)
		flap, ink, rim, ring = nil, nil, nil, nil
	end

	return wound
end

-- Fills the pools ahead of the first fight, one piece at a time: later(make) runs make whenever there is time for it.
function Wounds.warm(later: (() -> ()) -> ())
	if not Wounds.ready() then return end
	for name, count in CFG.Warm do
		for _ = 1, count do
			later(function()
				poolOf(name):fill(1)
			end)
		end
	end
end

function Wounds.pooled(): number
	local total = if lampPool then lampPool:size() else 0
	for _, pool in pools do
		total += pool:size()
	end
	return total
end

return Wounds
