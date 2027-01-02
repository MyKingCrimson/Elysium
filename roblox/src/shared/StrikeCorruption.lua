--!strict
-- Purpose: Amaria's corruption strike as a heavy one (client): every swing is a pale sheet ruled with straight wine lines, every hit leaves one more line on the struck one, and when the last blow finds them ruled it grants one of her five wishes: to have her back, to be held, to be known, to be seen, to rest.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install); numbers in StrikeComboData.corruptionHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), wishOf(attacker), install(kit, helpers), stats(), stop(). Looks only: nothing here moves, holds or hurts anyone; what a wish does to a fighter is the server's (not built yet). The wish is the attribute row.Attribute on the attacker, else on the workspace.

local Players = game:GetService("Players")

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local AWAY = CFrame.new(0, -500, 0)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }
type Line = { limb: BasePart, link: any }
type Twin = { model: Model, parts: { BasePart }, source: { BasePart }, whole: boolean, at: Vector3, record: { { CFrame } }, struck: number, shown: number, colour: number, lines: { Line } }
type Stand = { cut: any, twin: Twin?, foe: Vector3, aside: number? } -- where the struck one stood; degrees round them that it steps aside
type Mark = { target: Model, root: BasePart, attacker: Model?, away: Vector3, hits: number, last: number, lines: { Line }, stands: { Stand }, wish: string?, ends: number?, plucked: number, copies: { Twin }, share: number, over: boolean, place: any?, ruled: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local before = StrikeHeavy.before
local lerp, unit, after, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.after, StrikeHeavy.between
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeCorruption = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}
local spare: { [Model]: { Twin } } = setmetatable({}, { __mode = "k" }) :: any -- copies of a fighter that wait for their next strike

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Up, a while whole, and down again: 0 to 1 to 0.
local function breath(t: number, up: number, holds: number, down: number): number
	return smooth(t / up) * (1 - smooth((t - up - holds) / down))
end

local function mine(body: Model?): boolean
	local me = Players.LocalPlayer
	return body ~= nil and me ~= nil and me.Character == body
end

---------------------------------------------------------------------------
-- The lines on a body: level, and the same lines over every limb, as if it had been ruled standing. They never wave; struck, they swing like a string
---------------------------------------------------------------------------
local function ruled(limb: BasePart, row: any, picture: string): Line
	return { limb = limb, link = kit.takeLink(kit.image(picture), WHITE, 0, row.Lines.Z, 1) }
end

-- from, to = which lines (counted down from a point high over them), nil = all. pluck = how far they swing, in gaps.
local function rule(row: any, line: Line, middle: Vector3, from: number?, to: number?, swing: number, alpha: number)
	local L = row.Lines
	local beam, limb = line.link.beam, line.limb
	local camera = workspace.CurrentCamera
	if alpha >= 1 or not camera or limb.Parent == nil then
		beam.Enabled = false
		return
	end
	local frame, half = limb.CFrame, limb.Size / 2
	local axis = frame.YVector
	local a, b = frame.Position + axis * half.Y, frame.Position - axis * half.Y
	local eye = middle + UP * L.Over
	local d0, d1 = (a - eye).Magnitude / L.Gap, (b - eye).Magnitude / L.Gap
	-- a limb held level lies along its lines: they are ruled across it instead
	if math.abs(d1 - d0) < half.Y / L.Gap then
		local centre, step = (d0 + d1) / 2, half.Y / L.Gap * (if d1 < d0 then -1 else 1)
		d0, d1 = centre - step, centre + step
	end
	if d1 < d0 then a, b, d0, d1 = b, a, d1, d0 end
	if from and to then
		local lo, hi = math.max(d0, from), math.min(d1, to)
		if hi - lo < 0.05 then
			beam.Enabled = false
			return
		end
		a, b = a:Lerp(b, (lo - d0) / (d1 - d0)), a:Lerp(b, (hi - d0) / (d1 - d0))
		d0, d1 = lo, hi
	end
	local x = unit(b - a, -UP)
	local side = unit(x:Cross(camera.CFrame.Position - (a + b) / 2), frame.XVector)
	line.link.a0.WorldCFrame, line.link.a1.WorldCFrame = CFrame.fromMatrix(a, x, side), CFrame.fromMatrix(b, x, side)
	-- as wide as the limb looks from here, so that no line stands out beside it
	local wide = 0.92 * (half.X * 2 * math.abs(frame.XVector:Dot(side)) + half.Z * 2 * math.abs(frame.ZVector:Dot(side)))
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = wide, wide
	beam.TextureLength = d1 - d0
	beam:SetTextureOffset((d0 + swing) % 1)
	beam.Transparency = NumberSequence.new(alpha)
	beam.Enabled = true
end

local function limbsOf(row: any, body: Model, most: number): { BasePart }
	local found: { BasePart } = {}
	for _, name in row.Limbs do
		local limb = body:FindFirstChild(name)
		if limb and limb:IsA("BasePart") and #found < most then table.insert(found, limb) end
	end
	return found
end

