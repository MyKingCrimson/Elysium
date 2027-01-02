--!strict
-- Purpose: the hired hands of a ship at their work: on the halyards, at the bows, at the lookout, on a plank over the side while they mend her, all down together at "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, SailorData, SailorPose, ShipFigures (their bodies), ShipBody, ShipRopes, CrewWatch, ElysiumUI. Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw, post, job, who } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, mending, stage?), crew:ride(cf) (only carried along), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:fired(battery, now), crew:alarm(now) (everybody at a bow stands to it), crew:destroy(); ShipCrew.setQuality(level), .begin() (once a frame, before the crews), .Apart, .phase(hullId, post), .steering(hullId) -> job; crew.sail, crew.rudder: what a hired rower goes by; crew.room (1 to 0.45): how near they count as being, so what they cost; crew.looms, crew.wet (0 to 1): a wave over the bow (ShipSim.looms), and water on deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipFigures = require(Ships:WaitForChild("ShipFigures")) :: any
local ShipRopes = require(Ships:WaitForChild("ShipRopes")) :: any
local ShipBody = require(Ships:WaitForChild("ShipBody")) :: any
local CrewWatch = require(Ships:WaitForChild("CrewWatch")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	-- What a hand costs follows how far that one hand is from the camera, not the ship: on a long deck some are near and some far. By quality.
	Near = { [0] = 60, 75, 95, 110 }, -- studs within which belts, shoes, eyes and tools are drawn
	Shade = { [0] = 0, 75, 100, 120 }, -- studs within which a hand throws a shadow
	Look = 6, -- frames between two looks at how far one hand is
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 25, 3 }, { 60, 4 }, { 120, 7 }, { 240, 14 }, { math.huge, 60 } }, -- studs, and every how many frames the limbs of my own shipmates are looked at; in between they ride the ship, and nobody stands off the deck
	Others = { { 60, 5 }, { 120, 9 }, { 240, 18 }, { math.huge, 60 } }, -- the same for the people on other ships: a few times a second
	Fine = 0.0006, -- a limb is moved only when it goes further than this share of its distance from the camera: about half a dot of the picture
	Rest = 2, Awake = 1, -- a hand of whom less than half moved that far is looked at this many times less often at most; nobody rests so for so many seconds after a call or a shot
	Poses = { [0] = 3, 4, 6, 9 }, -- hands that move their limbs in one frame, over all ships, by quality, my own ship half of them at most; whoever must wait rides the ship and comes first in the next
	Behind = 12, -- studs behind the camera or beside the picture from which a hand moves as seldom as the farthest
	Ropes = { { 150, 2 }, { math.huge, 8 } }, -- studs from the nearest hand, and every how many frames the hauled ropes are bent anew
	Few = { { 320, 0.5 }, { 220, 0.75 } }, -- studs from the nearest hand beyond which only this share of them is drawn
	Dress = 0.5, -- seconds between two looks whether somebody's real figure has arrived
	Alarm = 25, -- seconds the hands stay at the bows after the last shot
	Kick = 0.45, -- seconds a stock throws whoever stands behind it
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Shout = 0.9, -- seconds the call is read
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
ShipCrew.Apart = 2.7 -- how far from the middle of the plank each of the two stands
local quality = 2
local left = math.huge -- poses still free in this frame
local PHASE = ShipRopes.Phase

