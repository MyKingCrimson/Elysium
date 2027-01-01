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
type Piece = { part: BasePart, size: Vector3, off: Vector3, turn: CFrame, kind: string, n: number, pivot: Vector3?, bright: number }
type Hung = { field: any, pieces: { Piece }, full: boolean, turnTo: boolean, mix: number, k: number, want: number, fade: number } -- mix: 0 = the quarters breathe as one (as the far shapes do), 1 = every colony for itself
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
				table.insert(out, { part = p, size = p:GetAttribute("Full") :: Vector3, off = p:GetAttribute("Offset") :: Vector3, turn = p:GetAttribute("Turn") :: CFrame, kind = letter, n = n, pivot = at and Vector3.new(at[1], at[2], at[3]), bright = -1 })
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
		local f = h.field
		local dx, dz = f.x - eye.X, f.z - eye.Z
		local d = math.sqrt(dx * dx + dz * dz + (ROOF.Height - eye.Y) ^ 2)
		local k = vault:draw(d) / d
		for _, i in islands do
			local ix, iz = i.x - eye.X, i.z - eye.Z
			local r = math.sqrt(ix * ix + iz * iz)
			if r > i.wide and r + i.wide < ROOF.Mass and (i.top - eye.Y) / r > (ROOF.Height - ROOF.Deep - eye.Y) / (d + ROOF.Mass) then
				local cos = (dx * ix + dz * iz) / math.max(r * math.sqrt(dx * dx + dz * dz), 1)
				if cos > 0 and math.acos(math.min(cos, 1)) < math.asin(i.wide / r) + math.atan(ROOF.Mass / d) then
					k = math.max(k, (r + i.wide) * ROOF.Islands / math.max(d - ROOF.Mass, 400))
				end
			end
		end
		h.want = math.min(k, ROOF.Closest)
	end
end

local function setSize(h: Hung)
	h.k = h.want
	for _, q in h.pieces do q.part.Size = q.size * h.k end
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
	return (vault:breath(x, z, f.id + n * 31, now) * 0.8 + 0.35 * vault:flare(f.id + n * 53, now)) * vault:dim(x, z, now)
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
			h = { field = f, pieces = pieces(f.kind, full), full = full, turnTo = full, mix = if full then 1 else 0, k = 0, want = 0.2, fade = 0 }
			hung[f.id] = h
			changed = true
		end
		near[n] = { h = h, d = f.d - (if h.turnTo then 500 else 0) } -- one that is whole stays so a little longer, or two would swap back and forth
		h.fade = math.clamp((edge - f.d) / (edge * 0.12), 0, 1) -- the last one comes up out of the dark, it never pops
		table.insert(order, h)
	end
	for id, h in hung do
		if not keep[id] then
			putAway(h)
			hung[id] = nil
			changed = true
		end
	end
	table.sort(near, function(a, b) return a.d < b.d end)
	for n, v in near do v.h.turnTo = n <= ROOF.Fields.Full[level()] end
	if changed then list() end
end

-- how bright its pieces are now; also how much light hangs right overhead
local function colour(h: Hung, eye: Vector3, now: number): (number, number)
	local f = h.field
	local sum, over = 0, 0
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
		b = math.clamp(b, 0, 1) * h.fade
		if math.abs(b - q.bright) > 0.008 then
			q.bright = b
			q.part.Color = Color3.new(b, b, b)
		end
	end
	return sum, over
end

-- from far shapes to whole ones and back: only while the quarters breathe as one do the two look the same, so that comes first
local function change(h: Hung, step: number)
	if h.full ~= h.turnTo and h.mix <= 0 then
		putAway(h)
		h.full = h.turnTo
		h.pieces, h.k = pieces(h.field.kind, h.full), 0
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
		local f = h.field
		local moved = not still
		if h.k == 0 or math.abs(h.want / h.k - 1) > 0.04 then setSize(h) moved = true end
		local k = h.k
		local home = CFrame.new(eye + (Vector3.new(f.x, ROOF.Height, f.z) - eye) * k) * CFrame.Angles(0, f.yaw, 0)
		for _, q in h.pieces do
			local pivot = q.pivot
			if pivot then -- threads sway on the line they hang on
				table.insert(parts, q.part)
				table.insert(places, home * CFrame.new(pivot * k) * CFrame.Angles(ROOF.Sway * math.sin(t * 0.5 + q.n * 1.9 + f.id), 0, ROOF.Sway * 0.8 * math.sin(t * 0.37 + q.n * 2.7)) * CFrame.new((q.off - pivot) * k) * q.turn)
			elseif moved then
				table.insert(parts, q.part)
				table.insert(places, home * CFrame.new(q.off * k) * q.turn)
			end
		end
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
	table.clear(hung) table.clear(order) table.clear(spare) table.clear(body)
	table.clear(cliffParts) table.clear(cliffLights)
	lights = {}
end

return BelowRoof
