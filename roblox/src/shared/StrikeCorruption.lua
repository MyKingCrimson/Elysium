--!strict
-- Purpose: Amaria's corruption strike as a heavy one (client): every swing is a pale sheet ruled with straight wine lines, every hit leaves one more line on the struck one, and when the last blow finds them ruled it grants one of her five wishes: to have her back, to be held, to be known, to be seen, to rest.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install); numbers in StrikeComboData.corruptionHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), wishOf(attacker), install(kit, helpers), stats(), stop(). Looks only: nothing here moves, holds or hurts anyone; what a wish does to a fighter is the server's (not built yet). The wish is the attribute row.Attribute on the attacker, else on the workspace.

local Players = game:GetService("Players")

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local AWAY = CFrame.new(0, -500, 0)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Line = { limb: BasePart, link: any }
type Twin = { model: Model, parts: { BasePart }, source: { BasePart }, at: Vector3, record: { { CFrame } }, born: number, shown: number, colour: number, lines: { Line } }
type Stand = { cut: any, twin: Twin? }
type Mark = { target: Model, root: BasePart, attacker: Model?, away: Vector3, hits: number, last: number, lines: { Line }, stands: { Stand }, wish: string?, ends: number?, plucked: number, shade: any?, share: number, over: boolean, place: any? }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, after = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.after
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
-- A copy of a fighter: the limbs and the weapon, bare and without a face
---------------------------------------------------------------------------
local function copyOf(row: any, body: Model): Twin?
	local kept = spare[body]
	local old = if kept then table.remove(kept) else nil
	if old then
		-- another weapon or another body since then: that copy is out of date
		local same = true
		for _, part in old.source do same = same and part:IsDescendantOf(body) end
		if same then return old end
		old.model:Destroy()
	end
	local source: { BasePart } = {}
	-- the limbs that are ruled come first
	for _, limb in limbsOf(row, body, #row.Limbs) do table.insert(source, limb) end
	for _, d in body:GetChildren() do
		if d:IsA("BasePart") and d.Name ~= "HumanoidRootPart" and d.Transparency < 1 and not table.find(source, d) then table.insert(source, d) end
	end
	local tip = body:FindFirstChild("TrailTip", true)
	local held = tip and tip:FindFirstAncestorWhichIsA("Model")
	if held and held ~= body then
		for _, d in held:GetDescendants() do
			if d:IsA("BasePart") and d.Transparency < 1 and #source < row.Twin.Parts then table.insert(source, d) end
		end
	end
	if #source == 0 then return nil end
	local model = Instance.new("Model")
	model.Name = "StrikeTwin"
	local parts: { BasePart } = {}
	for i, from in source do
		local part = from:Clone() :: BasePart
		for _, d in part:GetChildren() do
			if not d:IsA("DataModelMesh") then d:Destroy() end
		end
		part.Name = "StrikeTwinPart"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material = Enum.Material.SmoothPlastic
		if part:IsA("MeshPart") then part.TextureID = "" end
		part.Parent = model
		parts[i] = part
	end
	return { model = model, parts = parts, source = source, at = Vector3.zero, record = {}, born = 0, shown = 0, colour = -1, lines = {} }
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
local function pose(row: any, twin: Twin, frame: number, shown: number, dark: number, swing: number)
	if shown <= 0.01 then
		if twin.shown > 0 then twin.model.Parent = nil end
		twin.shown = 0
		for _, line in twin.lines do line.link.beam.Enabled = false end
		return
	end
	local frames = twin.record[math.clamp(math.floor(frame + 0.5), 1, #twin.record)]
	if not frames then return end
	if twin.shown == 0 then twin.model.Parent = kit.host.folder() end
	workspace:BulkMoveTo(twin.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	if math.abs(shown - twin.shown) > 0.02 or math.abs(dark - twin.colour) > 0.05 then
		local T = row.Twin
		local tint = T.Pale:Lerp(T.Dark, dark)
		if kit.isNight() then tint = tint:Lerp(Color3.new(), T.Night) end
		for _, part in twin.parts do part.Transparency, part.Color = 1 - shown, tint end
		twin.shown, twin.colour = shown, dark
	end
	for _, line in twin.lines do rule(row, line, twin.at, nil, nil, swing, 1 - shown) end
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
					local hinge = limb.CFrame * CFrame.new(out * (math.abs(out:Dot(half)) + 0.03) + edge * (wide / 2))
					-- a frame whose front looks out, turned about the edge
					local turn = CFrame.fromMatrix(Vector3.zero, edge, UP, edge:Cross(UP)) -- its x runs to the hinge
					local sign = if (-edge:Cross(UP)):Dot(out) > 0 then 1 else -1
					return hinge * turn * CFrame.Angles(0, sign * math.rad(K.Turn) * open, 0) * CFrame.new(-wide / 2, 0, 0), Vector3.new(wide * 0.98, half.Y * 2 * 0.96, K.Thick), if open <= 0.01 then 1 else 0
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
	local pieces: { Piece } = {}
	local limbs = limbsOf(row, m.target, S.Limbs[kit.host.level()])
	for k = 1, S.Fronts[kit.host.level()] do
		local turn = CFrame.Angles(0, math.pi / 2 * k, 0) -- the fourth is their own front
		for _, limb in limbs do
			table.insert(pieces, {
				colour = limb.Color:Lerp(row.Twin.Pale, S.Pale), face = if limb == head then face else nil,
				place = function(t: number): (CFrame, Vector3, number)
					local out = breath(t, S.Out, S.Holds, S.Back)
					local rest = m.root.CFrame:ToObjectSpace(limb.CFrame)
					local at = rest.Position * Vector3.new(1, 1, S.Flat) - Vector3.zAxis * (S.Far * out + 0.5)
					local flat = CFrame.fromMatrix(at, unit(rest.XVector * Vector3.new(1, 1, 0.3), Vector3.xAxis), unit(rest.YVector * Vector3.new(1, 1, 0.3), UP))
					return m.root.CFrame * turn * flat, Vector3.new(limb.Size.X, limb.Size.Y, S.Thick), if out <= 0.03 then 1 else 1 - math.min(1, out * 2.5)
				end,
			})
		end
	end
	lay(row, pieces, S.Out + S.Holds + S.Back)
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
type Tile = { part: BasePart, flat: CFrame, way: Vector3, far: number, own: boolean }
type Place = { foot: Vector3, tiles: { Tile }, due: { { way: Vector3, far: number, wide: number } }, parts: { BasePart } }
local tilePool: any = nil

local function newTile(): Instance
	local part = Instance.new("Part")
	part.Name = "StrikeTile"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Material = Enum.Material.SmoothPlastic
	return part
end

-- What stands and lies round them is looked up a little at a time while the lines gather, so that the last blow costs nothing.
local function survey(row: any, m: Mark, foot: Vector3): Place
	local H = row.Held
	local q = kit.host.level()
	local place: Place = { foot = foot, tiles = {}, due = {}, parts = {} }
	local far = H.From
	while far < H.Radius * H.Reach do
		local round = math.max(6, math.floor(2 * math.pi * H.Radius * math.sin(math.min(far / H.Radius, math.pi / 2)) / H.Tile[q] + 0.5))
		for i = 1, round do
			local a = 2 * math.pi * (i + 0.5 * (far % 2)) / round
			table.insert(place.due, { way = Vector3.new(math.cos(a), 0, math.sin(a)), far = far, wide = 2 * math.pi * far / round })
		end
		far += H.Tile[q]
	end
	local filter = OverlapParams.new()
	filter.FilterType = Enum.RaycastFilterType.Exclude
	filter.FilterDescendantsInstances = { m.target, m.attacker or m.target, kit.host.folder() }
	filter.MaxParts = H.Search
	for _, part in workspace:GetPartBoundsInRadius(foot, H.Radius * H.Reach, filter) do
		local size = part.Size.Magnitude
		if #place.parts >= H.Copies[q] then break end
		if part.Anchored and part.Transparency < 0.3 and size > H.Sizes[1] and size < H.Sizes[2] and part.Position.Y > foot.Y + 0.8 and ((part.Position - foot) * FLAT).Magnitude > H.From then table.insert(place.parts, part) end
	end
	return place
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
		part.Color = (if hit.Instance:IsA("Terrain") then workspace.Terrain:GetMaterialColor(hit.Material) else hit.Instance.Color):Lerp(Color3.new(), 0.1 * math.random())
		part.Size = Vector3.new(spot.wide, 0.3, H.Tile[kit.host.level()]) * H.Overlap
		table.insert(place.tiles, { part = part, flat = CFrame.fromMatrix(at + UP * math.clamp(hit.Position.Y - place.foot.Y, -2, 2), spot.way:Cross(UP), UP), way = spot.way, far = spot.far, own = true })
	end
	while left > 0 and #place.parts > 0 and #place.due == 0 do
		left -= 4 -- a copy costs more than a tile
		local from = table.remove(place.parts) :: BasePart
		if from.Parent == nil then continue end
		local part = from:Clone() :: BasePart?
		if not part then continue end
		for _, d in part:GetChildren() do
			if not (d:IsA("DataModelMesh") or d:IsA("SurfaceAppearance") or d:IsA("Decal")) then d:Destroy() end
		end
		part.Name = "StrikeTileCopy"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		local to = (from.Position - place.foot) * FLAT
		table.insert(place.tiles, { part = part, flat = from.CFrame, way = unit(to, Vector3.xAxis), far = to.Magnitude, own = false })
	end
end

local function leave(place: Place)
	for _, tile in place.tiles do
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
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= H.Bends + H.Holds + H.Opens then return false end
			local camera = workspace.CurrentCamera
			if not camera then return true end
			local bend = breath(t, H.Bends, H.Holds, H.Opens)
			local R = H.Radius / math.max(bend, 0.02)
			local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
			local parts, frames = table.create(#place.tiles), table.create(#place.tiles)
			for i, tile in place.tiles do
				local a = tile.far / R
				local at = place.foot + tile.way * (R * math.sin(a)) + UP * (R * (1 - math.cos(a)))
				-- the frame of the ground there, flat and bent
				local x = tile.way:Cross(UP)
				local flat = CFrame.fromMatrix(place.foot + tile.way * tile.far, x, UP)
				local bent = CFrame.fromMatrix(at, x, UP * math.cos(a) - tile.way * math.sin(a))
				parts[i] = tile.part
				-- nothing of it ever stands between them and their own eye
				frames[i] = if bend < 0.04 or (at - eye):Dot(look) < 3 then AWAY else bent * flat:Inverse() * tile.flat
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

-- How much of something at p may be seen: little where it stands before one of the two who fight, as this player sees them.
local function before(row: any, root: BasePart?, p: Vector3, near: number): number
	local camera = workspace.CurrentCamera
	if not camera or not root then return 1 end
	local eye = camera.CFrame.Position
	local sight = root.Position + UP * 0.6 - eye
	local f = (p - eye):Dot(sight) / math.max(sight:Dot(sight), 1e-3)
	if f > 1.02 or f < 0.05 then return 1 end
	local off = ((p - eye) / f - sight).Magnitude
	return lerp(row.Stand.Least, 1, math.clamp((off - near) / 1.3, 0, 1))
end

-- How much of a standing swing is left near the weapon that is raised again, so that the next blow can be read, and before the struck one.
local function veil(row: any, attacker: Model?, m: Mark): (p: Vector3) -> number
	local V = row.Stand
	local tip = if attacker then attacker:FindFirstChild("TrailTip", true) else nil
	local striker = if attacker then kit.rootOf(attacker) else nil
	return function(p: Vector3): number
		local clear = smooth((os.clock() - m.last - V.Calm) / 0.1)
		if m.ends and os.clock() >= m.ends then return 1 end
		local seen_ = lerp(1, before(row, m.root, p, V.Sight) * before(row, striker, p, V.Sight), clear)
		if m.ends or not tip or not tip:IsA("Attachment") then return seen_ end
		local part = tip.Parent :: BasePart
		local a = tip.WorldPosition
		local b = part.CFrame.Position
		local ab = b - a
		local k = math.clamp((p - a):Dot(ab) / math.max(ab:Dot(ab), 1e-3), 0, 1)
		return seen_ * lerp(1, lerp(V.Least, 1, math.clamp(((a + ab * k - p).Magnitude - V.Clear[1]) / (V.Clear[2] - V.Clear[1]), 0, 1)), clear)
	end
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
			local all = m.hits >= row.Releases and m.wish ~= nil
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
			for _, stand in m.stands do
				local twin = stand.twin
				if not twin then continue end
				if now - twin.born < T.Records and #twin.record < T.Most then snapshot(twin) end
				local apart = if from_ then ((from_.Position - twin.at) * FLAT).Magnitude else 99
				local shown = smooth((apart - T.Near[1]) / (T.Near[2] - T.Near[1])) * (if own then T.Own else 1)
				shown *= before(row, m.root, twin.at, T.Sight)
				local dark = if m.ends then smooth(1 + e / row.Back.Waits) else 0
				local frame = 1
				if e >= 0 then
					frame = 1 + e / row.Back.Strikes * (#twin.record - 1)
					shown *= 1 - smooth((e - row.Back.Strikes) / row.Back.Goes)
				end
				pose(row, twin, frame, shown, dark, 0.05 * dark * math.sin(now * L.Pitch))
			end
			if e >= 0 and not struck then
				struck = true
				for _, stand in m.stands do stand.cut.held = false end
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

local function release(row: any, m: Mark, info: HitInfo, foot: Vector3, normal: Vector3)
	local now = os.clock()
	local wish = StrikeCorruption.wishOf(row, info.attacker)
	m.wish = wish
	m.ends = now + (if wish == "back" then row.Back.Waits else 0)
	m.plucked = now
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
	if wish ~= "back" then help.touch("Press", m.root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end
	if wish == "known" then known(row, m)
	elseif wish == "seen" then seen(row, m)
	elseif wish == "rest" then rest(row, m, foot, normal)
	elseif wish == "held" and m.place then held(row, m, m.place) end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeCorruption.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(s: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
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
			local made: Mark = { target = info.target, root = root, attacker = info.attacker, away = away, hits = 0, last = now, lines = {}, stands = {}, wish = nil, ends = nil, plucked = now, shade = nil, share = share(row, root.Position, info), over = false, place = nil }
			for _, limb in limbsOf(row, info.target, row.Lines.Chest[q]) do table.insert(made.lines, ruled(limb, row, "WishLine")) end
			m = made
			marks[info.target] = made
			attend(row, made)
			if wish == "held" and mine(info.target) and row.Held.Copies[q] > 0 then made.place = survey(row, made, foot) end
		end
		m.hits += 1
		m.last, m.plucked, m.away = now, now, away
		if wish == "back" and s and s.tips and info.attacker and info.attacker == m.attacker and #m.stands < row.Stand.Most then
			-- the swing stays where it was made, and so does a copy of the one who made it
			s.held, s.veil = true, veil(row, info.attacker, m)
			local twin = if #m.stands < row.Twin.Count[q] and from then copyOf(row, info.attacker) else nil
			if twin and from then
				twin.at, twin.born = from.Position, now
				for i, part in twin.parts do
					if i <= row.Twin.Ruled[q] then table.insert(twin.lines, ruled(part, row, "WishLine")) end
				end
				snapshot(twin)
			end
			table.insert(m.stands, { cut = s, twin = twin })
		end
		if help.isBig(row, info) and m.hits >= row.Releases then release(row, m, info, foot, normal) end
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