---------------------------------------------------------------------------
-- A copy of a fighter. Bare: the limbs and the weapon, pale and without a face. Whole: everything they wear, in their own colours
---------------------------------------------------------------------------
local function copyOf(row: any, body: Model, whole: boolean): Twin?
	local T = row.Twin
	local tip = body:FindFirstChild("TrailTip", true)
	local held = tip and tip:FindFirstAncestorWhichIsA("Model")
	if held == body then held = nil end
	local source: { BasePart } = {}
	local function add(d: Instance?)
		if d and d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 and #source < T.Parts and not table.find(source, d) then table.insert(source, d) end
	end
	-- the limbs that are ruled come first
	for _, name in row.Limbs do add(body:FindFirstChild(name)) end
	for _, name in row.Ends do add(body:FindFirstChild(name)) end
	if whole then
		for _, d in body:GetDescendants() do
			if not (held and d:IsDescendantOf(held)) then add(d) end
		end
	elseif held then
		for _, d in held:GetDescendants() do add(d) end
	end
	if #source == 0 then return nil end
	local kept = spare[body]
	for i, old in kept or {} do
		if old.whole ~= whole then continue end
		table.remove(kept, i)
		-- another weapon or other clothes since then: that copy is out of date
		local same = #old.source == #source
		for k, part in source do same = same and old.source[k] == part end
		if same then return old end
		old.model:Destroy()
		break
	end
	local model = Instance.new("Model")
	model.Name = "StrikeTwin"
	local parts: { BasePart } = {}
	for i, from in source do
		local part = from:Clone() :: BasePart
		for _, d in part:GetChildren() do
			if not (d:IsA("DataModelMesh") or (whole and (d:IsA("Decal") or d:IsA("SurfaceAppearance")))) then d:Destroy() end
		end
		part.Name = "StrikeTwinPart"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		if not whole then
			part.Material = Enum.Material.SmoothPlastic
			if part:IsA("MeshPart") then part.TextureID = "" end
		end
		part.Parent = model
		parts[i] = part
	end
	return { model = model, parts = parts, source = source, whole = whole, at = Vector3.zero, record = {}, struck = 1, shown = 0, colour = -1, lines = {} }
end

local function keep(body: Model, twin: Twin)
	for _, line in twin.lines do kit.giveAll({ line.link }) end
	twin.lines, twin.record, twin.colour, twin.shown = {}, {}, -1, 0
	twin.model.Parent = nil
	local kept = spare[body] or {}
	spare[body] = kept
	table.insert(kept, twin)
end

local function snapshot(twin: Twin)
	local frames = {}
	for i, part in twin.source do frames[i] = part.CFrame end
	table.insert(twin.record, frames)
end

