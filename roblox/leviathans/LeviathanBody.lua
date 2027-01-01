--!strict
-- Purpose: her real body on this screen: puts the imported pieces together, lays them on the bones of the moment and changes to lighter pieces far away. Looks only, the server's parts take the hits.
-- Dependencies: LeviathanMotion and Clips.Clip<Who> beside this module, or LeviathanLiving[<Who>] and LeviathanRig<Who> for the ones who live (their folder of meshes has the attribute Living); Sea; ReplicatedStorage.LeviathanMeshes.<Who> (filed by install_leviathan_bodies.lua). Without the meshes nothing happens.
-- Public: stage(id, stage, kindId), windup(id, what, x, z, seconds, ship's heading, her beam), ended(id); LeviathanClient calls them with the server's events.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")

local Motion = require((script.Parent :: any):WaitForChild("LeviathanMotion")) :: any
local Sea = require(ReplicatedStorage:WaitForChild("Sea")) :: any

local CFG = {
	Mid = 2600, Far = 6500, Slack = 0.12, -- studs from the eye where the lighter pieces take over; share they overlap, so nothing flickers between two
	Beat = { Near = 0, Mid = 1 / 30, Far = 1 / 12 }, -- seconds between two poses
	Repeat = { Shaqum = { piece = "Middle", times = 4 } }, -- the length of him that is laid down again and again
	Throat = { Shaqum = { bone = "S01", at = Vector3.new(0, 0, 49.5), size = Vector3.new(162, 150, 108) } }, -- closes a gullet that ends open: a black egg behind the lip, in the rest frame of that bone (right, up, back). On the neck, not the head: the neck bends away from the head and the egg would break through the skin
	Leave = { Shaqum = { Tail1 = true, Tail2 = true } }, -- always under the ice
}

local WATER = { -- what a living body throws up and carries out of the sea
	Spray = { size = Vector3.new(230, 4, 230), rate = 90, life = NumberRange.new(1.1, 2), speed = NumberRange.new(70, 150), spread = Vector2.new(24, 24), drop = -75, wide = 26, squash = 0 },
	Sheet = { size = Vector3.new(190, 1, 190), rate = 70, life = NumberRange.new(1.2, 2.2), speed = NumberRange.new(2, 8), spread = Vector2.new(10, 10), drop = -95, wide = 17, squash = 2.2 },
	-- what a blow tears out of the sea, once: a wall of water that stands over the masts and falls back late, and low foam that runs out in a ring
	Burst = { size = Vector3.new(300, 4, 300), count = 70, life = NumberRange.new(2.6, 4.2), speed = NumberRange.new(130, 330), spread = Vector2.new(16, 16), drop = -150, wide = 105, squash = 0.9 },
	Foam = { size = Vector3.new(140, 2, 140), count = 64, life = NumberRange.new(2.2, 3.4), speed = NumberRange.new(150, 210), spread = Vector2.new(0, 180), drop = -4, wide = 90, squash = -0.9, flat = true },
	Seen = 4000, -- studs from the eye; farther off only the sea itself moves
}
-- The haze of the game swallows a big body long before it is far away: at hunting distance two thirds of what the eye gets is haze, and a darker skin would win back a twentieth of that. So every piece of her is darkened once more on top of the haze, the farther off the more, with a thin wet rim that shows at night. Face and neck less, so feelers and markings stay; what stands in the sea least, so her foot sinks into mist.
local SHAPE = {
	From = 350, Full = 1300, -- studs from the eye: where it begins, where it is complete
	Most = 0.46, Face = 0.36, Foot = 0.2, -- how much of the haze it covers then: the body, head and neck, and a piece that is half under water
	Faces = { Head = true, Jaw = true, Front = true, Body1 = true, Neck = true, Beak = true },
	Light = { Eyes = 0.7, Rest = 0.3 }, -- the same for what glows, in its own colour: the eyes first
	Dark = { Lotan = Color3.fromRGB(14, 13, 28), Kishar = Color3.fromRGB(22, 17, 16), Shaqum = Color3.fromRGB(17, 16, 24), Nuru = Color3.fromRGB(10, 18, 22), Labbu = Color3.fromRGB(20, 14, 22) },
	Pale = { Labbu = { MouthLegs = Color3.fromRGB(186, 196, 198) } }, PaleMost = 0.55, -- wet limbs that must be seen against the sky: paler than the haze, not darker
	Rim = Color3.fromRGB(172, 188, 230), Day = 0.88, Night = 0.6, -- colour of the wet edge, and how thin it is
	Beat = 0.2, Ease = 1.6, -- seconds between two looks at what is out of the water; and how fast a piece follows, so nothing jumps
	Mist = { size = Vector3.new(420, 20, 420), rate = 9, life = NumberRange.new(5, 8), wide = 210, thick = 0.74 }, -- lies round her foot from afar
}
local SPARK = { Colour = Color3.fromRGB(196, 212, 255), Thick = 7, Seen = 4500, Lit = Color3.fromRGB(150, 168, 210), Most = 0.5 } -- the lines that light up on a body before she throws lightning, and how much it lights her
local SMOKE = "rbxasset://textures/particles/smoke_main.dds" -- the engine's own soft puff
local ASIDE = CFrame.new(0, 30000, 0) -- where a piece waits that nobody can see (up, because the engine destroys what falls too deep)

type Bend = { bone: Bone, n: number, turn: CFrame }
type Piece = { part: MeshPart, seat: CFrame, bends: { Bend }, track: number, detail: string, glow: boolean, tint: Highlight, share: number, want: number, most: number, new: boolean, dark: Color3? }
type Body = { id: number, kind: string, clip: any, director: any, pieces: { Piece }, poses: { { number } }, from: { { number } }, shown: string, due: number, folder: Folder, was: Vector3?, speed: number, living: boolean, over: boolean?, throat: { part: BasePart, n: number, at: CFrame }?, water: { [string]: { part: BasePart, emitter: ParticleEmitter } }?, mist: { part: BasePart, emitter: ParticleEmitter }?, looked: number, tinted: number, struck: number?, lamps: { part: MeshPart, colour: Color3, lights: { [string]: PointLight } }? }

local Body = {}
local live: { [number]: Body } = {}
local clips: { [string]: any } = {}
local beat: RBXScriptConnection?

---------------------------------------------------------------------- putting her together

-- The 24 ways an importer can have turned a mesh.
local WAYS: { CFrame } = {}
for a = 0, 3 do
	for b = 0, 3 do
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(b * math.pi / 2, 0, 0))
	end
	for _, c in { 1, -1 } do
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2))
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2) * CFrame.Angles(0, math.pi / 2, 0))
	end
