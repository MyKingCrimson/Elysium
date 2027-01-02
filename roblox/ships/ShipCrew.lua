--!strict
-- Purpose: the hired hands of a ship at their work: on the halyards, at the bows, at the lookout, on a plank over the side while they mend her, all down together at "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, SailorData, SailorPose, ShipFigures (their bodies), CrewWatch, ElysiumTheme, ElysiumUI. Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw, post, job, who } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, mending, stage?), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:fired(battery, now), crew:alarm(now) (everybody at a bow stands to it), crew:destroy(); ShipCrew.setQuality(level), .Apart, .phase(hullId, post), .steering(hullId) -> job; crew.sail, crew.rudder: what a hired rower goes by; crew.looms, crew.wet (0 to 1): a wave over the bow (ShipSim.looms), and water on deck.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local ShipDeck = require(Ships:WaitForChild("ShipDeck")) :: any
local ShipGunnery = require(Ships:WaitForChild("ShipGunnery")) :: any
local Muster = require(Ships:WaitForChild("Muster")) :: any
local SailorData = require(Ships:WaitForChild("SailorData")) :: any
local SailorPose = require(Ships:WaitForChild("SailorPose")) :: any
local ShipFigures = require(Ships:WaitForChild("ShipFigures")) :: any
local CrewWatch = require(Ships:WaitForChild("CrewWatch")) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	-- What a hand costs follows how far that one hand is from the camera, not the ship: on a long deck some are near and some far. By quality.
	Near = { [0] = 60, 75, 95, 110 }, -- studs within which belts, shoes, eyes and tools are drawn
	Shade = { [0] = 0, 75, 100, 120 }, -- studs within which a hand throws a shadow
	Look = 6, -- frames between two looks at how far one hand is
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 90, 2 }, { 160, 3 }, { 230, 5 }, { math.huge, 7 } }, -- studs, and every how many frames the limbs move; in between they ride the ship, and nobody stands off the deck
	Behind = 12, -- studs behind the camera from which a hand moves as seldom as the farthest
	Ropes = { 150, 4 }, -- studs from the nearest hand beyond which the hauled ropes are bent anew only every so many frames
	Few = { { 320, 0.5 }, { 220, 0.75 } }, -- studs from the nearest hand beyond which only this share of them is drawn
	Dress = 0.5, -- seconds between two looks whether somebody's real figure has arrived
	Alarm = 25, -- seconds the hands stay at the bows after the last shot
	Kick = 0.45, -- seconds a stock throws whoever stands behind it
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Shout = 0.9, -- seconds the call is read
	Rope = Vector3.new(0.13, 0.13, 1), -- the ropes of the plank over the side
	RopeUp = 8.2, -- studs from the plank to the rail
	Halyard = { Thick = 0.16, Aloft = 0.62, Grip = 4.2, Low = 2.6 }, -- the rope a hauler pulls on, how far up the mast it leads, at what height the fists hold it, and below what height it hangs loose
	Fall = { High = 2.95, Travel = 1.1, Up = 0.75, Coil = 3.2, Dip = 0.4 }, -- the deck rope a line of hands hauls on: studs above the planks, how far it comes each time, how far up the mast it leads, where it lies down behind the last, how far it gives when one hangs from it
	Slack = { Sag = 0.17, Pieces = { [0] = 8, 12, 18, 20 }, Tail = 9, Hum = 0.07 }, -- a rope nobody pulls on: how deep it hangs (share of the way between two fists), pieces along the deck by quality, pieces from the last fist to the planks, how far it quivers when it snaps tight
	Coil = { Rings = { [0] = 1, 2, 4, 5 }, Sides = 8, Wide = 0.95, Turn = 1.7, Stow = 14 }, -- where the rope goes: rings by quality, pieces of each, studs, rope to a ring, seconds after which somebody clears it away
	Order = 4, Trim = 2, Every = 47, -- rounds they haul when the captain wants another sail, rounds now and then to keep her trimmed, seconds between those
	Sail = 0.12, -- so much more or less sail is an order
	Marks = 4, Mark = Vector3.new(0.24, 0.24, 0.5), -- dark whippings on it: they are what shows that it runs
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
ShipCrew.Apart = 2.7 -- how far from the middle of the plank each of the two stands
local quality = 2
local PHASE = 0.37 -- no two hands move alike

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
		return SailorPose.at("low", now, phase, { { at.side, at.side * 0.75, CFG.Fall.High / SailorData[at.who].h, -SailorPose.Off, self.wet } })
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
	local meet = me:PointToObjectSpace(Vector3.new(one.rope, at.y + CFG.Fall.High + (falls and 0.35 or 0.15), one.z + (two.z - one.z) * (falls and 0.5 or 0.36)))
	local rope = { -towards * SailorPose.Wait, (CFG.Fall.High - (falls and CFG.Fall.Dip or 0)) / d.h, -SailorPose.Off }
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
		hull = hullId, places = places, parent = parent, parts = {}, frames = {}, figures = {} :: { any }, nearest = 0, share = 1, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {}, holds = {},
		rig = {}, rigged = false, lines = {} :: { any }, ropes = {}, ropeFrames = {}, frame = 0, was = nil :: CFrame?, sail = 0, rudder = 0, peril = 0, hole = 0,
		looms = 0, wet = 0, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
	}, ShipCrew)
	self.folder.Name = "Crew"
	for i, at in places do
		if at.job == "heave" then
			table.insert(self.gang, i)
		end
	end
	return self
