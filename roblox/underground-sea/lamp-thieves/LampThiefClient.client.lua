--!strict
-- Purpose: the lamp thieves on this screen: runs the same movement code as the server on the ship as she is drawn here, lays it on the skinned pieces, the stolen light in their bodies, their sounds. Looks only.
-- Dependencies: ReplicatedStorage.LampThieves (Data, Road, Mind and the movement code), .LampThiefMeshes (filed by the installer), .LampThiefRemote (LampThiefService), .Ships.ShipClient. Without the meshes nothing is drawn.
-- Public: none. Nothing runs while no thief is on any ship.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Folder = ReplicatedStorage:WaitForChild("LampThieves")
local Data = require(Folder:WaitForChild("LampThiefData")) :: any
local Road = require(Folder:WaitForChild("LampThiefRoad")) :: any
Road.use(require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipConfig")))
local Mind = require(Folder:WaitForChild("LampThiefMind")) :: any
local Live = require(Folder:WaitForChild("LivePose")) :: any
local RIGS = { Stalk = require(Folder:WaitForChild("StalkRig")) :: any, Snuffer = require(Folder:WaitForChild("SnufferRig")) :: any }
local ShipClient = require(ReplicatedStorage:WaitForChild("Ships"):WaitForChild("ShipClient")) :: any
local player = Players.LocalPlayer

local V, dot = vector.create, vector.dot
local VIEW, GLOW = Data.View, Data.Glow
local MIDDLE = { Stalk = "P4", Snuffer = "S26" } -- the joint the pieces are hung on: near the middle of the animal, so the engine never thinks it out of view
local SPLASH = { drop = true }

type Frame = { p: vector, x: vector, y: vector, z: vector }
type Bend = { bone: Bone, n: number, turn: CFrame, back: CFrame }
type Piece = { part: MeshPart, seat: CFrame, bends: { Bend }, detail: string, when: string? }
type Thief = {
	ship: number, kind: string, hull: string, seed: number, sim: any, road: any, world: any, has: boolean, foe: number?, place: number,
	pieces: { Piece }, folder: Folder, shown: string, asleep: boolean, owed: number, out: { number }, rel: Frame?, lamp: Light, ember: Light, lampRel: vector?, emberRel: vector?, wet: boolean?, noise: { [string]: Sound },
}
type Light = { part: Part, light: PointLight }

local thieves: { [number]: Thief } = {}
local link: RBXScriptConnection?

---------------------------------------------------------------------- putting it together

-- The 24 ways an importer can have turned a mesh (as LeviathanBody).
local WAYS: { CFrame } = {}
for a = 0, 3 do
	for b = 0, 3 do table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(b * math.pi / 2, 0, 0)) end
	for _, c in { 1, -1 } do
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2))
		table.insert(WAYS, CFrame.Angles(0, a * math.pi / 2, 0) * CFrame.Angles(0, 0, c * math.pi / 2) * CFrame.Angles(0, math.pi / 2, 0))
	end
end

-- Seats a piece by its bones: whichever way it was turned, they must lie where the rig says they rest (ahead, left, up -> right, up, back).
local function seat(part: MeshPart, rig: any): (CFrame?, { Bend })
	local bones: { [string]: { bone: Bone, at: CFrame } } = {}
	local function walk(node: Instance, frame: CFrame)
		for _, b in node:GetChildren() do
			if b:IsA("Bone") then
				local at = frame * b.CFrame
				bones[b.Name] = { bone = b, at = at }
				walk(b, at)
			end
		end
	end
	walk(part, CFrame.new())
	if not bones.Root then return nil, {} end
	local root = bones.Root.at.Position
	local best, off = WAYS[1], math.huge
	for _, way in WAYS do
		local sum = 0
		for name, b in bones do
			local r = rig.at[name]
			if r then sum += (b.at.Position - root - way * Vector3.new(-r.y, r.z, -r.x)).Magnitude end
		end
		if sum < off then best, off = way, sum end
	end
	local bends = {}
	for n, name in rig.names do
		local b = bones[name]
		if b then
			local turn = (best:Inverse() * b.at.Rotation).Rotation
			table.insert(bends, { bone = b.bone, n = n, turn = turn, back = turn:Inverse() })
		end
	end
	return (CFrame.new(root) * best):Inverse(), bends