end

local function clipOf(kind: string): any
	if clips[kind] == nil then
		local folder = (script.Parent :: any):FindFirstChild("Clips")
		local first = folder and folder:FindFirstChild("Clip" .. kind)
		if not first then
			return nil
		end
		local books = { (require(first) :: any) }
		for i = 2, books[1].books or 1 do
			table.insert(books, (require(folder:WaitForChild("Clip" .. kind .. i)) :: any))
		end
		clips[kind] = Motion.read(books)
	end
	return clips[kind]
end

-- Where every bone rests inside the mesh, seen from the part.
local function rests(part: MeshPart): ({ [string]: { bone: Bone, at: CFrame } }, Vector3?)
	local list, root = {}, nil
	local function walk(node: Instance, frame: CFrame)
		for _, b in node:GetChildren() do
			if b:IsA("Bone") then
				local at = frame * b.CFrame
				if b.Name == "Root" then
					root = at.Position
				end
				list[b.Name] = { bone = b, at = at }
				walk(b, at)
			end
		end
	end
	walk(part, CFrame.new())
	return list, root
end

-- Seats a piece by its bones: whichever way it was turned, the bones must lie where the clip says they rest.
local function seat(part: MeshPart, track: any): (CFrame?, { Bend })
	local bones, root = rests(part)
	if not root then
		return nil, {}
	end
	local best, off = WAYS[1], math.huge
	for _, way in WAYS do
		local sum = 0
		for n, name in track.names do
			local b = bones[name]
			if b then
				local r = track.rest[n]
				sum += (b.at.Position - root - way * Vector3.new(r[1], r[2], r[3])).Magnitude
			end
		end
		if sum < off then
			best, off = way, sum
		end
	end
	local bends = {}
	for n, name in track.names do
		local b = bones[name]
		if b then
			table.insert(bends, { bone = b.bone, n = n, turn = (best:Inverse() * b.at.Rotation).Rotation })
		end
	end
	return (CFrame.new(root) * best):Inverse(), bends