end

local function still(p: BasePart)
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery = true, false, false, false
end

local function grow(self: any, cf: CFrame)
	local i = self.hands + 1
	local at = self.places[i]
	local f = ShipFigures.make(at.who, "Hand" .. i, TOOLS[at.job])
	f.first, f.limbs, f.small = #self.parts, #f.parts, #f.trims -- small: what is drawn near by only, the tool last
	f.near, f.shade, f.shades, f.trimFrames = false, true, {}, {}
	for _, p in f.parts do
		if p.CastShadow then
			table.insert(f.shades, p)
		end
	end
	table.move(f.parts, 1, #f.parts, #self.parts + 1, self.parts)
	if f.tool then
		table.insert(f.trims, f.tool.part)
	end
	for n = f.first + 1, #self.parts do
		self.frames[n] = AWAY
	end
	for n in f.trims do
		f.trimFrames[n] = AWAY
	end
	-- at their post from the first moment, before anybody can see them: a copy comes from where it was dressed, far from the ship
	local feet = cf * CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, at.yaw, 0)
	for _, list in { f.parts, f.trims } do
		for _, p in list do
			p.CFrame = feet * p.CFrame
		end
	end
	f.model.Parent = self.folder
	self.figures[i] = f
	self.hands = i
end

local function shrink(self: any, hands: number)
	for i = self.hands, hands + 1, -1 do
		local f = self.figures[i]
		f.model:Destroy()
		f.trim:Destroy()
		for n = #self.parts, f.first + 1, -1 do
			self.parts[n], self.frames[n] = nil, nil
		end
		self.figures[i] = nil
	end
	self.hands = math.min(self.hands, hands)
end

-- One more figure a frame at most, so that a ship coming into sight costs no stutter; and a plain one makes room as soon as the real one has arrived.
local function muster(self: any, now: number, cf: CFrame): boolean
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
		grow(self, cf)
		return true
	elseif now > self.dressAt then
		self.dressAt = now + CFG.Dress
		for i, f in self.figures do
			if f.plain and ShipFigures.dressed(self.places[i].who) then
				shrink(self, i - 1)
				grow(self, cf)
				return true
			end
		end
	end
	return false
end

-- Where a figure's parts are, its joints being where they are.
local function put(self: any, f: any, feet: CFrame, joints: { [string]: CFrame }, h: number, still: boolean)
	local frames, trims = self.frames, f.trimFrames
	for n, joint in f.joints do
		frames[f.first + n] = feet * joints[joint] * f.rests[n]
	end
	if not f.near then
		return
	end
	for n, joint in f.trimJoints do
		trims[n] = feet * joints[joint] * f.trimRests[n]
	end
	if f.tool then
		trims[f.small + 1] = still and AWAY or feet * SailorPose.tool(joints, h, f.tool.both) * f.tool.at
	end
