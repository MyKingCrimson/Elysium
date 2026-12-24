--!strict
-- Purpose: the things that move because somebody works on them, on this client: a trunk rolled to the river and the next one that slides in, a
--   log that loses its bark, a raft poled down the river and back, the mark struck into a log's end, saw dust, steam. All of it follows from
--   the clock of the one who does it (LifePath), so every player sees the same.
-- Dependencies: LifeActs, LifeHands, LifeFx, LifeProps, LifeData (towns.<town>.work = who does what), LifeMaps (towns.<town>.work = where), LoreUiConfig beside it.
--   The map tags its movable models LifeWork, attribute LifeId; without them only the people move.
--   stay = { act, by, at }: things of that act which stand at the spot `at` all day and move only while somebody is at them (LifeActs stays).
-- Public API: town(id): a town whose life has begun; ride(id, w) -> w: where somebody is who works on the raft; step(dt, eye, now, whereIs).

local CollectionService = game:GetService("CollectionService")

local Acts = require(script.Parent:WaitForChild("LifeActs")) :: any
local Data = require(script.Parent:WaitForChild("LifeData")) :: any
local Hands = require(script.Parent:WaitForChild("LifeHands")) :: any
local Maps = require(script.Parent:WaitForChild("LifeMaps")) :: any
local Fx = require(script.Parent:WaitForChild("LifeFx")) :: any
local CFG = (require(script.Parent:WaitForChild("LoreUiConfig")) :: any).Life
local WORK = CFG.Work

local M = {}

type Way = { points: { Vector3 }, at: { number }, length: number }
type Piece = { model: Model, home: CFrame, parts: { BasePart }, shown: boolean, twin: Piece? }
type Site = { work: any, roll: Way?, feed: Vector3?, raft: Way?, middle: Vector3, trunk: { [number]: number }, marks: { [string]: BasePart }, bare: { BasePart }, strips: { BasePart }, dust: number, steam: number, stay: { BasePart }, stand: CFrame? }
local sites: { Site } = {}
local pieces: { [string]: Piece } = {}

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function way(points: { { number } }?): Way?
	if not points or #points < 2 then
		return nil
	end
	local out: Way = { points = {}, at = { 0 }, length = 0 }
	for i, p in ipairs(points) do
		table.insert(out.points, Vector3.new(p[1], p[2], p[3]))
		if i > 1 then
			out.length += (out.points[i] - out.points[i - 1]).Magnitude
			out.at[i] = out.length
		end
	end
	return out
end

