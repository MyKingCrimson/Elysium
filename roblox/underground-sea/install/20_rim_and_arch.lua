-- 20_rim_and_arch.lua: the ceiling's last two repairs (tools/rim.py builds this). Edit mode; nothing is uploaded; safe to run again.
-- 1 banks of mist over the rim of the field that hangs over the jetty's end (it showed as a black plate); 2 five hanging rocks close the gaps in the cave's arch, where blue corners of a colony were cut off.
-- Needs 19_one_vault.lua. Roof.Haze.Bright is left as it is. Undo: _G.BelowUndo = true, then run again (before the undo of 19).
-- shared head of every script of this turn
local ServerStorage, RS = game:GetService("ServerStorage"), game:GetService("ReplicatedStorage")
local report = {}
local function log(s) table.insert(report, s) print("[Below] " .. s) end
local function done(name)
	local rv = ServerStorage:FindFirstChild("BelowReport_" .. name) or Instance.new("StringValue")
	rv.Name, rv.Value, rv.Parent = "BelowReport_" .. name, os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n"), ServerStorage
	return rv.Value
end

local undo = _G.BelowUndo == true
_G.BelowUndo = nil
local function trim(s) return (string.gsub(s, "%s+$", "")) end
local OLD = trim([==[
--!strict
--!native
-- Purpose: the roof of the sea under the continent: great masses of hanging rock lit by what lives in their folds, threads, sparks, a dark body that swims past,
--   and the colonies on Rope Harbour's cliff. Normal parts only. What is far is drawn nearer, in its true direction and size, or the fog would swallow it.
-- Dependencies: ReplicatedStorage.Below (.Roof), BelowVault (where, how bright), BelowVaultData, BelowCliffGlow, the meshes in BelowVaultMeshes, Quality of the player.
-- Public: show(at) four times a second, frame() every frame, hide(); lights() -> the list round the camera { x, y, z, size, colour, soft }, biggest first, the same table until
--   the camera has moved on; glow(i, now) -> 0..1 of light i; near() -> 0..1, how bright it is overhead.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Below = require(RS:WaitForChild("Below")) :: any
local Data = require(RS:WaitForChild("BelowVaultData")) :: any
local Cliff = require(RS:WaitForChild("BelowCliffGlow")) :: any
local ROOF = Below.Roof
local vault = (require(RS:WaitForChild("BelowVault")) :: any).new(ROOF, Data)

local BelowRoof = {}
type Piece = { part: BasePart, size: Vector3, off: Vector3, turn: CFrame, kind: string, n: number, pivot: Vector3?, bright: number, quarter: number, at: Vector3, rest: CFrame }
-- a quarter of a field: what hangs in it is drawn nearer all together, so its lights stay on its rock, and a near one always stands before a far one
type Haze = { beam: Beam, a: Attachment, b: Attachment }
type Quarter = { at: Vector3, reach: number, longest: number, k: number, want: number, seen: number, specks: BasePart?, size: Vector3, haze: Haze? }
type Hung = { field: any, pieces: { Piece }, quarters: { Quarter }, seen: { number }, seenFrom: Vector3?, still: boolean?, yaw: CFrame, full: boolean, turnTo: boolean, mix: number, fade: number } -- mix: 0 = the quarters breathe as one (as the far shapes do), 1 = every colony for itself
local folder: Folder? = nil
local hung: { [number]: Hung } = {} -- by the field's id
local order: { Hung } = {}
local spare: { [string]: { { Piece } } } = {} -- a field's pieces wait here for the next field of its kind
local body: { [string]: { BasePart } } = {}
local cliffParts: { BasePart } = {}
local cliffLights: { PointLight } = {}
local lights: { any } = {}
local seenAt: Vector3? = nil
local lastEye: Vector3? = nil
local lastNow = 0
local islandsAt, turnAt, turn, lit = -math.huge, 0, 0, 0.5
local islands: { { x: number, z: number, top: number, wide: number } } = {}

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return (if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3) + 1
end

local function copy(name: string): BasePart?
	local meshes = RS:FindFirstChild("BelowVaultMeshes")
	local source = meshes and meshes:FindFirstChild(name) :: BasePart?
	if not source then return nil end
	local p = source:Clone() -- its attributes: Full (its true size), Offset (from the middle of its field), Turn (how the importer turned it)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Parent = folder
	return p
end

local function shelf(kind: number, full: boolean): { { Piece } }
	local name = kind .. (if full then "full" else "far")
	spare[name] = spare[name] or {}
	return spare[name]
end
local function putAway(h: Hung)
	for _, q in h.pieces do q.part.Parent, q.bright = nil, -1 end
	table.insert(shelf(h.field.kind, h.full), h.pieces)
end

local function pieces(kind: number, full: boolean): { Piece }
	local old = table.remove(shelf(kind, full))
	if old then
		for _, q in old do q.part.Parent = folder end
		return old
	end
	local out: { Piece } = {}
	local name = "Vault" .. Data[kind].name .. "_"
	local function add(letter: string, count: number)
		for n = 1, count do
			local p = copy(("%s%s%02d"):format(name, letter, n))
			if p then
				local at = if letter == "C" then Data[kind].curtains[n] else nil
				table.insert(out, { part = p, size = p:GetAttribute("Full") :: Vector3, off = p:GetAttribute("Offset") :: Vector3, turn = p:GetAttribute("Turn") :: CFrame, kind = letter, n = n, pivot = at and Vector3.new(at[1], at[2], at[3]), bright = -1, at = Vector3.zero, rest = CFrame.identity,
					quarter = if letter == "F" then n elseif letter == "G" then (n - 1) // 2 + 1 elseif letter == "P" then Data[kind].pockets[n][5] else Data[kind].curtains[n][4] })
			end
		end
	end
	if not full then
		add("F", 4)
		return out
	end
	add("P", #Data[kind].pockets)
	add("G", 8)
	add("C", math.min(#Data[kind].curtains, ROOF.Curtain[level()]))
	return out
end

-- how near a field may be drawn: never in front of an island that stands before it
local function look(eye: Vector3)
	if os.clock() > islandsAt then
		islandsAt = os.clock() + 3
		table.clear(islands)
		local home = workspace:FindFirstChild("Below")
		for _, m in (if home then home:GetChildren() else {}) do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				if size.X < 4000 and size.Z < 4000 then
					table.insert(islands, { x = cf.X, z = cf.Z, top = cf.Y + size.Y / 2, wide = math.max(size.X, size.Z) / 2 })
				end
			end
		end
	end
	for _, h in order do
		for _, q in h.quarters do
			local dx, dz = q.at.X - eye.X, q.at.Z - eye.Z
			local d = (q.at - eye).Magnitude
			local k = vault:draw(d) / d * (if h.field.id == 7 then ROOF.First.Draw else 1)
			for _, i in islands do
				local ix, iz = i.x - eye.X, i.z - eye.Z
				local r = math.sqrt(ix * ix + iz * iz)
				if r > i.wide and r + i.wide < ROOF.Mass and (i.top - eye.Y) / r > (ROOF.Height - ROOF.Deep - eye.Y) / (d + q.reach) then
					local cos = (dx * ix + dz * iz) / math.max(r * math.sqrt(dx * dx + dz * dz), 1)
					if cos > 0 and math.acos(math.min(cos, 1)) < math.asin(i.wide / r) + math.atan(q.reach / d) then
						k = math.max(k, (r + i.wide) * ROOF.Islands / math.max(d - q.reach, 400))
					end
				end
			end
			q.want = math.min(k, 2040 / q.longest) -- a part may not be longer than 2048 studs
		end
		if h.full then -- near by a field keeps together, or its folds would come apart between two quarters
			local all = math.min(h.quarters[1].want, h.quarters[2].want, h.quarters[3].want, h.quarters[4].want)
			for _, q in h.quarters do q.want = all end
		end
	end
end

local function setSize(h: Hung, n: number)
	local quarter = h.quarters[n]
	local k = quarter.want
	quarter.k = k
	for _, q in h.pieces do
		if q.quarter == n then q.part.Size = q.size * k end
	end
	local p = quarter.specks
	if p then
		p.Size = quarter.size * k * ROOF.Specks.Box
		local far = (quarter.at - (lastEye or quarter.at)).Magnitude * k
		local e = p:FindFirstChild("Specks") :: ParticleEmitter
		local size = math.clamp(far / ROOF.Specks.Fine, 1, 9) -- as fine as a pinpoint from wherever it is seen
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.5), NumberSequenceKeypoint.new(1, size, size * 0.5) })
	end
end

-- a field hangs where it hangs: every piece learns its true place once
local function settle(h: Hung)
	local f = h.field
	local home = CFrame.new(f.x, ROOF.Height, f.z) * h.yaw
	for _, q in h.pieces do
		q.at, q.rest = home * q.off, h.yaw * q.turn
		q.part.Color = Color3.new(0, 0, 0)
	end
	for _, q in h.quarters do q.k, q.longest = 0, 1 end
	for _, p in h.pieces do
		local q = h.quarters[p.quarter]
		q.longest = math.max(q.longest, p.size.X, p.size.Y, p.size.Z)
	end
end

local function quartersOf(f: any, yaw: CFrame): { Quarter }
	local out: { Quarter } = {}
	local home = CFrame.new(f.x, ROOF.Height, f.z) * yaw
	for n, g in Data[f.kind].boxes do -- { x, up, z of its middle, and how far it goes each way }
		out[n] = { at = home * Vector3.new(g[1], g[2], g[3]), size = Vector3.new(g[4], g[5], g[6]), reach = math.sqrt(g[4] * g[4] + g[6] * g[6]) / 2, longest = 1, k = 0, want = 0.2, seen = 1 }
	end
	return out
end

-- a breath of light in the air under each quarter: it is added to the rock behind it, so the folds come out of the black. Soft to all sides, no light source
local hazeSpare: { Haze } = {}
local hazeStrong = -1
local function haze(h: Hung)
	if ROOF.Haze.On[level()] == 0 then return end
	for _, q in h.quarters do
		local z = table.remove(hazeSpare)
		if not z then
			local home = (folder :: Folder):FindFirstChild("Fill") :: BasePart
			local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			a.Parent, b.Parent = home, home
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments, beam.CurveSize0, beam.CurveSize1 = a, b, true, 2, 0, 0
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Below.Air.Puff, Enum.TextureMode.Stretch, 1, 0
			beam.LightEmission, beam.LightInfluence, beam.Color, beam.Transparency = 1, 0, ColorSequence.new(ROOF.Haze.Colour), NumberSequence.new(ROOF.Haze.Clear)
			beam.Brightness = math.max(hazeStrong, 0)
			beam.Name, beam.Parent = "RoofHaze", home
			z = { beam = beam, a = a, b = b }
		end
		local new = z :: Haze
		new.beam.Enabled = true
		q.haze = new
	end
end
local function putHaze(eye: Vector3)
	for _, h in order do
		for _, q in h.quarters do
			local z = q.haze
			if not z then continue end
			local way = q.at + Vector3.new(0, 120, 0) - eye
			local across = way:Cross(Vector3.yAxis).Unit
			local wide = q.reach * q.k * ROOF.Haze.Wide
			local at = eye + way * q.k * 0.85 -- just before the rock, never before an island
			z.a.WorldPosition, z.b.WorldPosition = at - across * wide, at + across * wide
			z.beam.Width0, z.beam.Width1 = wide * 2, wide * 2
		end
	end
	local strong = ROOF.Haze.Bright * ((workspace:GetAttribute("BelowHaze") or 1) :: number) -- the attribute is for trying it out by eye
	if strong ~= hazeStrong then
		hazeStrong = strong
		for _, h in hung do for _, q in h.quarters do if q.haze then q.haze.beam.Brightness = strong * (if h.full then ROOF.Haze.Near else 1) end end end
		for _, z in hazeSpare do z.beam.Brightness = strong end
	end
end

-- pinpoints over the rock, every one with a life of its own: they rise, hold and go out in four to eight seconds
local specksSpare: { BasePart } = {}
local function specks(h: Hung)
	local many = ROOF.Specks.Many[level()]
	for n, q in h.quarters do
		if many == 0 then continue end
		local p = table.remove(specksSpare)
		if not p then
			local new = Instance.new("Part")
			new.Name, new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow, new.Transparency = "Specks", true, false, false, false, false, 1
			local e = Instance.new("ParticleEmitter")
			e.Name, e.Texture, e.LightEmission, e.LightInfluence, e.Brightness = "Specks", Below.Air.Glint, 1, 0, ROOF.Specks.Bright
			e.Shape, e.ShapeStyle, e.LockedToPart = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, true
			e.Speed, e.Lifetime, e.Rotation = NumberRange.new(0), NumberRange.new(4, 8), NumberRange.new(0, 360)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.35, 0.3), NumberSequenceKeypoint.new(0.55, 0.15, 0.15), NumberSequenceKeypoint.new(1, 1) })
			e.Parent = new
			p = new
		end
		local part = p :: BasePart
		local e = part:FindFirstChild("Specks") :: ParticleEmitter
		e.Color, e.Rate = ColorSequence.new(ROOF.Tints[(h.field.id + n) % #ROOF.Tints + 1]), many / 6
		part.Parent = folder
		q.specks = part
		e:Emit(many // 2)
	end
end

local function list()
	local out = {}
	for _, h in order do
		local f, d = h.field, Data[h.field.kind]
		for _, p in d.bright do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = p[4], colour = ROOF.Colour, soft = false, field = f, group = p[5] })
		end
		for n, p in d.pockets do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = 420 * p[4], colour = ROOF.Colour, soft = true, field = f, pocket = n })
		end
	end
	table.sort(out, function(a, b) return a.size > b.size end)
	lights = out
end

-- colonies, and the small hearts of light on them (two rhythms in each quarter of a field)
local function quarterGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].groups[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function pocketGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].pockets[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function heartGlow(f: any, n: number, now: number): number
	local x, _, z = vault:spot(f, Data[f.kind].groups[(n - 1) // 2 + 1])
	return vault:heart(x, z, f.id + n * 31, now) * vault:dim(x, z, now)
end

function BelowRoof.lights(): { any } return lights end
function BelowRoof.glow(i: number, now: number): number
	local l = lights[i]
	if not l then return 0 end
	local h = hung[l.field.id]
	local quarter = if l.soft then Data[l.field.kind].pockets[l.pocket][5] else (l.group - 1) // 2 + 1
	local all, own = (quarterGlow(l.field, quarter, now)), 0
	if h and h.mix > 0 then own = if l.soft then (pocketGlow(l.field, l.pocket, now)) else heartGlow(l.field, l.group, now) end
	return math.clamp(all + (own - all) * (if h then h.mix else 0), 0, 1)
end
function BelowRoof.near(): number return lit end

local function gather(at: Vector3)
	if seenAt and (at - seenAt).Magnitude < 150 then return end
	seenAt = at
	local all = vault:fields(at.X, at.Z)
	local most = ROOF.Fields.Most[level()]
	local edge = if all[most + 1] then math.min(all[most + 1].d, ROOF.Fields.Reach) else ROOF.Fields.Reach
	local keep: { [number]: boolean } = {}
	local near: { { h: Hung, d: number } } = {}
	local changed = false
	table.clear(order)
	for n = 1, math.min(most, #all) do
		local f = all[n]
		keep[f.id] = true
		local h = hung[f.id]
		if not h then
			local full = lastEye == nil and n <= ROOF.Fields.Full[level()]
			local yaw = CFrame.Angles(0, f.yaw, 0)
			h = { field = f, pieces = pieces(f.kind, full), quarters = quartersOf(f, yaw), seen = table.create(#Data[f.kind].pockets, 1), yaw = yaw, full = full, turnTo = full, mix = if full then 1 else 0, fade = 0 }
			hung[f.id] = h
			hazeStrong = -1
			settle(h)
			specks(h)
			haze(h)
			changed = true
		end
		near[n] = { h = h, d = f.d - (if h.turnTo then 500 else 0) - (if f.id == 7 and (at - ROOF.First.From).Magnitude < ROOF.First.Near then 1e5 else 0) } -- one that is whole stays so a little longer, or two would swap back and forth
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			putAway(h)
			for _, q in h.quarters do
				if q.haze then
					q.haze.beam.Enabled = false
					table.insert(hazeSpare, q.haze)
				end
				if q.specks then
					q.specks.Parent = nil
					table.insert(specksSpare, q.specks)
				end
			end
			hung[id] = nil
			changed = true
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	for n, v in near do v.h.turnTo = n <= ROOF.Fields.Full[level()] end
	if changed then list() end
end

-- how bright its pieces are now; also how much light hangs right overhead
-- a colony that another field's rock cuts in two keeps only a faint shine: what is bright is always whole
local function sight(h: Hung, eye: Vector3)
	local from = h.seenFrom
	local first = from == nil
	if from and (eye - from).Magnitude < 25 and h.still then return end
	h.seenFrom = eye
	local moving = false
	local D = Data[h.field.kind]
	local whole, all = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	for n, p in D.pockets do
		local near = order
		local v = vault:seen(h.field, D.marks[n], near, eye.X, eye.Y, eye.Z)
		local t = math.clamp((v - 0.4) / 0.45, 0, 1)
		local want = ROOF.Cut + (1 - ROOF.Cut) * t
		local is = h.seen[n]
		local new = if first then want else is + math.clamp(want - is, -0.12, 0.12)
		if math.abs(want - new) > 0.01 then moving = true end
		h.seen[n] = new
		whole[p[5]] += new * p[4]
		all[p[5]] += p[4]
	end
	for n, q in h.quarters do q.seen = whole[n] / math.max(all[n], 0.01) end
	h.still = not moving
end

local function colour(h: Hung, eye: Vector3, now: number): (number, number)
	local f = h.field
	local sum, over = 0, 0
	sight(h, eye)
	for _, q in h.pieces do
		local b: number
		if q.kind == "F" then
			b = (quarterGlow(f, q.n, now))
		elseif q.kind == "G" then
			b = heartGlow(f, q.n, now)
		else
			local x, z: number
			if q.kind == "P" then
				b, x, z = pocketGlow(f, q.n, now)
				if (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < 4e6 then sum += b over += 1 end
			else
				local cx, _, cz = vault:spot(f, Data[f.kind].curtains[q.n])
				b = vault:breath(cx, cz, f.id + q.n * 17, now) * vault:dim(cx, cz, now) * 1.1
			end
		end
		if q.kind ~= "F" and h.mix < 1 then
			local D = Data[f.kind]
			local all = (quarterGlow(f, if q.kind == "G" then (q.n - 1) // 2 + 1 elseif q.kind == "P" then D.pockets[q.n][5] else D.curtains[q.n][4], now))
			b = all + (b - all) * h.mix
		end
		if f.id == 7 then b = math.max(b, 0.45 + b * 0.55) end -- the one in the opening never sinks far
		b = math.clamp(b, 0, 1) * h.fade * (if q.kind == "P" then h.seen[q.n] else h.quarters[q.quarter].seen)
		if math.abs(b - q.bright) > 0.008 then
			q.bright = b
			local s = ROOF.Shades[(f.id + (if q.kind == "P" then q.n else q.quarter * 5)) % #ROOF.Shades + 1]
			q.part.Color = Color3.new(b * s[1], b * s[2], b * s[3])
		end
	end
	return sum, over
end

-- from far shapes to whole ones and back: only while the quarters breathe as one do the two look the same, so that comes first
local function change(h: Hung, step: number)
	if h.full ~= h.turnTo and h.mix <= 0 then
		putAway(h)
		h.full = h.turnTo
		hazeStrong = -1 -- near by it takes more of it
		h.pieces = pieces(h.field.kind, h.full)
		settle(h)
		colour(h, workspace.CurrentCamera.CFrame.Position, workspace:GetServerTimeNow())
	end
	h.mix = math.clamp(h.mix + (if h.full and h.turnTo then step else -step), 0, 1)
end

-- the cliff: its lights hang in the cracks, a few true lights throw their shine on the stone
local function cliff(at: Vector3, now: number)
	local O, C = Cliff.origin, ROOF.Cliff
	local near = (Vector3.new(O[1], at.Y, O[3]) - at).Magnitude < C.Far
	if near and #cliffParts == 0 then
		for n = 1, 6 do
			local p = copy("Vault_Cliff" .. n)
			if p then
				p.Size = p:GetAttribute("Full") :: Vector3
				p.CFrame = CFrame.new(Vector3.new(O[1], O[2], O[3]) + p:GetAttribute("Offset") :: Vector3) * (p:GetAttribute("Turn") :: CFrame)
				table.insert(cliffParts, p)
			end
		end
		for n = 1, math.min(#Cliff.lights, C.Lights[level()]) do
			local l = Cliff.lights[n]
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "CliffLight", true, false, false, false, false, 1, Vector3.one
			p.Position = Vector3.new(O[1] + l[1], O[2] + l[2], O[3] + l[3])
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Shadows, light.Parent = ROOF.Colour, C.Range, false, p
			p.Parent = folder
			table.insert(cliffLights, light)
		end
	elseif not near and #cliffParts > 0 then
		for _, p in cliffParts do p:Destroy() end
		for _, l in cliffLights do (l.Parent :: Part):Destroy() end
		table.clear(cliffParts)
		table.clear(cliffLights)
	end
	for n, p in cliffParts do
		local b = math.clamp(vault:breath(O[1], O[3], n * 7, now) * 0.95, 0, 1)
		p.Color = Color3.new(b, b, b)
	end
	for n, l in cliffLights do l.Brightness = C.Bright * Cliff.lights[n][4] * vault:breath(O[1], O[3], (n % 6 + 1) * 7, now) end
end

-- now and then a few sparks come loose and go out on the water
local shower: ParticleEmitter? = nil
local showerTurn = -1
local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end
local function sparks(eye: Vector3, now: number)
	local S = ROOF.Shower
	local f = folder
	if not f or level() == 1 then return end
	local age = now % S.Every
	local e = shower
	if age > S.Lasts then
		if e then e.Enabled = false end
		return
	end
	local n = math.floor(now / S.Every)
	if n == showerTurn then return end
	showerTurn = n
	if not e then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Sparks", true, false, false, false, false, 1, Vector3.new(46, 1, 46)
		p.Parent = f
		local new = Instance.new("ParticleEmitter")
		new.Texture, new.LightEmission, new.LightInfluence, new.Brightness = Below.Air.Glint, 1, 0, 3
		new.Color = ColorSequence.new(ROOF.Colour)
		new.EmissionDirection, new.Speed, new.SpreadAngle = Enum.NormalId.Bottom, NumberRange.new(34, 46), Vector2.new(6, 6)
		new.Lifetime, new.Rate, new.Drag = NumberRange.new(S.High / 46, S.High / 40), 9, 0
		new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(0.85, 1.6), NumberSequenceKeypoint.new(1, 0) })
		new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1), NumberSequenceKeypoint.new(0.9, 0.2), NumberSequenceKeypoint.new(1, 1) })
		new.Parent = p
		shower, e = new, new
	end
	local a = chance(n, 3, 71) * 2 * math.pi
	local r = S.Near + (S.Far - S.Near) * chance(n, 5, 72)
	local part = (e :: ParticleEmitter).Parent :: Part
	part.CFrame = CFrame.new(eye.X + math.cos(a) * r, Below.Sea + S.High, eye.Z + math.sin(a) * r);
	(e :: ParticleEmitter).Enabled = true
end

-- the one that swims past: fixed pieces, bent along its way
local bodyK = 0.3
local function swim(eye: Vector3, now: number, parts: { BasePart }, places: { CFrame })
	local list = vault:body(eye.X, eye.Z, now)
	local used: { [string]: number } = {}
	if list then
		local m = list[#list // 2]
		local d = (Vector3.new(m.x, m.y, m.z) - eye).Magnitude
		local k = math.min(vault:draw(d) * ROOF.Body.Front / d, 1)
		if math.abs(bodyK / k - 1) > 0.04 then bodyK = k end
		for _, q in list do
			local n = (used[q.name] or 0) + 1
			used[q.name] = n
			local pool = body[q.name] or {}
			body[q.name] = pool
			local p = pool[n]
			if not p then
				p = copy("Vault_" .. q.name) :: BasePart
				if not p then continue end
				pool[n] = p
			end
			if not p.Parent then p.Parent = folder end
			local size = (p:GetAttribute("Full") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK
			if (size - p.Size).Magnitude > size.Magnitude * 0.03 then p.Size = size end
			table.insert(parts, p)
			table.insert(places, CFrame.new(eye + (Vector3.new(q.x, q.y, q.z) - eye) * bodyK) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(q.roll, 0, 0) * CFrame.new((p:GetAttribute("Offset") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK) * (p:GetAttribute("Turn") :: CFrame))
		end
	end
	for name, pool in body do
		for n = (used[name] or 0) + 1, #pool do pool[n].Parent = nil end
	end
end

function BelowRoof.frame()
	local camera = workspace.CurrentCamera
	if not camera or not folder or #order == 0 then return end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local t = now % 86400
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local still = lastEye ~= nil and (eye - lastEye).Magnitude < 0.02
	lastEye = eye
	local since = math.min(now - lastNow, 0.1)
	lastNow = now
	for _, h in order do
		change(h, since / ROOF.Fields.Turn)
		local fid = h.field.id
		local moved = not still
		for n, q in h.quarters do
			if q.k == 0 or math.abs(q.want / q.k - 1) > 0.04 then
				setSize(h, n)
				moved = true
			end
		end
		for _, q in h.quarters do
			if q.specks and moved then
				table.insert(parts, q.specks)
				table.insert(places, CFrame.new(eye + (q.at - eye) * q.k) * h.yaw)
			end
		end
		for _, q in h.pieces do
			local k = h.quarters[q.quarter].k
			local pivot = q.pivot
			if pivot then -- threads sway on the line they hang on
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * h.yaw * CFrame.new((pivot - q.off) * k) * CFrame.Angles(ROOF.Sway * math.sin(t * 0.5 + q.n * 1.9 + fid), 0, ROOF.Sway * 0.8 * math.sin(t * 0.37 + q.n * 2.7)) * CFrame.new((q.off - pivot) * k) * q.turn)
			elseif moved then
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * q.rest)
			end
		end
	end
	if not still or hazeStrong < 0 then putHaze(eye) end
	local called, at = workspace:GetAttribute("BelowSwim"), workspace:GetAttribute("BelowSwimAt")
	vault.call = if called and at then { t = (called :: number) % 86400, x = (at :: Vector3).X, z = (at :: Vector3).Z } else nil
	swim(eye, now, parts, places)
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)

	if os.clock() > turnAt then -- one field at a time: how bright its colonies are now
		turnAt = os.clock() + ROOF.Clock[level()] / 3
		turn = turn % #order + 1
		local h = order[turn]
		local sum, over = colour(h, eye, now)
		if over > 0 then lit += (math.clamp(sum / over, 0, 1) - lit) * 0.2 end
	end
	local home = folder:FindFirstChild("Fill") :: Part?
	if home then
		(home:FindFirstChild("RoofLight") :: PointLight).Brightness = ROOF.Fill * (0.5 + lit)
		home.CFrame = CFrame.new(camera.Focus.Position + Vector3.new(0, 24, 0))
	end
end

function BelowRoof.show(at: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "BelowRoof", workspace
		folder = f
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Fill", true, false, false, false, false, 1, Vector3.one
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Shadows, light.Parent = "RoofLight", ROOF.Colour, ROOF.FillFar, false, p
		p.Parent = f
	end
	local now = workspace:GetServerTimeNow()
	gather(at)
	look(at)
	cliff(at, now)
	sparks(at, now)
end

function BelowRoof.hide()
	if folder then folder:Destroy() end
	for _, sets in spare do for _, set in sets do for _, q in set do q.part:Destroy() end end end
	for _, pool in body do for _, p in pool do p:Destroy() end end
	folder, seenAt, lastEye, shower, showerTurn = nil, nil, nil, nil, -1
	for _, p in specksSpare do p:Destroy() end
	table.clear(specksSpare)
	table.clear(hazeSpare) -- they went with the folder
	hazeStrong = -1
	table.clear(hung) table.clear(order) table.clear(spare) table.clear(body)
	table.clear(cliffParts) table.clear(cliffLights)
	lights = {}
end

return BelowRoof
]==])
local NEW = trim([==[
--!strict
--!native
-- Purpose: the roof of the sea under the continent: great masses of hanging rock lit by what lives in their folds, threads, sparks, a dark body that swims past,
--   and the colonies on Rope Harbour's cliff. Normal parts only. What is far is drawn nearer, in its true direction and size, or the fog would swallow it.
-- Dependencies: ReplicatedStorage.Below (.Roof), BelowVault (where, how bright), BelowVaultData, BelowCliffGlow, the meshes in BelowVaultMeshes, Quality of the player.
-- Public: show(at) four times a second, frame() every frame, hide(); lights() -> the list round the camera { x, y, z, size, colour, soft }, biggest first, the same table until
--   the camera has moved on; glow(i, now) -> 0..1 of light i; near() -> 0..1, how bright it is overhead.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Below = require(RS:WaitForChild("Below")) :: any
local Data = require(RS:WaitForChild("BelowVaultData")) :: any
local Cliff = require(RS:WaitForChild("BelowCliffGlow")) :: any
local ROOF = Below.Roof
local vault = (require(RS:WaitForChild("BelowVault")) :: any).new(ROOF, Data)

local BelowRoof = {}
type Piece = { part: BasePart, size: Vector3, off: Vector3, turn: CFrame, kind: string, n: number, pivot: Vector3?, bright: number, quarter: number, at: Vector3, rest: CFrame }
-- a quarter of a field: what hangs in it is drawn nearer all together, so its lights stay on its rock, and a near one always stands before a far one
type Haze = { beam: Beam, a: Attachment, b: Attachment }
type Quarter = { at: Vector3, reach: number, longest: number, k: number, want: number, seen: number, specks: BasePart?, size: Vector3, haze: Haze? }
type Hung = { field: any, pieces: { Piece }, quarters: { Quarter }, seen: { number }, seenFrom: Vector3?, still: boolean?, yaw: CFrame, full: boolean, turnTo: boolean, mix: number, fade: number } -- mix: 0 = the quarters breathe as one (as the far shapes do), 1 = every colony for itself
local folder: Folder? = nil
local hung: { [number]: Hung } = {} -- by the field's id
local order: { Hung } = {}
local spare: { [string]: { { Piece } } } = {} -- a field's pieces wait here for the next field of its kind
local body: { [string]: { BasePart } } = {}
local cliffParts: { BasePart } = {}
local cliffLights: { PointLight } = {}
local lights: { any } = {}
local seenAt: Vector3? = nil
local lastEye: Vector3? = nil
local lastNow = 0
local islandsAt, turnAt, turn, lit = -math.huge, 0, 0, 0.5
local islands: { { x: number, z: number, top: number, wide: number } } = {}

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return (if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3) + 1
end

local function copy(name: string): BasePart?
	local meshes = RS:FindFirstChild("BelowVaultMeshes")
	local source = meshes and meshes:FindFirstChild(name) :: BasePart?
	if not source then return nil end
	local p = source:Clone() -- its attributes: Full (its true size), Offset (from the middle of its field), Turn (how the importer turned it)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Neon
	p.Parent = folder
	return p
end

local function shelf(kind: number, full: boolean): { { Piece } }
	local name = kind .. (if full then "full" else "far")
	spare[name] = spare[name] or {}
	return spare[name]
end
local function putAway(h: Hung)
	for _, q in h.pieces do q.part.Parent, q.bright = nil, -1 end
	table.insert(shelf(h.field.kind, h.full), h.pieces)
end

local function pieces(kind: number, full: boolean): { Piece }
	local old = table.remove(shelf(kind, full))
	if old then
		for _, q in old do q.part.Parent = folder end
		return old
	end
	local out: { Piece } = {}
	local name = "Vault" .. Data[kind].name .. "_"
	local function add(letter: string, count: number)
		for n = 1, count do
			local p = copy(("%s%s%02d"):format(name, letter, n))
			if p then
				local at = if letter == "C" then Data[kind].curtains[n] else nil
				table.insert(out, { part = p, size = p:GetAttribute("Full") :: Vector3, off = p:GetAttribute("Offset") :: Vector3, turn = p:GetAttribute("Turn") :: CFrame, kind = letter, n = n, pivot = at and Vector3.new(at[1], at[2], at[3]), bright = -1, at = Vector3.zero, rest = CFrame.identity,
					quarter = if letter == "F" then n elseif letter == "G" then (n - 1) // 2 + 1 elseif letter == "P" then Data[kind].pockets[n][5] else Data[kind].curtains[n][4] })
			end
		end
	end
	if not full then
		add("F", 4)
		return out
	end
	add("P", #Data[kind].pockets)
	add("G", 8)
	add("C", math.min(#Data[kind].curtains, ROOF.Curtain[level()]))
	return out
end

-- how near a field may be drawn: never in front of an island that stands before it
local function look(eye: Vector3)
	if os.clock() > islandsAt then
		islandsAt = os.clock() + 3
		table.clear(islands)
		local home = workspace:FindFirstChild("Below")
		for _, m in (if home then home:GetChildren() else {}) do
			if m:IsA("Model") then
				local cf, size = m:GetBoundingBox()
				if size.X < 4000 and size.Z < 4000 then
					table.insert(islands, { x = cf.X, z = cf.Z, top = cf.Y + size.Y / 2, wide = math.max(size.X, size.Z) / 2 })
				end
			end
		end
	end
	for _, h in order do
		for _, q in h.quarters do
			local dx, dz = q.at.X - eye.X, q.at.Z - eye.Z
			local d = (q.at - eye).Magnitude
			local k = vault:draw(d) / d * (if h.field.id == 7 then ROOF.First.Draw else 1)
			for _, i in islands do
				local ix, iz = i.x - eye.X, i.z - eye.Z
				local r = math.sqrt(ix * ix + iz * iz)
				if r > i.wide and r + i.wide < ROOF.Mass and (i.top - eye.Y) / r > (ROOF.Height - ROOF.Deep - eye.Y) / (d + q.reach) then
					local cos = (dx * ix + dz * iz) / math.max(r * math.sqrt(dx * dx + dz * dz), 1)
					if cos > 0 and math.acos(math.min(cos, 1)) < math.asin(i.wide / r) + math.atan(q.reach / d) then
						k = math.max(k, (r + i.wide) * ROOF.Islands / math.max(d - q.reach, 400))
					end
				end
			end
			q.want = math.min(k, 2040 / q.longest) -- a part may not be longer than 2048 studs
		end
		if h.full then -- near by a field keeps together, or its folds would come apart between two quarters
			local all = math.min(h.quarters[1].want, h.quarters[2].want, h.quarters[3].want, h.quarters[4].want)
			for _, q in h.quarters do q.want = all end
		end
	end
end

local function setSize(h: Hung, n: number)
	local quarter = h.quarters[n]
	local k = quarter.want
	quarter.k = k
	for _, q in h.pieces do
		if q.quarter == n then q.part.Size = q.size * k end
	end
	local p = quarter.specks
	if p then
		p.Size = quarter.size * k * ROOF.Specks.Box
		local far = (quarter.at - (lastEye or quarter.at)).Magnitude * k
		local e = p:FindFirstChild("Specks") :: ParticleEmitter
		local size = math.clamp(far / ROOF.Specks.Fine, 1, 9) -- as fine as a pinpoint from wherever it is seen
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size, size * 0.5), NumberSequenceKeypoint.new(1, size, size * 0.5) })
	end
end

-- a field hangs where it hangs: every piece learns its true place once
local function settle(h: Hung)
	local f = h.field
	local home = CFrame.new(f.x, ROOF.Height, f.z) * h.yaw
	for _, q in h.pieces do
		q.at, q.rest = home * q.off, h.yaw * q.turn
		q.part.Color = Color3.new(0, 0, 0)
	end
	for _, q in h.quarters do q.k, q.longest = 0, 1 end
	for _, p in h.pieces do
		local q = h.quarters[p.quarter]
		q.longest = math.max(q.longest, p.size.X, p.size.Y, p.size.Z)
	end
end

local function quartersOf(f: any, yaw: CFrame): { Quarter }
	local out: { Quarter } = {}
	local home = CFrame.new(f.x, ROOF.Height, f.z) * yaw
	for n, g in Data[f.kind].boxes do -- { x, up, z of its middle, and how far it goes each way }
		out[n] = { at = home * Vector3.new(g[1], g[2], g[3]), size = Vector3.new(g[4], g[5], g[6]), reach = math.sqrt(g[4] * g[4] + g[6] * g[6]) / 2, longest = 1, k = 0, want = 0.2, seen = 1 }
	end
	return out
end

-- a breath of light in the air under each quarter: it is added to the rock behind it, so the folds come out of the black. Soft to all sides, no light source
local hazeSpare: { Haze } = {}
local hazeStrong = -1
local function haze(h: Hung)
	if ROOF.Haze.On[level()] == 0 then return end
	for _, q in h.quarters do
		local z = table.remove(hazeSpare)
		if not z then
			local home = (folder :: Folder):FindFirstChild("Fill") :: BasePart
			local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			a.Parent, b.Parent = home, home
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments, beam.CurveSize0, beam.CurveSize1 = a, b, true, 2, 0, 0
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Below.Air.Puff, Enum.TextureMode.Stretch, 1, 0
			beam.LightEmission, beam.LightInfluence, beam.Color, beam.Transparency = 1, 0, ColorSequence.new(ROOF.Haze.Colour), NumberSequence.new(ROOF.Haze.Clear)
			beam.Brightness = math.max(hazeStrong, 0)
			beam.Name, beam.Parent = "RoofHaze", home
			z = { beam = beam, a = a, b = b }
		end
		local new = z :: Haze
		new.beam.Enabled = true
		q.haze = new
	end
end
local function putHaze(eye: Vector3)
	for _, h in order do
		for _, q in h.quarters do
			local z = q.haze
			if not z then continue end
			local way = q.at + Vector3.new(0, 120, 0) - eye
			local across = way:Cross(Vector3.yAxis).Unit
			local wide = q.reach * q.k * ROOF.Haze.Wide
			local at = eye + way * q.k * 0.85 -- just before the rock, never before an island
			z.a.WorldPosition, z.b.WorldPosition = at - across * wide, at + across * wide
			z.beam.Width0, z.beam.Width1 = wide * 2, wide * 2
		end
	end
	local strong = ROOF.Haze.Bright * ((workspace:GetAttribute("BelowHaze") or 1) :: number) -- the attribute is for trying it out by eye
	if strong ~= hazeStrong then
		hazeStrong = strong
		for _, h in hung do for _, q in h.quarters do if q.haze then q.haze.beam.Brightness = strong * (if h.full then ROOF.Haze.Near else 1) end end end
		for _, z in hazeSpare do z.beam.Brightness = strong end
	end
end

-- the First field hangs alone before the far air: mist of the air's own colour lies over its rim, the colony under it stays clear
local veils: { Haze } = {}
local veilClear = 1 -- how clear the banks are now: 1 is gone
local function veil(eye: Vector3)
	local first: Hung? = nil
	local V = ROOF.Veil
	local clear = 1
	for _, h in order do
		if h.field.id ~= 7 then continue end
		local far = (Vector3.new(h.field.x, eye.Y, h.field.z) - eye).Magnitude
		if far > V.Far then first, clear = h, 1 - math.min((far - V.Far) / V.Fade, 1) end -- from under it there is no rim to hide; the banks thin out on the way there
	end
	clear = math.round(clear * 50) / 50
	if clear ~= veilClear then
		veilClear = clear
		for _, z in veils do z.beam.Transparency = NumberSequence.new(clear) end
	end
	if first and #veils == 0 then
		local home = (folder :: Folder):FindFirstChild("Fill") :: BasePart
		for n = 1, #V * V.Thick do
			local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			a.Parent, b.Parent = home, home
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.Segments, beam.CurveSize0, beam.CurveSize1 = a, b, true, 2, 0, 0
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Below.Air.Puff, Enum.TextureMode.Stretch, 1, 0
			beam.LightEmission, beam.LightInfluence, beam.Brightness, beam.Color, beam.Transparency = 0, 0, 1, ColorSequence.new(Below.Look.Mist), NumberSequence.new(clear)
			beam.Name, beam.Parent = "RoofVeil", home
			veils[n] = { beam = beam, a = a, b = b }
		end
	end
	for n, z in veils do
		z.beam.Enabled = first ~= nil
		if not first then continue end
		local p = V[(n - 1) % #V + 1]
		local way = Vector3.new(p[1], p[2], p[3]) - eye
		local Q = first.quarters
		local k = math.min(Q[1].k, Q[2].k, Q[3].k, Q[4].k)
		local across = way:Cross(Vector3.yAxis).Unit
		local wide = p[4] * k * V.Before
		if n % 2 == 0 then across = -across end -- the second layer shows the picture the other way round
		local at = eye + way * k * V.Before
		z.a.WorldPosition, z.b.WorldPosition = at - across * wide, at + across * wide
		z.beam.Width0, z.beam.Width1 = wide * 2, wide * 2
	end
end

-- pinpoints over the rock, every one with a life of its own: they rise, hold and go out in four to eight seconds
local specksSpare: { BasePart } = {}
local function specks(h: Hung)
	local many = ROOF.Specks.Many[level()]
	for n, q in h.quarters do
		if many == 0 then continue end
		local p = table.remove(specksSpare)
		if not p then
			local new = Instance.new("Part")
			new.Name, new.Anchored, new.CanCollide, new.CanQuery, new.CanTouch, new.CastShadow, new.Transparency = "Specks", true, false, false, false, false, 1
			local e = Instance.new("ParticleEmitter")
			e.Name, e.Texture, e.LightEmission, e.LightInfluence, e.Brightness = "Specks", Below.Air.Glint, 1, 0, ROOF.Specks.Bright
			e.Shape, e.ShapeStyle, e.LockedToPart = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Volume, true
			e.Speed, e.Lifetime, e.Rotation = NumberRange.new(0), NumberRange.new(4, 8), NumberRange.new(0, 360)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.35, 0.35, 0.3), NumberSequenceKeypoint.new(0.55, 0.15, 0.15), NumberSequenceKeypoint.new(1, 1) })
			e.Parent = new
			p = new
		end
		local part = p :: BasePart
		local e = part:FindFirstChild("Specks") :: ParticleEmitter
		e.Color, e.Rate = ColorSequence.new(ROOF.Tints[(h.field.id + n) % #ROOF.Tints + 1]), many / 6
		part.Parent = folder
		q.specks = part
		e:Emit(many // 2)
	end
end

local function list()
	local out = {}
	for _, h in order do
		local f, d = h.field, Data[h.field.kind]
		for _, p in d.bright do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = p[4], colour = ROOF.Colour, soft = false, field = f, group = p[5] })
		end
		for n, p in d.pockets do
			local x, y, z = vault:spot(f, p)
			table.insert(out, { x = x, y = y, z = z, size = 420 * p[4], colour = ROOF.Colour, soft = true, field = f, pocket = n })
		end
	end
	table.sort(out, function(a, b) return a.size > b.size end)
	lights = out
end

-- colonies, and the small hearts of light on them (two rhythms in each quarter of a field)
local function quarterGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].groups[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function pocketGlow(f: any, n: number, now: number): (number, number, number)
	local x, _, z = vault:spot(f, Data[f.kind].pockets[n])
	return vault:breath(x, z, f.id + n * 17, now) * vault:dim(x, z, now), x, z
end
local function heartGlow(f: any, n: number, now: number): number
	local x, _, z = vault:spot(f, Data[f.kind].groups[(n - 1) // 2 + 1])
	return vault:heart(x, z, f.id + n * 31, now) * vault:dim(x, z, now)
end

function BelowRoof.lights(): { any } return lights end
function BelowRoof.glow(i: number, now: number): number
	local l = lights[i]
	if not l then return 0 end
	local h = hung[l.field.id]
	local quarter = if l.soft then Data[l.field.kind].pockets[l.pocket][5] else (l.group - 1) // 2 + 1
	local all, own = (quarterGlow(l.field, quarter, now)), 0
	if h and h.mix > 0 then own = if l.soft then (pocketGlow(l.field, l.pocket, now)) else heartGlow(l.field, l.group, now) end
	return math.clamp(all + (own - all) * (if h then h.mix else 0), 0, 1)
end
function BelowRoof.near(): number return lit end

local function gather(at: Vector3)
	if seenAt and (at - seenAt).Magnitude < 150 then return end
	seenAt = at
	local all = vault:fields(at.X, at.Z)
	local most = ROOF.Fields.Most[level()]
	local edge = if all[most + 1] then math.min(all[most + 1].d, ROOF.Fields.Reach) else ROOF.Fields.Reach
	local keep: { [number]: boolean } = {}
	local near: { { h: Hung, d: number } } = {}
	local changed = false
	table.clear(order)
	for n = 1, math.min(most, #all) do
		local f = all[n]
		keep[f.id] = true
		local h = hung[f.id]
		if not h then
			local full = lastEye == nil and n <= ROOF.Fields.Full[level()]
			local yaw = CFrame.Angles(0, f.yaw, 0)
			h = { field = f, pieces = pieces(f.kind, full), quarters = quartersOf(f, yaw), seen = table.create(#Data[f.kind].pockets, 1), yaw = yaw, full = full, turnTo = full, mix = if full then 1 else 0, fade = 0 }
			hung[f.id] = h
			hazeStrong = -1
			settle(h)
			specks(h)
			haze(h)
			changed = true
		end
		near[n] = { h = h, d = f.d - (if h.turnTo then 500 else 0) - (if f.id == 7 and (at - ROOF.First.From).Magnitude < ROOF.First.Near then 1e5 else 0) } -- one that is whole stays so a little longer, or two would swap back and forth
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			putAway(h)
			for _, q in h.quarters do
				if q.haze then
					q.haze.beam.Enabled = false
					table.insert(hazeSpare, q.haze)
				end
				if q.specks then
					q.specks.Parent = nil
					table.insert(specksSpare, q.specks)
				end
			end
			hung[id] = nil
			changed = true
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	for n, v in near do v.h.turnTo = n <= ROOF.Fields.Full[level()] end
	if changed then list() end
end

-- how bright its pieces are now; also how much light hangs right overhead
-- a colony that another field's rock cuts in two keeps only a faint shine: what is bright is always whole
local function sight(h: Hung, eye: Vector3)
	local from = h.seenFrom
	local first = from == nil
	if from and (eye - from).Magnitude < 25 and h.still then return end
	h.seenFrom = eye
	local moving = false
	local D = Data[h.field.kind]
	local whole, all = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
	for n, p in D.pockets do
		local near = order
		local v = vault:seen(h.field, D.marks[n], near, eye.X, eye.Y, eye.Z)
		local t = math.clamp((v - 0.4) / 0.45, 0, 1)
		local want = ROOF.Cut + (1 - ROOF.Cut) * t
		local is = h.seen[n]
		local new = if first then want else is + math.clamp(want - is, -0.12, 0.12)
		if math.abs(want - new) > 0.01 then moving = true end
		h.seen[n] = new
		whole[p[5]] += new * p[4]
		all[p[5]] += p[4]
	end
	for n, q in h.quarters do q.seen = whole[n] / math.max(all[n], 0.01) end
	h.still = not moving
end

local function colour(h: Hung, eye: Vector3, now: number): (number, number)
	local f = h.field
	local sum, over = 0, 0
	sight(h, eye)
	for _, q in h.pieces do
		local b: number
		if q.kind == "F" then
			b = (quarterGlow(f, q.n, now))
		elseif q.kind == "G" then
			b = heartGlow(f, q.n, now)
		else
			local x, z: number
			if q.kind == "P" then
				b, x, z = pocketGlow(f, q.n, now)
				if (x - eye.X) ^ 2 + (z - eye.Z) ^ 2 < 4e6 then sum += b over += 1 end
			else
				local cx, _, cz = vault:spot(f, Data[f.kind].curtains[q.n])
				b = vault:breath(cx, cz, f.id + q.n * 17, now) * vault:dim(cx, cz, now) * 1.1
			end
		end
		if q.kind ~= "F" and h.mix < 1 then
			local D = Data[f.kind]
			local all = (quarterGlow(f, if q.kind == "G" then (q.n - 1) // 2 + 1 elseif q.kind == "P" then D.pockets[q.n][5] else D.curtains[q.n][4], now))
			b = all + (b - all) * h.mix
		end
		if f.id == 7 then b = math.max(b, 0.45 + b * 0.55) end -- the one in the opening never sinks far
		b = math.clamp(b, 0, 1) * h.fade * (if q.kind == "P" then h.seen[q.n] else h.quarters[q.quarter].seen)
		if math.abs(b - q.bright) > 0.008 then
			q.bright = b
			local s = ROOF.Shades[(f.id + (if q.kind == "P" then q.n else q.quarter * 5)) % #ROOF.Shades + 1]
			q.part.Color = Color3.new(b * s[1], b * s[2], b * s[3])
		end
	end
	return sum, over
end

-- from far shapes to whole ones and back: only while the quarters breathe as one do the two look the same, so that comes first
local function change(h: Hung, step: number)
	if h.full ~= h.turnTo and h.mix <= 0 then
		putAway(h)
		h.full = h.turnTo
		hazeStrong = -1 -- near by it takes more of it
		h.pieces = pieces(h.field.kind, h.full)
		settle(h)
		colour(h, workspace.CurrentCamera.CFrame.Position, workspace:GetServerTimeNow())
	end
	h.mix = math.clamp(h.mix + (if h.full and h.turnTo then step else -step), 0, 1)
end

-- the cliff: its lights hang in the cracks, a few true lights throw their shine on the stone
local function cliff(at: Vector3, now: number)
	local O, C = Cliff.origin, ROOF.Cliff
	local near = (Vector3.new(O[1], at.Y, O[3]) - at).Magnitude < C.Far
	if near and #cliffParts == 0 then
		for n = 1, 6 do
			local p = copy("Vault_Cliff" .. n)
			if p then
				p.Size = p:GetAttribute("Full") :: Vector3
				p.CFrame = CFrame.new(Vector3.new(O[1], O[2], O[3]) + p:GetAttribute("Offset") :: Vector3) * (p:GetAttribute("Turn") :: CFrame)
				table.insert(cliffParts, p)
			end
		end
		for n = 1, math.min(#Cliff.lights, C.Lights[level()]) do
			local l = Cliff.lights[n]
			local p = Instance.new("Part")
			p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "CliffLight", true, false, false, false, false, 1, Vector3.one
			p.Position = Vector3.new(O[1] + l[1], O[2] + l[2], O[3] + l[3])
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Shadows, light.Parent = ROOF.Colour, C.Range, false, p
			p.Parent = folder
			table.insert(cliffLights, light)
		end
	elseif not near and #cliffParts > 0 then
		for _, p in cliffParts do p:Destroy() end
		for _, l in cliffLights do (l.Parent :: Part):Destroy() end
		table.clear(cliffParts)
		table.clear(cliffLights)
	end
	for n, p in cliffParts do
		local b = math.clamp(vault:breath(O[1], O[3], n * 7, now) * 0.95, 0, 1)
		p.Color = Color3.new(b, b, b)
	end
	for n, l in cliffLights do l.Brightness = C.Bright * Cliff.lights[n][4] * vault:breath(O[1], O[3], (n % 6 + 1) * 7, now) end
end

-- now and then a few sparks come loose and go out on the water
local shower: ParticleEmitter? = nil
local showerTurn = -1
local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end
local function sparks(eye: Vector3, now: number)
	local S = ROOF.Shower
	local f = folder
	if not f or level() == 1 then return end
	local age = now % S.Every
	local e = shower
	if age > S.Lasts then
		if e then e.Enabled = false end
		return
	end
	local n = math.floor(now / S.Every)
	if n == showerTurn then return end
	showerTurn = n
	if not e then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Sparks", true, false, false, false, false, 1, Vector3.new(46, 1, 46)
		p.Parent = f
		local new = Instance.new("ParticleEmitter")
		new.Texture, new.LightEmission, new.LightInfluence, new.Brightness = Below.Air.Glint, 1, 0, 3
		new.Color = ColorSequence.new(ROOF.Colour)
		new.EmissionDirection, new.Speed, new.SpreadAngle = Enum.NormalId.Bottom, NumberRange.new(34, 46), Vector2.new(6, 6)
		new.Lifetime, new.Rate, new.Drag = NumberRange.new(S.High / 46, S.High / 40), 9, 0
		new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(0.85, 1.6), NumberSequenceKeypoint.new(1, 0) })
		new.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.08, 0.1), NumberSequenceKeypoint.new(0.9, 0.2), NumberSequenceKeypoint.new(1, 1) })
		new.Parent = p
		shower, e = new, new
	end
	local a = chance(n, 3, 71) * 2 * math.pi
	local r = S.Near + (S.Far - S.Near) * chance(n, 5, 72)
	local part = (e :: ParticleEmitter).Parent :: Part
	part.CFrame = CFrame.new(eye.X + math.cos(a) * r, Below.Sea + S.High, eye.Z + math.sin(a) * r);
	(e :: ParticleEmitter).Enabled = true
end

-- the one that swims past: fixed pieces, bent along its way
local bodyK = 0.3
local function swim(eye: Vector3, now: number, parts: { BasePart }, places: { CFrame })
	local list = vault:body(eye.X, eye.Z, now)
	local used: { [string]: number } = {}
	if list then
		local m = list[#list // 2]
		local d = (Vector3.new(m.x, m.y, m.z) - eye).Magnitude
		local k = math.min(vault:draw(d) * ROOF.Body.Front / d, 1)
		if math.abs(bodyK / k - 1) > 0.04 then bodyK = k end
		for _, q in list do
			local n = (used[q.name] or 0) + 1
			used[q.name] = n
			local pool = body[q.name] or {}
			body[q.name] = pool
			local p = pool[n]
			if not p then
				p = copy("Vault_" .. q.name) :: BasePart
				if not p then continue end
				pool[n] = p
			end
			if not p.Parent then p.Parent = folder end
			local size = (p:GetAttribute("Full") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK
			if (size - p.Size).Magnitude > size.Magnitude * 0.03 then p.Size = size end
			table.insert(parts, p)
			table.insert(places, CFrame.new(eye + (Vector3.new(q.x, q.y, q.z) - eye) * bodyK) * CFrame.Angles(0, q.yaw, 0) * CFrame.Angles(q.roll, 0, 0) * CFrame.new((p:GetAttribute("Offset") :: Vector3) * Vector3.new(q.long, q.tall, q.wide) * bodyK) * (p:GetAttribute("Turn") :: CFrame))
		end
	end
	for name, pool in body do
		for n = (used[name] or 0) + 1, #pool do pool[n].Parent = nil end
	end
end

function BelowRoof.frame()
	local camera = workspace.CurrentCamera
	if not camera or not folder or #order == 0 then return end
	local eye = camera.CFrame.Position
	local now = workspace:GetServerTimeNow()
	local t = now % 86400
	local parts: { BasePart }, places: { CFrame } = {}, {}
	local still = lastEye ~= nil and (eye - lastEye).Magnitude < 0.02
	lastEye = eye
	local since = math.min(now - lastNow, 0.1)
	lastNow = now
	for _, h in order do
		change(h, since / ROOF.Fields.Turn)
		local fid = h.field.id
		local moved = not still
		for n, q in h.quarters do
			if q.k == 0 or math.abs(q.want / q.k - 1) > 0.04 then
				setSize(h, n)
				moved = true
			end
		end
		for _, q in h.quarters do
			if q.specks and moved then
				table.insert(parts, q.specks)
				table.insert(places, CFrame.new(eye + (q.at - eye) * q.k) * h.yaw)
			end
		end
		for _, q in h.pieces do
			local k = h.quarters[q.quarter].k
			local pivot = q.pivot
			if pivot then -- threads sway on the line they hang on
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * h.yaw * CFrame.new((pivot - q.off) * k) * CFrame.Angles(ROOF.Sway * math.sin(t * 0.5 + q.n * 1.9 + fid), 0, ROOF.Sway * 0.8 * math.sin(t * 0.37 + q.n * 2.7)) * CFrame.new((q.off - pivot) * k) * q.turn)
			elseif moved then
				table.insert(parts, q.part)
				table.insert(places, CFrame.new(eye + (q.at - eye) * k) * q.rest)
			end
		end
	end
	if not still or hazeStrong < 0 then
		putHaze(eye)
		veil(eye)
	end
	local called, at = workspace:GetAttribute("BelowSwim"), workspace:GetAttribute("BelowSwimAt")
	vault.call = if called and at then { t = (called :: number) % 86400, x = (at :: Vector3).X, z = (at :: Vector3).Z } else nil
	swim(eye, now, parts, places)
	workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged)

	if os.clock() > turnAt then -- one field at a time: how bright its colonies are now
		turnAt = os.clock() + ROOF.Clock[level()] / 3
		turn = turn % #order + 1
		local h = order[turn]
		local sum, over = colour(h, eye, now)
		if over > 0 then lit += (math.clamp(sum / over, 0, 1) - lit) * 0.2 end
	end
	local home = folder:FindFirstChild("Fill") :: Part?
	if home then
		(home:FindFirstChild("RoofLight") :: PointLight).Brightness = ROOF.Fill * (0.5 + lit)
		home.CFrame = CFrame.new(camera.Focus.Position + Vector3.new(0, 24, 0))
	end
end

function BelowRoof.show(at: Vector3)
	if not folder then
		local f = Instance.new("Folder")
		f.Name, f.Parent = "BelowRoof", workspace
		folder = f
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Fill", true, false, false, false, false, 1, Vector3.one
		local light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Shadows, light.Parent = "RoofLight", ROOF.Colour, ROOF.FillFar, false, p
		p.Parent = f
	end
	local now = workspace:GetServerTimeNow()
	gather(at)
	look(at)
	cliff(at, now)
	sparks(at, now)
end

function BelowRoof.hide()
	if folder then folder:Destroy() end
	for _, sets in spare do for _, set in sets do for _, q in set do q.part:Destroy() end end end
	for _, pool in body do for _, p in pool do p:Destroy() end end
	folder, seenAt, lastEye, shower, showerTurn = nil, nil, nil, nil, -1
	for _, p in specksSpare do p:Destroy() end
	table.clear(specksSpare)
	table.clear(hazeSpare) -- they went with the folder
	table.clear(veils)
	hazeStrong = -1
	table.clear(hung) table.clear(order) table.clear(spare) table.clear(body)
	table.clear(cliffParts) table.clear(cliffLights)
	lights = {}
end

return BelowRoof
]==])
local VEIL = [==[
		Veil = { -- banks of mist over the rim of the First field, so it has no edge against the far air: x, y, z and how wide (half), where they hang in truth
			Thick = 3, Before = 0.93, Far = 2500, Fade = 900, -- nearer than Far they are gone; Fade: studs over which they come
			{ -3598, -1701, 8458, 560 }, { -4382, -1701, 7961, 480 }, { -5142, -1701, 7414, 410 }, { -5724, -1701, 7059, 390 }, { -6196, -1701, 7398, 400 }, { -6709, -1701, 8288, 470 }, { -7779, -1701, 10192, 660 },
		},
]==]
local HAZE = "\t\tHaze = { On"
local home = workspace:FindFirstChild("Below")
local spur = home and home:FindFirstChild("Below_HearthSpur")
local roof = RS:FindFirstChild("BelowRoof")
assert(spur and roof, "the underground sea is not in this file")
local data = RS.Below.Source
local now = trim(roof.Source)
local i, j = string.find(data, VEIL, 1, true)

local function clear()
	local n = 0
	for _, d in spur:GetDescendants() do
		if d:GetAttribute("RimRock") then
			d.Parent = nil
			n += 1
		end
	end
	return n
end

if undo then
	if now == NEW then roof.Source = OLD .. "\n" end
	if i then RS.Below.Source = string.sub(data, 1, i - 1) .. string.sub(data, j + 1) end
	log(("taken back: mist %s, %d rocks gone"):format(if now == NEW then "gone" else "was not there", clear()))
	return done("RimAndArch")
end

-- look first
local other = {}
if now ~= OLD and now ~= NEW then table.insert(other, "BelowRoof") end
local at = string.find(data, HAZE, 1, true)
if not i and (not at or string.find(data, HAZE, at + 1, true) or string.find(data, "\t\tVeil = {", 1, true)) then table.insert(other, "Below.Roof") end
local from: MeshPart? = nil
local best = 60
for _, p in spur:GetDescendants() do
	if p:IsA("MeshPart") and string.find(p.Name, "HangRock1", 1, true) and not p:GetAttribute("RimRock") then
		local d = (p.Position - Vector3.new(-6042, -2883, 4000)).Magnitude
		if d < best then best, from = d, p end
	end
end
if not from or math.abs(from.Size.X - 51.6) > 2 or math.abs(from.Size.Y - 36.7) > 2 then table.insert(other, "the hanging rock to copy" .. (if from then " (" .. tostring(from.Size) .. ")" else "")) end
if #other > 0 then
	log("NOTHING CHANGED. Not as 19 left it: " .. table.concat(other, ", ") .. ". Send this line to the underground sea.")
	return done("RimAndArch")
end
local text = if i then data else string.sub(data, 1, at - 1) .. VEIL .. string.sub(data, at)
assert(loadstring(NEW, "BelowRoof"))
assert(loadstring(text, "Below"))
roof.Source = NEW .. "\n"
RS.Below.Source = text
log("mist over the rim: " .. (if now == NEW then "was there already" else "written") .. "; Haze.Bright is " .. tostring(string.match(text, "Haze = { On.-Bright = ([%d%.]+)")))

clear()
local src = from :: MeshPart
for n, r in { { -5976, -2887, 4225, 20, 1 }, { -5950, -2890, 4226, 110, 1.15 }, { -5926, -2896, 4229, 200, 1.2 }, { -5906, -2916, 4227, 290, 1.1 }, { -5893, -2934, 4226, 60, 1 } } do -- middle, turn, how large
	local c = src:Clone()
	c.Name = "MouthRock" .. n .. "__rock"
	c:SetAttribute("RimRock", true)
	c.Size = src.Size * (r[5] / 1.15)
	c.CFrame = CFrame.new(r[1], r[2], r[3]) * CFrame.Angles(0, math.rad(r[4]), 0) * src.CFrame.Rotation
	c.Parent = src.Parent
end
log("5 rocks hung in the arch")
log("rim and arch done")
return done("RimAndArch")
