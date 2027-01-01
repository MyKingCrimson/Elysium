--!strict
--!native
-- Purpose: the roof of the sea under the continent: living lights that twinkle and move, threads, sparks, hanging rock. The lights are drawn in their true
--   direction but near by (Roof.Drawn), or the fog would swallow them: one mesh, only what the camera sees, a part of it each frame.
-- Dependencies: ReplicatedStorage.Below (.Roof), BelowStars (where and how bright), BelowRoofMeshes (ToothA/B/C; the old Stars tiles for a device without moving meshes), Quality of the player.
-- Public: show(at) four times a second, frame() every frame, hide(); lights() -> the list round the camera, biggest first, the same table until it moves on;
--   glow(i, now) -> 0..1 of light i; near() -> 0..1, how bright it is overhead.
local RS = game:GetService("ReplicatedStorage")
local Below = require(RS:WaitForChild("Below")) :: any

local Stars = require(RS:WaitForChild("BelowStars")) :: any
local AssetService, Players = game:GetService("AssetService"), game:GetService("Players")
local ROOF = Below.Roof

local BelowRoof = {}
local folder: Folder? = nil
local free: { [string]: { BasePart } } = {}
local used: { [string]: { name: string, part: BasePart } } = {}
local lastCell: string? = nil
local teeth: { [string]: { x: number, z: number, top: number, foot: number, wide: number } } = {}

local walls = RS:FindFirstChild("BelowWalls")
ROOF.Stars.Walls = if walls then require(walls) :: any else nil
local field = Stars.new(ROOF.Stars)
local lights: { any } = {} -- what hangs round the camera
local patches: { any } = {}
local madeAt: Vector3? = nil
local making = false

local function level(): number
	local q = Players.LocalPlayer:GetAttribute("Quality")
	return if type(q) == "number" then math.clamp(math.floor(q), 0, 3) else 3
end

local function chance(a: number, b: number, salt: number): number
	return Random.new((a * 73856093 + b * 19349663 + salt * 83492791) % 2147483647):NextNumber()
end

local function take(name: string): BasePart?
	local pool = free[name]
	if pool and #pool > 0 then return table.remove(pool) end
	local meshes = RS:FindFirstChild("BelowRoofMeshes")
	local source = meshes and meshes:FindFirstChild(name)
	if not source then return nil end
	local part = source:Clone() :: BasePart
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	local star = string.sub(name, 1, 5) == "Stars"
	part.Material = star and Enum.Material.Neon or Enum.Material.Slate
	part.Color = if not star then ROOF.Rock elseif string.find(name, "Cold") then ROOF.Cold else ROOF.Warm
	return part
end

local function place(wanted: { [string]: boolean }, key: string, name: string, cf: CFrame)
	wanted[key] = true
	if used[key] then return end
	local part = take(name)
	if not part then return end
	part.CFrame = cf
	part.Parent = folder
	used[key] = { name = name, part = part }
end

local function clearOfIslands(x: number, z: number): boolean
	for _, island in Below.Islands do
		local d = Vector3.new(x - island.arrive.X, 0, z - island.arrive.Z)
		if d.Magnitude < ROOF.KeepFree then return false end
	end
	return true
end


-- the list for a new place is made over several frames; until it stands, the old one goes on
local function gather(at: Vector3)
	if making or (madeAt and (at - madeAt).Magnitude < 420) then return end
	making = true
	task.spawn(function()
		local due = os.clock() + 0.0015
		local fresh = field:around(at.X, at.Z, ROOF.Stars.Most, function()
			if os.clock() > due then
				task.wait()
				due = os.clock() + 0.0015
			end
		end)
		patches = field:patches(at.X, at.Z)
		lights, madeAt, making = fresh, at, false
	end)
end

function BelowRoof.lights(): { any } return lights end
function BelowRoof.glow(i: number, now: number): number
	local l = lights[i]
	return if l then field:glow(l, now) else 0
end