end

local function lightOf(folder: Folder, name: string, set: any): Light
	local part = Instance.new("Part")
	part.Name, part.Shape, part.Size = name, Enum.PartType.Ball, Vector3.one * GLOW.Ball
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Material, part.Color, part.Transparency = Enum.Material.Neon, Color3.fromRGB(table.unpack(GLOW.Core)), 1
	local light = Instance.new("PointLight")
	light.Shadows, light.Color, light.Range, light.Brightness, light.Enabled = false, Color3.fromRGB(table.unpack(GLOW.Color)), set.Range, set.Brightness, false
	light.Parent = part
	part.Parent = folder
	return { part = part, light = light }
end

local function quality(): number
	return math.clamp((player:GetAttribute("Quality") or 2) :: number, 0, 3)
end

local function sound(t: Thief, slot: string)
	local set = Data.Sounds[t.kind][slot]
	if not set or set.Id == "" or t.shown == "" then return end
	local s = t.noise[slot]
	if not s then
		s = Instance.new("Sound")
		s.Name, s.SoundId, s.Volume, s.PlaybackSpeed = slot, set.Id, set.Volume, set.Speed
		s.RollOffMode, s.RollOffMinDistance, s.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 12, Data.Sounds.Far
		s.Parent = t.lamp.part
		t.noise[slot] = s
	end
	s:Play()
end

-- its movement from a standstill: at the beginning, and when it comes into sight again
local function wake(t: Thief)
	t.sim = Mind.body(t.kind, t.road, t.seed)
	Mind.place(t.kind, t.sim, t.place)
	if t.has then
		if t.kind == "Stalk" then t.sim.held, t.sim.off, t.sim.stored = "breast", true, 1 else t.sim.lit = 1 end
	end
	t.owed, t.rel = 0, nil
end

local function show(t: Thief, detail: string)
	if t.asleep and detail ~= "" then wake(t) end
	t.shown, t.asleep = detail, detail == ""
	local lit = t.sim and t.sim.held == "breast"
	for _, p in t.pieces do
		local on = p.detail == detail and (p.when == nil or (p.when == "lit") == (lit or false))
		local parent = on and t.folder or nil
		if p.part.Parent ~= parent then
			p.part.Parent = parent :: any
			t.rel = nil -- a piece that has just come is laid out before it is seen
		end
	end
end

local function drop(id: number)
	local t = thieves[id]
	if not t then return end
	thieves[id] = nil
	for _, p in t.pieces do p.part:Destroy() end
	t.folder:Destroy()
	if next(thieves) == nil and link then
		link:Disconnect()
		link = nil
	end
end

---------------------------------------------------------------------- every picture

local parts: { BasePart }, places: { CFrame }, moves: { CFrame } = {}, {}, {}

local function inFrame(f: Frame, v: vector): vector
	return V(dot(v, f.x), dot(v, f.y), dot(v, f.z))
end
local function relTo(ship: Frame, f: Frame): Frame
	return { p = inFrame(ship, f.p - ship.p), x = inFrame(ship, f.x), y = inFrame(ship, f.y), z = inFrame(ship, f.z) }
end
local function outOf(ship: Frame, r: Frame): Frame
	return { p = Road.at(ship, r.p), x = Live.way(ship, r.x), y = Live.way(ship, r.y), z = Live.way(ship, r.z) }
end
local function game3(w: any, v: vector): Vector3
	return Vector3.new(Road.back(w, v))
end
local function direction(w: any, v: vector): Vector3
	return Vector3.new(v.y * w.c + v.x * w.s, v.z, -v.y * w.s + v.x * w.c)
end

