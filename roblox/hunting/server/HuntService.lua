--!strict
-- Purpose: the hunt on the server: trails, animals that listen, the hunting bow (animals only), the seam, the count, the journal.
-- Dependencies: HuntConfig, HuntRules, WorldTime; HuntingService (spawning, corpses, skinning) calls it through lines marked [ElysiumHunt].
-- Public: init(H, S), raise(player, def), request(player, what, a), admin(player, species?, coat?), and for HuntingService only:
--         quarry, dress, born, minds, temper, hurt, fell, seam, most, finish.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local DEF = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items

local M = {}
local H: any, S: any, K: any
local rng = Random.new()
local hunters: { [Player]: any } = {} -- { gear, grounds, bow, draw, trail, walk, ... }

type Root = { player: Player, root: BasePart, char: Model }

local function now(): number return workspace:GetServerTimeNow() end
local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function push(player: Player, what: string, data: any?) S.fire(player, "Hunt", what, data) end
local function between(r: { number }): number return rng:NextNumber(r[1], r[2]) end
local function perk(player: Player, name: string): boolean
	local P = S.PROG
	return P ~= nil and P.jobPerk ~= nil and P.jobPerk(player, name) == true
end
local function levelOf(player: Player): number return S.level(player, "Hunting") end

-- the journal is part of the character's save (SkillService packs skills.hunt)
local function book(player: Player): any
	local k = S.data(player)
	if not k then return nil end
	k.hunt = k.hunt or R.book(nil)
	return k.hunt
end

-- the first few hunts are told what to do
local function hunts(player: Player): number
	local n, b = 0, book(player)
	for _, e in b and b.kinds or {} do n += e.n end
	return n
end
local function green(player: Player): boolean return hunts(player) < C.Stalk.FirstHunts end

local function world(): any
	local w = { hour = 12, weather = ReplicatedStorage:GetAttribute("W_To") or "Clear", fullMoon = false }
	local m = ReplicatedStorage:FindFirstChild("WorldTime")
	local ok, st = pcall(function() return m and (require(m) :: any).state() end)
	if ok and st then w.hour, w.fullMoon = st.clock, st.fullMoon and not st.isDay end
	return w
end

---------------------------------------------------------------------------
-- The ask
---------------------------------------------------------------------------
local function askable(level: number): { string }
	local open = {}
	for _, id in K.CreatureOrder do
		if C.Species[id] and K.Creatures[id].active ~= "fullmoon" and K.Creatures[id].huntLvl <= level then table.insert(open, id) end
	end
	while #open > 3 do table.remove(open, 1) end -- what still teaches you something
	return open
end
local function currentAsk(player: Player, b: any): any
	if not b.ask then b.ask = R.ask(rng, askable(levelOf(player)), nil) end
	return b.ask
end
local function bookView(player: Player): any
	local b = book(player)
	if not b then return nil end
	local ask, h = currentAsk(player, b), hunters[player]
	local out: any = { kinds = {}, chain = b.chain, asks = b.asks, swap = h and math.max(0, C.AskSwap - (os.clock() - (h.swapped or -C.AskSwap))) or 0 }
	out.ask = ask and R.askWords(ask, K.Creatures[ask.species].name) or nil
	local most = 0
	for id, e in b.kinds do
		out.kinds[id] = { n = e.n, best = e.best, coats = e.coats }
		local stage = R.taleStage(e)
		if stage > most then most, out.tale = stage, { id, stage } end
	end
	if perk(player, "Season Book") then
		out.out = {}
		local w = world()
		for id, sp in C.Species do for i, c in sp.coats do if c[5] ~= "any" and R.fits(c[5], w) then table.insert(out.out, { id, i }) end end end
	end
	return out
end

---------------------------------------------------------------------------
-- Animals: size, coat and rank (HuntingService.spawn)
---------------------------------------------------------------------------
-- every animal has a size of its own; a tracked one also a rank and perhaps a coat
function M.quarry(q: any): any
	return q or { size = R.size(rng), rank = 1 }
end
-- a copy of the species with this animal's body: CreatureModels builds from it
function M.dress(id: string, def: any, q: any): any
	local coat = q.coat and C.Species[id] and C.Species[id].coats[q.coat]
	local d = table.clone(def)
	local look = table.clone(def.look or {})
	look.size = (look.size or 1) * R.scale(q.size)
	if coat then look.color, look.belly = coat[3], coat[4] end
	d.look, d.name = look, C.Stalk.Ranks[q.rank].name .. (coat and coat[2] .. " " or "") .. def.name
	return d
end
function M.born(st: any, q: any)
	st.q = q
	if q.by then st.model:SetAttribute("Quarry", q.by.UserId) end
end

---------------------------------------------------------------------------
-- The stalk: it feeds, its head comes up, it listens
---------------------------------------------------------------------------
local function setMood(st: any, mood: string?, t: number, lasts: number?)
	st.mood, st.moodFrom, st.moodTo = mood, t, t + (lasts or 0)
	st.model:SetAttribute("Mood", mood)
