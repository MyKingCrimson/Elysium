--!strict
-- Purpose: draws one ship: the hull's meshes or a plain stand-in, sails that fill, tear and furl, the mast that breaks, bolts in the air, the aiming line, spray.
-- Dependencies: ReplicatedStorage.ShipMeshes (one Model per hull, <hull>Fits with the parts one can fit, <hull>Far for a distance, <hull>Wreck in two halves, a SurfaceAppearance "Pale" for dyed cloth; see roblox/ships/README.md), ShipConfig, ShipSim, ShipGunnery, ShipDeck, ObjectPool, ElysiumTheme.
-- Public: ShipView.has(hullId) -> is its model there, .new(id, hullId) -> view (view.standsIn: a plain hull); view:pose(pose, sim, now, distance?), view:creak(at?), view:mastDown(side, at), view:mastUp(), view:cutLoose(at), view:tear(share), view:fit(ids), view:lantern(lit), view:planks(planks, holes), view:clear(eye?, dt), view:destroy(); ShipView.volley(shots), .frame(now), .aim(points, n), .hideAim(), .burst(kind, position), .wrecks(whirl?, now), .setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipSim = require(Ships:WaitForChild("ShipSim")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
local ShipWhirl = require(Ships:WaitForChild("ShipWhirl")) :: any
local ObjectPool = require(ReplicatedStorage:WaitForChild("ObjectPool")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local ShipWaters = require(script.Parent:WaitForChild("ShipWaters")) :: any

local CFG = {
	BoltRange = 1500, -- studs from the camera within which bolts are drawn
	BoltLife = 5, -- seconds
	AimDots = { [0] = 8, 12, 18, 24 }, -- by quality; level 0 still shows where the volley falls
	CaskFlame = { [0] = 12, 22, 36, 50 }, -- flames a second on a cask in the air
	CaskTurn = 5.2, -- radians a second it tumbles
	Burst = { [0] = 4, 10, 18, 28 }, -- particles per splash or hit
	Lamp = { [0] = 0, 1.2, 1.8, 2.4 }, -- brightness of the lantern's light by quality; level 0 keeps only the glowing glass
	LampRange = 60,
	DeepRange = 110, DeepBright = 1.5, -- a lantern fitted at the prow, in full darkness: studs, and times the brightness
	BowLamp = 0.6, BowIn = 0.5, BowRange = 36, BowBright = 0.75, BowFrom = 0.12, -- the small one the crew hangs out under the ash: size against the great one, studs it moves in on a side, studs of light, share of the brightness, from which darkness on
	DarkStep = 0.06, -- the smallest change of darkness that is acted on
	NetPull = 5, NetDrag = 0.7, NetMost = 0.6, -- how a net swings: pull to the plumb line (1/s2), drag (1/s), radians at most
	DigSpray = 0.35, -- how deep the bow must be under (0 to 1) before it throws spray
	FarWorks = { Caulking = true, StemBands = true, TakenBoards = true, DeckLamps = true }, -- these tell a much-travelled ship from a new one at fighting distance, and so does every third step: drawn as far as she is
	Near = 220, NearBack = 200, -- studs beyond which the small works on her deck are not drawn, and at which they are again; on quality 0 never
	Far = { [0] = 350, 460, 580, 700 }, FarBack = 0.88, -- studs from the camera at which the light version takes over, by quality, and the share of them at which she is drawn whole again
	Shade = 200, ShadeBack = 180, Slight = 1.2, -- studs from the camera beyond which ropes and pieces thinner than Slight both ways throw no shadow, and within which they do again
	SailStep = 0.012, BreathStep = 0.03, -- the smallest change of a sail that is drawn
	SailSwing = 0.09, -- how much a full sail breathes
	Slow = 0.0001, -- an oar, a net or a tiller is moved only when it goes further than this share of its distance from the camera
	FarEvery = 2, -- frames between two places of a light version
	MastFlat = 1.86, MastDips = 0.8, -- radians the broken mast has turned when its top lies in the water; a mast that stands high over the sea turns on until this share of it reaches down
	MastGone = 5, -- seconds a mast that was cut loose is still seen going down
	MastDrop = 1.6, -- studs/s2 it sinks with
	ClearSail = 0.78, ClearMast = 0.6, ClearArm = 0.72, ClearEase = 6, ClearStep = 0.02, ClearRoom = 5, -- how see-through what hides the bow or the horizon from the wheel becomes, how fast (1/s), the smallest change drawn, studs of free sight above the horizon
}

local ShipView = {}
ShipView.__index = ShipView

local folder = Instance.new("Folder")
folder.Name = "ClientShips"
local quality = 2
local ash: any = nil -- the roof of ash over the Sunless Sea, where the game has it
local dark = 0 -- how much of the light it takes at this screen, 0 to 1
local flying: { { shot: any, part: BasePart?, cask: Model? } } = {}
local dots: { BasePart } = {}

local function plain(size: Vector3, color: Color3, name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Color = name, size, color
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	return p
end

local boltPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.new(0.35, 0.35, 7), Theme.Color.Ink, "Bolt")
	local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
	a0.Position, a1.Position = Vector3.new(0, 0.25, 2.5), Vector3.new(0, -0.25, 2.5)
	a0.Parent, a1.Parent = p, p
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1, trail.Lifetime, trail.LightInfluence = a0, a1, 0.3, 1
	trail.Transparency = NumberSequence.new(0.5, 1)
	trail.Parent = p
	return p
end, 48)

-- A cask in the air: staves, a belly, two hoops, and the oil burning out of its head. It tumbles as it goes.
local caskPool = ObjectPool.new(function(): Instance
	local m = Instance.new("Model")
	m.Name = "Cask"
	local function drum(long: number, wide: number, at: number, color: Color3, name: string): Part
		local p = plain(Vector3.new(long, wide, wide), color, name)
		p.Shape, p.CFrame = Enum.PartType.Cylinder, CFrame.new(at, 0, 0)
		p.Parent = m
		return p
	end
	local body = drum(2.8, 1.75, 0, Theme.Color.Surface2, "Staves")
	body.Material = Enum.Material.Wood
	drum(1.5, 2.1, 0, Theme.Color.Surface2, "Belly").Material = Enum.Material.Wood
	for side = -1, 1, 2 do
		drum(0.22, 2.02, side * 0.9, Theme.Color.Abyss, "Hoop").Material = Enum.Material.Metal
	end
	local head = Instance.new("Attachment")
	head.Position = Vector3.new(1.4, 0, 0)
	head.Parent = body
	local flame = Instance.new("ParticleEmitter")
	flame.Texture = "rbxasset://textures/particles/fire_main.dds"
	flame.Color = ColorSequence.new(Theme.Color.Alarm, Theme.Color.WineSoft)
	flame.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(0.25, 2.4), NumberSequenceKeypoint.new(1, 0.3) })
	flame.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(0.2, 0.1), NumberSequenceKeypoint.new(1, 1) })
	flame.Lifetime, flame.Speed, flame.SpreadAngle = NumberRange.new(0.3, 0.55), NumberRange.new(2, 5), Vector2.new(25, 25)
	flame.LightEmission, flame.LightInfluence, flame.Rotation = 0.5, 0, NumberRange.new(-20, 20)
	flame.Parent = head
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Theme.Color.Alarm, 26, 2, false
	light.Parent = head
	m.PrimaryPart = body
	return m