local function along(w: Way, d: number): Vector3
	d = math.clamp(d, 0, w.length)
	for i = 2, #w.points do
		if d <= w.at[i] then
			return w.points[i - 1]:Lerp(w.points[i], (d - w.at[i - 1]) / math.max(w.at[i] - w.at[i - 1], 1e-3))
		end
	end
	return w.points[#w.points]
end

local function frameOf(w: any): CFrame
	local p = Vector3.new(w.x, w.y, w.z)
	return CFrame.lookAt(p, p + Vector3.new(w.dx, 0, w.dz))
end

---------------------------------------------------------------------------------------------------------------------
-- The map's models
---------------------------------------------------------------------------------------------------------------------
local function pieceOf(model: Model): Piece
	local parts = {}
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			table.insert(parts, p)
		end
	end
	return { model = model, home = model:GetPivot(), parts = parts, shown = true, twin = nil }
end

local function add(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	if inst:IsA("Model") and type(id) == "string" and not inst:GetAttribute("Twin") then
		pieces[id] = pieceOf(inst)
	end
end

local function drop(inst: Instance)
	local id = inst:GetAttribute("LifeId")
	local p = type(id) == "string" and pieces[id]
	if p and p.model == inst then
		if p.twin then
			p.twin.model:Destroy()
		end
		pieces[id :: string] = nil
	end
end

local function show(p: Piece, on: boolean, clear: number?)
	if on ~= p.shown or clear then
		p.shown = on
		for _, part in ipairs(p.parts) do
			part.LocalTransparencyModifier = if on then clear or 0 else 1
		end
	end
end

-- Two trunks take turns: while one rolls into the river the next one is on its way.
local function twinOf(p: Piece): Piece
	local twin = p.twin
	if not twin then
		local copy = p.model:Clone()
		copy:SetAttribute("Twin", true)
		copy.Parent = p.model.Parent
		twin = pieceOf(copy)
		twin.home = p.home
		p.twin = twin
	end
	return twin
end

-- A small thing of our own, not in anybody's hand: it moves by CFrame (loose props of LifeFx).
local function lay(part: BasePart, on: boolean, cf: CFrame?, clear: number?)
	part.Transparency = if on then clear or 0 else 1
	if on and cf then
		part.CFrame = cf
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The trunk: three heaves with the hook pole, then its own weight takes it down the skids into the water.
---------------------------------------------------------------------------------------------------------------------
local function trunkAt(site: Site, p: Piece, act: any, tau: number): (CFrame?, number)
	local road, feed, c = site.roll :: Way, site.feed :: Vector3, WORK.Trunk
	if tau < -c.Arrives then
		return nil, 0
	end
	if tau < 0 then
		return p.home.Rotation + feed:Lerp(road.points[1], ease((tau + c.Arrives) / (c.Arrives - 0.6))), 0
	end
	local free = tau - c.Free
	local s = math.rad(Hands.at(act, math.min(tau, act.every)).turned) * c.Radius
	s += if free > 0 then 0.5 * c.Pull * free * free else 0
	local ahead = (road.points[2] - road.points[1]) * Vector3.new(1, 0, 1)
	local axis = Vector3.yAxis:Cross(ahead.Unit)
	local rotation = CFrame.fromAxisAngle(axis, math.min(s, road.length) / c.Radius) * p.home.Rotation
	if s < road.length then
		return rotation + along(road, s), 0
	end
	-- in the water: it dips, comes up and goes with the river
	local wet = tau - c.Free - math.sqrt(2 * (road.length - (s - 0.5 * c.Pull * free * free)) / c.Pull)
	if wet > c.Drifts then
		return nil, 0
	end
	local river = site.raft and (site.raft.points[2] - site.raft.points[1]).Unit or ahead.Unit
	local dip = -0.5 * ease(wet / 0.4) - 0.5 * math.exp(-wet * 1.5) * math.sin(wet * 5)
	return rotation + road.points[#road.points] + Vector3.new(0, dip, 0) + (ahead.Unit * 3 + river * WORK.Raft.Speed * wet) * ease(wet / 2), math.clamp(wet - c.Drifts + 2, 0, 2) / 2
end

local function trunk(site: Site, w: any)
	local p = pieces[site.work.trunk.model]
	if not (p and site.roll and site.feed) then
		return
	end
	local act = Acts[site.work.trunk.act]
	local n, t = 0, 0
	if w and not w.moving and w.act == site.work.trunk.act then
		t, n = Hands.clock(act, w.since or 0, w.left)
	end
	for i, body in ipairs({ p, twinOf(p) }) do
		local tau: number
		if n % 2 == i - 1 then
			tau = t
		elseif t - act.every > -WORK.Trunk.Arrives then
			tau = t - act.every
		else
			tau = if n > 0 then t + act.every else -math.huge
		end
		local cf, clear = trunkAt(site, p, act, tau)
		if cf then
			body.model:PivotTo(cf)
			show(body, true, clear)
			local last = site.trunk[i] or tau
			local low = cf.Position.Y < (site.roll :: Way).points[#site.roll.points].Y + 0.05
			if low and last < 0 then
				Fx.burst("splash", CFrame.new(cf.Position) * CFrame.new(0, 0.8, 0))
			end
			site.trunk[i] = if low then 1 else -1
		else
			show(body, false)
			site.trunk[i] = -1
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The log that is peeled: bare wood grows by what every push lifts; after six strips the barker turns the log towards himself.
---------------------------------------------------------------------------------------------------------------------
local function peel(site: Site, w: any)
	local c = WORK.Peel
	local at = w and not w.moving and w.act == site.work.peel.act
	if not at then
		for _, list in ipairs({ site.bare, site.strips }) do
			for _, part in ipairs(list) do
				part.Transparency = 1
			end
		end
		return
	end
	local act = Acts[w.act]
	local t, n, busy = Hands.clock(act, w.since or 0, w.left)
	local turned = Hands.at(act, t).turned
	local middle = frameOf(w) * CFrame.new(c.Log[1], c.Log[2], c.Log[3])
	local p = pieces[site.work.peel.model]
	if p then
		local axis = frameOf(w).RightVector
		p.model:PivotTo(CFrame.fromAxisAngle(axis, math.rad(turned + n * c.Turn)) * p.home.Rotation + p.home.Position)
	end
	if #site.bare == 0 then
		for _ = 1, 12 do
			table.insert(site.bare, Fx.plain("PeeledWood", Vector3.new(1, 0.05, c.Radius * 0.36), WORK.PaleWood))
		end
		for _ = 1, 2 do
			local strip = Fx.loose("bark_strip")
			if strip then
				table.insert(site.strips, strip)
			end
		end
	end
	for g = 0, 1 do -- this round's strips, and those of the round before, on their way under the log
		for k = 0, 5 do
			local second = k > 2
			local u = (t - (if second then c.Bench else 0) - k % 3 * c.Push) / c.Push
			local long = if g == 1 then c.Reach elseif busy then c.Reach * ease(u / 0.55) else 0
			local angle = c.Angles[k % 3 + 1] + turned + g * c.Turn
			local on = long > 0.02 and angle < 178 and (g == 0 or n > 0)
			local x = c.Edge + (if second then c.Step else 0) + 0.05 - long
			local part = site.bare[g * 6 + k + 1]
			if on then
				part.Size = Vector3.new(long, part.Size.Y, part.Size.Z)
			end
			lay(part, on, middle * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(x + long / 2, c.Radius, 0))
			local strip = g == 0 and u > 0 and u < 1.95 and site.strips[k % 2 + 1]
			if strip and on then
				local fall = math.max(0, u - 0.6) * c.Push
				local size = long / c.Reach
				local down = middle * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(x, c.Radius + 0.02, 0)
				local floor = middle.Position.Y - c.Log[2] + 0.3
				local y = math.max(down.Position.Y - 11 * fall * fall, math.min(floor, down.Position.Y))
				down = down.Rotation * CFrame.Angles(0, 0, -math.min(fall * 1.5, 1.2)) + Vector3.new(down.Position.X, y, down.Position.Z) - middle.LookVector * math.min(fall * 1.6, 1.2)
				strip.Size = Fx.sizeOf("bark_strip") * size
				lay(strip, true, down * Fx.seat("bark_strip", size), math.clamp((u - 1.7) * 4, 0, 1))
			end
		end
	end
	for i, strip in ipairs(site.strips) do -- done with it, and the next push has not begun
		local live = false
		for k = i - 1, 5, 2 do
			local u = (t - (if k > 2 then c.Bench else 0) - k % 3 * c.Push) / c.Push
			live = live or busy and u > 0 and u < 1.95
		end
		if not live then
			strip.Transparency = 1
		end
	end
end

---------------------------------------------------------------------------------------------------------------------
-- The raft: down the river and back along the same way, as often as the time allows; its raftsman walks to the other end in between.
---------------------------------------------------------------------------------------------------------------------
local function raftFrame(road: Way, d: number): CFrame -- on its way, looking down the river
	local c = WORK.Raft
	local from, to = along(road, math.max(d - c.Bend, 0)), along(road, math.min(d + c.Bend, road.length))
	local p = along(road, d)
	return CFrame.lookAt(p, p + (to - from) * Vector3.new(1, 0, 1))
end

type Trip = { d: number, side: number, walk: number?, poles: number?, left: number, aboard: number, ashore: boolean? }
-- since and left = seconds since he came to the landing and until he goes; reach = studs from there to his place on the raft.
local function trip(road: Way, since: number, left: number, reach: number): Trip
	local c = WORK.Raft
	local board, leg, rest = reach / c.Walk, road.length / c.Speed, c.Rest
	local round = 2 * (leg + rest)
	local rounds = math.floor((since + left - 2 * board) / round)
	local t = since - board
	if t < 0 or rounds < 1 then
		return { d = 0, side = 1, left = 0, aboard = if rounds < 1 then 0 else since / board }
	end
	if t >= rounds * round then
		return { d = 0, side = 1, left = 0, aboard = math.clamp(1 - (t - rounds * round) / board, 0, 1), ashore = true }
	end
	t %= round
	if t < leg then
		return { d = t * c.Speed, side = 1, poles = t, left = leg - t, aboard = 1 }
	elseif t < leg + rest then
		return { d = road.length, side = 1, walk = (t - leg) / rest, left = 0, aboard = 1 }
	elseif t < 2 * leg + rest then
		local b = t - leg - rest
		return { d = road.length - b * c.Speed, side = -1, poles = b, left = leg - b, aboard = 1 }
	end
	return { d = 0, side = -1, walk = (t - 2 * leg - rest) / rest, left = 0, aboard = 1 }
end

local function place(road: Way, d: number, side: number): Vector3
	local c = WORK.Raft
	return (raftFrame(road, d) * CFrame.new(c.Stand[1] * side, c.Stand[2], c.Stand[3] * side)).Position
end

local function tripOf(site: Site, w: any): Trip
	local road = site.raft :: Way
	local reach = (place(road, 0, 1) - Vector3.new(w.x, w.y, w.z)).Magnitude
	return trip(road, w.since or 0, w.left or 0, reach)
end

function M.ride(id: string, w: any): any
	for _, site in ipairs(sites) do
		local def = site.work.raft
		if def and def.by == id and not w.moving and w.act == def.act then
			if not (site.raft and pieces[def.model]) then
				w.act = "fold" -- no raft: he waits for it
				return w
			end
			local road, one = site.raft :: Way, tripOf(site, w)
			local base = raftFrame(road, one.d)
			local at, dir = place(road, one.d, one.side), base.LookVector * one.side
			local act, moving = if one.poles then w.act else "fold", false
			if one.aboard < 1 then
				local shore = Vector3.new(w.x, w.y, w.z)
				moving = one.aboard > 0
				dir = if moving then ((at - shore) * Vector3.new(1, 0, 1)).Unit * (if one.ashore then -1 else 1) else Vector3.new(w.dx, 0, w.dz)
				at = shore:Lerp(at, one.aboard)
			elseif one.walk then
				local other = place(road, one.d, -one.side)
				local across = (other - at) * Vector3.new(1, 0, 1)
				local u = math.clamp(one.walk * WORK.Raft.Rest * WORK.Raft.Walk / across.Magnitude, 0, 1)
				moving = u < 1
				dir = if moving then across.Unit else base.LookVector * -one.side
				at = at:Lerp(other, u)
			end
			w.x, w.y, w.z, w.dx, w.dz = at.X, at.Y, at.Z, dir.X, dir.Z
			w.moving, w.speed, w.act = moving, if moving then WORK.Raft.Walk else 0, if moving then "walk" else act
			w.since, w.left = one.poles or 0, one.left
			return w
		end
	end
	return w
end

local function raft(site: Site, w: any, now: number)
	local p = pieces[site.work.raft.model]
	local road = site.raft
	if not (p and road and w) then
		return
	end
	local d = if not w.moving and w.act == site.work.raft.act then tripOf(site, w).d else 0
	local start = raftFrame(road, 0)
	local rock = CFrame.Angles(0.004 * math.sin(now * 0.9), 0, 0.006 * math.sin(now * 1.3))
	p.model:PivotTo(raftFrame(road, d) * rock * start:ToObjectSpace(p.home).Rotation + Vector3.new(0, p.home.Y - road.points[1].Y, 0))
end

---------------------------------------------------------------------------------------------------------------------
-- Small signs of work
---------------------------------------------------------------------------------------------------------------------
local function mark(site: Site, w: any)
	local c = WORK.Mark
	if w and not w.moving and w.act == site.work.mark.act and (w.since or 0) >= c.Hit and not site.marks[w.spot] then
		local at = frameOf(w) * CFrame.new(c.At[1], c.At[2], c.At[3] + 0.02) * CFrame.Angles(0, math.pi, 0)
		local part = Fx.loose("log_mark")
		if part then
			part.CFrame = at * Fx.seat("log_mark", 1)
			site.marks[w.spot] = part
			if w.since < c.Hit + 0.5 then
				Fx.burst("dust", at)
			end
		end
	end
end

local function saw(site: Site, w: any, now: number)
	local act = w and not w.moving and w.act == site.work.saw.act and Acts[w.act]
	if act then
		local t = now % act.every
		local stroke = math.floor(t / WORK.Saw.Stroke)
		if stroke ~= site.dust and t < WORK.Saw.Stops then
			Fx.burst("dust", frameOf(w) * CFrame.new(0, WORK.Saw.At[1], -WORK.Saw.At[2] + (if stroke % 2 == 0 then 1.3 else -1.3)))
		end
		site.dust = stroke
	end
end

-- The pot hangs over its fire all day, whether somebody stirs it or not.
local function hangPot(at: any)
	local pot = Fx.loose("cook_pot")
	if pot then
		local p = WORK.Pot
		pot.CFrame = CFrame.new(at.x, at.y, at.z) * CFrame.Angles(0, math.rad(at.yaw or 0), 0) * CFrame.new(p[1], p[2], p[3]) * Fx.seat("cook_pot", 1)
	end
end

local function steam(site: Site, w: any, now: number)
	if w and not w.moving and w.act == site.work.steam.act and now >= site.steam then
		site.steam = now + WORK.SteamSeconds
		local p = WORK.Pot
		Fx.burst("steam", frameOf(w) * CFrame.new(p[1], p[2] + 0.3, p[3]) * CFrame.Angles(math.pi / 2, 0, 0))
	end
end

-- What belongs to somebody's work and still never leaves its place: the hourglass in its post.
local function stay(site: Site, w: any)
	local def, stand = site.work.stay, site.stand
	if not stand then
		return
	end
	local act = Acts[def.act]
	local first = #act.keys[1].tools - act.stays
	if #site.stay == 0 then
		for i = 1, act.stays do
			local part = Fx.loose(act.stood[i])
			if part then
				part:SetAttribute("Slot", first + i)
				table.insert(site.stay, part)
			end
		end
	end
	local t = if w and not w.moving and w.act == def.act then (Hands.clock(act, w.since or 0, w.left)) else 0
	local tools = Hands.at(act, t).tools
	for _, part in ipairs(site.stay) do
		part.CFrame = stand * tools[part:GetAttribute("Slot")] * Fx.seat(part.Name, 1)
	end
end

function M.town(id: string)
	local work, map = Data.towns[id].work, Maps[id].work
	if not work then
		return
	end
	if #sites == 0 then
		for _, inst in ipairs(CollectionService:GetTagged("LifeWork")) do
			add(inst)
		end
		CollectionService:GetInstanceAddedSignal("LifeWork"):Connect(add)
		CollectionService:GetInstanceRemovedSignal("LifeWork"):Connect(drop)
	end
	local one, stand = Maps[id].spots[1], nil :: CFrame?
	for _, spot in ipairs(Maps[id].spots) do
		if work.steam and spot.id == work.steam.at then
			hangPot(spot)
		elseif work.stay and spot.id == work.stay.at then
			stand = CFrame.new(spot.x, spot.y, spot.z) * CFrame.Angles(0, math.rad(spot.yaw or 0), 0)
		end
	end
	local feed = map and map.feed
	table.insert(sites, { work = work, roll = map and way(map.roll), feed = feed and Vector3.new(feed[1], feed[2], feed[3]), raft = map and way(map.raft),
		middle = Vector3.new(one.x, one.y, one.z), trunk = {}, marks = {}, bare = {}, strips = {}, dust = -1, steam = 0, stay = {}, stand = stand })
end

local KINDS: { [string]: (Site, any, number) -> () } = { trunk = trunk, peel = peel, raft = raft, mark = mark, saw = saw, steam = steam, stay = stay }
local coarse = 0
function M.step(dt: number, eye: Vector3, now: number, whereIs: (string) -> any)
	coarse += dt
	local often = coarse >= CFG.FarSeconds
	if often then
		coarse = 0
	end
	for _, site in ipairs(sites) do
		local d = (site.middle - eye).Magnitude
		if d > WORK.Range or d > CFG.Range * 1.5 and not often then
			continue
		end
		local work = site.work
		for kind, does in pairs(KINDS) do
			if work[kind] then
				does(site, whereIs(work[kind].by), now)
			end
		end
	end
end

return M