-- Who does which work. The rest of the crew is dealt out in turn.
local AT_POST = { sails = { "BoatAesir", "haul" }, mend = { "SeWright", "caulk" }, watch = { "SeCaller", "look" }, oil = { "BayMender", "lamp" }, fore = { "Fisher", "rail" }, helm = { "Fisher", "row" } }
local OTHERS = { "DeckOrc", "BoatWoman", "SeMender", "DeckTiefling", "Fisher", "BoatAesir", "BayMender" }
local TOOLS: { [string]: string } = { caulk = "mallet", scrub = "brush" } -- what a kind of work has in its hands (ShipFigures.Tools)
-- Decks too full for the general rule: where the other hands stand, { x, z, yaw, where their fists lie on her side: how far apart from the middle, up from the planks, out from the chest (studs) }.
local SPOTS: { [string]: { { number } } } = {
	Bulwark = { { 33.4, 32.2, -math.pi / 2 }, { -33.4, 32.2, math.pi / 2 }, { -33.4, -72.4, math.pi / 2 }, { 33.4, -72.4, -math.pi / 2 }, { -7.8, -107.4, 0 }, { 22.6, -10.4, -math.pi / 2 }, { 5, -52, 0.5 }, { -20, 92, math.pi / 2 }, { -9.5, 29.5, 0.4 }, { 24, -96, -0.4 } },
	Deepmaw = { { -23.7, -59.5, math.pi / 2 }, { 21.7, -44.6, -0.9 }, { 23.2, -17, -math.pi / 2 }, { -23.2, 37.4, math.pi / 2 }, { -11.7, -88.4, 0 }, { 5, 14, math.pi }, { -12.5, -45, 0.9 }, { -15, 76, math.pi / 2 }, { 9.6, 62, 0.2 } },
	StormCutter = { { -4.9, 15, math.pi / 2 }, { 4.6, 24, -math.pi / 2 }, { -4.6, -7, math.pi / 2 } },
	Lifter = { { 18.4, 5, -math.pi / 2 }, { 8, 30, -0.4 }, { -18.2, -10, math.pi / 2 }, { -5, -24, 0.3 } },
	Cog = { { 12.1, -8.9, -math.pi / 2, 1.1, 3.9, 1.7 }, { -11.7, -15.1, math.pi / 2, 1.1, 3.9, 1.65 }, { -7.3, 34.4, math.pi / 2, 0.9, 3.6, 1.9 } },
}
-- Posts of the muster whose rail is not where a rail is on most hulls: one step nearer to it, then the fists as above, then a step to the right.
local HOLDS: { [string]: { [string]: { number } } } = {
	WhiteOak = { fore = { -1.5 } }, -- behind her bitts
	Jaeger = { oil = { 0, nil, nil, nil, 3 } :: any }, BellTender = { mend = { 0, nil, nil, nil, -1 } :: any },
	Cog = { fore = { -0.5, 0.5, 3.1, 2.2 }, mend = { 0.3, 1.1, 3, 1.7, -1 } }, -- both hands on her stem; her clamp under the rail
}
-- Mounted bows with timber, logs or a frame behind them: how far from the keel their hand stands, and how much further aft than the bow, from the foremost bow to the last (model/clear_places.py finds them).
local BEHIND: { [string]: { [number]: { number } } } = {
	WhiteOak = { { 12.6, 0 }, { 10.4, 0 }, { 10.1, 0 }, { 12.6, 0 } },
	Ironside = { { 9.2, 1.5 }, { 11.4, 0 }, { 12.9, 0 }, { 13.3, 0 }, { 12.8, 0 }, { 11.8, -3.5 } },
	Jaeger = { [6] = { 14.45, 1 }, [7] = { 15, -1.5 } },
}
-- Decks with room for a line of hands on one rope: x of the rope, z of each, nearest to the mast first. They stand on either side of it in turn with their faces to the rope, so that it runs clear before every chest.
local GANGS: { [string]: { rope: number, z: { number } } } = {
	Cog = { rope = -1.6, z = { -8, -11.4, -14.8 } }, -- between the two beams across her deck; the hatch lies aft of the mast
}
-- Planks that are laid in a curve and stand higher than the flat floor people walk on: the floor it is for, how high amidships, how much lower towards the sides (times x * x).
local CURVED: { [string]: { floor: number, high: number, falls: number } } = { Cog = { floor = 8.64, high = 8.98, falls = 0.0017 } }
local GANG = { "SeMender", "BoatWoman", "Fisher" }

local function planks(hullId: string, list: { any }): { any }
	local c = CURVED[hullId]
	for _, p in c and list or {} do
		if math.abs(p.y - c.floor) < 0.1 then
			p.y = c.high - c.falls * p.x * p.x
		end
	end
	return list
