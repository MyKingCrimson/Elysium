-- Elysium: the ships, lighter, and one ship per captain, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-08. The undo of 3-08 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back
-- Built by roblox/ships/rework/build_next.py: do not edit.
local MODE = "install"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipLighterBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {
}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.ShipPredict", {
		{ [=[
-- Dependencies: ShipConfig, ShipSim, ShipWhirl.
-- Public: ShipPredict.new(state, sea, wind), :steer(input), :frame(now, dt) -> pose, :server(packed, mods, inputLag), :fall(at).
]=], [=[
-- Dependencies: ShipConfig, ShipSim, ShipWhirl.
-- Public: ShipPredict.new(state, sea, wind), :steer(input), :frame(now, dt) -> pose, :server(packed, mods, inputLag, steering?), :fall(at).
]=] },
		{ [=[
--
-- The server's state is older than ours by half a round trip. We start again from
-- it, replay our own inputs up to now (5 to 10 steps of about 8 microseconds), and
-- let the small difference fade over EaseSeconds.
]=], [=[
--
-- The server's state is older than ours by half a round trip. We remember where we had
-- her at that moment. The same: nothing to do. A little off: the difference is added to
-- what we have now. Far off, or my own hand is on the wheel: we start again from the
-- server's state and replay our inputs up to now. What the eye sees of it fades over EaseSeconds.
]=] },
		{ [=[
local Net = ShipConfig.Net
local KEEP = 60 -- inputs remembered: two seconds
]=], [=[
local Net = ShipConfig.Net
local KEEP = 60 -- inputs and places remembered: two seconds
-- In the order of ShipSim.pack, after the time: how far apart two runs may be and still be the same one (studs, radians, studs/s, radians/s, sail, rudder)
local STATE = { "x", "y", "z", "yaw", "pitch", "roll", "u", "w", "vy", "r", "vp", "vr", "sail", "rudder" }
local SAME = { 0.05, 0.04, 0.05, 0.0008, 0.0008, 0.0008, 0.05, 0.05, 0.06, 0.002, 0.003, 0.003, 0.01, 0.01 }
local ADDS = { studs = 5, turn = 0.15 } -- up to here the difference is added; beyond it she is worked out again
]=] },
		{ [=[
		off = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }, before = last, pose = table.clone(last), jumps = 0,
]=], [=[
		off = { x = 0, y = 0, z = 0, yaw = 0, pitch = 0, roll = 0 }, before = last, pose = table.clone(last), jumps = 0,
		kept = {} :: { any }, replays = 0, added = 0,
]=] },
		{ [=[
	ShipSim.step(s, input, self.sea, self.wind(), DT)
]=], [=[
	ShipSim.step(s, input, self.sea, self.wind(), DT)
	local k = math.round(s.t / DT) -- key(s.t)
	local was = self.kept[k % KEEP]
	if not was then
		was = table.create(#STATE, 0)
		self.kept[k % KEEP] = was
	end
	was.k = k
	for n, f in STATE do
		was[n] = s[f]
	end
]=] },
		{ [=[
	return math.round(t / DT)
]=], [=[
	return math.round(t / DT)
end

-- The server's word beside what we had at the same moment. True when that settles it.
local function settled(self: Predict, packed: { number }, steering: boolean?): boolean
	local s = self.sim
	local from, till = key(packed[1]), key(s.t)
	local was = self.kept[from % KEEP]
	if not was or was.k ~= from or till - from >= KEEP then
		return false
	end
	local same = true
	for n, near in SAME do
		if abs(packed[n + 1] - was[n]) > near then
			same = false
			break
		end
	end
	if same then
		return true
	elseif steering -- her input reaches the server later than it reaches us: only a run with that lag in it can tell
		or abs(packed[2] - was[1]) + abs(packed[3] - was[2]) + abs(packed[4] - was[3]) > ADDS.studs or abs(packed[5] - was[4]) > ADDS.turn then
		return false
	end
	self.added += 1
	local before, off = self.before, self.off
	for n, f in STATE do
		local d = packed[n + 1] - was[n]
		s[f] += d
		if off[f] then
			before[f] += d
			off[f] -= d -- the eye sees none of it at once
		end
		-- what we remember since then moves along, or the next word would bring the same difference again
		for k = from, till do
			local then_ = self.kept[k % KEEP]
			if then_ and then_.k == k then
				then_[n] += d
			end
		end
	end
	s.sail, s.rudder = math.clamp(s.sail, 0, ShipConfig.MostSail), math.clamp(s.rudder, -1, 1)
	return true
]=] },
		{ [=[
-- The server's word. `lag`: seconds its input was behind ours when it wrote this state.
function ShipPredict.server(self: Predict, packed: { number }, mods: any?, lag: number?)
]=], [=[
-- The server's word. `lag`: seconds its input was behind ours when it wrote this state.
function ShipPredict.server(self: Predict, packed: { number }, mods: any?, lag: number?, steering: boolean?)
]=] },
		{ [=[
	end
	local old = { x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll }
]=], [=[
	end
	if settled(self, packed, steering) then
		return
	end
	self.replays += 1
	local old = { x = s.x, y = s.y, z = s.z, yaw = s.yaw, pitch = s.pitch, roll = s.roll }
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipFleet", {
		{ [=[
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, steering and lag or 0)
]=], [=[
	end
	p:server(packed, { sails = mSails, speed = mSpeed, turn = mTurn, drag = mDrag, list = mList, accel = mAccel, slope = mSlope, load = mLoad }, steering and lag or 0, steering)
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipCrew", {
		{ [=[
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 60, 3 }, { 120, 5 }, { 240, 10 }, { math.huge, 45 } }, -- studs, and every how many frames the limbs of my own shipmates are looked at; in between they ride the ship, and nobody stands off the deck
]=], [=[
	Edge = 1.15, -- put away only beyond this much more, so that nothing flickers at the edge
	Lively = { { 25, 3 }, { 60, 4 }, { 120, 7 }, { 240, 14 }, { math.huge, 60 } }, -- studs, and every how many frames the limbs of my own shipmates are looked at; in between they ride the ship, and nobody stands off the deck
]=] },
		{ [=[
	Others = { { 60, 5 }, { 120, 9 }, { 240, 18 }, { math.huge, 60 } }, -- the same for the people on other ships: a few times a second
	Fine = 0.0004, -- a limb is moved only when it goes further than this share of its distance from the camera: about half a dot of the picture
	Poses = { [0] = 3, 4, 6, 9 }, -- hands that move their limbs in one frame, over all ships, by quality, my own ship two thirds of them at most; whoever must wait rides the ship and comes first in the next
	Behind = 12, -- studs behind the camera from which a hand moves as seldom as the farthest
]=], [=[
	Others = { { 60, 5 }, { 120, 9 }, { 240, 18 }, { math.huge, 60 } }, -- the same for the people on other ships: a few times a second
	Fine = 0.0006, -- a limb is moved only when it goes further than this share of its distance from the camera: about half a dot of the picture
	Rest = 2, Awake = 1, -- a hand of whom less than half moved that far is looked at this many times less often at most; nobody rests so for so many seconds after a call or a shot
	Poses = { [0] = 3, 4, 6, 9 }, -- hands that move their limbs in one frame, over all ships, by quality, my own ship half of them at most; whoever must wait rides the ship and comes first in the next
	Behind = 12, -- studs behind the camera or beside the picture from which a hand moves as seldom as the farthest
]=] },
		{ [=[
		looms = 0, wet = 0, room = 1, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
]=], [=[
		looms = 0, wet = 0, room = 1, watch = CrewWatch.new(#places), order = nil :: number?, rounds = 0, ran = 0, pull = 0, coil = 0, hauled = -99, gang = {} :: { number }, beatAt = 0, set = nil :: number?, fall = nil :: any,
		alarmed = -1e9, fight = -1e9, wide = 10, ready = 0, shots = {} :: { [string]: number }, dressAt = 0,
]=] },
		{ [=[
	end
	f.near, f.due, f.gone = false, false, false
]=], [=[
	end
	f.near, f.due, f.gone, f.rest = false, false, false, 0
]=] },
		{ [=[
	local body, fine = self.body, f.far * self.room * CFG.Fine
]=], [=[
	local body, fine = self.body, f.far * self.room * CFG.Fine
	local moved = 0
]=] },
		{ [=[
	for _, limb in f.limbs do
		body:put(limb.part, feet * joints[limb.joint] * limb.rest, fine)
]=], [=[
	for _, limb in f.limbs do
		if body:put(limb.part, feet * joints[limb.joint] * limb.rest, fine) then
			moved += 1
		end
]=] },
		{ [=[
	end
	if f.tool and f.near then
]=], [=[
	end
	f.rest = if moved * 2 < #f.limbs then math.min(f.rest + 1, CFG.Rest) else 0
	if f.tool and f.near then
]=] },
		{ [=[
	f.far, f.every = far, lively[#lively][2]
	if off:Dot(look) > -CFG.Behind then
]=], [=[
	f.far, f.every = far, lively[#lively][2]
	local ahead = off:Dot(look)
	if ahead > -CFG.Behind and math.sqrt(math.max(off:Dot(off) - ahead * ahead, 0)) < math.max(ahead, 0) * self.wide + CFG.Behind then
]=] },
		{ [=[
function ShipCrew.alarm(self: any, now: number)
	self.alarmed = now
]=], [=[
function ShipCrew.alarm(self: any, now: number)
	self.alarmed, self.fight = now, now
]=] },
		{ [=[
function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.shots[battery] = now, now
]=], [=[
function ShipCrew.fired(self: any, battery: string, now: number)
	self.alarmed, self.fight, self.shots[battery] = now, now, now
]=] },
		{ [=[
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
]=], [=[
	local look = lens and cf:VectorToObjectSpace(lens.CFrame.LookVector) or Vector3.zero
	local size = lens and lens.ViewportSize
	self.wide = if size then math.tan(math.rad(lens.FieldOfView) / 2) * math.sqrt(1 + (size.X / math.max(size.Y, 1)) ^ 2) else 10 -- to the corner of the picture, for each stud ahead
]=] },
		{ [=[
	local free, nearest = nil :: number?, math.huge
]=], [=[
	local free, nearest = nil :: number?, math.huge
	local awake = since < CFG.Awake or self.looms > 0 or self.wet > 0.05 or watch.slip > 0 or now - self.fight < CFG.Awake
]=] },
		{ [=[
		end
		-- near by a third of them move their limbs each frame: twenty poses a second. Farther off, and on other ships, fewer do. Whoever does not is carried by the deck and costs nothing.
]=], [=[
		end
		-- near by a third or a quarter of them move their limbs each frame: fifteen to twenty poses a second. Farther off, and on other ships, fewer do. Whoever does not is carried by the deck and costs nothing.
]=] },
		{ [=[
		if not fresh then
			figure.due = figure.due or (self.frame + i) % figure.every == 0
			if not figure.due or left <= (self.mine and CFG.Poses[quality] // 3 or 0) then
]=], [=[
		if not fresh then
			figure.due = figure.due or (self.frame + i) % (figure.every * (awake and 1 or 1 + figure.rest)) == 0
			if not figure.due or left <= (self.mine and CFG.Poses[quality] // 2 or 0) then
]=] },
	} },
	{ "ReplicatedStorage.Ships.SailorPose", {
		{ [=[

-- The frame of every joint above the soles, -Y down the limb; the body unscaled is 3 to the hips. Fits any figure of that build, a player's too.
]=], [=[

-- The names of each side's pieces, put together once.
local SIDES = {}
for _, k in { "L", "R" } do
	table.insert(SIDES, { hand = k, s = k == "L" and -1 or 1, elbow = "E" .. k, foot = "F" .. k, upper = "UpperArm" .. k, lower = "LowerArm" .. k, thigh = "UpperLeg" .. k, shin = "LowerLeg" .. k, boot = "Foot" .. k })
end

-- The frame of every joint above the soles, -Y down the limb; the body unscaled is 3 to the hips. Fits any figure of that build, a player's too.
]=] },
		{ [=[
	for _ = 1, 2 do
		for _, k in { "L", "R" } do
			local hand = get(k)
]=], [=[
	for _ = 1, 2 do
		for _, of in SIDES do
			local hand = get(of.hand)
]=] },
		{ [=[
			end
			local way = Vector3.new(hand[1] * w, hand[2] * h, hand[3] * h) - back * Vector3.new((k == "L" and -1.45 or 1.45) * w, 1.35 * h, 0)
]=], [=[
			end
			local way = Vector3.new(hand[1] * w, hand[2] * h, hand[3] * h) - back * Vector3.new(of.s * 1.45 * w, 1.35 * h, 0)
]=] },
		{ [=[
	local worn = back * CFrame.new(0, -3 * h, 0) -- figure space as the trunk carries it
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local hand, elbow = get(k), get("E" .. k)
]=], [=[
	local worn = back * CFrame.new(0, -3 * h, 0) -- figure space as the trunk carries it
	for _, of in SIDES do
		local s = of.s
		local hand, elbow = get(of.hand), get(of.elbow)
]=] },
		{ [=[
		bow -= (d + AHEAD_OF) * (d:Dot(bow) / math.max(1 + d:Dot(AHEAD_OF), 0.02))
		out["UpperArm" .. k], out["LowerArm" .. k] = reach(shoulder, to, UPPER * h, LOWER * h, back:VectorToWorldSpace(bow), false)
]=], [=[
		bow -= (d + AHEAD_OF) * (d:Dot(bow) / math.max(1 + d:Dot(AHEAD_OF), 0.02))
		out[of.upper], out[of.lower] = reach(shoulder, to, UPPER * h, LOWER * h, back:VectorToWorldSpace(bow), false)
]=] },
		{ [=[
	end
	for _, k in { "L", "R" } do
		local s = k == "L" and -1 or 1
		local foot = get("F" .. k)
]=], [=[
	end
	for _, of in SIDES do
		local s = of.s
		local foot = get(of.foot)
]=] },
		{ [=[
		local ankle = shin * Vector3.new(0, -SHIN * h, 0)
		out["Foot" .. k] = CFrame.new(ankle) * boot
		out["UpperLeg" .. k], out["LowerLeg" .. k] = thigh, shin
]=], [=[
		local ankle = shin * Vector3.new(0, -SHIN * h, 0)
		out[of.boot] = CFrame.new(ankle) * boot
		out[of.thigh], out[of.shin] = thigh, shin
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipClient", {
		{ [=[
	table.insert(cons, remotes.State.OnClientEvent:Connect(function(...)
		guard:run("the server's word", ShipFleet.state, ...)
]=], [=[
	table.insert(cons, remotes.State.OnClientEvent:Connect(function(...)
		if not guard:run("the server's word", ShipFleet.state, ...) then
			guard:forget("the server's word") -- no rest here: the next word is about another moment, perhaps another ship
		end
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipFooting", {
		{ [=[
		firmAt = now + CFG.Firm
		for _, f in ShipDeck.floors(ship.hull) do
]=], [=[
		firmAt = now + CFG.Firm
		local hum = (r.Parent :: Instance):FindFirstChildOfClass("Humanoid")
		local stands = hum ~= nil and hum.FloorMaterial ~= Enum.Material.Air -- a fall is never remembered as firm ground
		for _, f in stands and ShipDeck.floors(ship.hull) or {} do
]=] },
	} },
	{ "ServerScriptService.ShipService", {
		{ [=[
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=], [=[
-- Dependencies: ReplicatedStorage.Ships (ShipConfig, ShipSim, ShipWorld, ShipCaptain, ShipDeck), ReplicatedStorage.Sea; hooks GiveItem; optional LeviathanService, SeaFavourService.
-- Public: ShipService.start(), .spawn(hullId, position, yaw, opts), .near, .pose, .toShip, .toWorld, .damage, .push, .hold, .release, .untether, .takeHelm, .board(player, shipId, side) -> ok, why, .handsOn(id), .sails(player, ship) (theirs from now on, the one before goes home), .peopled(id) (anybody aboard?), .riderAt(player), .place(player, id, x, y, z) (F2), .get(id), .remove(id, why), .world(), .company (hooks of CompanyService), .muster (hooks of MusterService), .whirl (hook of the sea below: taken(ship, players, whole, keeps) -> true when it receives them), .ask (what clients may ask), .send(player, event, ...), .tell(ship, event, ...), .freeHelm(ship), signals .OilDropped, .Sunk.
]=] },
		{ [=[
local sinceState = 0
]=], [=[
local sinceState = 0
local sweep: () -> () -- below, with the ships that sail
]=] },
		{ [=[
	guard:run("bodies", bodies)
]=], [=[
	guard:run("bodies", bodies)
	guard:run("strays", sweep)
]=] },
		{ [=[

local function setSail(player: Player, root: BasePart, id: string): any
]=], [=[

local function others(id: number, player: Player?): boolean
	for who, a in aboard do
		if a.ship == id and who ~= player then
			return true
		end
	end
	return false
end

-- Is any player on her deck?
function ShipService.peopled(id: number): boolean
	return others(id, nil)
end

-- One captain, one ship: whoever makes sail in a new one leaves the old one to the harbour. With others aboard it stays theirs until the last of them has left (strays).
function ShipService.sails(player: Player, new: any)
	for id, ship in table.clone(world.ships) do
		if ship ~= new and ship.owner == player and ship.sailed and not ship.damage.sinkingAt and not ship.gone then
			if others(id, player) then
				ship.stray = true
				if aboard[player] and aboard[player].ship == id then
					ashore(player) -- their wheel and post are free; their own machine says so if they still stand there
				end
			else
				world:remove(id, "harbour")
			end
		end
	end
	new.sailed, new.stray = true, nil
end

-- Ships whose captain sails another one by now: home as soon as nobody is aboard.
local function strays()
	for id, ship in table.clone(world.ships) do
		if ship.stray and not ship.helm and not others(id, nil) then
			world:remove(id, "harbour")
		end
	end
end
sweep = strays

local function setSail(player: Player, root: BasePart, id: string): any
]=] },
		{ [=[
	local ship = ShipService.spawn(id, Vector3.new(x, 0, z), yaw, { owner = player })
]=], [=[
	local ship = ShipService.spawn(id, Vector3.new(x, 0, z), yaw, { owner = player })
	ShipService.sails(player, ship)
]=] },
	} },
	{ "ServerScriptService.CompanyService", {
		{ [=[
	})
]=], [=[
	})
	ShipService.sails(player, ship)
]=] },
		{ [=[
		return false, "She is not at sea."
]=], [=[
		return false, "She is not at sea."
	elseif place.harbour and not ShipService.peopled(ship.id) then
		-- the captain drowned or swam ashore, and she lies out there with nobody on her
		if ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
			return false, "She is under fire out there. Nobody can bring her in yet."
		end
		settle(player, c, ship)
		ShipService.remove(ship.id, "moored")
		return true, "Your hands have brought her in."
]=] },
	} },
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end
local function sum(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local wrong, todo, there, steps = {}, 0, 0, {}
local ships, store = find("ReplicatedStorage.Ships"), game:GetService("ServerStorage")
local keep = store:FindFirstChild(KEEP)
if not ships then
	error("[ShipLighter] no ReplicatedStorage.Ships: the ships are not in this file", 0)
end
for _, w in WHOLE do
	local name, long, check, text = w[1], w[2], w[3], w[4]
	local m = ships:FindFirstChild(name)
	local old = keep and keep:FindFirstChild(name)
	if MODE == "undo" then
		if long == 0 then
			if m then
				todo += 1
				table.insert(steps, function()
					m:Destroy()
				end)
			end
		elseif m and old then
			todo += 1
			table.insert(steps, function()
				m.Source = old.Source
			end)
		else
			table.insert(wrong, name .. ": no kept text to go back to")
		end
	elseif m and m.Source == text then
		there += 1
	elseif long == 0 then
		if m then
			table.insert(wrong, name .. ": a module of that name is there already, with another text")
		else
			todo += 1
			table.insert(steps, function()
				local new = Instance.new("ModuleScript")
				new.Name, new.Source, new.Parent = name, text, ships
			end)
		end
	elseif not m then
		table.insert(wrong, name .. ": not there")
	elseif #m.Source ~= long or sum(m.Source) ~= check then
		table.insert(wrong, ("%s: has changed since this was made (%d characters, expected %d)"):format(name, #m.Source, long))
	else
		todo += 1
		table.insert(steps, function()
			local box = store:FindFirstChild(KEEP) or Instance.new("Folder")
			box.Name, box.Parent = KEEP, store
			local copy = box:FindFirstChild(name) or Instance.new("ModuleScript")
			copy.Name, copy.Source, copy.Parent = name, m.Source, box
			m.Source = text
		end)
	end
end
local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, entry[1] .. ": not there")
		continue
	end
	local src, list = m.Source, entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		if #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1 then
			there += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			todo += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if src ~= m.Source then
		table.insert(steps, function()
			m.Source = src
		end)
	end
end
for _, w in wrong do
	warn("[ShipLighter] " .. w)
end
print(("[ShipLighter] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipLighter] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipLighter] done: " .. MODE)
end