end, 6)

local burstPool = ObjectPool.new(function(): Instance
	local p = plain(Vector3.one, Theme.Color.Ink, "Burst")
	p.Transparency = 1
	local e = Instance.new("ParticleEmitter")
	e.Enabled, e.Drag, e.LightInfluence = false, 1.2, 1
	e.Acceleration = Vector3.new(0, -46, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = p
	return p
end, 12)

local STAND = { RampRun = 1.3, RampWide = 4, Rail = 3 } -- the stand-in hull, in studs (the run: per stud of rise)

-- What stands in for a hull whose meshes are not in the place: decks and sides one can really stand on.
local function standIn(hullId: string): Model
	local hull = ShipConfig.hull(hullId)
	local m = Instance.new("Model")
	local wood = Color3.fromHex(ShipConfig.NewWood)
	local dark = wood:Lerp(Theme.Color.Surface, 0.55)
	local function board(name: string, color: Color3, x0: number, x1: number, y0: number, y1: number, z0: number, z1: number, walk: boolean)
		local p = plain(Vector3.new(x1 - x0, y1 - y0, z1 - z0), color, name)
		p.Material = Enum.Material.WoodPlanks
		p.CFrame = CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
		p.CanCollide, p.CanQuery = true, walk
		p.Parent = m
	end
	local floors = ShipDeck.floors(hullId)
	local first, last = floors[1], floors[1] -- the decks nearest the bow and the stern
	for _, f in floors do
		board("Deck", wood, f.x0, f.x1, f.y - 0.8, f.y, f.z0, f.z1, true)
		first, last = f.z0 < first.z0 and f or first, f.z1 > last.z1 and f or last
		-- a ramp up to the next deck, on the port side, so that nobody is stuck on the lower one
		for _, up in floors do
			local rise = up.y - f.y
			local aft = up.z0 == f.z1
			if rise > 0 and (aft or up.z1 == f.z0) then
				local run = rise * STAND.RampRun
				local ramp = Instance.new("WedgePart")
				ramp.Name, ramp.Anchored, ramp.Material, ramp.Color = "Ramp", true, Enum.Material.WoodPlanks, dark
				ramp.CanTouch, ramp.Size = false, Vector3.new(STAND.RampWide, rise, run)
				-- a wedge is high at its +Z end
				ramp.CFrame = CFrame.new(up.x0 + STAND.RampWide / 2 + 0.5, f.y + rise / 2, aft and f.z1 - run / 2 or f.z0 + run / 2) * CFrame.Angles(0, aft and 0 or math.pi, 0)
				ramp.Parent = m
			end
		end
	end
	local nose, tail = hull.sections[1], hull.sections[#hull.sections]
	for i, s in hull.sections do
		local a, b, nextOne = s.min, s.max, hull.sections[i + 1]
		for side = -1, 1, 2 do
			board("Side", dark, side * b.x - 0.4, side * b.x + 0.4, a.y, b.y, a.z, b.z, false)
			-- close the step where the next length of hull is wider or narrower
			if nextOne and nextOne.max.x ~= b.x then
				local inner, outer = math.min(b.x, nextOne.max.x), math.max(b.x, nextOne.max.x)
				board("Step", dark, side < 0 and -outer or inner, side < 0 and -inner or outer, a.y, math.min(b.y, nextOne.max.y), b.z - 0.4, b.z + 0.4, false)
			end
		end
	end
	board("Stem", dark, -nose.max.x, nose.max.x, nose.min.y, nose.max.y, nose.min.z, nose.min.z + 0.8, false)
	board("Transom", dark, -tail.max.x, tail.max.x, tail.min.y, tail.max.y, tail.max.z - 0.8, tail.max.z, false)
	-- rails where the walking decks end, and planks beyond them out to the hull's ends
	board("Rail", dark, first.x0, first.x1, first.y, first.y + STAND.Rail, first.z0 - 0.6, first.z0, false)
	board("Rail", dark, last.x0, last.x1, last.y, last.y + STAND.Rail, last.z1, last.z1 + 0.6, false)
	board("Foredeck", wood, first.x0, first.x1, first.y - 0.8, first.y, nose.min.z, first.z0, false)
	board("Afterdeck", wood, last.x0, last.x1, last.y - 0.8, last.y, last.z1, tail.max.z, false)
	-- [ElysiumThieves] the post of her stern lantern, and the lantern
	local lamp, post = ShipConfig.Lamps[hullId].stern, ShipConfig.LampPosts[hullId] or { { 0, -4.6 }, { 0, -0.9 } }
	for i = 2, #post do
		local a, b = Vector3.new(lamp.x, lamp.y + post[i - 1][2], lamp.z + post[i - 1][1]), Vector3.new(lamp.x, lamp.y + post[i][2], lamp.z + post[i][1])
		local beam = plain(Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.5), dark, "LampPost")
		beam.Material, beam.CFrame, beam.Parent = Enum.Material.Wood, CFrame.lookAt((a + b) / 2, b, Vector3.xAxis), m
	end
	local iron, hook = Color3.fromHex(ShipConfig.Nails), post[#post][2]
	board("LampHook", iron, lamp.x - 0.1, lamp.x + 0.1, math.min(lamp.y + 0.9, lamp.y + hook), math.max(lamp.y + 0.9, lamp.y + hook), lamp.z - 0.1, lamp.z + 0.1, false)
	board("LampCap", iron, lamp.x - 0.8, lamp.x + 0.8, lamp.y + 0.8, lamp.y + 1.1, lamp.z - 0.8, lamp.z + 0.8, false)
	board("LampFoot", iron, lamp.x - 0.7, lamp.x + 0.7, lamp.y - 1.1, lamp.y - 0.8, lamp.z - 0.7, lamp.z + 0.7, false)
	board("Lamp", Color3.fromHex(ShipConfig.LampCast), lamp.x - 0.55, lamp.x + 0.55, lamp.y - 0.8, lamp.y + 0.8, lamp.z - 0.55, lamp.z + 0.55, false)
	-- the wheel, if that is what she has, and a block where each great bow of the broadside stands
	local w = ShipDeck.wheel(hullId)
	if not hull.oarlock and not hull.tiller then
		board("WheelPost", dark, w.x - 0.3, w.x + 0.3, w.y, w.y + 3, w.z - 1, w.z - 0.4, false)
		board("Wheel", wood, w.x - 1.5, w.x + 1.5, w.y + 1.6, w.y + 4.6, w.z - 0.4, w.z - 0.1, false)
	end
	for side, key in { [-1] = "port", [1] = "starboard" } do
		local battery = hull.batteries[key]
		for i = 1, battery and battery.count or 0 do
			local z = battery.from + (battery.to - battery.from) * (battery.count > 1 and (i - 1) / (battery.count - 1) or 0)
			local y = battery.y
			if battery.spots then
				z, y = battery.spots[i][1], battery.spots[i][2]
			end
			board("BowBlock", wood, side * hull.beam / 2 - 1, side * hull.beam / 2 + 1, y - 0.6, y + 0.6, z - 1.8, z + 1.8, false)
		end
	end
	-- oars where she is rowed, a tiller where she has one
	if hull.oarlock then
		local o = hull.oarlock
		for side, name in { [-1] = "OarPort", [1] = "OarStarboard" } do
			local oar = plain(Vector3.new(12, 0.25, 0.25), wood, name)
			oar.CFrame, oar.Parent = CFrame.new(side * (o.x + 3), o.y, o.z), m
		end
		return m
	end
	if hull.bank then
		local o = hull.bank.locks[hull.bank.drawn]
		for side, name in { [-1] = "OarPort", [1] = "OarStarboard" } do
			local oar = plain(Vector3.new(hull.bank.Blade + hull.bank.Inboard, 0.25, 0.25), wood, name)
			oar.CFrame, oar.Parent = CFrame.new(side * (o.x + (hull.bank.Blade - hull.bank.Inboard) / 2), o.y, o.z), m
		end
	end
	if hull.tiller then
		local bar = plain(Vector3.new(0.4, 0.4, 5.5), wood, "Tiller")
		bar.CFrame, bar.Parent = CFrame.new(hull.tiller.x, hull.tiller.y + 0.3, hull.tiller.z - 2.7), m
	end
	-- the main mast with one plain sail, so that the breaking is seen on it too
	local at, off = hull.mast, hull.mast.x or 0
	local mast = plain(Vector3.new(1.4, at.top - at.foot, 1.4), dark, "Mast")
	mast.CFrame = CFrame.new(off, (at.foot + at.top) / 2, at.z)
	mast:SetAttribute("Falls", true)
	mast.Parent = m
	local stump = plain(Vector3.new(1.6, at.foot - hull.deck, 1.6), dark, "Stump")
	stump.CFrame = CFrame.new(off, (at.foot + hull.deck) / 2, at.z)
	stump.Parent = m
	local sail = plain(Vector3.new(hull.beam * 1.15, (at.top - at.foot) * 0.7, 0.3), Theme.Color.InkSoft, "SailMain")
	sail.CFrame = CFrame.new(off, at.top - (at.top - at.foot) * 0.4, at.z - 1.6)
	sail:SetAttribute("OpensFrom", 0)
	sail:SetAttribute("OpensTo", 1)
	sail:SetAttribute("Falls", true)
	sail.Parent = m
	return m
end

-- Under a higher deck most models have neither floor nor wall: whoever walked on there fell through the empty hull into the sea. The missing walls, unseen like the floors they stand on.
local function close(model: Model)
	if model:GetAttribute("GreatShips") then
		return -- these have their own
	end
	local floors, first = {}, nil :: BasePart?
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and (p.Name == "WalkFloor" or p.Name == "Deck") and p.CanCollide then
			local at, size = p.Position, p.Size / 2
			first = first or p
			table.insert(floors, { x0 = at.X - size.X, x1 = at.X + size.X, z0 = at.Z - size.Z, z1 = at.Z + size.Z, top = at.Y + size.Y, bottom = at.Y - size.Y })
		end
	end
	for _, w in ShipDeck.gaps(floors) do
		local p = plain(Vector3.new(w[2] - w[1], w[4] - w[3], w[6] - w[5]), Theme.Color.Ink, "WalkWall")
		p.Transparency, p.CanCollide, p.CFrame = 1, true, CFrame.new((w[1] + w[2]) / 2, (w[3] + w[4]) / 2, (w[5] + w[6]) / 2)
		p.Parent = (first :: BasePart).Parent
	end
end

-- How far a mast has turned `age` seconds after the crack: it hangs, tips, then comes down in a rush.
local function flat(hullId: string): number
	local m = ShipConfig.hull(hullId).mast
	return math.max(CFG.MastFlat, math.pi / 2 + math.asin(math.clamp((m.foot - ShipConfig.lines(hullId).y) / ((m.top - m.foot) * CFG.MastDips), 0, 0.6)))
end

local function fallen(age: number, most: number): number
	return math.min(most, 0.05 * (math.exp(1.62 * math.max(age, 0)) - 1))
end

-- Is there a model of this hull, or only the plain stand-in?
function ShipView.has(hullId: string): boolean
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	return meshes ~= nil and meshes:FindFirstChild(hullId) ~= nil
end

function ShipView.new(id: number, hullId: string): any
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(hullId)
	local model = source and (source :: Model):Clone() or standIn(hullId)
	model.Name = "Ship" .. id
	close(model)
	local parts, rel, sails, spars = {}, {}, {}, {}
	-- one joined body: its root is moved and everything rides along; what falls with the mast hangs on a limb of its own, which is all that moves then
	local body = ShipBody.new("Keel", model)
	local top = body:limb("Aloft")
	-- the mesh model is stored in ship space: a part's CFrame is its place on the ship
	local cloth = {}
	local hiding = {} -- cloth and masts that can stand between the captain and the bow
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= body.root and p ~= top then
			local mast = string.find(p.Name, "^Mast") ~= nil or string.find(p.Name, "^Bell") ~= nil or p:GetAttribute("Falls") == true
			if string.find(p.Name, "^Sail") then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearSail, now = 0, drawn = 0 })
			elseif string.find(p.Name, "^NearArm") then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearArm, now = 0, drawn = 0 })
			elseif mast then
				table.insert(hiding, { part = p, rel = p.CFrame, size = p.Size, most = CFG.ClearMast, now = 0, drawn = 0 })
			end
			if string.find(p.Name, "^Sail") or string.find(p.Name, "^Furled") or p.Name == "Pennant" then
				table.insert(cloth, p)
			end
			local opens = p:GetAttribute("OpensFrom")
			if opens then
				body:add(p, p.CFrame, true, p:GetAttribute("Falls") == true and top or nil)
				table.insert(sails, { part = p, falls = p:GetAttribute("Falls") == true, torn = false, rel = p.CFrame, size = p.Size, from = opens, to = p:GetAttribute("OpensTo") or 1, furled = model:FindFirstChild("Furled" .. string.sub(p.Name, 5), true) })
			else
				table.insert(parts, p)
				table.insert(rel, p.CFrame)
				if p:GetAttribute("Falls") then
					p.CanCollide = false -- nobody is pushed about by a falling mast
					body:add(p, p.CFrame, false, top)
					table.insert(spars, { index = #parts, part = p, clear = p.Transparency })
				end
			end
		end
	end
	-- what turns on its own: oars and tiller; and the stays, which part when the mast goes
	local turning, stays, nets = {}, {}, {}
	local hull = ShipConfig.hull(hullId)
	local locks: { [any]: any }, splashes: { [any]: boolean } = {}, {}
	if hull.bank then
		-- one oar of each side is drawn; the others of the bank are the same one, further along
		local bank = hull.bank
		local first = bank.locks[bank.drawn]
		for i = 1, #parts do
			local p = parts[i]
			if string.find(p.Name, "^Oar") then
				local side = p.Name == "OarPort" and -1 or 1
				for n, lock in bank.locks do
					local oar = n == bank.drawn and p or p:Clone()
					if oar ~= p then
						oar.CFrame = p.CFrame + Vector3.new(side * (lock.x - first.x), 0, lock.z - first.z)
						oar.Parent = p.Parent
						table.insert(parts, oar)
						table.insert(rel, oar.CFrame)
					end
					locks[oar], splashes[oar] = lock, n % 3 == 1
				end
			end
		end
	end
	for i, p in parts do
		if string.find(p.Name, "^Oar") then
			table.insert(turning, { index = i, side = p.Name == "OarPort" and -1 or 1, lock = locks[p] or hull.oarlock, splash = not locks[p] or splashes[p] })
		elseif p.Name == "Tiller" then
			table.insert(turning, { index = i, side = 0 })
		elseif p.Name == "RopeNet" or p.Name == "RopeFloats" then
			table.insert(nets, i)
		elseif p.Name == "RopeStay" then
			table.insert(stays, p)
		end
	end
	local moves = {}
	for _, k in turning do
		moves[k.index] = true
	end
	for _, i in nets do
		moves[i] = true
	end
	for i, p in parts do
		if not body.places[p] then
			body:add(p, rel[i], moves[i])
		end
	end
	-- which sail is shot away first: the high ones, and those of the main mast last, because they go with it
	table.sort(sails, function(a, b)
		if a.falls ~= b.falls then
			return b.falls
		end
		return (a.rel :: CFrame).Y > (b.rel :: CFrame).Y
	end)
	local loose = 0
	for _, s in sails do
		loose += s.falls and 0 or 1
	end
	folder.Parent = workspace
	model.Parent = folder
	return setmetatable({
		id = id, hull = hullId, standsIn = source == nil, model = model, parts = parts, rel = rel, body = body, top = top, tick = 0, sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
		spars = spars, loose = loose, mast = nil :: any, bare = #parts, glass = {}, small = {}, gear = nil :: any, isNear = true, bow = nil :: any, deep = false, darkAt = 0, lit = false, dyed = {}, cloth = cloth, hiding = hiding, cleared = false, planked = 0, holed = 0, turning = turning, stays = stays, nets = nets, swing = { angle = 0, speed = 0, at = 0 }, distant = nil :: any, isFar = false,
	}, ShipView)
end

-- One piece more on her, at its place in ship space; and everything after the pieces of her own off again.
local function hang(self: any, p: BasePart, at: CFrame)
	table.insert(self.parts, p)
	table.insert(self.rel, at)
	self.body:add(p, at)
	p.Parent = self.model
end

local function off(self: any, i: number)
	local p = self.parts[i]
	self.body:drop(p)
	p:Destroy()
	table.remove(self.parts, i)
	table.remove(self.rel, i)
end

-- Dyed cloth or other bow wood: the pale picture in the wanted colour over the part's own.
local function dye(self: any, part: BasePart, color: string)
	if color == "own" then -- hide, not cloth: it keeps the picture it came with
		return
	end
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local pale = meshes and meshes:FindFirstChild("Pale")
	if pale then
		local coat = pale:Clone() :: SurfaceAppearance
		coat.Color = Color3.fromHex(color)
		coat.Parent = part
		table.insert(self.dyed, coat)
	else
		part.Color = Color3.fromHex(color)
	end
end

-- The parts her owner has had fitted: meshes of their own that travel with the hull, dyed sails, another lantern.
function ShipView.fit(self: any, ids: { string })
	local planked, holed = self.planked, self.holed
	self.planked, self.holed = 0, 0
	for i = #self.parts, self.bare + 1, -1 do
		off(self, i)
	end
	for _, coat in self.dyed do
		coat:Destroy()
	end
	table.clear(self.dyed)
	table.clear(self.glass)
	table.clear(self.small)
	local was = self.gear and table.find(self.stays, self.gear)
	if was then
		table.remove(self.stays, was)
	end
	self.gear = nil
	self.bow, self.darkAt = nil, -1
	self.isNear = true
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(self.hull .. "Fits")
	local color, at = "Alarm", "stern"
	self.deep = false
	local wear = ShipConfig.Cloths[self.hull] or ShipConfig.Cloth
	local whole = {} -- a small work is told by its last step; the steps before it are on her too
	for _, id in ids do
		local work, step = id:match("^(Work_%a+)(%d)$")
		for n = 1, tonumber(step) or 0 do
			table.insert(whole, work .. n)
		end
		if not work then
			table.insert(whole, id)
		end
	end
	for _, id in whole do
		for _, tail in { "", "Dark", "Light", "Edge", "Glow" } do -- Light goes out with her lantern, Glow does not
			local mesh = source and source:FindFirstChild("Fit_" .. id .. tail) :: BasePart?
			if mesh then
				local p = mesh:Clone()
				p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
				if id:sub(1, 5) == "Work_" then
					p.CastShadow = false
					local work, step = id:match("^Work_(%a+)(%d)$")
					if step ~= "3" and not CFG.FarWorks[work] then
						table.insert(self.small, p)
					elseif id == "Work_RunningGear3" then -- it hangs from her mast and goes with it
						self.gear = p
						p.Transparency = self.mast and 1 or 0
						table.insert(self.stays, p)
					end
				end
				if tail == "Light" then
					table.insert(self.glass, p)
				end
				hang(self, p, p.CFrame)
			end
		end
		local look = ShipConfig.Looks[id]
		if look then
			if look.light then
				color, at, self.deep = look.light, "prow", true
			end
			wear = look.sails or wear
			for i = 1, self.bare do
				if look.bows and self.parts[i].Name == "RibBow" then
					dye(self, self.parts[i], look.bows)
				end
			end
		end
	end
	for _, p in self.cloth do
		dye(self, p, p.Name == "Pennant" and ShipConfig.Cloth or wear)
	end
	self.wear = wear
	if self.distant then
		self.distant.model:Destroy()
		self.distant = nil
	end
	local hull = self.model:FindFirstChild("Lamp", true) or self.parts[1]
	if self.lamp then
		self.lamp.Parent:Destroy()
		self.lamp = nil
	end
	if hull then
		local spot = ShipConfig.Lamps[self.hull][at]
		local holder = Instance.new("Attachment")
		holder.Name = "Lantern"
		holder.Position = self.rel[table.find(self.parts, hull) or 1]:PointToObjectSpace(Vector3.new(spot.x, spot.y, spot.z))
		local light = Instance.new("PointLight")
		light.Shadows, light.Range, light.Color = false, CFG.LampRange, color == "Alarm" and Color3.fromHex(ShipConfig.LampCast) or Theme.Color[color]
		light.Parent, holder.Parent = holder, hull
		self.lamp = light
	end
	for i = 1, self.bare do -- the lantern's own glass and the cabin windows, amber rather than yellow
		local p = self.parts[i]
		if p.Name == "Lamp" or p.Name == "Glow" then
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			p.Color = Color3.fromHex(ShipConfig.LampCast)
			table.insert(self.glass, p)
		end
	end
	ShipView.planks(self, planked, holed)
	ShipView.lantern(self, self.lit)
end

local NEW, NAIL = Color3.fromHex(ShipConfig.NewWood), Color3.fromHex(ShipConfig.Nails)
local function sideBoard(self: any, size: Vector3, color: Color3, at: CFrame)
	local p = plain(size, color, "SideBoard")
	p.Material = Enum.Material.Wood
	hang(self, p, at)
end

-- Her sides, at the places in ShipConfig.Planks: first the new planks from repairs at sea (three thick boards each, nailed on crooked), then holes where
-- three boards are stove in. They ride with her other parts.
function ShipView.planks(self: any, planks: number, holes: number)
	local spots = ShipConfig.Planks[self.hull] or {}
	planks = math.min(planks, #spots)
	holes = math.min(holes, #spots - planks)
	if planks == self.planked and holes == self.holed then
		return
	end
	for i = #self.parts, self.bare + 1, -1 do
		if self.parts[i].Name == "SideBoard" then
			off(self, i)
		end
	end
	self.planked, self.holed = planks, holes
	local size = ShipConfig.BoardSize[self.hull] or 1
	for i = 1, planks + holes do
		local s, new = spots[i], i <= planks
		local at, side = CFrame.new(s.x, s.y, s.z) * CFrame.Angles(0, s.turn, 0), math.sign(s.x)
		for row, b in ShipConfig.Boards[i % 2 + 1] do
			if new then
				local board = at * CFrame.new(side * (0.1 + b[5]) * size, b[1] * size, b[2] * size) * CFrame.Angles(math.rad(b[4]), 0, 0)
				sideBoard(self, Vector3.new(0.62, 1.15, b[3]) * size, NEW, board)
				if quality > 0 then -- an iron nail head near each end
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26) * size, NAIL, board * CFrame.new(0, 0.2 * size, (b[3] / 2 - 0.55) * size))
					sideBoard(self, Vector3.new(0.74, 0.26, 0.26) * size, NAIL, board * CFrame.new(0, -0.15 * size, (0.6 - b[3] / 2) * size))
				end
			else
				sideBoard(self, Vector3.new(0.2, 1.05, 2.2 + (row + i) % 2 * 1.9) * size, Theme.Color.Bg, at * CFrame.new(0, b[1] * size, b[2] * size))
			end
		end
	end
end


-- Under the ash the crew hangs a small lantern over the bow, so that a captain sees where she goes. A lantern fitted there does it better and takes its place.
local function bowLamp(self: any, out: boolean)
	if out and not self.bow then
		local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
		local source = meshes and meshes:FindFirstChild(self.hull .. "Fits")
		local iron = source and source:FindFirstChild("Fit_SeamLantern") :: BasePart?
		if not iron then
			return
		end
		local out_ = if math.abs(iron.Position.X) > 1 then math.sign(iron.Position.X) * (iron.Size.X / 2 + CFG.BowIn) else 0 -- on some hulls it hangs at the side: made smaller, it has to stay at the timber
		local foot, k = iron.Position - Vector3.new(out_, iron.Size.Y / 2, 0), CFG.BowLamp
		local spot, bow = ShipConfig.Lamps[self.hull].prow, { parts = {}, light = nil :: any }
		for _, tail in { "", "Light" } do
			local mesh = (source :: Instance):FindFirstChild("Fit_SeamLantern" .. tail) :: BasePart?
			if mesh then
				local p = mesh:Clone()
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
				p.Size, p.CFrame = mesh.Size * k, mesh.CFrame.Rotation + foot + (mesh.Position - foot) * k
				if tail == "Light" then
					if p:IsA("MeshPart") then
						p.TextureID = ""
					end
					p.Color, p.Material = Color3.fromHex(ShipConfig.LampCast), Enum.Material.Neon
				end
				table.insert(bow.parts, p)
				hang(self, p, p.CFrame)
			end
		end
		local holder = Instance.new("Attachment")
		holder.Name = "Lantern"
		holder.Position = self.rel[table.find(self.parts, bow.parts[1]) :: number]:PointToObjectSpace(foot + (Vector3.new(spot.x, spot.y, spot.z) - foot) * k)
		local light = Instance.new("PointLight")
		light.Shadows, light.Range, light.Color = false, CFG.BowRange, Color3.fromHex(ShipConfig.LampCast)
		light.Parent, holder.Parent = holder, bow.parts[1]
		bow.light, self.bow = light, bow
	end
	if self.bow then
		for _, p in self.bow.parts do
			p.Transparency = out and 0 or 1
		end
		self.bow.light.Enabled = out and quality > 0
		self.bow.light.Brightness = CFG.Lamp[quality] * CFG.BowBright * dark
	end
end

function ShipView.lantern(self: any, lit: boolean)
	self.lit = lit
	self.darkAt = dark
	if self.lamp then
		self.lamp.Enabled = lit and quality > 0
		self.lamp.Brightness = CFG.Lamp[quality] * (self.deep and 1 + (CFG.DeepBright - 1) * dark or 1)
		self.lamp.Range = CFG.LampRange + (self.deep and (CFG.DeepRange - CFG.LampRange) * dark or 0)
	end
	bowLamp(self, lit and dark > CFG.BowFrom and not self.deep)
	for _, p in self.glass do
		p.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
	if self.distant and self.distant.FarLamp then
		self.distant.FarLamp.Material = lit and Enum.Material.Neon or Enum.Material.SmoothPlastic
	end
end

local function showSpars(self: any, shown: boolean)
	for _, p in self.stays do
		p.Transparency = shown and 0 or 1
	end
	for _, s in self.spars do
		s.part.Transparency = shown and s.clear or 1
	end
end

-- The mast groans and sways before it gives way (at = nil: it held after all).
function ShipView.creak(self: any, at: number?)
	self.creakAt = at
end

-- side: 1 starboard, -1 port. at: when it cracked, on the server's clock; long ago for somebody who comes by later.
function ShipView.mastDown(self: any, side: number, at: number)
	if not self.mast then
		self.mast = { side = side, at = at, landed = workspace:GetServerTimeNow() - at > ShipConfig.Combat.MastFall + 1, cutAt = nil, gone = false }
		for _, p in self.stays do
			p.Transparency = 1
		end
	end
end

function ShipView.mastUp(self: any)
	if self.mast then
		self.mast = nil
		showSpars(self, true)
	end
end

-- What stands between the eye at the wheel and the bow or the horizon ahead turns see-through, for this player only. eye: in ship space, nil when nobody here steers or looks ahead.
function ShipView.clear(self: any, eye: Vector3?, dt: number)
	if not eye and not self.cleared then
		return
	end
	local hull = ShipConfig.hull(self.hull)
	local bow = -hull.length / 2
	self.cleared = eye ~= nil
	for _, h in self.hiding do
		local goal = 0
		if eye then
			local at: Vector3 = h.rel.Position
			local k = math.clamp((eye.Z - at.Z) / math.max(eye.Z - bow, 1), 0, 1)
			local low = eye.Y + (hull.deck - eye.Y) * k -- the line of sight down to the bow
			if at.Z < eye.Z and at.Y - h.size.Y / 2 < eye.Y + CFG.ClearRoom and at.Y + h.size.Y / 2 > low then
				goal = h.most
			end
		end
		h.now += (goal - h.now) * (1 - math.exp(-dt * CFG.ClearEase))
		if math.abs(h.now - goal) < CFG.ClearStep then
			h.now = goal
		end
		if math.abs(h.now - h.drawn) >= CFG.ClearStep or (h.now == goal and h.drawn ~= goal) then
			h.drawn = h.now
			h.part.LocalTransparencyModifier = h.now
		end
		self.cleared = self.cleared or h.drawn > 0
	end
end

function ShipView.cutLoose(self: any, at: number)
	if self.mast and not self.mast.cutAt then
		self.mast.cutAt = at
	end
end

-- share: what is left of her sails. They go one by one; the main mast's stay until it breaks.
function ShipView.tear(self: any, share: number)
	local last = ShipConfig.Combat.MastSails
	local gone = math.floor((1 - math.clamp((share - last) / (1 - last), 0, 1)) * (self.loose + 0.99))
	for i, s in self.sails do
		s.torn = not s.falls and i <= gone
	end
end

-- The frame that carries everything on the broken mast, in ship space, or nil while it stands.
local function mastFrame(self: any, cf: CFrame, now: number): CFrame?
	local m = self.mast
	local at = ShipConfig.hull(self.hull).mast
	local off = at.x or 0
	if not m then
		if not self.creakAt then
			return nil
		end
		local grow = math.clamp((now - self.creakAt) / ShipConfig.Combat.MastCreak, 0, 1)
		local sway = 0.045 * grow * math.sin((now - self.creakAt) * 9)
		return CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, sway) * CFrame.new(-off, -at.foot, -at.z)
	end
	local most = flat(self.hull)
	local turn = fallen(now - m.at, most)
	if turn >= most then
		turn += 0.03 * math.sin(now * 1.3) -- the water lifts its top
	end
	local down = CFrame.new(off, at.foot, at.z) * CFrame.Angles(0, 0, -m.side * turn)
	if not m.landed and turn >= most then
		m.landed = true
		for _, k in { 0.45, 0.72, 1 } do
			ShipView.burst("splash", cf * down * Vector3.new(0, (at.top - at.foot) * k, 0))
		end
	elseif not m.cracked and now - m.at < 1 then
		m.cracked = true
		ShipView.burst("wood", cf * Vector3.new(off, at.foot, at.z))
	end
	if m.cutAt then
		local since = math.min(now - m.cutAt, CFG.MastGone + 0.1) -- gone: it sinks no further, or the end of the world would take it for good
		if since > CFG.MastGone and not m.gone then
			m.gone = true
			showSpars(self, false)
		end
		down = CFrame.new(m.side * since * 1.5, -CFG.MastDrop * since * since, since * since * 3) * down
	end
	return down * CFrame.new(-off, -at.foot, -at.z)
end

function ShipView.cframe(p: any): CFrame
	return CFrame.new(p.x, p.y, p.z) * CFrame.fromEulerAnglesYXZ(p.pitch, p.yaw, p.roll)
end

-- Far off she is a few plain meshes (<hull>Far: FarHull, FarWood, FarMast, FarSail, FarLamp). True while they stand in for her.
local function fromAfar(self: any, cf: CFrame, sim: any, distance: number): boolean
	local far = distance > CFG.Far[quality] * (self.isFar and CFG.FarBack or 1)
	if far and not self.distant then
		local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
		local source = meshes and meshes:FindFirstChild(self.hull .. "Far")
		if not source then
			return false
		end
		local d: any = { model = source:Clone() }
		d.body = ShipBody.new("Keel", d.model)
		for _, p in d.model:GetChildren() do
			if p:IsA("BasePart") and p ~= d.body.root then
				p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = false, false, false, false
				d[p.Name] = p
				d.body:add(p, p.CFrame)
			end
		end
		self.distant = d
		if d.FarSail then
			dye(self, d.FarSail, self.wear or ShipConfig.Cloth)
		end
		ShipView.lantern(self, self.lit)
	end
	if far ~= self.isFar then
		self.isFar = far;
		(far and self.distant.body or self.body):move(cf) -- her place first: whatever is joined comes into the world there
		self.model.Parent = if far then nil else folder
		self.distant.model.Parent = if far then folder else nil
	end
	if far then
		local d = self.distant
		self.tick += 1
		if self.tick % CFG.FarEvery == 0 then
			d.body:move(cf)
		end
		if d.FarMast then
			d.FarMast.Transparency = self.mast and 1 or 0
		end
		if d.FarSail then
			d.FarSail.Transparency = (self.mast or sim.sail < 0.5) and 1 or 0
		end
	end
	return far
end

-- Ropes, rails and lamps throw a shadow only where somebody could see it; hull, decks, masts and sails always do.
local function shade(self: any, distance: number)
	local off = distance > (self.unshaded and CFG.ShadeBack or CFG.Shade)
	if off == (self.unshaded ~= nil) then
		return
	elseif not off then
		for _, p in self.unshaded do
			p.CastShadow = true
		end
		self.unshaded = nil
		return
	end
	self.unshaded = {}
	for _, p in self.parts do
		local s = p.Size
		local middle = s.X + s.Y + s.Z - math.max(s.X, s.Y, s.Z) - math.min(s.X, s.Y, s.Z)
		if p.CastShadow and (string.find(p.Name, "^Rope") or middle < CFG.Slight) then
			p.CastShadow = false
			table.insert(self.unshaded, p)
		end
	end
end

-- A net under its boom hangs plumb, but late: she rolls first, the wet net follows and swings through.
local function swingNet(self: any, cf: CFrame, now: number, slow: number)
	local boom = ShipConfig.hull(self.hull).net
	if not boom or #self.nets == 0 then
		return
	end
	local a, b, n = boom[1], boom[2], self.swing
	local dt = math.clamp(now - n.at, 0, 0.1)
	n.at = now
	local axis = Vector3.new(b.x - a.x, b.y - a.y, b.z - a.z).Unit
	local plumb = cf:VectorToObjectSpace(Vector3.new(0, -1, 0))
	n.speed += ((axis.Z * plumb.X - axis.X * plumb.Z - n.angle) * CFG.NetPull - n.speed * CFG.NetDrag) * dt
	n.angle = math.clamp(n.angle + n.speed * dt, -CFG.NetMost, CFG.NetMost)
	local at = CFrame.new(a.x, a.y, a.z)
	local turn = at * CFrame.fromAxisAngle(axis, n.angle) * at:Inverse()
	for _, i in self.nets do
		self.body:put(self.parts[i], turn * self.rel[i], slow)
	end
end

-- Coils, racks and first hooks: too small to see from another ship's far side, so they cost nothing there.
local function smallWorks(self: any, distance: number)
	local near = quality > 0 and distance < (self.isNear and CFG.Near or CFG.NearBack)
	if near ~= self.isNear then
		self.isNear = near
		for _, p in self.small do
			p.Transparency = near and 0 or 1
		end
	end
end

-- She is moved by her root alone. Besides that only what moves on her is written: oars and tiller while they turn, a net while it swings, the broken mast, a sail that is set or taken in.
function ShipView.pose(self: any, pose: any, sim: any, now: number, distance: number?): CFrame
	local cf = ShipView.cframe(pose)
	if fromAfar(self, cf, sim, distance or 0) then
		return cf
	end
	smallWorks(self, distance or 0)
	if math.abs(dark - self.darkAt) > CFG.DarkStep or (dark == 0) ~= (self.darkAt == 0) then
		ShipView.lantern(self, self.lit)
	end
	shade(self, distance or 0)
	local body, parts, rel = self.body, self.parts, self.rel
	local slow = (distance or 0) * CFG.Slow
	body:move(cf)
	for _, k in self.turning do
		local hull = ShipConfig.hull(self.hull)
		if k.side == 0 then
			local at = CFrame.new(hull.tiller.x, hull.tiller.y, hull.tiller.z)
			body:put(parts[k.index], at * CFrame.Angles(0, ShipDeck.TillerTurn * sim.rudder, 0) * at:Inverse() * rel[k.index], slow)
		else
			local set = hull.bank or ShipConfig.Oars
			local pull = hull.bank and ShipDeck.bankPull(sim.sail) or sim.sail
			local sweep, dip = ShipDeck.stroke(now, pull, sim.rudder, k.side, set)
			local beat = now / ShipConfig.Oars.Round + 0.97 -- the splash goes up as the blade is in
			local stroke = math.floor(beat)
			if stroke ~= k.beat then
				k.beat = stroke
				if k.splash and beat - stroke < 0.2 and ShipDeck.stroke((stroke - 0.88) * ShipConfig.Oars.Round, pull, sim.rudder, k.side, set) > 0.1 then
					local far = k.lock.x + set.Blade
					local blade = cf * Vector3.new(k.side * far, 0.3, k.lock.z - math.sin(sweep) * set.Blade)
					if self.sheets then
						table.insert(self.dips, blade) -- ShipSpray throws its drops
					else
						ShipView.burst("blade", blade)
					end
				end
			end
			local at = CFrame.new(k.side * k.lock.x, k.lock.y, k.lock.z)
			local there = at * CFrame.Angles(0, k.side * sweep, 0) * CFrame.Angles(0, 0, -k.side * (dip - (hull.bank and set.Rest or 0))) * at:Inverse() * rel[k.index]
			body:put(parts[k.index], there, slow)
		end
	end
	swingNet(self, cf, now, slow)
	local broken = mastFrame(self, cf, now)
	body:put(self.top, broken or CFrame.identity, slow)
	local set = ShipSim.stage(sim.sail, "set")
	for _, s in self.sails do
		local k = math.clamp((set - s.from) / (s.to - s.from), 0, 1)
		k = k * k * (3 - 2 * k)
		local over = s.falls and self.mast ~= nil
		if s.torn or over then
			-- shot away; on the broken mast it hangs in a heap until the sea has it
			k = s.torn and 0 or self.mast.gone and 0 or math.max(k * 0.8, 0.3)
		end
		local shown = k > 0.03
		s.part.Transparency = shown and 0 or 1
		if shown then
			local breath = 1 + CFG.SailSwing * math.sin(now * 2.3 + s.rel.Z)
			-- a new size is dear for the engine (it rebuilds the part): only when the eye could see the difference
			if math.abs(k - (s.setAt or -1)) > CFG.SailStep or math.abs(breath - (s.breathAt or 0)) > CFG.BreathStep or (k == 1 and s.setAt ~= 1) then
				s.setAt, s.breathAt = k, breath
				s.part.Size = Vector3.new(s.size.X * (0.97 + 0.03 * k), s.size.Y * k, s.size.Z * k * breath)
			end
			-- it hangs from its yard: the top edge stays, the foot rises
			body:put(s.part, s.rel * CFrame.new(0, s.size.Y * (1 - k) / 2, 0))
		end
		if s.furled then
			s.furled.Transparency = (k < 0.35 and not s.torn and not over) and 0 or 1
		end
	end
	if (sim.slam > 0.3 or sim.dig > CFG.DigSpray and sim.u > 8) and now > self.sprayAt and not self.sheets then -- sheets: ShipSpray draws her water
		self.sprayAt = now + 0.8
		local hull = ShipConfig.hull(self.hull)
		for side = -1, 1, 2 do
			ShipView.burst("spray", cf * Vector3.new(side * hull.beam * 0.25, 1, -hull.length * 0.42))
		end
	end
	return cf
end

function ShipView.destroy(self: any)
	self.body:destroy()
	self.model:Destroy()
	if self.distant then
		self.distant.model:Destroy()
	end
end

function ShipView.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipView.volley(shots: { any })
	local cam = workspace.CurrentCamera
	for _, shot in shots do
		if cam and (cam.CFrame.Position - Vector3.new(shot.x, shot.y, shot.z)).Magnitude < CFG.BoltRange then
			local w = ShipConfig.weapon(shot.weapon)
			if w.kind == "drop" then
				local m = caskPool:take() :: Model
				local flame = m:FindFirstChildWhichIsA("ParticleEmitter", true) :: ParticleEmitter
				flame.Rate = CFG.CaskFlame[quality]
				table.insert(flying, { shot = shot, cask = m })
				continue
			end
			local part = boltPool:take() :: BasePart
			local oil = w.burn ~= nil
			part.Color = oil and Theme.Color.Alarm or Theme.Color.Ink
			local trail = part:FindFirstChildOfClass("Trail") :: Trail
			trail.Color = ColorSequence.new(part.Color)
			trail:Clear()
			table.insert(flying, { shot = shot, part = part })
		end
	end
end

local function land(i: number)
	local f = flying[i]
	if f.cask then
		caskPool:give(f.cask)
	elseif f.part then
		boltPool:give(f.part)
	end
	table.remove(flying, i)
end

-- A bolt the server says has struck: it stops being drawn.
function ShipView.stopBolt(born: number)
	for i, f in flying do
		if math.abs(f.shot.born - born) < 1e-3 then
			land(i)
			return
		end
	end
end

function ShipView.frame(now: number)
	if not ash then
		local module = ReplicatedStorage:FindFirstChild("AshRoof")
		ash = module and require(module) :: any
	end
	dark = ash and math.clamp(ash.light or 0, 0, 1) or 0
	for i = #flying, 1, -1 do
		local f = flying[i]
		local s = f.shot
		if now >= s.born then
			local x, y, z = ShipGunnery.at(s, now)
			local at = Vector3.new(x, y, z)
			if y < ShipWaters.of(s.y).height(x, z, now) or now - s.born > CFG.BoltLife then
				if now - s.born <= CFG.BoltLife then
					ShipView.burst("splash", at)
					if f.cask then
						ShipView.burst("wood", at)
						ShipView.burst("oil", at)
					end
				end
				land(i)
			else
				local k = now - s.born
				local m: any = f.cask or f.part
				if f.cask then
					-- it lies along the rail and rolls away from it
					f.cask:PivotTo(CFrame.lookAlong(at, Vector3.new(s.vx, 0, s.vz + 1e-3)) * CFrame.Angles(-CFG.CaskTurn * k, 0, 0.25 * k))
				elseif f.part then
					f.part.CFrame = CFrame.lookAlong(at, Vector3.new(s.vx, s.vy - s.g * k, s.vz))
				end
				if not m.Parent then
					m.Parent = folder
				end
			end
		end
	end
end

-- The wrecks that circle in a great whirlpool: broken hulls, half under, turning slowly. One part list per wreck, reused.
local wrecks: { Model } = {}
local WRECKED = { "Coaster", "BellTender" } -- small enough for the race to carry
-- all of her timbers hang on the one in the middle
local function joined(m: Model): Model
	local keel = m.PrimaryPart :: BasePart
	for _, p in m:GetChildren() do
		if p:IsA("BasePart") and p ~= keel then
			ShipBody.weld(p, keel, keel.CFrame:Inverse() * p.CFrame)
		end
	end
	return m
end

local function brokenHull(i: number): Model
	local m = Instance.new("Model")
	m.Name = "Wreck"
	local dark = Color3.fromHex(ShipConfig.NewWood):Lerp(Theme.Color.Surface, 0.7)
	local function beam(size: Vector3, at: CFrame)
		local p = plain(size, dark, "Timber")
		p.Material, p.CFrame, p.Parent = Enum.Material.WoodPlanks, at, m
	end
	local keel = Instance.new("Part")
	keel.Name, keel.Transparency, keel.Anchored, keel.CanCollide, keel.CanQuery, keel.CanTouch, keel.Size, keel.CFrame, keel.Parent = "Middle", 1, true, false, false, false, Vector3.one, CFrame.identity, m
	m.PrimaryPart = keel
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local source = meshes and meshes:FindFirstChild(WRECKED[i % #WRECKED + 1] .. "Wreck")
	if source then -- one half of a real one: bow or stern in turn
		for _, p in source:GetChildren() do
			if p:IsA("BasePart") and string.find(p.Name, i % 2 == 0 and "Fore$" or "Aft$") then
				local q = p:Clone()
				q.Anchored, q.CanCollide, q.CanTouch, q.CanQuery = true, false, false, false
				q.CFrame, q.Parent = p.CFrame * CFrame.new(0, -3, 0), m
			end
		end
		return joined(m)
	end
	beam(Vector3.new(1.4, 1.6, 26), CFrame.new(0, -2, 0))
	for k = 1, 5 + i % 3 do -- ribs, the far ones broken short
		for side = -1, 1, 2 do
			local long = 9 - (k * 7 + i * 3 + side) % 5
			beam(Vector3.new(0.9, long, 1.1), CFrame.new(side * 4.4, long * 0.38 - 2, k * 3.6 - 12) * CFrame.Angles(0, 0, -side * 0.45))
		end
	end
	beam(Vector3.new(0.5, 5.5, 15), CFrame.new(-5, 0.6, -3) * CFrame.Angles(0, 0, 0.45))
	beam(Vector3.new(1.1, 1.1, 24), CFrame.new(3, 2.6, 4) * CFrame.Angles(0.35, 0.5, 0))
	return joined(m)
end
function ShipView.wrecks(w: any, now: number)
	local cam = workspace.CurrentCamera
	local n = w and ShipConfig.Whirl.Wrecks.Count or 0
	for i = 1, math.max(n, #wrecks) do
		local x, z, k, no = 0, 0, 0, 0
		if i <= n then
			x, z, k, no = ShipWhirl.wreck(w, i, now)
		end
		local seenAt = i <= n and cam and (Vector2.new(cam.CFrame.Position.X, cam.CFrame.Position.Z) - Vector2.new(x, z)).Magnitude < CFG.BoltRange
		local m = wrecks[i]
		if seenAt then
			if not m then
				m = brokenHull(i)
				wrecks[i] = m
			end
			local sink = 20 * (math.clamp(1 - k * 30, 0, 1) + math.clamp(k * 30 - 29, 0, 1)) -- comes up out of the race, goes down at the brim
			local sea = ShipWaters.upper -- the only sea with a great whirlpool
			local y = sea.height(x, z, now)
			local gx, gz = sea.height(x + 9, z, now) - y, sea.height(x, z + 9, now) - y
			local middle = m.PrimaryPart :: BasePart
			middle.CFrame = CFrame.new(x, y - sink, z) * CFrame.Angles(gz / 9, 0, -gx / 9) * CFrame.Angles(0, now * 0.11 + no, 0) * CFrame.Angles(0.12, 0, 0.3 * math.sin(no))
			if not m.Parent then
				m.Parent = folder
			end
		elseif m and m.Parent then
			m.Parent = nil
		end
	end
end

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local LOOK: { [string]: { color: string, picture: string?, size: number, speed: number, life: number } } = {
	splash = { color = "Ink", picture = SMOKE, size = 5, speed = 46, life = 1.5 },
	spray = { color = "Ink", picture = SMOKE, size = 7, speed = 34, life = 1.7 },
	blade = { color = "Ink", picture = SMOKE, size = 2.6, speed = 14, life = 0.8 },
	wood = { color = "Surface2", size = 1.6, speed = 30, life = 1.2 },
	oil = { color = "Alarm", size = 5, speed = 18, life = 1.0 },
}
function ShipView.burst(kind: string, at: Vector3)
	local cam = workspace.CurrentCamera
	if not cam or (cam.CFrame.Position - at).Magnitude > CFG.BoltRange then
		return
	end
	local look = LOOK[kind] or LOOK.splash
	local part = burstPool:take() :: BasePart
	part.Position = at
	part.Parent = folder
	local e = part:FindFirstChildOfClass("ParticleEmitter") :: ParticleEmitter
	e.Color = ColorSequence.new(Theme.Color[look.color])
	e.Texture = look.picture or "rbxasset://textures/particles/sparkles_main.dds"
	e.Size = NumberSequence.new(look.size * 0.4, look.size)
	e.Transparency = NumberSequence.new(0.35, 1)
	e.Speed = NumberRange.new(look.speed * 0.4, look.speed)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Lifetime = NumberRange.new(look.life * 0.6, look.life)
	e:Emit(CFG.Burst[quality])
	task.delay(look.life + 0.1, function()
		burstPool:give(part)
	end)
end

-- The line the volley will take: dots that lie on its path, brighter towards where it falls.
function ShipView.aim(points: { Vector3 }, n: number, ready: boolean)
	local count = CFG.AimDots[quality]
	for i = 1, count do
		local dot = dots[i]
		if not dot then
			dot = plain(Vector3.new(0.6, 0.6, 0.6), Theme.Color.Ink, "Aim")
			dot.Shape = Enum.PartType.Ball
			dots[i] = dot
		end
		local k = math.max(1, math.round(n * i / count))
		dot.Position = points[k]
		dot.Size = Vector3.one * (0.5 + 1.1 * i / count)
		dot.Color = ready and Theme.Color.Ink or Theme.Color.InkSoft
		dot.Transparency = ready and 0.75 - 0.55 * i / count or 0.85
		dot.Parent = folder
	end
end

function ShipView.hideAim()
	for _, dot in dots do
		dot.Parent = nil
	end
end

return ShipView