end

local function build(id: number, kind: string): Body?
	local meshes = ReplicatedStorage:FindFirstChild("LeviathanMeshes")
	local store = meshes and meshes:FindFirstChild(kind)
	local brain, rig = (script.Parent :: any):FindFirstChild("LeviathanLiving" .. kind) or (script.Parent :: any):FindFirstChild("LeviathanLiving"), (script.Parent :: any):FindFirstChild("LeviathanRig" .. kind)
	local living = store ~= nil and store:GetAttribute("Living") == true and brain ~= nil and rig ~= nil
	local joints: any = living and require(rig)
	local clip: any = store and (living and { tracks = joints.tracks or { joints } } or clipOf(kind)) -- a rig with several tracks: a length that is laid down again and again has a chain of its own
	if not store or not clip then
		return nil
	end
	local folder = Instance.new("Folder")
	folder.Name = "LeviathanBody" .. id
	local body: Body = { id = id, kind = kind, clip = clip, director = living and (require(brain) :: any).new(joints, id) or Motion.new(kind, clip), living = living, pieces = {}, poses = {}, from = {}, shown = "", due = 0, folder = folder, was = nil, speed = 0, looked = 0, tinted = 0 }
	for i in clip.tracks do
		body.poses[i], body.from[i] = {}, {}
	end
	local leave, rep = (CFG.Leave :: any)[kind] or {}, (CFG.Repeat :: any)[kind]
	for _, mesh in store:GetChildren() do
		local piece, detail = mesh:GetAttribute("Piece"), mesh:GetAttribute("Detail")
		local colour = mesh:GetAttribute("Colour")
		if mesh:IsA("MeshPart") and piece and not leave[piece] and (detail ~= "Glow" or colour) then -- a dim light is painted on the skin already
			local first, last = 1, 1
			if rep and rep.piece == piece then
				first, last = 2, math.min(1 + rep.times, #clip.tracks)
			end
			for track = first, last do
				local part = mesh:Clone()
				part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
				part.CastShadow = detail == "Near"
				local where, bends = seat(part, clip.tracks[track])
				if where then
					if detail == "Glow" then
						part.Material, part.CastShadow = Enum.Material.Neon, false
						part.Color = colour
					end
					local glow = detail == "Glow"
					local tint = Instance.new("Highlight")
					tint.DepthMode, tint.Enabled, tint.Adornee = Enum.HighlightDepthMode.Occluded, false, part
					tint.FillColor, tint.OutlineColor = glow and (colour :: Color3):Lerp(Color3.new(1, 1, 1), 0.3) or (SHAPE.Dark :: any)[kind] or SHAPE.Dark.Lotan, SHAPE.Rim
					local pale = not glow and (SHAPE.Pale :: any)[kind] and (SHAPE.Pale :: any)[kind][piece]
					tint.FillColor = pale or tint.FillColor
					tint.FillTransparency, tint.OutlineTransparency = 1, 1
					tint.Parent = part
					local face = (SHAPE.Faces :: any)[piece] == true
					local most = glow and (face and SHAPE.Light.Eyes or SHAPE.Light.Rest) or face and SHAPE.Face or pale and SHAPE.PaleMost or SHAPE.Most
					if glow and living and body.director.lamps then -- a lantern lights the skin round it; how bright, her own brain says
						for bone in body.director:lamps() do
							local b = part:FindFirstChild(bone, true)
							if b then
								local l = Instance.new("PointLight")
								l.Color, l.Range, l.Brightness, l.Shadows = colour :: Color3, 60, 0, false
								l.Parent = b
								body.lamps = body.lamps or { part = part, colour = colour :: Color3, lights = {} }
								body.lamps.lights[bone] = l
							end
						end
					end
					table.insert(body.pieces, { part = part, seat = where, bends = bends, track = track, detail = detail, glow = glow, tint = tint, share = most, want = most, most = most, new = true })
				else
					warn("LeviathanBody: " .. mesh.Name .. " has no bone Root")
				end
			end
		end
	end
	local throat = (CFG.Throat :: any)[kind]
	local n = throat and not living and table.find(clip.tracks[1].names, throat.bone)
	if n then
		local part = Instance.new("Part")
		part.Name, part.Shape, part.Size = "Throat", Enum.PartType.Block, throat.size
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
		part.Color, part.Material = Color3.new(0, 0, 0), Enum.Material.SmoothPlastic
		local egg = Instance.new("SpecialMesh") -- a Ball can't be longer than wide
		egg.MeshType = Enum.MeshType.Sphere
		egg.Parent = part
		body.throat = { part = part, n = n, at = CFrame.new(throat.at) }
	end
	if living and body.director.water then
		local water = {}
		for name, w in { Spray = WATER.Spray, Sheet = WATER.Sheet, Burst = WATER.Burst, Foam = WATER.Foam } :: { [string]: any } do
			local part = Instance.new("Part")
			part.Name, part.Size, part.Transparency = name, w.size, 1
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
			local e = Instance.new("ParticleEmitter")
			e.Color, e.LightInfluence = ColorSequence.new(Color3.fromRGB(196, 208, 214)), 1
			e.Lifetime, e.Speed, e.SpreadAngle, e.Acceleration = w.life, w.speed, w.spread, Vector3.new(0, w.drop, 0)
			e.Size = NumberSequence.new(w.wide * 0.4, w.wide)
			e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(0.4, 0.7), NumberSequenceKeypoint.new(1, 1) })
			e.Squash, e.Rate, e.Enabled = NumberSequence.new(w.squash), 0, false
			e.Texture = SMOKE
			if w.flat then -- thrown sideways, all the way round, and braked by the sea
				e.EmissionDirection, e.Drag = Enum.NormalId.Front, 0.7
			end
			e.Parent = part
			part.Parent = folder
			water[name] = { part = part, emitter = e }
		end
		body.water = water
	end
	local m = SHAPE.Mist
	local cloud, puff = Instance.new("Part"), Instance.new("ParticleEmitter")
	cloud.Name, cloud.Size, cloud.Transparency = "Mist", m.size, 1
	cloud.Anchored, cloud.CanCollide, cloud.CanTouch, cloud.CanQuery, cloud.CastShadow = true, false, false, false, false
	puff.Texture, puff.LightInfluence, puff.Lifetime, puff.Speed, puff.Rate, puff.Enabled = SMOKE, 1, m.life, NumberRange.new(2, 7), 0, false
	puff.SpreadAngle, puff.RotSpeed, puff.Size = Vector2.new(80, 80), NumberRange.new(-6, 6), NumberSequence.new(m.wide * 0.6, m.wide)
	puff.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, m.thick), NumberSequenceKeypoint.new(0.7, m.thick), NumberSequenceKeypoint.new(1, 1) })
	puff.Parent, cloud.Parent = cloud, folder
	body.mist = { part = cloud, emitter = puff }
	folder.Parent = workspace
	return body