end
local function feedOf(st: any, downwind: boolean): number
	return R.feed(rng, st.q.rank, downwind) * (st.winded and C.Trail.WindedFeed or 1)
end
local function owner(st: any): (Player?, any)
	local by = st.q and st.q.by
	local h = by and hunters[by]
	return by, h
end
-- it has had enough: prey runs, the others come for whoever woke them
local function provoke(st: any, r: Root?, t: number, why: string)
	if not st.mood then return end
	setMood(st, nil, t)
	local by = owner(st)
	if by then push(by, "Gone", { why = why, prey = st.def.behaviour == "flee", new = green(by) }) end
	if st.q and st.q.by then st.q.spooked += 1 end
	if st.def.behaviour == "flee" then
		st.fleeFrom, st.fleeUntil = r and r.root.Position or st.root.Position, t + C.Stalk.Bolt
		st.bolted = t
	elseif r then
		st.target, st.angryAt = { player = r.player, root = r.root, char = r.char }, t
	end
end
function M.hurt(st: any) -- struck by anything: no more listening
	if not st.mood then return end
	setMood(st, nil, os.clock())
	if st.def.behaviour == "flee" and st.q and st.q.by then st.bolted = os.clock() end
end

-- how much further away you seem to be: crouched (the stance's own NoticeWild), and in the grass once that thread's module is installed
local function cover(r: Root): number
	local low = r.char:GetAttribute("Stance") == "crouch"
	local still = math.clamp(r.char:GetAttribute("NoticeWild") or 1, 0.3, 1)
	local module = ReplicatedStorage:FindFirstChild("GrassCover")
	if not module then return 1 / still end
	local feet = r.root.Position - Vector3.new(0, 3, 0)
	local ok, v = pcall(function()
		local G = require(module) :: any
		return (1 + G.hide(feet, low and C.Stalk.Crouched or C.Stalk.Stands)) / G.noise(feet)
	end)
	return (ok and v or 1) / still
end
local function raised(player: Player): boolean
	local h = hunters[player]
	return h ~= nil and h.bow ~= nil
end
local function mindStep(st: any, t: number, roots: { Root })
	local near: Root?, dist = nil, C.Stalk.Watch
	for _, r in roots do
		local d = (r.root.Position - st.root.Position).Magnitude
		if d < dist and (raised(r.player) or (st.q and st.q.by == r.player) or d < 20) then near, dist = r, d end
	end
	local S_ = C.Stalk
	if not st.mood then
		-- any grazing prey is stalked once a bow is up near it; a quarry starts out feeding
		if near and not st.bolted and st.def.behaviour == "flee" and dist > 20 and t >= (st.fleeUntil or 0) then setMood(st, "feed", t, R.feed(rng, st.q.rank, false)) end
		return
	end
	if not near then
		if not (st.q and st.q.by) then setMood(st, nil, t) end -- alone again: back to its usual ways
		return
	end
	st.hears = near.player
	local v = flat(near.root.AssemblyLinearVelocity).Magnitude
	local says = R.alarm(st.mood, t - st.moodFrom, dist, v, cover(near))
	if says == "gone" then return provoke(st, near, t, dist < S_.Touch and "close" or "moved") end
	local rank = S_.Ranks[st.q.rank]
	if says == "rise" or (st.mood == "feed" and t >= st.moodTo) then
		setMood(st, "rise", t, rank.tell)
		st.scent = R.downwind(ReplicatedStorage:GetAttribute("W_WindAngle") or 0, st.root.Position.X - near.root.Position.X, st.root.Position.Z - near.root.Position.Z)
		st.hum:MoveTo(st.root.Position)
	elseif st.mood == "rise" and t >= st.moodTo then
		setMood(st, "listen", t, rng:NextNumber(S_.Listen[1], S_.Listen[2]))
	elseif st.mood == "listen" and t >= st.moodTo then
		setMood(st, "feed", t, feedOf(st, st.scent))
		st.hum.WalkSpeed = 4
		local a = rng:NextNumber() * math.pi * 2
		st.hum:MoveTo(st.root.Position + Vector3.new(math.cos(a), 0, math.sin(a)) * 4)
	end
end
-- While the one you stalk looks for you (your quarry, or else the nearest) you can't loose: the string is held, the ring is gone. It starts anew when the head goes down
-- The others round it are not asked: two or three that look up in turn would leave no time for a shot
local function watchStep(roots: { Root }, t: number)
	local at: { [Player]: Vector3 }, best: { [Player]: any }, near: { [Player]: number } = {}, {}, {}
	for _, r in roots do at[r.player] = r.root.Position end
	for _, st in H.creatures() do
		local p = st.mood and st.hears
		if p and at[p] and st.hum.Health > 0 then
			local d = st.q.by == p and 0 or (st.root.Position - at[p]).Magnitude
			if d < (near[p] or math.huge) then best[p], near[p] = st, d end
		end
	end
	local eyes: { [Player]: boolean } = {}
	for p, st in best do eyes[p] = st.mood == "rise" or st.mood == "listen" end
	for _, r in roots do
		local h = hunters[r.player]
		if h and (h.watched ~= nil) ~= (eyes[r.player] == true) then
			h.watched = eyes[r.player] and now() or nil
			if not h.watched and h.draw then
				h.draw = now()
				r.char:SetAttribute("HuntDraw", h.draw)
			end
			push(r.player, "Watch", { on = h.watched ~= nil, draw = h.draw })
		end
	end
end
-- HuntingService asks before its own behaviour: true = this animal is being stalked, leave it be
function M.minds(st: any): boolean
	if st.temper and not st.target then M.ease(st) end
	return st.mood ~= nil
end

---------------------------------------------------------------------------
-- Temper: the boar warns and comes straight, the bear stands up and then hunts you, the wolf circles and springs when you look away
---------------------------------------------------------------------------
local function phase(st: any, name: string, t: number, lasts: number)
	st.temper = { phase = name, from = t, to = t + lasts, blow = st.nextAttack }
	st.model:SetAttribute("Temper", name) -- the client shows it
end
function M.ease(st: any)
	st.temper = nil
	st.model:SetAttribute("Temper", nil)
end
local function face(st: any, at: Vector3, share: number)
	local pos = st.root.Position
	local way = flat(at - pos)
	if way.Magnitude < 0.1 then return end
	way = st.root.CFrame.LookVector:Lerp(way.Unit, share)
	if way.Magnitude > 0.1 then st.root.CFrame = CFrame.lookAt(pos, pos + flat(way)) end
end
-- HuntingService asks once it has a target and before it runs at it: true = leave it be this time
function M.temper(st: any, target: any, dist: number, reach: number, t: number): boolean
	local T = C.Temper[st.id]
	if not T then return false end
	local now_, pos, there = st.temper, st.root.Position, target.root.Position
	local struck = now_ and st.nextAttack ~= now_.blow -- its blow has been given
	if T.Warn then
		if not now_ then
			if dist > T.From then return false end
			phase(st, "warn", t, T.Warn)
			st.hum:MoveTo(pos)
			face(st, there, 0.6)
		elseif now_.phase == "warn" then
			face(st, there, 0.6)
			if t >= now_.to and T.Chase then phase(st, "drop", t, T.Drop)
			elseif t >= now_.to then
				local way = flat(there - pos)
				phase(st, "charge", t, (way.Magnitude + T.Past) / st.def.speed + 0.4)
				st.temper.aim = there + (if way.Magnitude > 0.1 then way.Unit else Vector3.new(0, 0, 1)) * T.Past
			end
		elseif now_.phase == "drop" then
			if t >= now_.to then phase(st, "chase", t, T.Chase) end
		elseif now_.phase == "chase" then
			if struck then now_.to, now_.blow = t + T.Chase, st.nextAttack end -- as long as it reaches you it does not stop to threaten
			if t >= now_.to then M.ease(st) end
			return false
		elseif now_.phase == "charge" then
			if struck or t >= now_.to or flat(now_.aim - pos).Magnitude < 2 then
				phase(st, "turn", t, T.Turn)
				st.hum:MoveTo(pos)
			elseif dist <= reach and flat(there - pos):Dot(flat(now_.aim - pos)) > 0 then return false -- you stand in its way: the blow
			else
				st.hum.WalkSpeed = st.def.speed
				st.hum:MoveTo(now_.aim)
			end
		elseif t >= now_.to then M.ease(st)
		else face(st, there, 0.35) end -- heavy: it comes round slowly
		return true
	end
	if not now_ or struck then
		if not now_ and dist > T.Ring + 5 then return false end
		phase(st, "circle", t, rng:NextNumber(T.Wait[1], T.Wait[2]))
		st.temper.late, st.temper.side = t + T.Wait[2], if rng:NextNumber() < 0.5 then 1 else -1
		now_ = st.temper
	end
	if now_.phase == "spring" then
		if t < now_.to then return false end
		M.ease(st)
		return true
	end
	local out = flat(pos - there)
	out = if out.Magnitude > 0.1 then out.Unit else Vector3.new(0, 0, 1)
	local seen = flat(target.root.CFrame.LookVector):Dot(out)
	if (t >= now_.to and seen < T.Side) or t >= now_.late then
		phase(st, "spring", t, T.Spring)
		return false
	end
	local a = math.rad(T.Arc) * now_.side
	local goal = Vector3.new(out.X * math.cos(a) - out.Z * math.sin(a), 0, out.X * math.sin(a) + out.Z * math.cos(a)) * T.Ring
	st.hum.WalkSpeed = st.def.speed * T.Gait
	st.hum:MoveTo(Vector3.new(there.X, pos.Y, there.Z) + goal)
	return true
end

---------------------------------------------------------------------------
-- The trail
---------------------------------------------------------------------------
local function grounded(from: Vector3, yaw: number, leg: number): Vector3?
	local p = H.dropTo(from.X - math.sin(yaw) * leg, from.Z - math.cos(yaw) * leg)
	return p and math.abs(p.Y - from.Y) < leg * 0.7 and p or nil
end
local function yawOf(v: Vector3): number return math.atan2(-v.X, -v.Z) end

local function endTrail(player: Player, h: any, what: string?)
	h.trail, h.walk = nil, rng:NextNumber(C.Trail.NextWait[1], C.Trail.NextWait[2])
	push(player, "End", what and { why = what } or nil)
end
local function dropChain(player: Player)
	local b = book(player)
	if b then b.chain = R.chain(b.chain, false) end
end

-- the rarest coat got away: it keeps to itself for a few hunts, but the tale goes on
local function missed(player: Player, q: any)
	local b = book(player)
	local e = b and b.kinds[q.id]
	if e and q.coat == #C.Species[q.id].coats then R.tell(e, nil) end
end

-- which animal made this trail: what lives here now, what your level can skin; rather what still teaches you. want: this one or none
local function choose(player: Player, zone: any, want: string?): string?
	local level, weights = levelOf(player), {}
	for id, w in zone and zone.weights or {} do
		local sp, def = C.Species[id], K.Creatures[id]
		if sp and def and def.huntLvl <= level then weights[id] = w * (sp.teach >= level and 1 or 0.3) end
	end
	local w = world()
	local day = w.hour >= 6 and w.hour < 18
	if want then return weights[want] and H.pick({ weights = { [want] = 1 } }, day, w.fullMoon) or nil end
	return H.pick({ weights = weights }, day, w.fullMoon)
end
-- the species whose rarest coat walks here at this hour, if hunters have seen one
local function walking(player: Player, b: any, zone: any): string?
	local w = world()
	for id in b.kinds do
		if R.taleOut(b, id, w) and choose(player, zone, id) then return id end
	end
	return nil
end

-- one set of prints ahead of you, off to a side by so many degrees
local function prints(player: Player, b: any, r: Root, id: string, heading: number, side: number): any
	for try = 0, 7 do
		local yaw = heading + math.rad(side) + (try == 0 and 0 or rng:NextNumber(-0.3, 0.3))
		local p = grounded(r.root.Position - Vector3.new(0, 3, 0), yaw, rng:NextNumber(C.Trail.First[1], C.Trail.First[2]))
		if p then
			return { at = p, yaw = yaw, print = C.Species[id].print, name = b.kinds[id] and K.Creatures[id].name or nil,
				q = { by = player, id = id, size = R.size(rng), rank = R.rank(levelOf(player)), faults = 0, spooked = 0 } }
		end
	end
	return nil
end
local function shown(o: any): any return { at = o.at, yaw = o.yaw, print = o.print, name = o.name, deep = o.deep, strange = o.strange } end
-- you take one of the trails: now it is settled how many signs it has and what coat waits at its end
local function take(player: Player, h: any, o: any)
	local tr, q, b = h.trail, o.q, book(player)
	tr.choice, tr.q, tr.sign, tr.yaw = nil, q, o.at, o.yaw
	if o.strange then q.coat, q.size = #C.Species[q.id].coats, math.max(q.size, C.Tale.Size) end
	q.coat = q.coat or R.coat(rng, q.id, world(), b.dry)
	tr.need = R.signs(b.kinds[q.id] and b.kinds[q.id].n or 0, q.coat, o.deep)
end

-- a fresh trail shows. After the first hunts there are two, and the walk there is a choice: another animal, or an older and deeper print
local function begin(player: Player, h: any, r: Root, forced: string?, coat: number?): boolean
	local b = book(player)
	local id = forced or choose(player, h.zone)
	if not (b and id) then return false end
	local P = C.Trail.Pair
	local v = flat(r.root.AssemblyLinearVelocity)
	local heading = yawOf(v.Magnitude > 1 and v or r.root.CFrame.LookVector)
	local two = not forced and not green(player)
	local side = (rng:NextNumber() < 0.5 and 1 or -1) * (two and rng:NextNumber(P.Apart[1], P.Apart[2]) or rng:NextNumber(0, C.Trail.FirstCone))
	local one = prints(player, b, r, id, heading, side)
	if not one then return false end
	one.q.coat = coat
	h.trail = { i = 0, phase = "seek", sign = one.at }
	if not two then
		take(player, h, one)
		push(player, "Sign", { shown(one) })
		return true
	end
	local strange = walking(player, b, h.zone)
	local asked = b.ask and b.ask.species ~= id and rng:NextNumber() < P.Want and choose(player, h.zone, b.ask.species) or nil
	local other = strange or asked or choose(player, h.zone) :: string
	local second = prints(player, b, r, other, heading, -side)
	h.trail.choice = { one, second }
	if second then
		second.strange = strange ~= nil
		second.deep = other == id and not strange
		if second.deep then second.q.size = math.max(R.size(rng), P.Deep + rng:NextNumber() * (1 - P.Deep) * 0.6) end
	end
	local told = { shown(one), second and shown(second) or nil }
	told[1].tell = hunts(player) < C.Stalk.FirstHunts * 2 -- the first few times it is said that you choose
	push(player, "Sign", told)
	return true
end

local function release(player: Player, h: any, r: Root): boolean
	local tr = h.trail
	local away = flat(tr.sign - r.root.Position)
	local base = tr.yaw or yawOf(away.Magnitude > 1 and away or r.root.CFrame.LookVector)
	for try = 0, 9 do
		local yaw = base + (try % 2 == 0 and 1 or -1) * math.ceil(try / 2) * 0.3
		local p = grounded(tr.sign, yaw, between(tr.winded and C.Trail.WindedQuarry or C.Trail.Quarry))
		local model = p and H.spawn(tr.q.id, p, nil, tr.q)
		local st = model and H.creatures()[model]
		if st then
			tr.phase, tr.st = "stalk", st
			st.winded = tr.winded -- out of breath: it stands and blows
			setMood(st, "feed", os.clock(), feedOf(st, false))
			push(player, "Near", { model = model, at = p, new = green(player), winded = tr.winded })
			return true
		end
	end
	return false
end

-- you stand on a sign: it tells you something, and lines lead off
local function readSign(player: Player, h: any, r: Root)
	local tr = h.trail
	local q = tr.q
	tr.i += 1
	if tr.fresh and tr.fast and os.clock() <= tr.fast then tr.winded, q.heels = true, true end
	local sp, name = C.Species[q.id], K.Creatures[q.id].name
	local told: any = { i = tr.i, need = tr.need, name = C.Stalk.Ranks[q.rank].name .. name, sign = sp.sign, print = sp.print, new = green(player) }
	if tr.i >= 2 or tr.need <= 2 then told.kg, told.large = R.kg(q.id, q.size), q.size >= C.Count.LargeFrom end
	if q.coat and tr.i >= tr.need - 1 then told.coat, told.rare = sp.coats[q.coat][2], q.coat end
	if tr.fresh or tr.i >= tr.need then
		push(player, "Read", told)
		if not release(player, h, r) then endTrail(player, h, "ground") end
		return
	end
	for _ = 1, 8 do
		local lines, truth = {}, false
		for _, l in R.lines(rng, tr.yaw, levelOf(player)) do
			local p = grounded(tr.sign, l[1], l[2])
			if p then table.insert(lines, { to = p, yaw = l[1], ok = l[3] }) truth = truth or l[3] end
		end
		if truth then
			tr.lines, tr.phase = lines, "follow"
			told.at, told.lines = tr.sign, {}
			for _, l in lines do table.insert(told.lines, { l.to, l.ok and 1 or 0 }) end -- 1 = the crisper prints
			return push(player, "Read", told)
		end
		tr.yaw += 0.8 -- water or a cliff ahead: it turned here
	end
	endTrail(player, h, "ground")
end

local function trailStep(player: Player, h: any, r: Root, t: number)
	local tr, pos = h.trail, r.root.Position
	local T = C.Trail
	if tr.phase == "stalk" then
		local st = tr.st
		if not st.model.Parent or st.hum.Health <= 0 then return end -- M.fell closes the trail
		local d = flat(st.root.Position - pos).Magnitude
		if st.bolted and t - st.bolted >= C.Stalk.Bolt and st.hum.Health >= st.hum.MaxHealth and d > 45 then
			-- gone from sight. Once, it leaves a fresh sign; after that it is really gone
			local dir = flat(st.root.Position - pos)
			H.despawn(st)
			local p = tr.q.spooked < 2 and grounded(pos - Vector3.new(0, 3, 0), yawOf(dir), rng:NextNumber(T.FreshLeg[1], T.FreshLeg[2]))
			if p then
				tr.phase, tr.fresh, tr.sign, tr.yaw, tr.st = "seek", true, p, yawOf(dir), nil
				tr.fast = t + T.Heels
				return push(player, "Sign", { { at = p, yaw = tr.yaw, print = C.Species[tr.q.id].print, fresh = true, lasts = T.Heels } })
			end
			dropChain(player)
			missed(player, tr.q)
			return endTrail(player, h, "lost")
		end
		if d < T.LoseAt then tr.far = nil return end
		tr.far = tr.far or t
		if t - tr.far > C.Stalk.Abandon then H.despawn(st) endTrail(player, h, "far") end
		return
	end
	local d = flat(tr.sign - pos).Magnitude
	for _, o in tr.choice or {} do -- two trails show: the one you walk up to is yours
		local e = flat(o.at - pos).Magnitude
		if e < T.Arrive then
			take(player, h, o)
			return readSign(player, h, r)
		end
		d = math.min(d, e)
	end
	if tr.phase == "seek" and not tr.choice and d < T.Arrive then return readSign(player, h, r) end
	if tr.phase == "follow" then
		for i, l in tr.lines do
			local e = flat(l.to - pos).Magnitude
			d = math.min(d, e)
			if e < T.Arrive and not l.cold then
				if l.ok then
					tr.sign, tr.yaw, tr.lines = l.to, l.yaw, nil
					return readSign(player, h, r)
				end
				l.cold = true
				tr.q.faults += 1
				push(player, "Cold", { i = i })
			end
		end
	end
	if d < T.LoseAt then tr.far = nil return end
	tr.far = tr.far or t
	if t - tr.far > T.LoseAfter * (perk(player, "Fresh Print") and 2 or 1) then endTrail(player, h, "far") end
end

---------------------------------------------------------------------------
-- Who is hunting
---------------------------------------------------------------------------
local function gearOf(player: Player): boolean
	local c = S.current(player)
	if not (c and c.inv) then return false end
	for _, list in { c.inv.bar, c.inv.bag } do
		for _, s in list do
			local def = s and DEF[s.id]
			if def and def.bow then return true end
		end
	end
	return H.bestKnife(player) ~= nil
end
local function zoneAt(pos: Vector3): any
	for _, z in H.zones() do
		local d = flat(pos - z.center).Magnitude
		if d <= z.ring[2] + C.Trail.Grounds and d >= z.ring[1] - C.Trail.Grounds / 2 then return z end
	end
	return nil
end

local function lower(player: Player, h: any, why: string?)
	if not h.bow then return end
	h.bow, h.draw = nil, nil
	local char = h.char
	if char and char.Parent then
		char:SetAttribute("HuntBow", nil)
		char:SetAttribute("HuntDraw", nil)
	end
	if why then push(player, "Lowered", { why = why }) end
end
local function canHold(char: Model): boolean
	local hum = char:FindFirstChildOfClass("Humanoid")
	local state = char:GetAttribute("CombatState")
	return hum ~= nil and hum.Health > 0 and not hum.Sit and (state == nil or state == "idle")
		and char:GetAttribute("Skinning") == nil and char:GetAttribute("CraftAction") == nil
end

local function hunterStep(player: Player, r: Root, t: number)
	local h = hunters[player]
	if not h then
		h = { walk = rng:NextNumber(C.Trail.FirstWait[1], C.Trail.FirstWait[2]), nextGear = 0 }
		hunters[player] = h
	end
	if t >= h.nextGear then
		h.nextGear = t + C.Trail.Gear
		h.gear, h.zone = gearOf(player), zoneAt(r.root.Position)
	end
	if h.bow then
		if h.char ~= r.char or not canHold(r.char) then lower(player, h, "busy")
		elseif h.draw and not h.watched and now() - h.draw > C.Bow.MaxHold then h.draw = nil h.char:SetAttribute("HuntDraw", nil) push(player, "Slack") end
	end
	if h.trail then return trailStep(player, h, r, t) end
	if not (h.gear and h.zone) or r.char:GetAttribute("Skinning") then return end
	if flat(r.root.AssemblyLinearVelocity).Magnitude < C.Stalk.Still then return end
	h.walk -= C.Stalk.Tick
	if h.walk <= 0 and not begin(player, h, r) then h.walk = C.Trail.NextWait[1] end
end

local function step()
	local t, roots = os.clock(), H.playerRoots()
	if #roots == 0 then return end
	local bows = false
	for _, r in roots do
		hunterStep(r.player, r, t)
		bows = bows or raised(r.player)
	end
	for _, st in H.creatures() do
		if (st.mood or bows) and st.hum.Health > 0 and st.root.Parent then mindStep(st, t, roots) end
		if st.temper then H.step(st, t) end -- a charge can't wait for HuntingService's slower round
	end
	watchStep(roots, t)
end

---------------------------------------------------------------------------
-- The bow
---------------------------------------------------------------------------
-- used from the hotbar (GameServer.useItem): up, and with the next use down again
function M.raise(player: Player, def: any)
	local h, char = hunters[player], player.Character
	if not (h and char) then return end
	if h.bow then
		local same = h.bow == def.bow
		lower(player, h)
		if same then return end
	end
	if not canHold(char) then return S.notify(player, "You can't raise a bow now.") end
	h.bow, h.char, h.ready = def.bow, char, 0
	char:SetAttribute("HuntBow", def.bow)
end

local actions: { [string]: (Player, any, any) -> any } = {}

local function when(v: any): number? -- a client's time, held to what a real delay can explain
	if type(v) ~= "number" or v ~= v then return nil end
	return math.clamp(v, now() - C.Bow.Late, now() + C.Bow.Early)
end
function actions.draw(_, h: any, a: any): any
	local t = when(a)
	if not (h.bow and t) or h.draw or os.clock() < h.ready then return false end
	h.draw = t
	h.char:SetAttribute("HuntDraw", t)
	return true
end
function actions.slack(_, h: any): any
	h.draw = nil
	if h.bow then h.char:SetAttribute("HuntDraw", nil) end
	return true
end

local sight = RaycastParams.new()
sight.FilterType = Enum.RaycastFilterType.Exclude
local function clear(from: Vector3, to: Vector3, char: Model): boolean
	sight.FilterDescendantsInstances = { char, workspace:FindFirstChild("Creatures") :: any }
	local hit = workspace:Raycast(from, to - from, sight)
	return hit == nil or (hit.Position - to).Magnitude < 2
end
-- the animal the arrow is meant for. Only HuntingService's own animals are ever looked at: no player, no person, no mount
local function aimedAt(h: any, from: Vector3, dir: Vector3): (any, number)
	local best, bestDot, bestDist = nil, -1, 0
	for _, st in H.creatures() do
		if st.hum.Health > 0 and st.root.Parent then
			local to = st.root.Position - from
			local d = to.Magnitude
			if d > 1 and d <= C.Bow.Range then
				local dot = dir:Dot(to / d)
				local need = math.min(C.Bow.AimDot, math.cos(math.atan(st.root.Size.Z / d)))
				if dot > need and dot > bestDot and clear(from, st.root.Position, h.char) then best, bestDot, bestDist = st, dot, d end
			end
		end
	end
	return best, bestDist
end

function actions.loose(player: Player, h: any, a: any): any
	if not (h.bow and h.draw and type(a) == "table") then return nil end
	local t, dir = when(a[1]), a[2]
	local head = h.char:FindFirstChild("Head") :: BasePart?
	if not (t and head) or typeof(dir) ~= "Vector3" or not (dir.Magnitude > 0.5 and dir.Magnitude < 2) then return nil end
	local held = t - h.draw
	h.draw = nil
	h.char:SetAttribute("HuntDraw", nil)
	if h.watched and t >= h.watched then return { word = "watched" } end -- it is looking at you: the string is eased, nothing flies
	if held < C.Bow.Period * 0.5 then return { word = "slack" } end
	h.ready = os.clock() + C.Bow.Cooldown
	dir = dir.Unit
	local from = head.Position
	local st, dist = aimedAt(h, from, dir)
	local bow = C.Bows[h.bow]
	local word = st and R.judge(R.ringOff(held, C.Bow.Period), R.window(dist, bow, st.q.rank), C.Bow.CleanShare) or "miss"
	local to = st and st.root.Position or from + dir * C.Bow.Range
	if st and word == "miss" then to += Vector3.new(rng:NextNumber(-3, 3), rng:NextNumber(1, 3), rng:NextNumber(-3, 3)) end
	local root: Root = { player = player, root = h.char.PrimaryPart, char = h.char }
	for _, r in H.playerRoots() do
		if r.player ~= player and (r.root.Position - from).Magnitude < C.View.ArrowRange then push(r.player, "Arrow", { from, to }) end
	end
	local clock = os.clock()
	if st and word ~= "miss" then
		local prey, unaware = st.def.behaviour == "flee", st.mood ~= nil
		st.shots = st.shots or {}
		st.shots[player] = st.shots[player] or { word = word, dist = dist, unaware = unaware }
		local amount = R.damage(word, unaware, prey, st.hum.Health, st.hum.MaxHealth, bow)
		H.combat("damage", h.char, st.model, amount, { Tag = { DEX = 100 }, Poise = 0 })
		if st.hum.Health > 0 and not prey then
			setMood(st, nil, clock)
			st.target, st.angryAt = { player = player, root = root.root, char = h.char }, clock
		end
	else -- an arrow gone wide: whatever stands near its way has heard it
		for _, c in H.creatures() do
			if c.mood and c.root.Parent then
				local along = math.clamp((c.root.Position - from):Dot(dir), 0, C.Bow.Range)
				if (from + dir * along - c.root.Position).Magnitude < C.Bow.PassBy then provoke(c, root, clock, "arrow") end
			end
		end
	end
	return { word = word, to = to, dist = dist, hit = st ~= nil and word ~= "miss" }
end

---------------------------------------------------------------------------
-- The kill, the seam, the count (called by HuntingService)
---------------------------------------------------------------------------
function M.fell(st: any, corpse: any)
	local q = st.q or M.quarry(nil)
	corpse.hunt, corpse.shots = q, st.shots or {}
	st.model:SetAttribute("Mood", nil)
	local by, h = owner(st)
	if by and h and h.trail and h.trail.st == st then
		endTrail(by, h, corpse.owners[by] and "taken" or "other")
	end
end

-- the knife follows a drawn line: five points, a ring on each. Returns how long the work takes
function M.seam(player: Player, s: any, corpse: any): number
	local N = C.Seam
	local knife = H.bestKnife(player)
	local beat = N.Beat[1] + N.Beat[2] * s.dur -- a better knife still works faster
	s.seam = { points = R.points(corpse.id), t0 = now() + N.Lead, beat = beat, window = N.Window + N.PerTier * (knife and knife.tier or 1), clean = 0, hit = 0, last = 0 }
	s.dur = N.Lead + beat * N.Points + 0.35
	s.corpse = corpse
	return s.dur
end
function M.seamView(s: any): any return { t0 = s.seam.t0, beat = s.seam.beat, window = s.seam.window, n = C.Seam.Points, points = s.seam.points } end
function actions.cut(player: Player, _, a: any): any
	local s, t = H.session(player), when(a)
	if not (s and s.seam and t) then return nil end
	local m = s.seam
	local i = R.nearest(m.points, (t - m.t0) / m.beat)
	if i <= m.last then return nil end -- one cut a point
	m.last = i
	local word = R.judge(math.abs(t - m.t0 - m.points[i] * m.beat), m.window, C.Seam.CleanShare)
	if word == "miss" and perk(player, "Clean Knife") then word = "hit" end
	if word ~= "miss" then m[word] += 1 end
	return { i = i, word = word }
end

-- the most this skin can give, so a full pack is told before the work and not after it
function M.most(corpse: any, loot: { [string]: number }): { [string]: number }
	local out = table.clone(loot)
	local sp = C.Species[corpse.id]
	if sp then
		out[sp.prime] = (out[sp.prime] or 0) + C.Seam.MostPrime
		local coat = corpse.hunt and corpse.hunt.coat and sp.coats[corpse.hunt.coat]
		if coat and coat.extra then out[coat.extra] = (out[coat.extra] or 0) + 1 end
	end
	return out
end

-- the work is done: what it was worth. Adds to s.loot before HuntingService hands it over
function M.finish(player: Player, corpse: any, s: any)
	local sp, b, m = C.Species[corpse.id], book(player), s.seam
	if not (sp and b and m) then return end
	local q = corpse.hunt or M.quarry(nil)
	local mine = q.by == player
	local hunt = {
		id = corpse.id, size = q.size, coat = mine and q.coat or nil, rank = q.rank, tracked = mine, faults = mine and q.faults or 0, spooked = mine and q.spooked or 0,
		shot = corpse.shots and corpse.shots[player] or nil, seam = { clean = m.clean, hit = m.hit }, chain = 0, heels = mine and q.heels or nil,
	}
	if mine then
		b.chain = R.chain(b.chain, R.clean(hunt))
		hunt.chain = b.chain
	end
	local lines, total, grade, flawless = R.count(hunt)
	if perk(player, "Perfect Hide") and rng:NextNumber() < 0.1 then grade = "masterwork" end
	local ask = currentAsk(player, b)
	local asked = ask ~= nil and R.meets(ask, hunt)
	local prime = corpse.scorched and 0 or C.Count.Prime[grade] + (asked and 1 or 0)
	if prime > 0 then s.loot[sp.prime] = (s.loot[sp.prime] or 0) + prime end
	local coat = hunt.coat and sp.coats[hunt.coat]
	if coat and coat.extra then s.loot[coat.extra] = (s.loot[coat.extra] or 0) + 1 end
	local before = R.taleStage(b.kinds[corpse.id])
	local record, fresh = R.write(b, hunt)
	local stage = R.taleStage(b.kinds[corpse.id])
	local xp = R.xp(hunt, levelOf(player), grade, asked)
	if xp > 0 then S.addXP(player, "Hunting", xp, "hunt") end
	if asked then
		b.asks += 1
		b.ask = R.ask(rng, askable(levelOf(player)), ask)
	end
	push(player, "Count", {
		lines = lines, total = total, grade = grade, flawless = flawless, xp = xp, name = C.Stalk.Ranks[q.rank].name .. K.Creatures[corpse.id].name,
		kg = R.kg(corpse.id, q.size), record = record, coat = coat and coat[2] or nil, fresh = fresh, chain = hunt.chain, prime = prime,
		tale = stage > before and { corpse.id, stage } or nil,
		asked = asked and R.askWords(ask, K.Creatures[ask.species].name) or nil,
	})
	push(player, "Book", bookView(player))
end

---------------------------------------------------------------------------
-- Requests, admin, start
---------------------------------------------------------------------------
function actions.book(player: Player): any return bookView(player) end
function actions.swap(player: Player, h: any): any
	local b = book(player)
	if b and os.clock() - (h.swapped or -math.huge) >= C.AskSwap then
		h.swapped = os.clock()
		b.ask = R.ask(rng, askable(levelOf(player)), b.ask)
	end
	return bookView(player)
end
-- through SkillServer's remote, which already limits how often a player may ask
function M.request(player: Player, what: any, a: any): any
	local act, h = type(what) == "string" and actions[what], hunters[player]
	if not (act and h) then return nil end
	return act(player, h, a)
end

-- F2: a trail right in front of you, of any species, with any coat, whatever the hour and your level
function M.admin(player: Player, species: string?, coat: number?): boolean
	local h = hunters[player]
	local char = player.Character
	if not (h and char and char.PrimaryPart) then return false end
	if species and not C.Species[species] then return false end
	if h.trail then
		if h.trail.st then H.despawn(h.trail.st) end
		endTrail(player, h)
	end
	return begin(player, h, { player = player, root = char.PrimaryPart, char = char }, species or "Hare", coat)
end
function M.openBook(player: Player) push(player, "Book", bookView(player)) push(player, "Open") end

function M.init(hunting: any, service: any)
	H, S = hunting, service
	K = S.K
	Players.PlayerRemoving:Connect(function(player)
		local h = hunters[player]
		hunters[player] = nil
		if h and h.trail and h.trail.st then H.despawn(h.trail.st) end
	end)
	task.spawn(function()
		while true do
			task.wait(C.Stalk.Tick)
			local ok, err = pcall(step)
			if not ok then warn("HuntService: step failed: " .. tostring(err)) task.wait(1) end
		end
	end)
end

return M
