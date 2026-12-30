--!strict
-- Purpose: the hired hands of a ship at their work: on the halyards, at the bows, at the lookout, on a plank over the side while they mend her, all down together at "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, SailorData, SailorPose, ElysiumTheme, ElysiumUI; ReplicatedStorage.ShipMeshes.Sailors (<who>_<piece>, see README; without it plain figures stand in). Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw, post, job, who } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, mending, stage?), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:destroy(); ShipCrew.setQuality(level), .Apart, .phase(hullId, post), .steering(hullId) -> job; crew.sail, crew.rudder: what a hired rower goes by.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	Slow = 160, -- beyond this they move every third frame
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Shout = 0.9, -- seconds the call is read
	Rope = Vector3.new(0.13, 0.13, 1), -- the ropes of the plank over the side
	RopeUp = 8.2, -- studs from the plank to the rail
	Halyard = { Thick = 0.16, Aloft = 0.62, Grip = 4.2 }, -- the rope a hauler pulls on, how far up the mast it leads, and at what height the fists hold it
	Marks = 4, Mark = Vector3.new(0.24, 0.24, 0.5), -- dark whippings on it: they are what shows that it runs
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
ShipCrew.Apart = 2.7 -- how far from the middle of the plank each of the two stands
local quality = 2
local PHASE = 0.37 -- no two hands move alike

-- Who does which work. The rest of the crew is dealt out in turn.
local AT_POST = { sails = { "BoatAesir", "haul" }, mend = { "SeWright", "rail" }, watch = { "SeCaller", "look" }, oil = { "BayMender", "lamp" }, fore = { "Fisher", "rail" }, helm = { "Fisher", "row" } }
local OTHERS = { "SeMender", "BoatWoman", "Fisher", "BayMender", "BoatAesir" }
local PIECES: { string } = SailorPose.Pieces
-- Decks too full for the general rule: where the other hands stand, { x, z, yaw }.
local SPOTS: { [string]: { { number } } } = {
	StormCutter = { { -4.9, 15, math.pi / 2 }, { 4.6, 24, -math.pi / 2 }, { -4.6, -9, math.pi / 2 } },
	Lifter = { { 18.4, 5, -math.pi / 2 }, { 8, 30, -0.4 }, { -18.2, -10, math.pi / 2 }, { -5, -24, 0.3 } },
	Cog = { { 11.2, 14, -math.pi / 2 }, { -11.2, -14, math.pi / 2 }, { 11.2, -5, -math.pi / 2 }, { -8.6, 36, math.pi / 2 }, { 8.6, 30, -math.pi / 2 } },
}

-- The stand-in for a piece whose mesh is missing: { size, colour }.
local PLAIN: { [string]: { any } } = {
	LowerTorso = { Vector3.new(1.9, 0.5, 1), "Fog" }, UpperTorso = { Vector3.new(1.9, 1.6, 1), "InkSoft" }, Head = { Vector3.new(1.15, 1.2, 1.15), "Ink" },
	UpperArm = { Vector3.new(0.9, 1.2, 0.9), "InkSoft" }, LowerArm = { Vector3.new(0.85, 1.3, 0.85), "Ink" }, UpperLeg = { Vector3.new(0.95, 1.2, 0.95), "Fog" }, LowerLeg = { Vector3.new(0.95, 1.5, 0.95), "Fog" },
}
local AWAY = CFrame.new(0, -5000, 0) -- below the world: cheaper than making and destroying a figure at every change of posts