end

local function pour(body: Body, t: number, far: number)
	local water = body.water
	if not water then
		return
	end
	local at, hard, neck, wet, blow = body.director:water()
	if blow and blow ~= body.struck then -- the moment of the last blow: a new one bursts once
		local fresh = body.struck ~= nil and t - blow < 0.5
		body.struck = blow
		if fresh and far < WATER.Seen then
			local share = 0.4 + 0.2 * ((Players.LocalPlayer and Players.LocalPlayer:GetAttribute("Quality") or 3) :: number) -- what QualityService mirrors there, 0 to 3; the lowest still shows where it fell
			for _, name in { "Burst", "Foam" } do
				water[name].part.CFrame = CFrame.new(at.x, Sea.level(at.x, at.z, t), at.z)
				water[name].emitter:Emit(math.ceil((WATER :: any)[name].count * share))
			end
		end
	end
	for _, name in { "Spray", "Sheet" } do
		local w = water[name]
		local k = far < WATER.Seen and (name == "Spray" and hard or wet) or 0
		w.emitter.Enabled = k > 0.02
		if k > 0.02 then
			local p = name == "Spray" and at or neck
			w.emitter.Rate = (WATER :: any)[name].rate * k
			w.part.CFrame = CFrame.new(p.x, Sea.level(at.x, at.z, t) + (name == "Spray" and 0 or p.y), p.z)
		end
	end