end

local function carry(self: any, f: any, by: CFrame?)
	for n = f.first + 1, f.first + f.limbs do
		self.frames[n] = by and by * self.frames[n] or AWAY
	end
	if f.near then
		for n, at in f.trimFrames do
			f.trimFrames[n] = by and by * at or AWAY
		end
	end
end

local function move(self: any)
	if #self.parts > 0 then
		workspace:BulkMoveTo(self.parts, self.frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, f in self.figures do
		if f.near and #f.trims > 0 then
			workspace:BulkMoveTo(f.trims, f.trimFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end
end

-- What this hand shows at its distance, and how often it moves. off: the way to it from the camera; look: where the camera looks. True when something has just come back that has to be found its place.
local function detail(self: any, f: any, off: Vector3, look: Vector3): boolean
	local far = off.Magnitude
	f.far, f.every = far, CFG.Lively[#CFG.Lively][2]
	if off:Dot(look) > -CFG.Behind then
		for _, l in CFG.Lively do
			if far < l[1] then
				f.every = l[2]
				break
			end
		end
	end
	local near = far < CFG.Near[quality] * (f.near and CFG.Edge or 1)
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

-- Ropes that were bent in an earlier frame ride along with the ship.
local function ride(parts: { BasePart }, frames: { CFrame }, by: CFrame)
	for n, at in frames do
		frames[n] = by * at
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Somebody shoots, or is shot at: whoever has a bow stands to it.
function ShipCrew.alarm(self: any, now: number)
	self.alarmed = now
end

function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.shots[battery] = now, now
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

-- A piece of rope from a on towards b. Its length is made once, so it may reach a little past b.
local function strand(a: Vector3, b: Vector3, long: number): CFrame
	local way = (b - a).Unit
	return CFrame.lookAt(a + way * (long / 2), a + way * long)
end

-- u from 0 to 1 along a loose end that leaves the fist at a, hangs, and lies down at b.
local function loose(a: Vector3, b: Vector3, u: number): Vector3
	local mid = Vector3.new(a.X + (b.X - a.X) * 0.35, b.Y, a.Z + (b.Z - a.Z) * 0.35)
	return a:Lerp(mid, u):Lerp(mid:Lerp(b, u), u)
end

-- Ring `n` of a coil round `middle`: no ring lies quite on the one below.
local function ring(middle: Vector3, n: number, side: number): Vector3
	local C = CFG.Coil
	local a, wide = side / C.Sides * 2 * math.pi + n * 0.4, C.Wide * (1 - 0.07 * (n * 1.7 % 3))
	return middle + Vector3.new(wide * math.cos(a) + 0.09 * math.sin(n * 2.3), (n - 0.5) * CFG.Halyard.Thick * 0.85, wide * math.sin(a) + 0.09 * math.cos(n * 3.1))
end

local function cord(name: string, long: number, color: Color3, parent: { BasePart }): BasePart
	local p = Instance.new("Part")
	p.Name, p.Color, p.Material, p.Size = name, color, Enum.Material.Fabric, Vector3.new(CFG.Halyard.Thick, CFG.Halyard.Thick, long)
	still(p)
	table.insert(parent, p)
	return p
end

local function coil(name: string, rings: number, parent: { BasePart })
	for _ = 1, rings * CFG.Coil.Sides do
		cord(name, 2 * CFG.Coil.Wide * math.sin(math.pi / CFG.Coil.Sides) * 1.12, Theme.Color.InkFaint, parent)
	end
end

-- One rope for everybody who hauls, from the mast to their fists, and loose from there to a coil on the planks. It is part of the ship, so it only rides along.
local LOOSE = 4 -- pieces of the loose end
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
			local foot = grip - way * ((grip.Y - at.y - CFG.Halyard.Low * SailorData[at.who].h) / way.Y) -- straight through the fists to just below the lower one
			local all, aside = {}, CFrame.Angles(0, at.yaw, 0) * Vector3.new(1.5, 0, -0.5)
			local part = cord("Halyard", (top - foot).Magnitude, Theme.Color.InkFaint, all)
			line = { part = part, at = CFrame.lookAt((foot + top) / 2, top), foot = CFrame.lookAt(foot, top), marks = {}, all = all, who = at.who, tail = {}, ring = {}, from = foot, middle = Vector3.new(foot.X, at.y, foot.Z) + aside }
			for _ = 1, CFG.Marks do
				local m = cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, all)
				m.Size = CFG.Mark
				table.insert(line.marks, m)
			end
			line.lies = ring(line.middle, 1, CFG.Coil.Sides / 2)
			for n = 1, LOOSE do
				table.insert(line.tail, cord("Halyard", (loose(foot, line.lies, n / LOOSE) - loose(foot, line.lies, (n - 1) / LOOSE)).Magnitude * 1.06, Theme.Color.InkFaint, all))
			end
			coil("Halyard", 1, line.ring)
			for n, p in line.ring do
				table.insert(all, p)
				line.ring[n] = { p, strand(ring(line.middle, 1, n), ring(line.middle, 1, n + 1), p.Size.Z) }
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
		local swing = Vector3.new(0.16 * math.sin(now * 2.7), 0, 0.16 * math.cos(now * 2.1))
		for n, p in line.tail do
			local a, b = (n - 1) / LOOSE, n / LOOSE
			count += 1
			ropes[count], frames[count] = p, cf * strand(loose(line.from, line.lies, a) + swing * (4 * a * (1 - a)), loose(line.from, line.lies, b) + swing * (4 * b * (1 - b)), p.Size.Z)
		end
		for _, r in line.ring do
			count += 1
			ropes[count], frames[count] = r[1], cf * r[2]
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

-- When the line of hands pulls: at once when the captain wants another sail, and now and then to trim. A wave over the bow stops them.
local function beat(self: any, now: number, dt: number)
	if not self.set then
		self.set = self.sail
	elseif math.abs(self.sail - self.set) > CFG.Sail then
		self.set = self.sail
		if self.order and now < self.order + self.rounds * SailorPose.Round then
			self.rounds = math.max(self.rounds, math.ceil((now - self.order) / SailorPose.Round) + 1) -- still coming: one more
		else
			self.order, self.rounds = now + 0.25, CFG.Order
		end
	end
	local turn = now % CFG.Every
	if not self.order and self.sail > 0 and turn < 0.5 then
		self.order, self.rounds = now - turn + 0.5, CFG.Trim
	end
	if self.order and (now > self.order + self.rounds * SailorPose.Round or self.looms > 0.55 or self.brace or self.peril > 0) then
		self.order = nil
	end
	local since = self.order and now - self.order or -1
	local to = since >= -0.25 and self.order and 1 or 0
	self.pull += math.clamp(to - self.pull, -dt / 0.35, dt / 0.25)
	self.beatAt = self.order and math.max(since, 0) or 0
	local come = self.order and since > 0 and math.floor(since / SailorPose.Round) + SailorPose.come(since) or 0
	if come > 0 then
		local more = math.max(come - (self.come or 0), 0) * CFG.Fall.Travel
		self.ran += more
		self.coil = math.min(self.coil + more / CFG.Coil.Turn, CFG.Coil.Rings[quality] + 0.99)
		self.hauled = now
	elseif now - self.hauled > CFG.Coil.Stow then
		self.coil = math.max(self.coil - dt * 0.8, 0)
	end
	self.come = come
end

-- How far the rope hangs below the fists at z: tight between them while they pull, in a bow when nobody does. held = every place where a fist has it, { z, how far it is pulled down there }.
local function sag(held: { { number } }, z: number, tight: number, hum: number): number
	for i = 2, #held do
		local a, b = held[i - 1], held[i]
		if (z - a[1]) * (z - b[1]) <= 0 then
			local gap = math.max(math.abs(b[1] - a[1]), 0.01)
			local u = math.abs(z - a[1]) / gap
			return a[2] + (b[2] - a[2]) * u + 4 * u * (1 - u) * (CFG.Slack.Sag * gap * (1 - tight) + hum * math.min(gap / 3, 1))
		end
	end
	return held[#held][2]
end

-- The rope they pull: down the mast, round a block, along the deck through every fist, and in a loose bow to the coil behind the last.
local function fall(self: any, cf: CFrame)
	local first, last = self.places[self.gang[1] or 0], nil :: any
	for _, i in self.gang do
		if i <= self.hands then
			last = self.places[i]
		end
	end
	local rope = self.fall
	if not last then
		if rope then
			for _, p in rope.parts do
				p.Parent = nil
			end
		end
		return
	end
	local F, S, C, mast = CFG.Fall, CFG.Slack, CFG.Coil, ShipConfig.hull(self.hull).mast
	local aft = first.z > mast.z and 1 or -1
	local block = Vector3.new(first.rope, first.y + F.High, mast.z + aft * 1.2)
	if rope and rope.rings ~= C.Rings[quality] then
		for _, p in rope.parts do
			p:Destroy()
		end
		rope = nil
	end
	if not rope then
		local top = Vector3.new(mast.x or 0, mast.foot + (mast.top - mast.foot) * F.Up, mast.z)
		rope = { parts = {}, frames = {}, aloft = CFrame.lookAt((top + block) / 2, block), along = S.Pieces[quality], rings = C.Rings[quality], middle = Vector3.new(last.rope + 0.5, last.y, last.z + aft * F.Coil) }
		local ink = Theme.Color.InkFaint
		cord("Fall", (block - top).Magnitude + 0.1, ink, rope.parts)
		for _ = 1, rope.along do
			cord("Fall", (math.abs(last.z - block.Z) + 0.2) / rope.along * 1.08, ink, rope.parts)
		end
		for _ = 1, S.Tail do
			cord("Fall", 3.6 / S.Tail, ink, rope.parts)
		end
		coil("Fall", rope.rings, rope.parts)
		for _ = 1, CFG.Marks do
			cord("Whipping", CFG.Mark.Z, Theme.Color.Ink, rope.parts).Size = CFG.Mark
		end
		self.fall = rope
	end
	-- where the fists are
	local held, tight, watch = { { block.Z, 0 } }, 0, self.watch
	for n, i in self.gang do
		if i > self.hands then
			break
		end
		local at, hand = self.places[i], watch.hands[i]
		local w = SailorData[at.who].w
		local far, near, pulls = SailorPose.hauling(self.beatAt, F.Travel / w, self.pull)
		far, near, tight = far + (SailorPose.Wait - far) * hand.duck, near + (SailorPose.Wait - near) * hand.duck, math.max(pulls, n == 2 and watch.slip * 0.8 or 0)
		local down = n == 2 and F.Dip * watch.slip or 0
		table.insert(held, { at.z - aft * far * w, down })
		table.insert(held, { at.z - aft * near * w, down })
	end
	local since = self.beatAt % SailorPose.Round - 0.42
	local hum = since > 0 and self.pull > 0 and S.Hum * self.pull * math.sin(since * 70) * math.exp(-since * 7) or 0
	local finish = held[#held][1]
	local function on(u: number): Vector3
		local z = block.Z + (finish - block.Z) * u
		return Vector3.new(block.X, block.Y - sag(held, z, tight, hum), z)
	end
	local parts, frames = rope.parts, rope.frames
	frames[1] = cf * rope.aloft
	local n, a = 1, on(0)
	for k = 1, rope.along do
		n += 1
		local b = on(k / rope.along)
		frames[n] = cf * strand(a, b, parts[n].Size.Z)
		a = b
	end
	local lies = ring(rope.middle, math.floor(self.coil) + 1, C.Sides * 0.6)
	local from = a
	for k = 1, S.Tail do
		n += 1
		local b = loose(from, lies, k / S.Tail)
		frames[n] = cf * strand(a, b, parts[n].Size.Z)
		a = b
	end
	for k = 1, rope.rings do
		for side = 1, C.Sides do
			n += 1
			frames[n] = (k == 1 or k + (side - 1) / C.Sides <= self.coil + 1) and cf * strand(ring(rope.middle, k, side), ring(rope.middle, k, side + 1), parts[n].Size.Z) or AWAY
		end
	end
	for k = 1, CFG.Marks do -- the whippings come out of the block and vanish in the coil
		n += 1
		local u = (k / CFG.Marks + self.ran / math.abs(finish - block.Z)) % 1
		frames[n] = cf * strand(on(u), on(u + 0.01), CFG.Mark.Z)
	end
	if parts[1].Parent ~= self.folder then
		for _, p in parts do
			p.Parent = self.folder
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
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
	local by = self.was and cf * self.was:Inverse() -- how the ship moved since the last frame
	self.was = cf
	if self.folder.Parent ~= self.parent then
		by = nil
	end
	local lens = workspace.CurrentCamera
	local eye = lens and cf:PointToObjectSpace(lens.CFrame.Position) or Vector3.new(0, 0, distance) -- the camera, as the ship sees it
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
	local new = muster(self, now, cf) and self.hands or 0 -- whoever has just come has no place from the last frame
	local hands = self.hands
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
	local up = cf:VectorToObjectSpace(Vector3.yAxis)
	local watch, before = self.watch, self.seen or now
	self.seen = now
	watch:step(now, self.looms, self.wet, up.X, up.Z)
	beat(self, now, math.clamp(now - before, 0, 0.1))
	if by and self.nearest > CFG.Ropes[1] and self.frame % CFG.Ropes[2] ~= 0 then
		ride(self.ropes, self.ropeFrames, by)
		if self.fall then
			ride(self.fall.parts, self.fall.frames, by)
		end
	else
		halyards(self, cf, now)
		fall(self, cf)
	end
	local since = now - self.called
	self.ready = math.clamp(self.ready + (now - self.alarmed < CFG.Alarm and 2 or -0.7) * math.clamp(now - before, 0, 0.1), 0, 1)
	local ready = self.ready * self.ready * (3 - 2 * self.ready)
	-- two at the planks: the carpenter's hand (or a player) and the first of those who only wait at a bow
	local free, nearest = nil :: number?, math.huge
	for i = 1, hands do
		local at = self.places[i]
		local figure = self.figures[i]
		local fresh = i == new or figure.gone
		if fresh or not by or (self.frame + i) % CFG.Look == 0 then
			fresh = detail(self, figure, Vector3.new(at.x, at.y + 3, at.z) - eye, look) or fresh
		end
		nearest = math.min(nearest, figure.far)
		if self.away[i] then
			carry(self, figure, nil)
			figure.gone = true
			continue
		end
		local second = mending and not free and (at.post == "port" or at.post == "starboard")
		if second then
			free = i
		end
		-- near by half of them move their limbs each frame and the other half ride along: thirty poses a second, the deck at full rate. Farther off fewer do.
		if by and not fresh and (self.frame + i) % figure.every ~= 0 then
			carry(self, figure, by)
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
		local grip = nil :: any
		if job == "row" or job == "tiller" then
			grip = ShipDeck.grip(self.hull, at, d.h, d.w, now, self.sail, self.rudder)
		elseif job == "heave" then
			grip = { { at.side, CFG.Fall.High / d.h, CFG.Fall.Travel / d.w, self.pull } }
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
		local feet = cf * CFrame.new(x, y, z) * CFrame.Angles(0, yaw, 0)
		local lean = feet:VectorToObjectSpace(Vector3.yAxis) * (1 - 0.7 * k)
		-- a brush wants two hands: whoever needs one of them for something else has laid it down
		local busy = figure.tool and figure.tool.both and (k > 0.05 or afraid > 0.05 or watch.rough > 0.5 or watch.hands[i].duck > 0.05 or watch.hands[i].soaked > 0.05)
		figure.gone = false
		put(self, figure, feet, SailorPose.joints(pose, d.h, d.w, lean.X, lean.Z), d.h, busy)
	end
	self.nearest = if hands > 0 then nearest else distance
	move(self)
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
			on = self.parts[self.figures[i].first + 1]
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
	for _, f in self.figures do
		f.trim:Destroy() -- put aside, it has no parent
	end
	table.clear(self.figures)
	for _, p in self.fall and self.fall.parts or {} do
		p:Destroy()
	end
	self.fall = nil
	self.folder:Destroy()
end

return ShipCrew