-- Where they stand: one at every post but the wheel, then one behind each bow. Facing outboard.
function ShipCrew.places(hullId: string): { { x: number, y: number, z: number, yaw: number, post: string?, job: string, who: string } }
	local list: { any } = {}
	local rowed = ShipConfig.hull(hullId).rowed
	for _, p in Muster.list(hullId) do
		if rowed then -- one pair of oars, one hand: whoever comes to row sends them ashore
			if p.id == "helm" then
				table.insert(list, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, post = "helm", who = AT_POST.helm[1], job = "row" })
			end
			continue
		end
		if p.id ~= "helm" and p.id ~= "port" and p.id ~= "starboard" then
			table.insert(list, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, post = p.id, who = AT_POST[p.id][1], job = AT_POST[p.id][2] })
		end
	end
	local function floor(x: number, z: number): number?
		for _, f in ShipDeck.floors(hullId) do
			if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
				return f.y
			end
		end
		return nil
	end
	local function add(x: number, z: number, yaw: number)
		local y = floor(x, z)
		if y then
			table.insert(list, { x = x, y = y, z = z, yaw = yaw, post = x < 0 and "port" or "starboard", who = OTHERS[#list % #OTHERS + 1], job = "rail" })
		end
	end
	if rowed then
		return list
	end
	local hull = ShipConfig.hull(hullId)
	if hull.bank then -- the rest sit to the oars, from amidships outward, a pair at a time
		for i = 0, #hull.bank.locks * 2 - 1 do
			local n = math.floor(i / 2)
			local oar = math.ceil(#hull.bank.locks / 2) + (n % 2 == 0 and -1 or 1) * math.ceil(n / 2)
			local lock, side = hull.bank.locks[oar], i % 2 == 0 and 1 or -1
			if lock then
				table.insert(list, { x = side * (lock.x - hull.bank.Inboard + 0.6), y = hull.deck, z = lock.z - hull.bank.Seat, yaw = math.pi, oar = oar, post = side < 0 and "port" or "starboard", who = OTHERS[i % #OTHERS + 1], job = "row" })
			end
		end
		return list
	elseif SPOTS[hullId] then
		for _, p in SPOTS[hullId] do
			add(p[1], p[2], p[3])
		end
		return list
	end
	local wheel, mast = ShipDeck.wheel(hullId), hull.mast
	if hull.crew.max >= 10 then -- a second pair of arms on the halyards, and an officer beside the wheel
		local y = floor(-hull.beam * 0.22, mast.z - 2)
		if y then
			table.insert(list, { x = -hull.beam * 0.22, y = y, z = mast.z - 2, yaw = 0.5, who = "SeMender", job = "haul" })
		end
		table.insert(list, { x = wheel.x - hull.beam * 0.22, y = wheel.y, z = wheel.z - 3, yaw = 0.2, who = "BoatCaptain", job = "officer" })
	end
	local port, starboard = ShipGunnery.mounts(hullId, "port"), ShipGunnery.mounts(hullId, "starboard")
	for i = 1, #port do
		-- port and starboard in turn, so a small crew still stands on both sides
		local s, p = starboard[i], port[#port + 1 - i]
		add(s.x * 0.68, s.z, -math.pi / 2)
		add(p.x * 0.68, p.z, math.pi / 2)
	end
	if #port == 0 then
		for i = 1, math.min(hull.crew.max, 6) do
			local side = i % 2 == 0 and 1 or -1
			add(side * hull.beam * 0.26, hull.length * (-0.26 + 0.085 * i), -side * math.pi / 2)
		end
	end
	return list
end

-- The beat somebody at a post works to, hired or not: the rope runs to the same one.
function ShipCrew.phase(hullId: string, post: string): number
	for i, p in ShipCrew.places(hullId) do
		if p.post == post then
			return i * PHASE
		end
	end
	return 0
end

-- How far somebody has let the work go and holds on instead, 0 to 1. Not all at once: the steady ones stay longest, and whoever steers never does.
function ShipCrew.fear(peril: number, phase: number, job: string): number
	if peril <= 0 or job == "helm" or job == "tiller" or job == "row" then
		return 0
	end
	local k = math.clamp((peril * 1.3 - phase * 0.618 % 1) / 0.3, 0, 1)
	return k * k * (3 - 2 * k)
end

-- How somebody stands at what she is steered with: SailorPose's job.
function ShipCrew.steering(hullId: string): string
	local h = ShipConfig.hull(hullId)
	return h.rowed and "row" or h.tiller and "tiller" or "helm"
end

function ShipCrew.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipCrew.new(hullId: string, parent: Instance): any
	local places = ShipCrew.places(hullId)
	local self = setmetatable({
		hull = hullId, places = places, parent = parent, parts = {}, frames = {}, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
		rig = {}, rigged = false, lines = {} :: { any }, ropes = {}, ropeFrames = {}, frame = 0, was = nil :: CFrame?, sail = 0, rudder = 0, peril = 0, hole = 0,
	}, ShipCrew)
	self.folder.Name = "Crew"
	return self
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function piece(who: string, name: string): BasePart
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local sailors = meshes and meshes:FindFirstChild("Sailors")
	local mesh = sailors and sailors:FindFirstChild(who .. "_" .. name) :: BasePart?
	if mesh then
		return mesh:Clone()
	end
	local plain = PLAIN[name] or PLAIN[string.sub(name, 1, -2)]
	local d, p = SailorData[who], Instance.new("Part")
	p.Size, p.Color = Vector3.new(plain[1].X * d.w, plain[1].Y * d.h, plain[1].Z), Theme.Color[plain[2]]
	p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Fabric, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local function fill(self: any, hands: number)
	for i = self.hands + 1, hands do
		for _, name in PIECES do
			local p = piece(self.places[i].who, name)
			p.Name = "Hand" .. i
			still(p)
			p.Parent = self.folder
			table.insert(self.parts, p)
		end
	end
	for i = #self.parts, hands * #PIECES + 1, -1 do
		self.parts[i]:Destroy()
		self.parts[i], self.frames[i] = nil, nil
	end
	self.hands = hands
end

-- The plank they stand on to nail boards over a hole, two ropes at each end and a lantern on one of them.
local function rig(self: any, cf: CFrame, stage: any)
	if not self.rigged then
		self.rigged = true
		local function add(size: Vector3, color: Color3, material: Enum.Material)
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color, p.Material = "Stage", size, color, material
			still(p)
			p.Parent = self.folder
			table.insert(self.rig, p)
		end
		add(Vector3.new(2.7, 0.35, stage.length), Color3.fromHex(ShipConfig.NewWood), Enum.Material.Wood)
		for _ = 1, 4 do
			add(CFG.Rope, Theme.Color.InkFaint, Enum.Material.Fabric)
		end
		add(Vector3.new(0.7, 1, 0.7), Theme.Color.Alarm, Enum.Material.Neon)
		if quality >= 2 then
			local light = Instance.new("PointLight")
			light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromHex(ShipConfig.LampCast), 22, 1.2, false
			light.Parent = self.rig[6]
		end
	end
	local at = cf * CFrame.new(stage.x, stage.y, stage.z)
	self.rig[1].CFrame = at * CFrame.new(0, -0.18, 0)
	for i = 0, 3 do
		local out, z = (i % 2 == 0 and 0.8 or -0.8) * stage.side, (i < 2 and -1 or 1) * (stage.length / 2 - 0.7)
		local a, b = at * Vector3.new(out, 0, z), at * Vector3.new(-stage.side * 1.7, CFG.RopeUp, z)
		local p = self.rig[2 + i]
		p.Size = Vector3.new(CFG.Rope.X, CFG.Rope.Y, (b - a).Magnitude)
		p.CFrame = CFrame.lookAt((a + b) / 2, b)
	end
	self.rig[6].CFrame = at * CFrame.new(stage.side * 0.4, 3.6, 0.7 - stage.length / 2)
end

-- One rope for everybody who hauls, from the planks through their fists to the mast. It is part of the ship, so it only rides along.
local function halyards(self: any, cf: CFrame, now: number)
	local mast = ShipConfig.hull(self.hull).mast
	local ropes, frames, count = self.ropes, self.ropeFrames, 0
	for i, at in self.places do
		local line = self.lines[i]
		if at.job ~= "haul" then
			continue
		elseif i > self.hands or self.away[i] and not self.holds[at.post] or self.brace then
			if line then
				for _, p in line.all do
					p.Parent = nil
				end
			end
			continue
		elseif not line then
			local x, z = SailorPose.rope(at.who)
			local grip = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0) * Vector3.new(x, CFG.Halyard.Grip * SailorData[at.who].h, z)
			local top = Vector3.new(mast.x and mast.x * 0.98 or at.x, mast.foot + (mast.top - mast.foot) * CFG.Halyard.Aloft, mast.z)
			local way = (top - grip).Unit
			local foot = grip - way * ((grip.Y - at.y) / way.Y) -- straight through the fists and on to the planks
			local p = Instance.new("Part")
			p.Name, p.Color, p.Material = "Halyard", Theme.Color.InkFaint, Enum.Material.Fabric
			p.Size = Vector3.new(CFG.Halyard.Thick, CFG.Halyard.Thick, (top - foot).Magnitude)
			still(p)
			line = { part = p, at = CFrame.lookAt((foot + top) / 2, top), foot = CFrame.lookAt(foot, top), marks = {}, all = { p }, who = at.who }
			for _ = 1, CFG.Marks do
				local m = Instance.new("Part")
				m.Name, m.Color, m.Material, m.Size = "Whipping", Theme.Color.Ink, Enum.Material.Fabric, CFG.Mark
				still(m)
				table.insert(line.marks, m)
				table.insert(line.all, m)
			end
			self.lines[i] = line
		end
		count += 1
		ropes[count], frames[count] = line.part, cf * line.at
		-- every pull brings rope down: the whippings come from aloft and vanish in the coil
		local apart = 3.2
		local ran = SailorPose.run(now, i * PHASE) * SailorData[line.who].h
		for n, m in line.marks do
			count += 1
			ropes[count], frames[count] = m, cf * line.foot * CFrame.new(0, 0, -(((n * apart - ran) % (CFG.Marks * apart))))
		end
		if line.part.Parent ~= self.folder then
			for _, p in line.all do
				p.Parent = self.folder
			end
		end
	end
	for i = #ropes, count + 1, -1 do
		ropes[i], frames[i] = nil, nil
	end
	if count > 0 then
		workspace:BulkMoveTo(ropes, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

local function strike(self: any)
	if self.rigged then
		for _, p in self.rig do
			p:Destroy()
		end
		table.clear(self.rig)
		self.rigged = false
	end
end

-- mending: the carpenter and a second hand are at the planks, over the side when there is a stage (ShipDeck.stage). A call to brace comes first.
-- brace: does the captain hold it? The movement is one for all of them, with a hair's breadth between the first and the last.
function ShipCrew.pose(self: any, cf: CFrame, brace: boolean, now: number, distance: number, mending: boolean?, stage: any)
	if distance > CFG.Range then
		self.folder.Parent = nil
		return
	end
	self.frame += 1
	if distance > CFG.Slow and self.frame % 3 ~= 0 and self.folder.Parent == self.parent and #self.frames == #self.parts and self.was then
		-- too far to see a hand move: they keep their attitude and only ride the ship
		local by = cf * self.was:Inverse()
		for i, f in self.frames do
			self.frames[i] = by * f
		end
		self.was = cf
		workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
		if stage and self.rigged then
			rig(self, cf, stage)
		end
		halyards(self, cf, now)
		return
	end
	local by = self.was and #self.frames == #self.parts and cf * self.was:Inverse() -- how the ship moved since the last frame
	self.was = cf
	local hands = math.min(#self.places, CFG.Hands[quality])
	if hands ~= self.hands then
		fill(self, hands)
	end
	if self.folder.Parent ~= self.parent then
		self.folder.Parent = self.parent
	end
	if brace ~= self.brace then
		self.brace, self.called = brace, now
	end
	if stage then
		rig(self, cf, stage)
	else
		strike(self)
	end
	halyards(self, cf, now)
	local since = now - self.called
	local frames, n = self.frames, 0
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free = nil :: number?
	for i = 1, hands do
		local at = self.places[i]
		if self.away[i] then
			for _ in PIECES do
				n += 1
				frames[n] = AWAY
			end
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- half of them move their limbs each frame, the other half ride along: thirty poses a second, the deck at full rate
		if by and (self.frame + i) % 2 == 0 then
			for _ in PIECES do
				n += 1
				frames[n] = by * frames[n]
			end
			continue
		end
		local late = (i * 0.618 % 1) * CFG.Down * 0.4
		local k = math.clamp((since - late) / (brace and CFG.Down * 0.6 or 0.5), 0, 1)
		k = k * k * (3 - 2 * k)
		if not brace then
			k = 1 - k
		end
		local phase, job = i * PHASE, at.job
		local x, y, z, yaw = at.x, at.y, at.z, at.yaw
		if mending and (at.post == "mend" or second) then
			job = (at.post == "mend" or self.holds.mend) and "mend" or "hold" -- one hammers, the other holds the board
			if stage then
				-- a player at the planks has the after end
				local fore = at.post == "mend" or self.holds.mend ~= nil
				x, y, z, yaw = stage.x, stage.y, stage.z + (fore and -1 or 1) * ShipCrew.Apart, stage.side * math.pi / 2
				k = 0
			end
		end
		local d = SailorData[at.who]
		local pose = SailorPose.at(job, now, phase, (job == "row" or job == "tiller") and ShipDeck.grip(self.hull, at, d.h, d.w, now, self.sail, self.rudder) or nil)
		local afraid = ShipCrew.fear(self.peril, phase, job)
		if afraid > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("cling", now, phase, { { self.hole - yaw } }), afraid)
		end
		if k > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("brace", now, phase), k)
		end
		-- the soles stay on the planks, the body above them stays upright against the lean of the deck
		local feet = cf * CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local up = feet:VectorToObjectSpace(Vector3.yAxis) * (1 - 0.7 * k)
		n = SailorPose.place(at.who, pose, feet, frames, n, up.X, up.Z)
	end
	if n > 0 then
		workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Posts that players hold. One hired figure makes room at each: the nearest to the post.
function ShipCrew.held(self: any, at: { [string]: number })
	table.clear(self.away)
	self.holds = at
	for id in at do
		local post = Muster.post(self.hull, id)
		local best, far = nil :: number?, math.huge
		for i, p in post and self.places or {} do
			local d = (p.x - post.x) ^ 2 + (p.z - post.z) ^ 2
			if p.post == id and d < far then
				best, far = i, d
			end
		end
		if best then
			self.away[best] = true
		end
	end
end

-- The mate's call, written over the deck so it is read without sound.
function ShipCrew.shout(self: any)
	local on = nil
	for i = 1, self.hands do
		if not self.away[i] then
			on = self.parts[(i - 1) * #PIECES + 2]
			break
		end
	end
	if not on then
		return
	end
	if not self.call then
		local board = Instance.new("BillboardGui")
		board.Name, board.Size, board.StudsOffset, board.AlwaysOnTop = "Call", UDim2.fromOffset(160, 32), Vector3.new(0, 5, 0), true
		local label = UI.text("HudValue", "Brace!", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = board })
		UI.halo(label)
		self.call = board
	end
	self.call.Adornee = on
	self.call.Parent = self.folder
	self.callAt = (self.callAt or 0) + 1
	local mine = self.callAt
	task.delay(CFG.Shout, function()
		if self.callAt == mine and self.call then
			self.call.Parent = nil
		end
	end)
end

function ShipCrew.destroy(self: any)
	self.callAt = nil
	if self.call then
		self.call:Destroy()
		self.call = nil
	end
	for _, line in self.lines do
		for _, p in line.all do
			p:Destroy() -- one put aside has no parent
		end
	end
	table.clear(self.lines)
	self.folder:Destroy()
end

return ShipCrew