end

local spare: { BasePart } = {}
-- lightning that crawls up her skin: thin bright pieces between one point of her line and the next
local function crackle(body: Body, t: number, far: number)
	if not body.director.sparks then
		return
	end
	local b = body :: any
	b.line, b.arcs = b.line or {}, b.arcs or {}
	local n, lit = body.director:sparks(b.line)
	n = far < SPARK.Seen and n or 0
	for i = 2, n do
		local a, c, k = b.line[i - 1][1], b.line[i][1], b.line[i][2]
		local p = b.arcs[i - 1]
		if not p then
			p = table.remove(spare) or Instance.new("Part")
			p.Name, p.Material, p.Color = "Spark", Enum.Material.Neon, SPARK.Colour
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
			p.Parent = body.folder
			b.arcs[i - 1] = p
		end
		local sea = Sea.level(a.x, a.z, t)
		local from, to = Vector3.new(a.x, a.y + sea, a.z), Vector3.new(c.x, c.y + sea, c.z)
		p.Transparency = 1 - k
		p.Size = Vector3.new(SPARK.Thick * (0.4 + 0.6 * k), SPARK.Thick * (0.4 + 0.6 * k), (to - from).Magnitude + 3)
		p.CFrame = CFrame.lookAt((from + to) / 2, to)
	end
	for i = #b.arcs, math.max(n, 1), -1 do
		local p = table.remove(b.arcs)
		p.Parent = nil
		table.insert(spare, p)
	end
	if lit > 0.02 or b.lit then -- for a moment the bolt shows all of her
		b.lit = lit > 0.02
		for _, p in body.pieces do
			if not p.glow and p.part.Parent then
				p.dark = p.dark or p.tint.FillColor
				p.tint.FillColor = (p.dark :: Color3):Lerp(SPARK.Lit, lit)
				if lit > 0.02 then
					p.tint.Enabled = true
					p.tint.FillTransparency = math.min(p.tint.FillTransparency, 1 - SPARK.Most * lit)
				end
			end
		end
	end
end

local function drop(id: number)
	local body = live[id]
	if not body then
		return
	end
	live[id] = nil
	for _, p in body.pieces do
		p.part:Destroy()
	end
	if body.throat then
		body.throat.part:Destroy()
	end
	body.folder:Destroy()
	if not next(live) and beat then
		beat:Disconnect()
		beat = nil
	end
end

---------------------------------------------------------------------- every picture

local function detailAt(body: Body, far: number): string
	local s = CFG.Slack
	if body.shown == "Near" then
		return far < CFG.Mid * (1 + s) and "Near" or "Mid"
	elseif body.shown == "Far" then
		return far > CFG.Far * (1 - s) and "Far" or "Mid"
	elseif body.shown == "Mid" then
		return far < CFG.Mid * (1 - s) and "Near" or far > CFG.Far * (1 + s) and "Far" or "Mid"
	end
	return far < CFG.Mid and "Near" or far < CFG.Far and "Mid" or "Far"
end

local function showOnly(body: Body, detail: string)
	if body.shown == detail then
		return
	end
	body.shown, body.due, body.looked = detail, 0, 0
	for _, p in body.pieces do
		local on = p.detail == detail or (p.glow and (detail ~= "Far" or p.most == SHAPE.Light.Eyes))
		p.part.Parent = on and body.folder or nil :: any
	end
	if body.throat then
		body.throat.part.Parent = detail ~= "none" and body.folder or nil :: any
	end