local one = { names = { "" }, parent = { 0 }, at = {} }
local tmp: { number } = {}
-- the numbers of all bones, the topmost ones seen from the frame the pieces hang in
local function numbers(rig: any, F: { [string]: Frame }, model: Frame, out: { number })
	Live.numbers(rig, F, out)
	for n, name in rig.names do
		if rig.parent[n] == 0 then
			one.names[1], one.at[name] = name, rig.at[name]
			Live.numbers(one, { [name] = relTo(model, F[name]) }, tmp)
			table.move(tmp, 1, 7, (n - 1) * 7 + 1, out)
		end
	end
end

local function detailAt(t: Thief, far: number): string
	local s, now = VIEW.Slack, t.shown
	local near, mid, last = VIEW.Near, VIEW.Mid, VIEW.Far
	if now == "Near" then near *= 1 + s elseif now ~= "" then near *= 1 - s end
	if now == "Far" then mid *= 1 - s end
	if now == "" then last *= 1 - s end
	return far < near and "Near" or far < mid and "Mid" or far < last and "Far" or ""
end

local function glow(t: Thief, w: any, ship: Frame)
	local sim, share = t.sim, VIEW.Light[quality()]
	local carried = t.kind == "Stalk" and sim.held == "claws" and sim.off
	local inside = t.kind == "Stalk" and sim.held == "breast" or t.kind == "Snuffer" and (sim.held == "neck" or sim.lit > 0)
	local on = t.shown ~= "" and t.shown ~= "Far"
	local a, b = t.lamp, t.ember
	a.part.Transparency = carried and 0 or 1
	a.light.Enabled = on and share > 0 and (carried or inside) or false
	a.light.Brightness = GLOW.Stolen.Brightness * share
	b.light.Enabled = on and share > 0 and t.kind == "Stalk"
	b.light.Brightness = GLOW.Ember.Brightness * share
	if t.lampRel then
		table.insert(parts, a.part)
		table.insert(places, CFrame.new(game3(w, Road.at(ship, t.lampRel))))
	end
	if t.emberRel then
		table.insert(parts, b.part)
		table.insert(places, CFrame.new(game3(w, Road.at(ship, t.emberRel))))
	end
end

local function draw(t: Thief, dt: number, eye: Vector3)
	local ship = ShipClient.byId(t.ship)
	local pose = ship and ship.predict and ship.predict.pose
	if not pose then
		if not t.asleep then show(t, "") end
		return
	end
	local w = Road.water(pose.x, pose.z, pose.yaw)
	local frame: Frame = Road.frame(0, pose.y, 0, 0, pose.pitch, pose.roll)
	local detail = detailAt(t, (game3(w, Road.lamp(t.road, frame)) - eye).Magnitude)
	show(t, detail)
	if detail == "" then return end
	local sim, rig = t.sim, (RIGS :: any)[t.kind]
	t.owed += dt
	local hz = detail == "Near" and VIEW.Hz.Near[quality()] or VIEW.Hz[detail]
	if t.owed >= 1 / hz or not t.rel then
		local world = Mind.world(t.kind, t.road, frame, t.world)
		local foe = t.foe and Players:GetPlayerByUserId(t.foe)
		local root = foe and foe.Character and foe.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root then
			local p = root.Position
			world.foe = Road.into(w, p.X, p.Y, p.Z)
		end
		world.foe = world.foe or world.lamp
		sim:step(math.clamp(t.owed, 1 / 240, 0.25), world)
		t.owed = 0
		for name in sim.events do sound(t, name) end
		local F = sim.frames
		local hold: Frame = F[MIDDLE[t.kind]]
		local model: Frame = { p = hold.p - Live.way(hold, rig.at[MIDDLE[t.kind]]), x = hold.x, y = hold.y, z = hold.z }
		numbers(rig, F, model, t.out)
		t.rel = relTo(frame, model)
		local at = if t.kind == "Snuffer" and sim.lit > 0 and not sim.held then F.GulL3.p else sim.lamp
		t.lampRel = at and inFrame(frame, at - frame.p) or nil
		t.emberRel = F.Lamp4 and inFrame(frame, F.Lamp4.p - frame.p) or nil
		local wet = hold.p.z < pose.y
		if t.wet == false and wet and SPLASH[sim.mode] then sound(t, "splash") end
		t.wet = wet
		local out = t.out
		for n = 1, #rig.names do -- once a bone; most bones are in several pieces
			local q = (n - 1) * 7
			moves[n] = CFrame.new(out[q + 5], out[q + 6], out[q + 7], out[q + 1], out[q + 2], out[q + 3], out[q + 4])
		end
		for _, p in t.pieces do
			if p.part.Parent then
				for _, b in p.bends do
					b.bone.Transform = b.back * moves[b.n] * b.turn
				end
			end
		end
	end
	local m = outOf(frame, t.rel :: Frame)
	local origin = CFrame.fromMatrix(game3(w, m.p), direction(w, -m.y), direction(w, m.z), direction(w, -m.x))
	for _, p in t.pieces do
		if p.part.Parent then
			table.insert(parts, p.part)
			table.insert(places, origin * p.seat)
		end
	end
	glow(t, w, frame)