-- shown 0..1; dark 0..1 while they hold their breath
local function pose(row: any, twin: Twin, frame: number, shown: number, dark: number, swing: number, move: CFrame?)
	if shown <= 0.01 then
		if twin.shown > 0 then twin.model.Parent = nil end
		twin.shown = 0
		for _, line in twin.lines do line.link.beam.Enabled = false end
		return
	end
	local frames = twin.record[math.clamp(math.floor(frame + 0.5), 1, #twin.record)]
	if not frames then return end
	if move then
		local moved = table.create(#frames)
		for i, at in frames do moved[i] = move * at end
		frames = moved
	end
	if twin.shown == 0 then twin.model.Parent = kit.host.folder() end
	workspace:BulkMoveTo(twin.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if math.abs(shown - twin.shown) > 0.02 or math.abs(dark - twin.colour) > 0.05 then
		local T = row.Twin
		local tint = T.Pale:Lerp(T.Dark, math.max(T.Matt, dark)) -- never white, not in the blow either
		if kit.isNight() then tint = tint:Lerp(Color3.new(), T.Night) end
		for _, part in twin.parts do
			part.Transparency = 1 - shown
			if not twin.whole then part.Color = tint end
		end
		twin.shown, twin.colour = shown, dark
	end
	local middle = if move then move * twin.at else twin.at
	for _, line in twin.lines do rule(row, line, middle, nil, nil, swing, 1 - shown) end
end

-- Keeps every movement of the one who strikes, from the first moment of the swing until it is over, so that a copy can make it again.
local function film(row: any, s: any)
	local T = row.Twin
	local twin = copyOf(row, s.body, false)
	if not twin then return end
	s.twin = twin
	local t0, last, over = os.clock(), 0, nil :: number?
	kit.host.run({
		step = function(now: number): boolean
			if s.done and not over then over = now end
			if now - last >= T.Every and #twin.record < T.Most and not (over and now - over > T.After) then
				last = now
				snapshot(twin)
			end
			return now - t0 < T.Gives and not (over and now - over > T.Waits)
		end,
		done = function()
			if not s.stands then keep(s.body, twin) end -- it hit nobody
		end,
	})
end

---------------------------------------------------------------------------
-- Slips: flat pieces in one pool, for the wishes that open, copy or lay down a body. place(i, t) = frame, size, transparency
---------------------------------------------------------------------------
type Slip = { part: Part, face: Decal, backs: Decal }
local slips: any = nil
local slipsOut = 0

local function newSlip(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeSlip"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	for _, side in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local decal = Instance.new("Decal")
		decal.Name = if side == Enum.NormalId.Front then "Face" else "Lines"
		decal.Face = side
		decal.Parent = part
	end
	return part
end

type Piece = { colour: Color3, face: string?, back: string?, place: (t: number) -> (CFrame, Vector3, number) }

local function lay(row: any, pieces: { Piece }, lives: number)
	local most = row.Slips.Most[kit.host.level()]
	if not slips then slips = kit.pool(newSlip, row.Slips.Most[3]) end
	local used: { { part: Part, piece: Piece, clear: number } } = {}
	for _, piece in pieces do
		if slipsOut >= most then break end
		local part = slips:take() :: Part
		slipsOut += 1
		part.Color = if kit.isNight() then piece.colour:Lerp(Color3.new(), row.Twin.Night) else piece.colour
		local face, back = part:FindFirstChild("Face") :: Decal, part:FindFirstChild("Lines") :: Decal
		face.Texture, back.Texture = piece.face or "", piece.back or ""
		part.Parent = kit.host.folder()
		table.insert(used, { part = part, piece = piece, clear = -1 })
	end
	if #used == 0 then return end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= lives then return false end
			local parts, frames = table.create(#used), table.create(#used)
			for i, u in used do
				local frame, size, clear = u.piece.place(t)
				parts[i], frames[i] = u.part, if clear >= 1 then AWAY else frame
				if (u.part.Size - size).Magnitude > 0.02 then u.part.Size = size end
				if math.abs(u.clear - clear) > 0.02 then
					u.clear = clear
					u.part.Transparency = clear
					for _, d in u.part:GetChildren() do (d :: Decal).Transparency = clear end
				end
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			return true
		end,
		done = function()
			for _, u in used do
				slips:give(u.part)
				slipsOut -= 1
			end
		end,
	})
end

-- The body itself goes dark, and comes back.
local function darken(row: any, body: Model, colour: Color3, most: number, up: number, holds: number, down: number)
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeCorruption"
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.OutlineTransparency = 1
	end
	light.FillColor, light.FillTransparency = colour, 1
	light.Adornee = body
	light.Parent = kit.host.folder()
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			light.FillTransparency = 1 - most * breath(t, up, holds, down)
			return t < up + holds + down and body.Parent ~= nil
		end,
		done = function()
			light.Adornee = nil
			light.FillTransparency = 1
			table.insert(lights, light)
		end,
	})
end

---------------------------------------------------------------------------
-- To be known: every limb opens along its edges like a box that is unfolded. There is nothing in it
---------------------------------------------------------------------------
local SIDES = { { Vector3.zAxis, Vector3.xAxis }, { -Vector3.zAxis, -Vector3.xAxis }, { Vector3.xAxis, -Vector3.zAxis }, { -Vector3.xAxis, Vector3.zAxis } } -- a side, and the edge it hangs on

local function known(row: any, m: Mark)
	local K = row.Known
	local pieces: { Piece } = {}
	for i, limb in limbsOf(row, m.target, K.Limbs[kit.host.level()]) do
		for _, side in SIDES do
			local out, edge = side[1], side[2]
			table.insert(pieces, {
				colour = limb.Color:Lerp(row.Twin.Pale, K.Pale), back = kit.image("WishSheet"),
				place = function(t: number): (CFrame, Vector3, number)
					local half = limb.Size / 2
					local wide = math.abs(edge:Dot(half)) * 2
					local open = breath(t - 0.006 * i, K.Opens, K.Holds, K.Closes)
					local far = if out.Z < 0 then K.Front else K.Turn
					local hinge = limb.CFrame * CFrame.new(out * (math.abs(out:Dot(half)) + 0.03) + edge * (wide / 2))
					-- a frame whose front looks out, turned about the edge
					local turn = CFrame.fromMatrix(Vector3.zero, edge, UP, edge:Cross(UP)) -- its x runs to the hinge
					local sign = if (-edge:Cross(UP)):Dot(out) > 0 then 1 else -1
					return hinge * turn * CFrame.Angles(0, sign * math.rad(far) * open, 0) * CFrame.new(-wide / 2, 0, 0), Vector3.new(wide * 0.98, half.Y * 2 * 0.96, K.Thick), if open <= 0.01 then 1 else 0
				end,
			})
		end
	end
	lay(row, pieces, K.Opens + K.Holds + K.Closes + 0.1)
	darken(row, m.target, row.Hollow, K.Dark, K.Opens, K.Holds, K.Closes)
end

---------------------------------------------------------------------------
-- To be seen: four whole fronts of them step out, one to every side; the faces stay
---------------------------------------------------------------------------
local function seen(row: any, m: Mark)
	local S = row.Seen
	local head = m.target:FindFirstChild("Head")
	local face: string? = nil
	if head then
		for _, d in head:GetChildren() do
			if d:IsA("Decal") and d.Face == Enum.NormalId.Front and d.Texture ~= "" then face = d.Texture end
		end
	end
	-- whole people, as they are at this moment and as they move on; their own body is the fourth, and stays where it is
	local out = m.copies
	m.copies = {}
	local t0 = os.clock()
	for k, twin in out do
		twin.record = { table.create(#twin.parts) }
		for i = 1, row.Twin.Ruled[kit.host.level()] do
			if twin.parts[i] then table.insert(twin.lines, ruled(twin.parts[i], row, "WishLine")) end
		end
	end
	if #out > 0 then
		kit.host.run({
			step = function(now: number): boolean
				local t = now - t0
				if t >= S.Out + S.Holds + S.Back or m.root.Parent == nil then return false end
				local far = S.Far * breath(t, S.Out, S.Holds, S.Back)
				local home = m.root.CFrame
				for k, twin in out do
					local move = home * CFrame.Angles(0, math.pi / 2 * k, 0) * CFrame.new(0, 0, -far) * home:Inverse()
					local frames = twin.record[1]
					for i, part in twin.source do frames[i] = move * part.CFrame end
					twin.at = (move * home).Position
					pose(row, twin, 1, smooth((far - 0.25) / 0.5), 0, 0.05 * math.sin(now * row.Lines.Pitch))
				end
				return true
			end,
			done = function()
				for _, twin in out do keep(m.target, twin) end
			end,
		})
	end
	if not (head and head:IsA("BasePart")) then return end
	-- a face on every side of the head, a little while longer
	local faces: { Piece } = {}
	for k = 1, 3 do
		local turn = CFrame.Angles(0, math.pi / 2 * k, 0)
		table.insert(faces, {
			colour = head.Color, face = face,
			place = function(t: number): (CFrame, Vector3, number)
				local size = head.Size
				local deep = if k == 2 then size.Z / 2 else size.X / 2
				return head.CFrame * turn * CFrame.new(0, 0, -deep - S.Lies), Vector3.new(size.X * 0.96, size.Y * 0.94, 0.06), if t < S.Out + S.Holds then 1 else smooth((t - S.Faces + 0.25) / 0.25)
			end,
		})
	end
	lay(row, faces, S.Faces)
end

---------------------------------------------------------------------------
-- To rest: they lie down behind themselves, flat as a shadow, and what still stands there is dark
---------------------------------------------------------------------------
local function rest(row: any, m: Mark, foot: Vector3, normal: Vector3)
	local R = row.Rest
	local right = unit(m.away:Cross(UP), Vector3.xAxis)
	local pieces: { Piece } = {}
	for _, limb in limbsOf(row, m.target, R.Limbs[kit.host.level()]) do
		local from = m.root.CFrame:PointToObjectSpace(limb.Position)
		local long = (from.Y + 3) * R.Long
		-- it lies on its back: what was up points away from the one who struck
		local x = unit(right - normal * right:Dot(normal), right)
		local y = normal:Cross(x)
		if y:Dot(m.away) < 0 then x, y = -x, -y end
		table.insert(pieces, {
			colour = limb.Color:Lerp(row.Twin.Pale, R.Pale), face = kit.image("WishSheet"), back = kit.image("WishSheet"),
			place = function(t: number): (CFrame, Vector3, number)
				local down = breath(t, R.Falls, R.Lies, R.Rises)
				local at = foot + x * from.X + y * ((long + 0.4) * down + 0.1) + normal * (0.1 + 0.01 * math.abs(from.X))
				return CFrame.fromMatrix(at, x, y), Vector3.new(limb.Size.X, math.max(0.1, limb.Size.Y * R.Long * down), 0.08), 1 - math.min(1, down * 2)
			end,
		})
	end
	lay(row, pieces, R.Falls + R.Lies + R.Rises)
	darken(row, m.target, row.Hollow, R.Dark, R.Falls, R.Stands, R.Back)
end

---------------------------------------------------------------------------
-- To be held: on the struck one's own screen the place itself bends up round them, like the inside of a ball. Everyone else sees lines that close in on the ground
---------------------------------------------------------------------------
type Tile = { part: BasePart, flat: CFrame, way: Vector3, far: number, own: boolean, size: number, line: any?, walls: { { link: any, a: Vector3, b: Vector3 } } }
type Place = { foot: Vector3, tiles: { Tile }, due: { { way: Vector3, far: number, wide: number, layer: number } }, parts: { BasePart } }
local tilePool: any = nil

local function newTile(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeTile"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	return part
end

-- How far along the ball something lies that stands so far away: what is near stays, what is far is drawn in, and the sky stays open.
local function drawnIn(H: any, far: number): number
	local most = H.Radius * H.Reach
	return most * (1 - math.exp(-far / most))
end

-- What stands and lies round them is looked up a little at a time while the lines gather, so that the last blow costs nothing.
local function survey(row: any, m: Mark, foot: Vector3): Place
	local H = row.Held
	local q = kit.host.level()
	local place: Place = { foot = foot, tiles = {}, due = {}, parts = {} }
	local far, ring = H.From, 0
	while far < H.Radius * H.Edge do
		ring += 1
		local round = math.max(5, math.ceil(2 * math.pi * H.Radius * math.sin(math.min((far + H.Tile[q] / 2) / H.Radius, math.pi / 2)) / H.Tile[q]))
		for i = 1, round do
			local a = 2 * math.pi * (i + 0.5 * (ring % 2)) / round
			table.insert(place.due, { torn = (i * 3 + ring) % H.Torn == 0, way = Vector3.new(math.cos(a), 0, math.sin(a)), far = far, wide = 2 * H.Radius * math.sin(math.min((far + H.Tile[q] / 2) / H.Radius, math.pi / 2)) * math.tan(math.pi / round), layer = (i % 2) * 0.03 + (ring % 2) * 0.06 })
		end
		far += H.Tile[q]
	end
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances = { m.target, m.attacker or m.target, kit.host.folder() }
	filter.MaxParts = H.Search
	-- the houses, trees and stones that are biggest to the eye
	local looks: { [BasePart]: number } = {}
	local camera = workspace.CurrentCamera
	local look = unit((if camera then camera.CFrame.LookVector else m.away) * FLAT, m.away)
	for _, part in workspace:GetPartBoundsInRadius(foot, H.Sees, filter) do
		local size = part.Size.Magnitude
		local off = ((part.Position - foot) * FLAT).Magnitude
		if part.Anchored and part.Transparency < 0.3 and size > H.Sizes[1] and size < H.Sizes[2] and part.Position.Y + part.Size.Y / 2 > foot.Y + 0.6 and off > H.From - 1 and part.Position.Y - part.Size.Y / 2 < foot.Y + H.Foot then
			looks[part] = size / off * (1 + 0.9 * look:Dot(unit((part.Position - foot) * FLAT, look))) -- what they are looking at first
			table.insert(place.parts, part)
		end
	end
	table.sort(place.parts, function(a: BasePart, b: BasePart): boolean return looks[a] < looks[b] end)
	while #place.parts > H.Copies[q] do table.remove(place.parts, 1) end
	return place
end

-- The lines run over a wall where the wall is: between the points that a level row of looks from the struck one meets on it.
local function wall(row: any, m: Mark, place: Place, tile: Tile, from: BasePart)
	local H = row.Held
	local wide = math.max(from.Size.X, from.Size.Z) / 2
	local centre = from.Position
	local across = tile.way:Cross(UP)
	for level = 1, H.Walls[kit.host.level()] do
		local eye = place.foot + UP * (level * H.Apart - 0.6)
		local first: Vector3?, last: Vector3?, face: Vector3? = nil, nil, nil
		local function close()
			if first and last and face and (last - first).Magnitude > 1.5 then
				table.insert(tile.walls, { link = kit.takeLink("", H.Ink, 0, 0.1, 1), a = tile.flat:PointToObjectSpace(first + face * 0.15), b = tile.flat:PointToObjectSpace(last + face * 0.15) })
			end
			first, last, face = nil, nil, nil
		end
		for k = -H.Looks, H.Looks do
			local aim = (centre + across * (wide * k / H.Looks) - eye) * FLAT
			local hit = kit.host.ray(eye, aim * 1.3, { kit.host.folder(), m.target, m.attacker or m.target })
			local there = hit and hit.Instance == from and math.abs(hit.Normal.Y) < 0.3
			if not there or (face and face:Dot(hit.Normal) < 0.97) then close() end
			if there then
				first, last, face = first or hit.Position, hit.Position, hit.Normal
			end
		end
		close()
	end
end

local function gather(row: any, m: Mark, place: Place)
	local H = row.Held
	if not tilePool then tilePool = kit.pool(newTile, H.Pool) end
	local folder = kit.host.folder()
	local left = H.Each
	while left > 0 and #place.due > 0 do
		left -= 1
		local spot = table.remove(place.due) :: any
		local at = place.foot + spot.way * spot.far
		local hit = kit.host.ray(at + UP * 14, -UP * 30, { folder, m.target, m.attacker or m.target })
		if not hit then continue end
		local part = tilePool:take() :: Part
		part.Color = if hit.Instance:IsA("Terrain") then workspace.Terrain:GetMaterialColor(hit.Material) else hit.Instance.Color
		part.Material = hit.Material
		local long = H.Tile[kit.host.level()]
		part.Size = Vector3.new(spot.wide * 1.04, 0.3, long * 1.06)
		-- the lines on the ground: across the tile, so that they close into rings round them, and tear where the ground does
		local line = if spot.torn then nil else kit.takeLink(kit.image("WishLine"), WHITE, 0, 0.05, 1)
		if line then
			line.beam.FaceCamera = false
			line.beam.Width0, line.beam.Width1 = spot.wide * 0.94, spot.wide * 0.94
			line.beam.Transparency = NumberSequence.new(0)
			line.beam.TextureLength = math.max(1, math.floor(long / H.Gap + 0.5))
		end
		table.insert(place.tiles, { part = part, flat = CFrame.fromMatrix(at + UP * (spot.layer - 0.15), spot.way:Cross(UP), UP), way = spot.way, far = spot.far, own = true, size = 1, line = line, walls = {} })
	end
	if left > 0 and #place.parts > 0 and #place.due == 0 then
		local from = table.remove(place.parts) :: BasePart -- one copy in a frame, the biggest first
		if from.Parent == nil then return end
		local part = from:Clone() :: BasePart?
		if not part then return end
		for _, d in part:GetChildren() do
			if not (d:IsA("DataModelMesh") or d:IsA("SurfaceAppearance") or d:IsA("Decal")) then d:Destroy() end
		end
		part.Name = "StrikeTileCopy"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local to = (from.Position - place.foot) * FLAT
		local size = math.clamp(drawnIn(H, to.Magnitude) / math.max(to.Magnitude, 1), 0.4, 1)
		part.Size = from.Size * size
		local tile: Tile = { part = part, flat = from.CFrame, way = unit(to, Vector3.xAxis), far = to.Magnitude, own = false, size = size, line = nil, walls = {} }
		table.insert(place.tiles, tile)
		if from.Size.Y > H.Tall then wall(row, m, place, tile, from) end
	end
end

local function leave(place: Place)
	for _, tile in place.tiles do
		if tile.line then kit.giveAll({ tile.line }) end
		for _, w in tile.walls do kit.giveAll({ w.link }) end
		if tile.own then tilePool:give(tile.part) else tile.part:Destroy() end
	end
	table.clear(place.tiles)
end

local function held(row: any, m: Mark, place: Place)
	local H = row.Held
	m.place = nil
	local t0 = os.clock()
	local folder = kit.host.folder()
	for _, tile in place.tiles do tile.part.Parent = folder end
	local long = H.Tile[kit.host.level()] * 0.5
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= H.Bends + H.Holds + H.Opens then return false end
			local camera = workspace.CurrentCamera
			if not camera then return true end
			local bend = breath(t, H.Bends, H.Holds, H.Opens)
			local R = H.Radius / math.max(bend, 0.02)
			local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
			local tug = CFrame.new(0, 0, 0.1 * math.exp(-t / 0.15) * math.sin(t * row.Lines.Pitch)) -- the lines on the ground are plucked too
			local parts, frames = table.create(#place.tiles), table.create(#place.tiles)
			for i, tile in place.tiles do
				local far = if tile.own then tile.far else lerp(tile.far, drawnIn(H, tile.far), bend)
				local a = far / R
				local at = place.foot + tile.way * (R * math.sin(a)) + UP * (R * (1 - math.cos(a)))
				-- the frame of the ground there, flat and bent
				local x = tile.way:Cross(UP)
				local flat = CFrame.fromMatrix(place.foot + tile.way * tile.far, x, UP)
				local bent = CFrame.fromMatrix(at, x, UP * math.cos(a) - tile.way * math.sin(a))
				local own = flat:Inverse() * tile.flat
				if tile.size < 1 then own = own.Rotation + own.Position * tile.size end
				local frame = bent * own
				parts[i] = tile.part
				-- nothing of it ever stands between them and their own eye
				local there = bend >= 0.04 and (at - eye):Dot(look) > 3
				frames[i] = if there then frame else AWAY
				if tile.line then
					local link = tile.line
					link.beam.Enabled = there
					if there then
						local on = frame * CFrame.new(0, 0.2, 0) * tug
						link.a0.WorldCFrame = CFrame.fromMatrix(on * Vector3.new(0, 0, -long), on.ZVector, on.XVector)
						link.a1.WorldCFrame = CFrame.fromMatrix(on * Vector3.new(0, 0, long), on.ZVector, on.XVector)
					end
				end
				for _, w in tile.walls do
					w.link.beam.Enabled = there
					if there then
						local a0, a1 = frame * (w.a * tile.size), frame * (w.b * tile.size)
						local way = unit(a1 - a0, x)
						w.link.a0.WorldCFrame, w.link.a1.WorldCFrame = CFrame.fromMatrix(a0, way, StrikeHeavy.aside(way)), CFrame.fromMatrix(a1, way, StrikeHeavy.aside(way))
						w.link.beam.Transparency = NumberSequence.new(0)
						w.link.beam.Width0, w.link.beam.Width1 = H.Thick, H.Thick
					end
				end
			end
			if #parts > 0 then workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged) end
			return true
		end,
		done = function() leave(place) end,
	})
end

---------------------------------------------------------------------------
-- The mark, from the first line to the last
---------------------------------------------------------------------------
-- The wish a fighter's strikes grant: their own attribute, else the place's, else the first.
function StrikeCorruption.wishOf(row: any, attacker: Model?): string
	local own = attacker and attacker:GetAttribute(row.Attribute) or workspace:GetAttribute(row.Attribute)
	return if type(own) == "string" and table.find(row.Wishes, own) then own else row.Wishes[1]
end

-- How much of a standing swing is left before the two who fight, their hands and the weapon that is raised again, so that the next blow can be read.
local function veil(row: any, attacker: Model?, m: Mark): (p: Vector3) -> number
	local V = row.Stand
	local reads = StrikeHeavy.reads(V, attacker)
	return function(p: Vector3): number
		if m.ends then return 1 end
		local clear = smooth((os.clock() - m.last - V.Calm) / 0.1)
		if clear <= 0 then return 1 end
		return lerp(1, before(V, m.root.Position + UP * 0.6, p, V.Sight) * reads(p), clear)
	end
end

-- How a copy throws its whole body into the blow: turned back against the cut (back 0..1, below 0 = past it), then a step towards the struck one (step 0..1).
local function wound(row: any, foe: Vector3, cut: any, twin: Twin, back: number, step: number): CFrame
	local B = row.Back
	local tips = cut.tips
	local first, last = tips[1], tips[#tips]
	local turn = 0
	if first and last then
		local level = ((first - twin.at) * FLAT):Cross((last - twin.at) * FLAT).Y
		turn = -math.sign(level) * math.rad(B.Turns) * back
	end
	local way = unit((foe - twin.at) * FLAT, Vector3.xAxis)
	return CFrame.new(twin.at + way * (B.Steps * step - 0.5 * math.max(0, back))) * CFrame.Angles(0, turn, 0) * CFrame.new(-twin.at)
end

-- Where the one who strikes still stands there, their copies step out to both sides of the struck one, and their swings with them: so they never cover each other, and every blow reaches.
local function sides(row: any, m: Mark)
	local from = if m.attacker then kit.rootOf(m.attacker) else nil
	local n = 0
	for _, stand in m.stands do
		if not stand.twin then
			if row.Twin.Count[kit.host.level()] > 0 then stand.cut.held = false end -- more swings than copies: these are let go
		elseif from and ((from.Position - stand.twin.at) * FLAT).Magnitude < row.Back.Clear then
			n += 1
			stand.aside = row.Back.Aside[n]
		end
	end
end

local function steppedAside(m: Mark, stand: Stand, k: number, room: number): CFrame
	local shift = (m.root.Position - stand.foe) * FLAT
	local back = if stand.twin then (stand.twin.at - stand.foe) * FLAT else Vector3.zero
	return CFrame.new(stand.foe + shift * k) * CFrame.Angles(0, math.rad(stand.aside or 0) * k, 0) * CFrame.new(unit(back, Vector3.zero) * (math.max(0, room - back.Magnitude) * k) - stand.foe)
end

local function attend(row: any, m: Mark)
	local L, T = row.Lines, row.Twin
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local struck = false
	local quiet = 0
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local e = if m.ends then now - m.ends else -1
			local going = if m.ends then smooth((e - L.Stays) / L.Leaves) else smooth((now - m.last - row.Lasts) / L.Fades)
			if going >= 1 or m.target.Parent == nil or m.root.Parent == nil then return false end
			local since = now - m.plucked
			-- a plucked string: it is two lines at once, then one
			local force = math.exp(-since / L.Rings)
			local swing = if m.ends then L.Swings * force * math.sin(since * L.Pitch) else 0
			local picture = kit.image(if since < (if m.ends then L.Blurs[2] else L.Blurs[1]) then "WishPluck" else "WishLine")
			local all = m.ruled
			local from = L.First - math.floor(m.hits / 2)
			-- while they stand open there is nothing to rule
			local K = row.Known
			local hidden = if m.wish == "known" then math.max(going, breath(e, K.Opens * 0.5, K.Opens * 0.5 + K.Holds, K.Closes)) else going
			for _, line in m.lines do
				if line.link.beam.Texture ~= picture then line.link.beam.Texture = picture end
				rule(row, line, m.root.Position, if all then nil else from, if all then nil else from + m.hits, swing, hidden)
			end
			-- the swings that stand there, and the one who made them
			local own = mine(m.target)
			local from_ = if m.attacker then kit.rootOf(m.attacker) else nil
			local B = row.Back
			for _, stand in m.stands do
				local twin, cut = stand.twin, stand.cut
				local move: CFrame? = nil
				local dark, frame, gone = 0, if twin then twin.struck else 1, 0
				if m.ends and m.wish == "back" then
					local w = B.Waits + e -- since the last blow
					dark = smooth(w / 0.3) * (1 - smooth(e / 0.05))
					local drawn = smooth(w / B.Draws)
					local out = if stand.aside then steppedAside(m, stand, smooth(w / B.Parts), B.Room) else nil
					local foe = if out then stand.foe else m.root.Position
					cut.move = out
					if e < 0 then
						-- they draw back, and their swing is reeled in onto the blade
						cut.sweep = lerp(1, B.Left, drawn)
						if twin then
							frame = lerp(twin.struck, 1, drawn)
							move = wound(row, foe, cut, twin, drawn, 0)
						end
					else
						-- and all of them strike, the whole blow from its beginning
						local k = math.min(1, e / B.Strikes) ^ 1.25
						cut.sweep, cut.trails, cut.wide = lerp(B.Left, 1, k), 0.8, lerp(1, B.Wider, k)
						if twin then
							frame = lerp(1, #twin.record, k)
							move = wound(row, foe, cut, twin, 1 - k * 1.5, k)
						end
						if e >= B.Strikes then cut.held = false end
						gone = smooth((e - B.Strikes - 0.08) / B.Goes)
					end
					if out then move = if move then out * move else out end
					cut.dim, cut.dims = T.Dark, dark
				end
				if not twin then continue end
				local apart = if from_ then ((from_.Position - (if move then move * twin.at else twin.at)) * FLAT).Magnitude else 99
				local shown = smooth((apart - T.Near[1]) / (T.Near[2] - T.Near[1])) * (if own then T.Own else 1)
				-- before the two who fight a copy gives way, until it has stepped aside
				local parted = if not m.ends then 0 elseif stand.aside then smooth((B.Waits + e) / B.Parts) else 1
				if parted < 1 then
					local clear = before(row.Stand, m.root.Position, twin.at, T.Sight)
					if from_ and clear > 0 then clear *= math.min(before(row.Stand, from_.Position + UP, twin.at + UP, T.Before), before(row.Stand, from_.Position + UP, twin.at - UP, T.Before)) end
					shown *= lerp(lerp(row.Stand.Least, 1, clear), 1, parted)
				end
				pose(row, twin, frame, shown * (1 - gone), dark, 0.05 * dark * math.sin(now * L.Pitch), move)
			end
			if e >= 0 and not struck then
				struck = true
				if m.wish == "back" then
					m.plucked = now
					help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
				end
			end
			if shade then
				quiet += ((if m.ends and going < 0.3 then m.share else 0) - quiet) * math.min(1, dt * 12)
				shade.dark = quiet
				grade()
			end
			if m.place and not m.ends then gather(row, m, m.place) end
			return true
		end,
		done = function()
			for _, line in m.lines do kit.giveAll({ line.link }) end
			for _, stand in m.stands do
				stand.cut.held = false -- without the one who made them they fall to nothing
				if stand.twin and m.attacker then keep(m.attacker, stand.twin) end
			end
			for _, twin in m.copies do keep(m.target, twin) end
			if m.place then leave(m.place) end
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			if marks[m.target] == m then marks[m.target] = nil end
			kit.release(row)
		end,
	})
end

-- A critical: every swing that was never finished closes in on them at once, and the lines on them shiver as it does. Pale and matt, no light.
local function closeIn(row: any, m: Mark, info: HitInfo)
	local K = row.Close
	local n = K.Count[kit.host.level()]
	local cuts = {}
	for i = 1, n do
		local way = CFrame.Angles(0, math.rad(K.Fan * ((i - 0.5) / n - 0.5) + between({ -8, 8 })), 0) * m.away
		local stands = m.root.Position + way * K.Stands + UP * lerp(K.High[1], K.High[2], (i * 0.618) % 1)
		local level = CFrame.fromAxisAngle(way, math.rad(between({ -K.Tilt, K.Tilt })))
		local turns = if i % 2 == 0 then 1 else -1
		local cut: any = { row = row, body = info.attacker or m.target, done = true, held = true, sweep = 0, wide = K.Wide }
		StrikeHeavy.band(cut)
		if not cut.tips then break end
		for k = 0, K.Steps do
			local out = level * (CFrame.Angles(0, math.rad(K.Arc * turns * (2 * k / K.Steps - 1)), 0) * -way)
			local tip = stands + out * (K.Reach + K.Blade / 2)
			cut.tips[k + 1], cut.insides[k + 1] = tip, stands + out * (K.Reach - K.Blade / 2)
			cut.along[k + 1] = if k > 0 then cut.along[k] + (tip - cut.tips[k]).Magnitude else 0
		end
		table.insert(cuts, cut)
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local through = math.clamp((t - K.Waits) / K.Takes, 0, 1)
			for _, cut in cuts do cut.sweep = math.max(0.02, lerp(K.Hangs * smooth(t / K.Waits), 1, through ^ 1.25)) end
			if through < 1 then return m.root.Parent ~= nil end
			m.plucked = now
			help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds })
			return false
		end,
		done = function()
			for _, cut in cuts do cut.held = false end
		end,
	})