end

-- her outline against the haze: how much every piece needs it from here
local function outline(body: Body, t: number, far: number)
	local k = math.clamp((far - SHAPE.From) / (SHAPE.Full - SHAPE.From), 0, 1)
	k *= k * (3 - 2 * k)
	local night = math.clamp((math.abs(Lighting.ClockTime - 12.5) - 5) / 1.5, 0, 1)
	local rim = (1 - SHAPE.Day + (SHAPE.Day - SHAPE.Night) * night) * k
	local look = t >= body.looked
	local follow = math.clamp((t - body.tinted) * SHAPE.Ease, 0, 1)
	body.tinted = t
	local foot, feet = Vector3.zero, 0
	for _, p in body.pieces do
		if p.part.Parent and look and k > 0.02 then
			local out, all = 0, 0
			for i = 1, #p.bends, math.max(1, #p.bends // 8) do
				local at = p.bends[i].bone.TransformedWorldCFrame.Position
				local over = at.Y < 20000 and at.Y - Sea.level(at.X, at.Z, t) or -1000
				all += 1
				out += over > 0 and 1 or 0
				if math.abs(over) < 260 then
					foot += Vector3.new(at.X, at.Y - over, at.Z)
					feet += 1
				end
			end
			local dry = all > 0 and out / all or 0
			p.want = dry == 0 and 0 or p.glow and p.most or math.min(p.most, SHAPE.Foot + (p.most - SHAPE.Foot) * math.clamp(dry * 2 - 1, 0, 1))
			if p.new then
				p.share, p.new = p.want, false
			end
		elseif not p.part.Parent then
			p.new = true -- a lighter piece takes over with what its place needs, not from nothing
		end
		if p.part.Parent then
			p.share += (p.want - p.share) * follow
			p.tint.Enabled = k * p.share > 0.01
			p.tint.FillTransparency = 1 - p.share * k
			p.tint.OutlineTransparency = p.glow and 1 or 1 - rim * math.min(1, p.share / SHAPE.Face)
		end
	end
	if look then
		body.looked = t + SHAPE.Beat
		local mist = body.mist
		if mist then
			mist.emitter.Enabled = feet > 0 and k > 0.1
			mist.emitter.Rate = SHAPE.Mist.rate * k
			if feet > 0 then
				mist.part.CFrame = CFrame.new(foot / feet + Vector3.yAxis * 10)
				local air = Lighting:FindFirstChildOfClass("Atmosphere")
				mist.emitter.Color = ColorSequence.new(air and air.Color or Lighting.FogColor)
			end
		end
	end
end

-- where a joint of the clip stands now, in her own frame
local function joint(track: any, pose: { number }, n: number): CFrame
	local q, rest, up = (n - 1) * 7, track.rest[n], track.parent[n]
	local move = CFrame.new(pose[q + 5], pose[q + 6], pose[q + 7], pose[q + 1], pose[q + 2], pose[q + 3], pose[q + 4])
	if up == 0 then
		return CFrame.new(rest[1], rest[2], rest[3]) * move
	end
	local from = track.rest[up]
	return joint(track, pose, up) * CFrame.new(rest[1] - from[1], rest[2] - from[2], rest[3] - from[3]) * move
end

-- a length of a long body that lies deep below needs no work and is put aside
local function seen(body: Body, track: number): boolean
	return not body.living or not body.director.shown or body.director:shown(track)
end

local parts, frames = {}, {}
local function swallow(body: Body, origin: CFrame)
	local throat = body.throat
	if throat and body.poses[1][1] then
		table.insert(parts, throat.part)
		table.insert(frames, origin * joint(body.clip.tracks[1], body.poses[1], throat.n) * throat.at)
	end
end