end

local function every(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then return end
	table.clear(parts)
	table.clear(places)
	for _, t in thieves do draw(t, dt, camera.CFrame.Position) end
	if #parts > 0 then workspace:BulkMoveTo(parts, places, Enum.BulkMoveMode.FireCFrameChanged) end
end

---------------------------------------------------------------------- what the server tells

local on: { [string]: (...any) -> () } = {}

function on.came(id: number, kind: string, seed: number, state: any)
	drop(id)
	local road, store = Road.of(state.hull), ReplicatedStorage:FindFirstChild("LampThiefMeshes")
	local set = store and store:FindFirstChild(kind)
	if not road or not set then return end
	local folder = Instance.new("Folder")
	folder.Name = "LampThief" .. id
	local t: Thief = {
		ship = id, kind = kind, hull = state.hull, seed = seed, sim = nil, road = road, world = {}, has = state.has, foe = nil, place = state.at,
		pieces = {}, folder = folder, shown = "", asleep = false, owed = 0, out = {}, rel = nil, lamp = lightOf(folder, "Lamp", GLOW.Stolen), ember = lightOf(folder, "Ember", GLOW.Ember), lampRel = nil, emberRel = nil, wet = nil, noise = {},
	}
	for _, mesh in set:GetChildren() do
		if mesh:IsA("MeshPart") then
			local part = mesh:Clone()
			part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery = true, false, false, false
			part.CastShadow = mesh:GetAttribute("Detail") == "Near" and mesh.Material ~= Enum.Material.Neon
			local where, bends = seat(part, (RIGS :: any)[kind])
			if where then
				table.insert(t.pieces, { part = part, seat = where, bends = bends, detail = mesh:GetAttribute("Detail"), when = mesh:GetAttribute("When") })
			else
				part:Destroy()
				warn("LampThiefClient: " .. mesh.Name .. " has no bone Root")
			end
		end
	end
	wake(t)
	if state.mode ~= "still" then t.sim:order(state.mode, { to = state.to }) end
	folder.Parent = workspace
	thieves[id] = t
	link = link or RunService.PreRender:Connect(every)
end

function on.order(id: number, name: string, to: number?, foe: number?)
	local t = thieves[id]
	if not t then return end
	t.foe = foe or t.foe
	if to then t.place = to end -- where it will be: enough for whoever does not see the way
	if not t.asleep then
		t.sim:order(name, { to = to })
		if name == "strike" then sound(t, "warn") end
	end
end

function on.has(id: number, has: boolean)
	local t = thieves[id]
	if t then t.has = has end
end

on.gone = drop

local remote = ReplicatedStorage:WaitForChild("LampThiefRemote") :: RemoteEvent
remote.OnClientEvent:Connect(function(what: string, ...)
	local fn = on[what]
	if fn then fn(...) end
end)
remote:FireServer("list")