end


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
			local h = HOLDS[hullId] and HOLDS[hullId][p.id]
			local near, aside = h and h[1] or 0, h and h[5] or 0
			table.insert(list, { x = p.x - math.sin(p.yaw) * near + math.cos(p.yaw) * aside, y = p.y, z = p.z - math.cos(p.yaw) * near - math.sin(p.yaw) * aside, yaw = p.yaw, post = p.id, who = AT_POST[p.id][1], job = AT_POST[p.id][2], hold = h and h[2] and { h[2], h[3], h[4] } or nil })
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
	local function add(x: number, z: number, yaw: number, hold: { number }?, job: string?)
		local y = floor(x, z)
		if y then
			table.insert(list, { x = x, y = y, z = z, yaw = yaw, post = x < 0 and "port" or "starboard", who = OTHERS[#list % #OTHERS + 1], job = job or "rail", hold = hold })
		end
	end
	if rowed then
		return planks(hullId, list)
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
		return planks(hullId, list)
	elseif SPOTS[hullId] then
		for _, p in SPOTS[hullId] do
			-- who stands square to her has a side before them; who stands at an angle has only the deck, and that wants scrubbing
			local square = math.abs(p[3] / (math.pi / 2) - math.round(p[3] / (math.pi / 2))) < 0.01
			add(p[1], p[2], p[3], p[4] and { p[4], p[5], p[6] }, square and "rail" or "scrub")
		end
		local gang = GANGS[hullId]
		for i, z in gang and gang.z or {} do
			local who, side, aft = GANG[(i - 1) % #GANG + 1], i % 2 == 1 and 1 or -1, z > hull.mast.z and 1 or -1
			local x = gang.rope + aft * side * SailorPose.Off * SailorData[who].h
			local y = floor(x, z)
			if y then
				table.insert(list, { x = x, y = y, z = z, yaw = aft * side * math.pi / 2, who = who, job = "heave", side = side, rope = gang.rope })
			end
		end
		return planks(hullId, list)
	end
	local wheel, mast = ShipDeck.wheel(hullId), hull.mast
	if hull.crew.max >= 10 then -- a second pair of arms on the halyards, and an officer beside the wheel
		local y = floor(-hull.beam * 0.22, mast.z - 2)
		if y then
			table.insert(list, { x = -hull.beam * 0.22, y = y, z = mast.z - 2, yaw = 0.5, who = "SeMender", job = "haul" })
		end
		table.insert(list, { x = wheel.x - math.min(hull.beam * 0.22, 7.2), y = wheel.y, z = wheel.z - 3, yaw = 0.2, who = "BoatCaptain", job = "officer" })
	end
	local port, starboard = ShipGunnery.mounts(hullId, "port"), ShipGunnery.mounts(hullId, "starboard")
	for i = 1, #port do
		-- port and starboard in turn, so a small crew still stands on both sides
		local s, p = starboard[i], port[#port + 1 - i]
		local a, b = BEHIND[hullId] and BEHIND[hullId][i], BEHIND[hullId] and BEHIND[hullId][#port + 1 - i]
		add(a and a[1] or s.x * 0.68, s.z + (a and a[2] or 0), -math.pi / 2, nil, "bow")
		add(b and -b[1] or p.x * 0.68, p.z + (b and b[2] or 0), math.pi / 2, nil, "bow")
	end
	if #port == 0 then
		for i = 1, math.min(hull.crew.max, 6) do
			local side = i % 2 == 0 and 1 or -1
			add(side * hull.beam * 0.26, hull.length * (-0.26 + 0.085 * i), -side * math.pi / 2)
		end
	end
	return planks(hullId, list)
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
	ShipRopes.setQuality(level)
end

-- A new frame: so many hands may move their limbs in it, over all ships. The crew that is posed first (the player's own) has the first right.
function ShipCrew.begin()
	left = CFG.Poses[quality]
end

-- Where the right fist of somebody at the rail lies, as SailorPose measures it.
function ShipCrew.wood(at: any): any
	local d = SailorData[at.who]
	return at.hold and { at.hold[1] / d.w, at.hold[2] / d.h, -at.hold[3] / d.h } or nil
end

-- Down under a wave: behind the rail, behind the rope they hold, or flat on the planks.
function ShipCrew.down(self: any, i: number, job: string, now: number, phase: number, fist: number): any
	local at = self.places[i]
	if job == "haul" then
		local h = SailorPose.Halyard
		return SailorPose.at("low", now, phase, { { h[1], h[2], h[3], h[4], self.wet } })
	elseif job == "heave" then
		return SailorPose.at("low", now, phase, { { at.side, at.side * 0.75, ShipRopes.Fall.High / SailorData[at.who].h, -SailorPose.Off, self.wet } })
	end
	return SailorPose.at("duck", now, phase, { { fist, job == "rail" and 1 or 0, self.wet }, ShipCrew.wood(at) })
end

-- Water on deck takes a foot from under the second of a line, and the next one has their arm before they are gone.
function ShipCrew.stumble(self: any, i: number, pose: any, now: number, phase: number): any
	local watch, gang = self.watch, self.gang
	local k = i == gang[2] and watch.slip or i == gang[3] and watch.catch or 0
	if k <= 0 or gang[3] > self.hands or self.away[gang[2]] or self.away[gang[3]] then
		return pose
	end
	local at, one, two = self.places[i], self.places[gang[2]], self.places[gang[3]]
	local d, falls = SailorData[at.who], i == gang[2]
	local me = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	local towards = me:PointToObjectSpace(Vector3.new(one.rope, 0, falls and two.z or one.z)).X > 0 and 1 or -1
	local meet = me:PointToObjectSpace(Vector3.new(one.rope, at.y + ShipRopes.Fall.High + (falls and 0.35 or 0.15), one.z + (two.z - one.z) * (falls and 0.5 or 0.36)))
	local rope = { -towards * SailorPose.Wait, (ShipRopes.Fall.High - (falls and ShipRopes.Fall.Dip or 0)) / d.h, -SailorPose.Off }
	return SailorPose.mix(pose, SailorPose.at(falls and "slide" or "catch", now, phase, { { towards }, rope, { meet.X / d.w, meet.Y / d.h, meet.Z / d.h } }), k)
end

-- At a mounted bow: a hand on the stock while it is quiet, the cheek on it while there is somebody to shoot at, and the throw of it when it looses.
function ShipCrew.atBow(self: any, battery: string?, now: number, phase: number, ready: number): any
	local pose = SailorPose.at("tend", now, phase)
	if ready <= 0 then
		return pose
	end
	local aim = SailorPose.at("aim", now, phase)
	local since = now - (self.shots[battery or ""] or -10) - phase * 0.618 % 1 * 0.12
	if since > 0 and since < CFG.Kick then
		aim = SailorPose.mix(aim, SailorPose.at("kick", now, phase), since < 0.06 and since / 0.06 or 1 - (since - 0.06) / (CFG.Kick - 0.06))
	end
	return ready >= 1 and aim or SailorPose.mix(pose, aim, ready)
end

-- The same work in rough water and under a breaking sea: wide feet or a fist on the rail, a look at the wave, down, and the water shaken off.
function ShipCrew.weather(self: any, i: number, pose: any, job: string, yaw: number, now: number, phase: number): any
	local watch = self.watch
	local hand = watch.hands[i]
	local co, si = math.cos(yaw), math.sin(yaw)
	local x, z = watch.swayX * co - watch.swayZ * si, watch.swayX * si + watch.swayZ * co
	local fist = i % 2 == 0 and 1 or -1
	local rail = job == "rail"
	if rail then
		-- the first take hold early, the last when nobody can stand any more
		local k = math.clamp((watch.rough * 1.25 - phase * 0.618 % 1 * 0.6) / 0.35, 0, 1)
		if k > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("hang", now, phase, { { x, -z, fist }, ShipCrew.wood(self.places[i]) }), k * k * (3 - 2 * k))
		end
	elseif job ~= "heave" then
		pose = SailorPose.sea(pose, watch.rough, x, -z)
	end
	pose = SailorPose.heed(pose, hand.heed * (1 - hand.duck), -yaw, i == watch.caller and job ~= "heave")
	if hand.soaked > 0 and job ~= "heave" then -- whoever has a rope in hand goes straight back to it
		local after = rail and hand.role == "cling" and "grasp" or hand.role == "wipe" and "wipe" or "soaked"
		pose = SailorPose.mix(pose, SailorPose.at(after, hand.since, phase, rail and { {}, ShipCrew.wood(self.places[i]) } or nil), hand.soaked)
	end
	if hand.duck > 0.005 then
		pose = SailorPose.mix(pose, ShipCrew.down(self, i, job, now, phase, fist), hand.duck)
		-- the arm that goes over the head goes round before the face, not through the shoulder
		local held = job == "haul" and 1 or job == "heave" and self.places[i].side or fist
		local over = pose[held < 0 and "R" or "L"]
		over[3] -= 3.6 * hand.duck * (1 - hand.duck)
	end
	return ShipCrew.stumble(self, i, pose, now, phase)
end

function ShipCrew.new(hullId: string, parent: Instance): any
	local places = ShipCrew.places(hullId)
	local self = setmetatable({
		hull = hullId, places = places, parent = parent, figures = {} :: { any }, nearest = 0, mine = false, share = 1, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
		rig = {}, rigged = false, lines = {} :: { any }, body = nil :: any, frame = 0, sail = 0, rudder = 0, peril = 0, hole = 0,
		looms = 0, wet = 0, room = 1, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, fight = -1e9, wide = 10, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
	}, ShipCrew)
	self.folder.Name = "Crew"
	self.body = ShipBody.new("CrewKeel", self.folder) -- all hands and their ropes hang on this one and ride with the deck
	for i, at in places do
		if at.job == "heave" then
			table.insert(self.gang, i)
		end
	end
	return self
end

local function grow(self: any)
	local i = self.hands + 1
	local at = self.places[i]
	local f = ShipFigures.make(at.who, "Hand" .. i, TOOLS[at.job])
	if not f.shades then -- a new body; one from the spares has been through this
		f.shade, f.shades = true, {}
		for _, p in f.parts do
			if p.CastShadow then
				table.insert(f.shades, p)
			end
		end
	end
	f.near, f.due, f.gone, f.rest = false, false, false, 0
	-- at their post from the first moment, before anybody can see them: a body comes from wherever it was last, perhaps far from the ship
	local middle = CFrame.new(at.x, at.y + 3, at.z)
	for _, limb in f.limbs do
		self.body:add(limb.part, middle, true)
	end
	if f.tool then
		self.body:add(f.tool.part, middle, true)
	end
	f.model.Parent = self.folder
	self.figures[i] = f
	self.hands = i
end

local function shrink(self: any, hands: number)
	for i = self.hands, hands + 1, -1 do
		local f = self.figures[i]
		f.model.Parent, f.trim.Parent = nil, nil
		for _, limb in f.limbs do
			self.body:drop(limb.part)
		end
		if f.tool then
			self.body:drop(f.tool.part)
		end
		ShipFigures.give(f)
		self.figures[i] = nil
	end
	self.hands = math.min(self.hands, hands)
end

-- One more figure a frame at most, so that a ship coming into sight costs no stutter; and a plain one makes room as soon as the real one has arrived.
local function muster(self: any, now: number): boolean
	local hands = math.min(#self.places, CFG.Hands[quality])
	local share = 1
	for _, few in CFG.Few do
		if share == 1 and self.nearest > few[1] * (self.share <= few[2] and 1 or CFG.Edge) then
			share = few[2]
		end
	end
	self.share = share
	hands = math.ceil(hands * share)
	if self.hands > hands then
		shrink(self, hands)
	elseif self.hands < hands then
		grow(self)
		return true
	elseif now > self.dressAt then
		self.dressAt = now + CFG.Dress
		for i, f in self.figures do
			if f.plain and ShipFigures.dressed(self.places[i].who) then
				shrink(self, i - 1)
				grow(self)
				return true
			end
		end
	end
	return false
end

-- A figure's limbs, its joints being where they are: only those that have really moved.
local function put(self: any, f: any, feet: CFrame, joints: { [string]: CFrame }, h: number, still: boolean)
	local body, fine = self.body, f.far * self.room * CFG.Fine
	local moved = 0
	for _, limb in f.limbs do
		if body:put(limb.part, feet * joints[limb.joint] * limb.rest, fine) then
			moved += 1
		end
	end
	f.rest = if moved * 2 < #f.limbs then math.min(f.rest + 1, CFG.Rest) else 0
	if f.tool and f.near then
		f.tool.part.Transparency = still and 1 or 0
		body:put(f.tool.part, feet * SailorPose.tool(joints, h, f.tool.both) * f.tool.at, fine)
	end
end

-- What this hand shows at its distance, and how often it moves. off: the way to it from the camera; look: where the camera looks. away: a player has their post. True when something has just come back that has to be found its place.
local function detail(self: any, f: any, off: Vector3, look: Vector3, away: boolean): boolean
	local far = off.Magnitude / self.room
	local lively = if self.mine then CFG.Lively else CFG.Others
	f.far, f.every = far, lively[#lively][2]
	local ahead = off:Dot(look)
	if ahead > -CFG.Behind and math.sqrt(math.max(off:Dot(off) - ahead * ahead, 0)) < math.max(ahead, 0) * self.wide + CFG.Behind then
		for _, l in lively do
			if far < l[1] then
				f.every = l[2]
				break
			end
		end
	end
	if away ~= f.gone then
		f.gone = away
		f.model.Parent = if away then nil else self.folder
	end
	local near = not away and far < CFG.Near[quality] * (f.near and CFG.Edge or 1)
	local shade = far < CFG.Shade[quality] * (f.shade and CFG.Edge or 1)
	if shade ~= f.shade then
		f.shade = shade
		for _, p in f.shades do
			p.CastShadow = shade
		end
	end
	if near == f.near then
		return false
	end
	f.near = near
	f.trim.Parent = near and self.folder or nil
	return near
end

-- Somebody shoots, or is shot at: whoever has a bow stands to it.
function ShipCrew.alarm(self: any, now: number)
	self.alarmed, self.fight = now, now
end

function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.fight, self.shots[battery] = now, now, now
end

-- mending: the carpenter and a second hand are at the planks, over the side when there is a stage (ShipDeck.stage). A call to brace comes first.
-- brace: does the captain hold it? The movement is one for all of them, with a hair's breadth between the first and the last.
function ShipCrew.pose(self: any, cf: CFrame, brace: boolean, now: number, distance: number, mending: boolean?, stage: any)
	if distance > CFG.Range then
		self.folder.Parent = nil
		return
	end
	self.frame += 1
	self.body:move(cf)
	local lens = workspace.CurrentCamera
	local eye = lens and cf:PointToObjectSpace(lens.CFrame.Position) or Vector3.new(0, 0, distance) -- the camera, as the ship sees it
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
	local size = lens and lens.ViewportSize
	self.wide = if size then math.tan(math.rad(lens.FieldOfView) / 2) * math.sqrt(1 + (size.X / math.max(size.Y, 1)) ^ 2) else 10 -- to the corner of the picture, for each stud ahead
	local new = muster(self, now) and self.hands or 0 -- whoever has just come has to be found a place
	local hands = self.hands
	if self.folder.Parent ~= self.parent then
		self.folder.Parent = self.parent
	end
	if brace ~= self.brace then
		self.brace, self.called = brace, now
	end
	if stage then
		ShipRopes.rig(self, stage)
	else
		ShipRopes.strike(self)
	end
	local up = cf:VectorToObjectSpace(Vector3.yAxis)
	local watch, before = self.watch, self.seen or now
	self.seen = now
	watch:step(now, self.looms, self.wet, up.X, up.Z)
	ShipRopes.beat(self, now, math.clamp(now - before, 0, 0.1))
	local every = if self.nearest < CFG.Ropes[1][1] then CFG.Ropes[1][2] else CFG.Ropes[2][2]
	if self.frame % every == 0 or not self.bent then
		self.bent = true
		local fine = math.min(self.nearest, CFG.Range) * CFG.Fine
		ShipRopes.halyards(self, now, fine)
		ShipRopes.fall(self, fine)
	end
	local since = now - self.called
	self.ready = math.clamp(self.ready + (now - self.alarmed < CFG.Alarm and 2 or -0.7) * math.clamp(now - before, 0, 0.1), 0, 1)
	local ready = self.ready * self.ready * (3 - 2 * self.ready)
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free, nearest = nil :: number?, math.huge
	local awake = since < CFG.Awake or self.looms > 0 or self.wet > 0.05 or watch.slip > 0 or now - self.fight < CFG.Awake
	for i = 1, hands do
		local at = self.places[i]
		local figure = self.figures[i]
		local away = self.away[i] == true
		local fresh = i == new or figure.gone and not away
		if fresh or away ~= figure.gone or (self.frame + i) % CFG.Look == 0 then
			fresh = detail(self, figure, Vector3.new(at.x, at.y + 3, at.z) - eye, look, away) or fresh
		end
		nearest = math.min(nearest, figure.far)
		if away then
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- near by a third or a quarter of them move their limbs each frame: fifteen to twenty poses a second. Farther off, and on other ships, fewer do. Whoever does not is carried by the deck and costs nothing.
		if not fresh then
			figure.due = figure.due or (self.frame + i) % (figure.every * (awake and 1 or 1 + figure.rest)) == 0
			if not figure.due or left <= (self.mine and CFG.Poses[quality] // 2 or 0) then
				continue
			end
		end
		figure.due = false
		left -= 1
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
		local grip = nil :: any
		if job == "row" or job == "tiller" then
			grip = ShipDeck.grip(self.hull, at, d.h, d.w, now, self.sail, self.rudder)
		elseif job == "heave" then
			grip = { { at.side, ShipRopes.Fall.High / d.h, ShipRopes.Fall.Travel / d.w, self.pull } }
		end
		if job == "rail" and at.hold then
			grip = { {}, ShipCrew.wood(at) }
		end
		local pose = job == "bow" and ShipCrew.atBow(self, at.post, now, phase, ready) or SailorPose.at(job, job == "heave" and self.pull > 0 and self.beatAt or now, phase, grip)
		if job ~= "row" and job ~= "tiller" and job ~= "helm" and not (mending and (at.post == "mend" or second)) then
			pose = ShipCrew.weather(self, i, pose, job, yaw, now, phase)
		end
		local afraid = ShipCrew.fear(self.peril, phase, job)
		if afraid > 0 then
			pose = SailorPose.mix(pose, SailorPose.at("cling", now, phase, { { self.hole - yaw } }), afraid)
		end
		if k > 0 then
			pose = SailorPose.mix(pose, job == "heave" and ShipCrew.down(self, i, job, now, phase, 1) or SailorPose.at("brace", now, phase), k)
		end
		-- the soles stay on the planks, the body above them stays upright against the lean of the deck
		local feet = CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local lean = feet:VectorToObjectSpace(up) * (1 - 0.7 * k)
		-- a brush wants two hands: whoever needs one of them for something else has laid it down
		local busy = figure.tool and figure.tool.both and (k > 0.05 or afraid > 0.05 or watch.rough > 0.5 or watch.hands[i].duck > 0.05 or watch.hands[i].soaked > 0.05)
		put(self, figure, feet, SailorPose.joints(pose, d.h, d.w, lean.X, lean.Z), d.h, busy)
	end
	self.nearest = if hands > 0 then nearest else distance
end

-- Nobody is looking: the deck carries them, nobody moves.
function ShipCrew.ride(self: any, cf: CFrame)
	if self.folder.Parent then
		self.body:move(cf)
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
			on = self.figures[i].parts[1]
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
	ShipRopes.destroy(self)
	shrink(self, 0)
	self.body:destroy()
	self.folder:Destroy()
end

return ShipCrew