local function draw(body: Body, t: number, dt: number, eye: Vector3)
	local world = workspace:FindFirstChild("Leviathans")
	local model = world and world:FindFirstChild(body.kind .. body.id)
	local at: Vector3? = model and model:GetAttribute("At") or body.was -- x, yaw, z
	if not at then
		return
	end
	if body.was then
		local v = math.sqrt((at.X - body.was.X) ^ 2 + (at.Z - body.was.Z) ^ 2)
		if v > 0 then -- the server tells her place ten times a second
			body.speed += (math.min(v / 0.1, 200) - body.speed) * 0.2
		else
			body.speed *= math.exp(-dt)
		end
	end
	body.was = at
	local prey = body.living and model and model:GetAttribute("Prey") or nil
	local show = body.director:step(t, at.X, at.Z, at.Y, body.speed, prey and vector.create(prey.X, 0, prey.Z))
	if show.hidden then
		showOnly(body, "none")
		for _, w in body.water or {} :: any do
			w.emitter.Enabled = false
		end
		if body.over then
			drop(body.id)
		end
		return
	end
	local origin = CFrame.new(show.x, Sea.level(show.x, show.z, t) - show.lower, show.z) * CFrame.Angles(0, show.yaw, 0)
	local far = (origin.Position - eye).Magnitude
	showOnly(body, detailAt(body, far))
	pour(body, t, far)
	outline(body, t, far)
	crackle(body, t, far)
	local lamps = body.lamps
	if lamps then
		local most = 0
		for bone, k in body.director:lamps() do
			most = math.max(most, k)
			if lamps.lights[bone] then
				lamps.lights[bone].Brightness = 2.5 * k
			end
		end
		lamps.part.Color = lamps.colour:Lerp(Color3.new(0, 0, 0), 1 - math.clamp(0.12 + 0.88 * most, 0, 1))
	end
	for _, p in body.pieces do
		if p.part.Parent then
			table.insert(parts, p.part)
			table.insert(frames, seen(body, p.track) and origin * p.seat or ASIDE)
		end
	end
	if t < body.due then
		swallow(body, origin)
		return
	end
	body.due = t + ((CFG.Beat :: any)[body.shown] or 0)
	if body.living then
		body.director.calm = body.shown == "Far"
		for i in body.clip.tracks do
			if seen(body, i) then
				body.director:pose(body.poses[i], i)
			end
		end
	end
	for i, track in body.living and {} or body.clip.tracks do
		Motion.pose(body.clip, track, show.at, body.poses[i])
		if show.k < 1 then
			Motion.pose(body.clip, track, show.from, body.from[i])
			Motion.mix(body.poses[i], body.from[i], show.k)
		end
	end
	swallow(body, origin)
	for _, p in body.pieces do
		if p.part.Parent and seen(body, p.track) then
			local pose = body.poses[p.track]
			for _, b in p.bends do
				local q = (b.n - 1) * 7
				local move = CFrame.new(pose[q + 5], pose[q + 6], pose[q + 7], pose[q + 1], pose[q + 2], pose[q + 3], pose[q + 4])
				b.bone.Transform = b.turn:Inverse() * move * b.turn
			end
		end
	end
end

local function every(dt: number)
	local eye = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position
	if not eye then
		return
	end
	table.clear(parts)
	table.clear(frames)
	local t = workspace:GetServerTimeNow()
	for _, body in live do
		draw(body, t, dt, eye)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

---------------------------------------------------------------------- what the server tells

function Body.stage(id: number, stage: string, kind: string)
	local body = live[id] or build(id, kind)
	if not body then
		return
	end
	live[id] = body
	body.director:stage(stage, workspace:GetServerTimeNow())
	if not beat then
		beat = RunService.PreRender:Connect(every)
	end
end

function Body.windup(id: number, what: string, x: number, z: number, seconds: number, ship: number?, beam: number?)
	local body = live[id]
	if body then
		body.director:windup(what, x, z, seconds, workspace:GetServerTimeNow(), ship, beam)
	end
end

-- The server's model is gone at once; she stays for the seconds it takes her to go down.
function Body.ended(id: number)
	local body = live[id]
	if body then
		body.over = true
		body.director:stage("over", workspace:GetServerTimeNow())
	end
end

return Body