end

local function release(row: any, m: Mark, info: HitInfo, foot: Vector3, normal: Vector3, wish: string?)
	local now = os.clock()
	m.wish = wish
	m.ends = now + (if wish == "back" then row.Back.Waits else 0)
	m.plucked = now
	if wish == "back" then sides(row, m) end
	m.ruled = wish ~= nil or info.critical == true
	-- every limb is ruled now
	for _, limb in limbsOf(row, m.target, row.Lines.Limbs[kit.host.level()]) do
		local has = false
		for _, line in m.lines do has = has or line.limb == limb end
		if not has then table.insert(m.lines, ruled(limb, row, "WishLine")) end
	end
	local G = row.Ground
	local closes = wish == "held"
	StrikeHeavy.onGround("WishGround", WHITE, 0, 1, 0.03, foot, normal, function(t: number): number?
		return if t >= G.Lasts then nil elseif closes then lerp(G.Size, G.Size * 0.35, smooth(t / G.Closes)) else G.Size * lerp(0.9, 1, smooth(t / 0.1))
	end, function(t: number): number return math.max(1 - smooth(t / 0.05), smooth((t - G.Lasts + G.Fades) / G.Fades)) end)
	if info.critical then closeIn(row, m, info) end
	if wish and wish ~= "back" then help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end
	if wish == "known" then known(row, m)
	elseif wish == "seen" then seen(row, m)
	elseif wish == "rest" then rest(row, m, foot, normal)
	elseif wish == "held" and m.place then held(row, m, m.place) end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeCorruption.element = {
	start = function(s: any)
		StrikeHeavy.band(s)
		if s.tips and s.row.Twin.Count[kit.host.level()] > 0 and StrikeCorruption.wishOf(s.row, s.body) == "back" then film(s.row, s) end
	end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(s: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local m = marks[info.target]
		if m and m.ends then
			if now < m.ends + row.Lines.Stays then return end -- a wish is being granted already
			marks[info.target] = nil
			m = nil :: any
		end
		local wish = StrikeCorruption.wishOf(row, info.attacker)
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, attacker = info.attacker, away = away, hits = 0, last = now, lines = {}, stands = {}, wish = nil, ends = nil, plucked = now, copies = {}, share = share(row, root.Position, info), over = false, place = nil, ruled = false }
			for _, limb in limbsOf(row, info.target, row.Lines.Chest[q]) do table.insert(made.lines, ruled(limb, row, "WishLine")) end
			m = made
			marks[info.target] = made
			attend(row, made)
			if wish == "held" and mine(info.target) and row.Held.Copies[q] > 0 then made.place = survey(row, made, foot) end
		end
		m.hits += 1
		m.last, m.plucked, m.away = now, now, away
		local big = help.isBig(row, info)
		local last = big and m.hits >= row.Releases
		if wish == "back" and not last and s and s.tips and info.attacker and info.attacker == m.attacker and #m.stands < row.Stand.Most then
			-- the swing stays where it was made, and so does a copy of the one who made it
			s.held, s.veil, s.stands = true, veil(row, info.attacker, m), true
			local twin = s.twin
			if twin and from then
				if #m.stands >= row.Twin.Count[q] then
					s.stands, twin = false, nil
				else
					twin.at, twin.struck = from.Position, math.max(1, #twin.record)
					for i = 1, row.Twin.Ruled[q] do
						if twin.parts[i] then table.insert(twin.lines, ruled(twin.parts[i], row, "WishLine")) end
					end
				end
			end
			table.insert(m.stands, { cut = s, twin = twin, foe = root.Position, aside = nil })
		end
		-- the people who will step out are made ready one at a time, before the last blow
		if wish == "seen" and #m.copies < row.Seen.Copies[q] then
			local twin = copyOf(row, info.target, true)
			if twin then table.insert(m.copies, twin) end
			if last or m.hits == 2 then
				while #m.copies < row.Seen.Copies[q] do
					local more = copyOf(row, info.target, true)
					if not more then break end
					table.insert(m.copies, more)
				end
			end
		end
		if last or info.critical then release(row, m, info, foot, normal, if last then wish else nil) end
	end,
}

function StrikeCorruption.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeCorruption.stats(): { marks: number, slips: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n, slips = slipsOut }
end

function StrikeCorruption.stop()
	table.clear(marks)
	for _, kept in spare do
		for _, twin in kept do twin.model:Destroy() end
	end
	table.clear(spare)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
	if slips then slips:destroy() end
	if tilePool then tilePool:destroy() end
	slips, tilePool, slipsOut = nil, nil, 0
end

return StrikeCorruption