-- the mesh: one six-sided light each (a small one shows as a point), rays for the greatest in view, a fine line for each thread
local AWAY = Vector3.new(0, 900, 0) -- where an unused light waits: one point, so nothing is drawn
local BOX = 1000
type Slot = { light: any, hid: number, want: number, shown: number }
local mesh: any, body: MeshPart?, failed = nil, nil, false
local verts: { { number } }, hues: { { number } } = {}, {}
local spots: { { Vector3 } }, tones: { { Color3 } } = {}, {}
local slots: { Slot } = {}
local flares, count, parts = 0, 0, 1
local turn, rayAt, chooseAt, lit = 0, 0, 0, 0.5
local fill: PointLight? = nil
local glows: { { beam: Beam, a: Attachment, b: Attachment } } = {}
local MIST = Below.Look.Mist :: Color3

-- six corners for a light with rays and twelve for its rays; four for a small light
local function build(): boolean
	local lv = level() + 1
	count, flares, parts = ROOF.Most[lv], ROOF.Flares[lv], ROOF.Parts[lv]
	local ok, m = pcall(function() return AssetService:CreateEditableMesh() end)
	if not ok or not m then return false end
	local normal = m:AddNormal(Vector3.yAxis)
	verts, hues, spots, tones = {}, {}, {}, {}
	for p = 1, parts do verts[p], hues[p], spots[p], tones[p] = {}, {}, {}, {} end
	local ids: { verts: { number }, colors: { number } } = { verts = {}, colors = {} }
	local function face(v: { number }, c: number, a: number, b: number, d: number)
		local id = m:AddTriangle(v[a], v[b], v[d])
		m:SetFaceNormals(id, { normal, normal, normal })
		m:SetFaceColors(id, { c, c, c })
	end
	for i = 1, count do
		local p = (i - 1) % parts + 1
		local c = m:AddColor(Color3.fromRGB(i % 256, i // 256, 0), 1) -- every corner and colour is its own here, or the copy below would melt them into one
		table.insert(ids.colors, c)
		table.insert(hues[p], c)
		table.insert(tones[p], Color3.new())
		local v = {}
		for k = 1, if i <= flares then 14 else 4 do
			v[k] = m:AddVertex(AWAY + Vector3.new(k // 2, k % 2, 0) + Vector3.new(i % 50, 0, i // 50) * 9)
			table.insert(ids.verts, v[k])
			table.insert(verts[p], v[k])
			table.insert(spots[p], AWAY)
		end
		if i <= flares then
			for k = 2, 5 do face(v, c, 1, k, k + 1) end
			for _, o in { 6, 10 } do face(v, c, o + 1, o + 2, o + 3) face(v, c, o + 1, o + 3, o + 4) end
		else
			face(v, c, 1, 2, 3)
			face(v, c, 1, 3, 4)
		end
	end
	for _, side in { -1, 1 } do -- two specks hold the mesh's box, so its middle stays the eye
		local v = {}
		for k = 0, 2 do v[k + 1] = m:AddVertex(Vector3.new(side, side, side) * BOX + Vector3.new(k % 2, 0, k // 2) * 0.01) end
		local id = m:AddTriangle(v[1], v[2], v[3])
		m:SetFaceNormals(id, { normal, normal, normal })
	end
	local part: MeshPart? = nil
	local seaMesh = game:GetService("StarterPlayer"):FindFirstChild("SeaMesh", true)
	if seaMesh then -- the sea's own way to a mesh of fixed size, which holds far less memory
		m, part = (require(seaMesh) :: any).finish(m, ids)
		if not m or not part then return false end
		local nv, put = 0, table.create(parts, 0)
		for i = 1, count do
			local p = (i - 1) % parts + 1
			hues[p][(i - 1) // parts + 1] = ids.colors[i]
			local wide = if i <= flares then 14 else 4
			for k = 1, wide do verts[p][put[p] + k] = ids.verts[nv + k] end
			put[p] += wide
			nv += wide
		end
	else
		local okPart, made = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromObject(m), { CollisionFidelity = Enum.CollisionFidelity.Box })
		end)
		if not okPart or not made then m:Destroy() return false end
		part = made
	end
	for p = 1, parts do -- nothing shows until a light is given its place
		m:BatchSetValues(verts[p], spots[p])
		m:BatchSetValues(hues[p], tones[p])
	end
	part.Name, part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = "BelowLights", true, false, false, false, false
	part.Material, part.DoubleSided, part.Parent = Enum.Material.Neon, true, folder
	mesh, body = m, part
	slots = table.create(count)
	for i = 1, count do slots[i] = { light = nil, hid = 1, want = 1, shown = 0 } end
	return true
end

-- is there an island or hanging rock between the eye and a light? What is nearer than Drawn hides it by itself
local include = RaycastParams.new()
include.FilterType = Enum.RaycastFilterType.Include
local function covered(eye: Vector3, l: any): boolean
	local to = Vector3.new(l.x - eye.X, l.y - eye.Y, l.z - eye.Z)
	local d = to.Magnitude
	if d < ROOF.Drawn then return false end
	local u = to / d
	local flat = math.sqrt(u.X * u.X + u.Z * u.Z)
	for _, t in teeth do
		local x, z = t.x - eye.X, t.z - eye.Z
		local along = (x * u.X + z * u.Z) / math.max(flat, 0.01)
		if along < ROOF.Drawn * 0.9 or along > d * flat then continue end
		local y = eye.Y + along / math.max(flat, 0.01) * u.Y
		if y < t.foot then continue end
		local aside = math.abs(x * u.Z - z * u.X) / math.max(flat, 0.01)
		if aside < t.wide * math.max((y - t.foot) / (t.top - t.foot), 0) ^ 1.2 then return true end
	end
	if u.Y > 0.75 then return false end
	return workspace:Raycast(eye + u * ROOF.Drawn * 0.9, u * math.min(d - ROOF.Drawn * 0.9 - 25, 4200), include) ~= nil
end

-- which lights get a place: those in the view and a little beside it, biggest first. Who had one keeps it, so nothing jumps
local held: { [number]: number } = {} -- light's id -> slot
local function choose(camera: Camera)
	local cf = camera.CFrame
	local eye, look = cf.Position, cf.LookVector
	local size = camera.ViewportSize
	local half = math.atan(math.tan(math.rad(camera.FieldOfView / 2)) * math.sqrt(1 + (size.X / math.max(size.Y, 1)) ^ 2))
	local edge = math.cos(math.min(half + 0.14, 1.5))
	local chosen: { [number]: any }, n = {}, 0
	local great, now = 0, workspace:GetServerTimeNow()
	for _, l in lights do
		if l.kind == "body" then field:place(l, now) end
		local x, y, z = l.x - eye.X, l.y - eye.Y, l.z - eye.Z
		local d = math.sqrt(x * x + y * y + z * z)
		if y < d * ROOF.Lowest or (x * look.X + y * look.Y + z * look.Z) < d * edge then continue end
		n += 1
		chosen[l.id] = l
		if n >= count then break end
	end
	for _, s in slots do
		local l = s.light
		if l then
			s.light = chosen[l.id] -- the same light, perhaps out of a newer list
			if not s.light then held[l.id] = nil end
		end
	end
	local looks = ROOF.Rays[level() + 1] * 4 -- so many new ones are looked at at once, the others light up when their turn comes
	local function put(i: number, l: any, from: Slot?)
		local hid = if from then from.hid else 1
		local want = if from then from.want else 1
		if not from and looks > 0 then
			looks -= 1
			want = if covered(eye, l) then 1 else 0
			hid = want
		end
		slots[i] = { light = l, hid = hid, want = want, shown = 0 }
		held[l.id] = i
	end
	local free, small = 1, flares + 1
	for _, l in lights do
		if chosen[l.id] ~= l then continue end
		local has = held[l.id]
		if l.kind == "great" and great < flares then
			great += 1
			if has and has <= flares then continue end
			while free <= flares and slots[free].light do free += 1 end
			if free <= flares then
				local from = if has then slots[has] else nil
				put(free, l, from)
				if from then from.light = nil end
				continue
			end
		end
		if has then continue end
		while small <= count and slots[small].light do small += 1 end
		if small > count then break end
		put(small, l)
	end
end

local function glowBeams(eye: Vector3, now: number)
	local f = folder
	if not f then return end
	local most = ({ 0, 10, 18, 26 })[level() + 1]
	local cf = workspace.CurrentCamera.CFrame
	local list = {}
	for _, q in patches do
		local to = Vector3.new(q.x - eye.X, ROOF.Height + 20 - eye.Y, q.z - eye.Z)
		local d = to.Magnitude
		if to.Y > d * 0.11 and to:Dot(cf.LookVector) > d * 0.35 then table.insert(list, { to / d, q.wide / d, q, d }) end
	end
	table.sort(list, function(a, b) return a[2] * a[3].thick > b[2] * b[3].thick end)
	for i = 1, math.max(#glows, math.min(most, #list)) do
		local g = glows[i]
		if not g then
			local home = f:FindFirstChild("Glow") or Instance.new("Part")
			if not home.Parent then
				local h = home :: Part
				h.Name, h.Anchored, h.CanCollide, h.CanQuery, h.CanTouch, h.CastShadow, h.Transparency, h.Size = "Glow", true, false, false, false, false, 1, Vector3.one
				h.Parent = f
			end
			local a, b, beam = Instance.new("Attachment"), Instance.new("Attachment"), Instance.new("Beam")
			a.Parent, b.Parent = home, home
			beam.Attachment0, beam.Attachment1, beam.FaceCamera, beam.LightInfluence, beam.LightEmission, beam.Segments = a, b, true, 0, 1, 10
			beam.Texture, beam.TextureMode, beam.TextureLength, beam.TextureSpeed, beam.Brightness = Below.Air.Puff, Enum.TextureMode.Stretch, 1, 0, 2
			beam.Color = ColorSequence.new(ROOF.Stars.Colours[2])
			beam.Parent = home
			g = { beam = beam, a = a, b = b }
			glows[i] = g
		end
		local l = if i <= most then list[i] else nil
		g.beam.Enabled = l ~= nil
		if l then
			local u, q = l[1], l[3]
			local far = ROOF.Drawn * 1.25
			local wide = math.min(l[2] * far, 620)
			local side = Vector3.new(-u.Z, 0, u.X).Unit
			g.a.WorldPosition, g.b.WorldPosition = eye + u * far - side * wide, eye + u * far + side * wide
			local tall = wide * math.clamp(u.Y * 1.5, 0.12, 1.2)
			g.beam.Width0, g.beam.Width1 = tall, tall
			local wave = field:glow({ x = q.x, z = q.z, kind = "small", hang = 0, p = 0, w = 0.1 }, now)
			g.beam.Transparency = NumberSequence.new(1 - ROOF.Stars.Patch.Thick * q.thick * (0.55 + 0.9 * wave))
		end
	end
end

-- now and then a few sparks come loose and go out on the water
local shower: ParticleEmitter? = nil
local showerTurn = -1
local function sparks(eye: Vector3, now: number)
	local S = ROOF.Shower
	local f = folder
	if not f or level() == 0 then return end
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
		new.Texture, new.LightEmission, new.LightInfluence, new.Brightness = Below.Air.Glint, 1, 0, 4
		new.Color = ColorSequence.new(ROOF.Stars.Colours[1])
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

function BelowRoof.near(): number return lit end

-- a device without moving meshes: the old still tiles, the whole roof made small round the eye, which looks the same
local function still(eye: Vector3)
	local cx, cz = math.round(eye.X / ROOF.Tile), math.round(eye.Z / ROOF.Tile)
	local wanted: { [string]: boolean } = {}
	local s = 0.3
	for i = cx - ROOF.Reach, cx + ROOF.Reach do
		for j = cz - ROOF.Reach, cz + ROOF.Reach do
			local name = "StarsCold" .. (if chance(i, j, 1) < 0.5 then "A" else "B")
			local key = `c{i},{j}`
			wanted[key] = true
			place(wanted, key, name, CFrame.identity)
			local u = used[key]
			local source = RS:FindFirstChild("BelowRoofMeshes") and RS.BelowRoofMeshes:FindFirstChild(name) :: BasePart?
			if u and source then
				u.part.Size = source.Size * s
				u.part.CFrame = CFrame.new(eye + (Vector3.new(i * ROOF.Tile, ROOF.Height, j * ROOF.Tile) - eye) * s) * CFrame.Angles(0, math.floor(chance(i, j, 2) * 4) * math.pi / 2, 0)
			end
		end
	end
	for key, u in used do
		if string.sub(key, 1, 1) == "c" and not wanted[key] then u.part:Destroy() used[key] = nil end
	end
end

function BelowRoof.frame()
	local camera = workspace.CurrentCamera
	if not camera or not folder or #lights == 0 then return end
	local cf = camera.CFrame
	local eye = cf.Position
	if failed then still(eye) return end
	if not mesh then
		if not build() then failed = true return end
	end
	local clock, now = os.clock(), workspace:GetServerTimeNow()
	if clock > chooseAt then
		chooseAt = clock + 0.12
		include.FilterDescendantsInstances = { workspace:FindFirstChild("Below") :: Instance }
		choose(camera)
		glowBeams(eye, now)
		sparks(eye, now)
	end
	local lv = level() + 1
	for _ = 1, ROOF.Rays[lv] do
		rayAt = rayAt % count + 1
		local s = slots[rayAt]
		if s.light then s.want = if covered(eye, s.light) then 1 else 0 end
	end
	(body :: MeshPart).CFrame = CFrame.new(eye)
	turn = turn % parts + 1
	local P, T = spots[turn], tones[turn]
	local see = ROOF.See
	local right, up = cf.RightVector, cf.UpVector
	local n, c, sum, over = 0, 0, 0, 0
	local flick = now % 86400
	for i = turn, count, parts do
		local s = slots[i]
		local l = s.light
		local wide = if i <= flares then 14 else 4
		local D = ROOF.Drawn
		c += 1
		if not l then
			if s.shown > 0 then for k = n + 1, n + wide do P[k] = AWAY end s.shown = 0 end
			n += wide
			continue
		end
		if l.kind == "body" then field:place(l, now) end
		local x, y, z = l.x - eye.X, math.max(l.y - eye.Y, 1), l.z - eye.Z
		if l.hang > 0 then -- threads sway, their ends most
			x += l.hang * 0.05 * math.sin(flick * 0.35 + l.p)
			z += l.hang * 0.04 * math.sin(flick * 0.27 + l.p * 1.7)
		end
		local flat = math.sqrt(x * x + z * z)
		local d = math.sqrt(flat * flat + y * y)
		s.hid += (s.want - s.hid) * 0.35
		local fade = math.clamp((l.far * 1.05 - flat) / (l.far * 0.2), 0, 1) * (1 - s.hid) * math.clamp((y / d - ROOF.Lowest) * 25, 0, 1)
		local g = field:glow(l, now)
		if d < 2200 then sum += g over += 1 end
		if d < D then D = d end -- nearer than that it is drawn where it is
		local r = math.max(math.min(l.size / d, ROOF.Biggest) * D, see * D / ROOF.Drawn * math.min(fade * 2, 1)) * fade * (0.55 + 0.45 * g)
		if r < 0.05 then
			if s.shown > 0 then for k = n + 1, n + wide do P[k] = AWAY end s.shown = 0 end
			n += wide
			continue
		end
		s.shown = 1
		local m = Vector3.new(x, y, z) * (D / d)
		T[c] = MIST:Lerp(l.colour, math.min(1, 0.12 + g * 1.05) * fade)
		if i <= flares then
			for k = 0, 5 do
				local a = k * math.pi / 3 + 0.3
				P[n + 1 + k] = m + (right * math.cos(a) + up * math.sin(a)) * r * 0.9
			end
			local e = r * (1 + 2.6 * math.max(g - 0.6, 0) / 0.4)
			local w = r * 0.13
			P[n + 7], P[n + 8], P[n + 9], P[n + 10] = m - right * e, m + up * w, m + right * e, m - up * w
			P[n + 11], P[n + 12], P[n + 13], P[n + 14] = m - up * e, m + right * w, m + up * e, m - right * w
		elseif l.kind == "end" then -- the last drop, drawn out upwards into the thread it hangs on
			local top = Vector3.new(l.x - eye.X, y + l.hang, l.z - eye.Z)
			P[n + 1], P[n + 2], P[n + 3], P[n + 4] = m - up * r, m + right * r * 0.8, top * (D / top.Magnitude), m - right * r * 0.8
		else
			P[n + 1], P[n + 2], P[n + 3], P[n + 4] = m - right * r, m + up * r, m + right * r, m - up * r
		end
		n += wide
	end
	mesh:BatchSetValues(verts[turn], P)
	mesh:BatchSetValues(hues[turn], T)
	if over > 0 then lit += (math.clamp(sum / over * 1.6, 0, 1) - lit) * 0.05 end
	local light = fill
	if not light then
		local p = Instance.new("Part")
		p.Name, p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow, p.Transparency, p.Size = "Fill", true, false, false, false, false, 1, Vector3.one
		p.Parent = folder
		light = Instance.new("PointLight")
		light.Name, light.Color, light.Range, light.Shadows, light.Parent = "RoofLight", ROOF.Cold, ROOF.FillFar, false, p
		fill = light
	end
	(light :: PointLight).Brightness = ROOF.Fill * (0.5 + lit);
	((light :: PointLight).Parent :: Part).CFrame = CFrame.new(camera.Focus.Position + Vector3.new(0, 24, 0))
end

function BelowRoof.show(at: Vector3)
	gather(at)
	local tx, tz = math.round(at.X / ROOF.TeethEvery), math.round(at.Z / ROOF.TeethEvery)
	local cell = `{tx},{tz}`
	if cell == lastCell then return end -- nothing to do until the next square
	lastCell = cell
	if not folder then
		local f = Instance.new("Folder")
		f.Name = "BelowRoof"
		f.Parent = workspace
		folder = f
	end
	local wanted: { [string]: boolean } = {}
	for i = tx - ROOF.TeethReach, tx + ROOF.TeethReach do
		for j = tz - ROOF.TeethReach, tz + ROOF.TeethReach do
			if chance(i, j, 3) > ROOF.TeethChance then continue end
			local x = (i + chance(i, j, 4) - 0.5) * ROOF.TeethEvery
			local z = (j + chance(i, j, 5) - 0.5) * ROOF.TeethEvery
			if not clearOfIslands(x, z) then continue end
			local name = ({ "ToothA", "ToothB", "ToothC" })[1 + math.floor(chance(i, j, 6) * 3)]
			local part = RS:FindFirstChild("BelowRoofMeshes") and RS.BelowRoofMeshes:FindFirstChild(name)
			local half = if part then (part :: BasePart).Size.Y / 2 else 0
			teeth[`t{i},{j}`] = { x = x, z = z, top = ROOF.Height + 80, foot = ROOF.Height + 80 - 2 * half, wide = if part then (part :: BasePart).Size.X * 0.36 else 0 }
			place(wanted, `t{i},{j}`, name, CFrame.new(x, ROOF.Height + 80 - half, z) * CFrame.Angles(0, chance(i, j, 7) * 6.28, 0))
		end
	end
	for key, u in used do
		if string.sub(key, 1, 1) == "t" and not wanted[key] then
			u.part.Parent = nil
			free[u.name] = free[u.name] or {}
			table.insert(free[u.name], u.part)
			used[key] = nil
			teeth[key] = nil
		end
	end
end

function BelowRoof.hide()
	for _, u in used do u.part:Destroy() end
	for _, pool in free do
		for _, part in pool do part:Destroy() end
	end
	table.clear(used)
	table.clear(free)
	table.clear(teeth)
	table.clear(held)
	table.clear(slots)
	table.clear(glows)
	lights, patches, madeAt, shower, fill, showerTurn = {}, {}, nil, nil, nil, -1
	if mesh then mesh:Destroy() end
	mesh, body, failed = nil, nil, false
	lastCell = nil
	if folder then folder:Destroy() end
	folder = nil
end

return BelowRoof
