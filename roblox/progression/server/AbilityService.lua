--!strict
-- Purpose: using abilities in a fight: charge, sign, hit, answer. The server decides everything; AbilityClient sends keys and draws. What each ability does: AbilityDeeds.
-- Dependencies: ProgressionService (what a player has equipped), SkillService (XP, heals, shields), SpellService (mana), AbilityDeck, ProgressionConfig, CardEffects, AbilityDeeds, CardDeeds; CombatServer lends its hands through bind.
-- Public API: bind(fx), over(cards) -> the hooks CombatServer calls, start(), hold(f, slot, aim), release(f, aim), drop(f, why), setBack(f), casting(f), step(), use(f, id, aim, full); helpers for AbilityDeeds: see "What a deed may do".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local C = require(Progression:WaitForChild("ProgressionConfig")) :: any
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local S = require(ServerScriptService:WaitForChild("SkillService")) :: any
local SPELL = require(ServerScriptService:WaitForChild("SpellService")) :: any
local LIMBS = require(ServerScriptService:WaitForChild("LimbService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Cast = any
type Dict = { [any]: any }

local N = C.Abilities.Cast -- every number of casting lies in ProgressionConfig

local A = {}
local FX: any = nil
local DEEDS: any = nil
local CDEEDS: any = nil -- the cards you use yourself (CardDeeds)
local remote: RemoteEvent? = nil

local casts: { [Fighter]: Cast } = {}
local mods: { [Fighter]: { [string]: Dict } } = {} -- what lies on a fighter for a while
local fought: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- per player (or fighter): ability -> when it is ready
local soon: { Dict } = {} -- things to do later: { at, fn }
local zones: { Dict } = {}
local arts: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any -- what the cards of magic count: signs, the last spells
local taken: { [Fighter]: { Dict } } = setmetatable({}, { __mode = "k" }) :: any -- damage of the last seconds, for abilities that count it

local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function alive(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function key(f: Fighter): any return f.player or f end
A.flat, A.alive = flat, alive
local P = N.Cards
local function art(f: Fighter): Dict
	local s = arts[f]
	if not s then
		s = { signs = 0, row = {}, full = 0 }
		arts[f] = s
	end
	return s
end
function A.card(f: Fighter, id: string): boolean return CARDS.has(f, id) end
local card = A.card
local function setSigns(f: Fighter, n: number)
	art(f).signs = n
	f.char:SetAttribute("Signs", n > 0 and n or nil)
end
local function raining(): boolean
	local now = ReplicatedStorage:GetAttribute("W_To")
	return now == "Rain" or now == "Storm"
end

---------------------------------------------------------------------------
-- Telling the clients
---------------------------------------------------------------------------
local function show(at: Vector3, kind: string, data: Dict)
	if not remote then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude <= N.ShowRange then remote:FireClient(p, kind, data) end
	end
end
local function tell(f: Fighter, kind: string, data: Dict?)
	if remote and f.player then remote:FireClient(f.player, kind, data) end
end
A.show, A.tell = show, tell
function A.quiet(_f: Fighter): boolean return false end -- charges without sound and light (StanceService puts the real one here)
local function charging(f: Fighter, id: string, held: number)
	local data = { char = f.char, id = id, held = held }
	if A.quiet(f) then tell(f, "Charge", data) else show(f.root.Position, "Charge", data) end
end

---------------------------------------------------------------------------
-- What lies on a fighter for a while (mods). Fields: see `over`
---------------------------------------------------------------------------
function A.gentle(_f: Fighter, _g: Fighter): boolean return false end -- friends of one group, whose blows count for less (GroupCards puts the real ones here)
function A.mates(_f: Fighter, _g: Fighter): boolean return false end
function A.mod(f: Fighter, name: string, seconds: number, fields: Dict?): Dict
	local list = mods[f]
	if not list then
		list = {}
		mods[f] = list
	end
	local m: Dict = fields or {}
	m.name, m.till = name, FX.now() + seconds
	if m.bad and (m.by and A.gentle(m.by, f) or A.spared(f)) then -- between friends nothing bad stays
		m.till = 0
		return m
	end
	if m.bad and m.speed and m.by and CARDS.stateOf(f).calm == m.by then m.speed = nil end -- Say It Aloud: the one you named can't slow you
	if m.bad and m.speed and CARDS.has(f, "HoldFast") then m.speed = 1 - (1 - m.speed) * 0.75 end
	list[name] = m
	if m.attr then f.char:SetAttribute(m.attr, m.value == nil and true or m.value) end
	if m.speed then FX.speed(f) end
	return m
end
function A.has(f: Fighter, name: string): Dict?
	local m = mods[f] and mods[f][name]
	return m and m.till > FX.now() and m or nil
end
function A.unmod(f: Fighter, name: string, early: boolean?)
	local m = mods[f] and mods[f][name]
	if not m then return end
	mods[f][name] = nil
	if m.attr then
		-- another one may still ask for the same thing
		local still = nil
		for _, o in pairs(mods[f]) do if o.attr == m.attr and o.till > FX.now() then still = o end end
		f.char:SetAttribute(m.attr, still and (still.value == nil and true or still.value) or nil)
	end
	if m.speed then FX.speed(f) end
	if m.ends then m.ends(early == true) end
end
function A.modsOf(f: Fighter): { [string]: Dict } return mods[f] or {} end
-- the product of one field over everything that lies on f
local function product(f: Fighter, field: string): number
	local v, t = 1, FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then v *= m[field] end
	end
	return v
end
local function any(f: Fighter, field: string): Dict?
	local t = FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then return m end
	end
	return nil
end
A.any = any

---------------------------------------------------------------------------
-- What a deed may do
---------------------------------------------------------------------------
function A.now(): number return FX.now() end
-- who acts right now: what they do to a friend of their group holds nobody, pushes nobody and throws nobody, while blows between them count for less
local acting: Fighter? = nil
local function as(f: Fighter?, fn: (...any) -> (), ...: any)
	local was = acting
	acting = f
	fn(...)
	acting = was
end
local function spared(g: Fighter): boolean return acting ~= nil and A.gentle(acting, g) end
A.spared = spared
function A.later(seconds: number, fn: () -> ())
	local who = acting
	table.insert(soon, { at = FX.now() + seconds, fn = who and function() as(who, fn) end or fn })
end
function A.of(char: any): Fighter? return FX.of(char) end

local eyes = RaycastParams.new()
eyes.FilterType = Enum.RaycastFilterType.Exclude
eyes.RespectCanCollide = true
-- walls count, bodies do not
local function wall(from: Vector3, to: Vector3): RaycastResult?
	local skip = {}
	FX.each(function(g) table.insert(skip, g.char) end)
	eyes.FilterDescendantsInstances = skip
	return workspace:Raycast(from, to - from, eyes)
end
A.wall = wall
local function sees(f: Fighter, g: Fighter): boolean
	return wall(f.root.Position + Vector3.new(0, 1.5, 0), g.root.Position + Vector3.new(0, 1, 0)) == nil
end
A.sees = sees

-- friend: a player who has not traded blows with you lately
function A.friendly(f: Fighter, g: Fighter): boolean
	if f == g then return true end
	if A.mates(f, g) then return true end
	if not (g.player or g.friend) then return false end
	local t, a, b = FX.now(), fought[f], fought[g]
	return t - (a and a[g] or -math.huge) > N.FriendAfter and t - (b and b[f] or -math.huge) > N.FriendAfter
end
function A.gap(f: Fighter, g: Fighter): number return math.max(0, (g.root.Position - f.root.Position).Magnitude - (g.hitRadius or N.Body)) end

local function hiddenFrom(f: Fighter, g: Fighter): boolean
	local m = any(g, "veil")
	return m ~= nil and (g.root.Position - f.root.Position).Magnitude > m.veil
end

-- the one in front within range, nearest to where f looks
function A.aimed(f: Fighter, dir: Vector3, range: number, dot: number?, want: string?): Fighter?
	local best, score = nil, -math.huge
	FX.each(function(g: Fighter)
		if g == f then return end
		local friend = want == "friend" or want == "fallen"
		if want == "fallen" and not A.mates(f, g) or friend and not A.friendly(f, g) or not friend and (not FX.foe(f, g) or A.gentle(f, g)) then return end
		if (want == "fallen") ~= (g.state == "downed") or hiddenFrom(f, g) then return end
		local off = g.root.Position - f.root.Position
		local d = A.gap(f, g)
		if d > range then return end
		local face = flat(off).Magnitude < 0.5 and 1 or flat(off).Unit:Dot(dir)
		if face < (dot or N.Aim) then return end
		local s = face * 40 - d
		if s > score and sees(f, g) then best, score = g, s end
	end)
	return best
end
-- everyone f may harm around a point; reach counts from their skin
function A.near(f: Fighter, at: Vector3, radius: number, tall: number?): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if not (alive(g) and FX.foe(f, g)) then return end
		local off = g.root.Position - at
		if flat(off).Magnitude <= radius + (g.hitRadius or N.Body) and math.abs(off.Y) <= (tall or N.Tall) + (g.hitHalf or 0) then table.insert(out, g) end
	end)
	return out
end
function A.friends(f: Fighter, radius: number): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if alive(g) and A.friendly(f, g) and (g.root.Position - f.root.Position).Magnitude <= radius then table.insert(out, g) end
	end)
	return out
end
-- the ground where f aims, at most range away
function A.ground(f: Fighter, dir: Vector3, range: number): Vector3
	local from = f.root.Position
	local hit = wall(from, from + dir * range)
	local at = hit and hit.Position - dir * 2 or from + dir * range
	local floor = wall(at + Vector3.new(0, 4, 0), at - Vector3.new(0, 40, 0))
	return floor and floor.Position or Vector3.new(at.X, from.Y - 3, at.Z)
end

function A.heal(c: Cast?, g: Fighter, amount: number)
	if not alive(g) or amount <= 0 then return end
	local f = c and c.f or g
	S.heal(f.player, g.char, amount * (c and c.power or 1))
end
function A.gain(f: Fighter, what: string, amount: number): number
	if what == "mana" then
		local had = f.char:GetAttribute("Mana") or 0
		local new = math.clamp(had + amount, 0, f.char:GetAttribute("MaxMana") or had)
		f.char:SetAttribute("Mana", new)
		return new - had
	end
	local had = f.resolve
	f.resolve = math.clamp(had + amount, 0, f.char:GetAttribute("MaxResolve") or 100)
	return f.resolve - had
end
function A.burn(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Burning", damage, seconds) end
function A.bleed(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Bleeding", damage, seconds) end
function A.slow(c: Cast, g: Fighter, share: number, seconds: number)
	if any(g, "sturdy") or A.gentle(c.f, g) then return end
	A.mod(g, "Slow", seconds, { speed = 1 - share, bad = true, by = c.f })
end
local function held(g: Fighter): boolean return spared(g) or any(g, "sturdy") ~= nil or any(g, "anchor") ~= nil end
function A.push(g: Fighter, dir: Vector3, studs: number, frames: number?)
	if held(g) or flat(dir).Magnitude < 0.01 then return end
	FX.push(g, flat(dir).Unit, studs * CARDS.pushMul(g), frames or 14)
end
function A.pull(c: Cast, g: Fighter, studs: number)
	local off = flat(c.f.root.Position - g.root.Position)
	A.push(g, off, math.min(studs, math.max(0, off.Magnitude - 3)))
	if c.def.group == "Sea" and card(c.f, "OffYourFeet") then A.mod(g, "OffFeet", P.OffYourFeet, { bad = true, by = c.f, noDodge = true, attr = "NoJump" }) end
end
function A.stop(g: Fighter, seconds: number, dir: Vector3?)
	if alive(g) and not any(g, "sturdy") and not spared(g) then FX.stun(g, seconds, "stagger", dir or Vector3.zero) end
end
function A.knock(g: Fighter, dir: Vector3, studs: number?)
	if not alive(g) or any(g, "sturdy") or any(g, "steady") or spared(g) then return end
	if g.noKnockdown then return FX.stun(g, 0.55, "stagger", dir) end
	if CARDS.onlyPushed(g, dir) then return end
	FX.knockdown(g, dir, held(g) and 0 or studs or 3)
end
-- throws a fighter through the air: a player's own body moves on their machine, everyone else is slid
function A.toss(g: Fighter, dir: Vector3, studs: number, up: number?)
	if held(g) then return end
	if g.player then tell(g, "Move", { dir = dir, dist = studs, time = 0.45, up = up or 6, thrown = true }) else A.push(g, dir, studs, 26) end
end
-- moves the caster. opts: up, through (bodies), time, slip (seconds nothing can hit them)
function A.dash(f: Fighter, dir: Vector3, studs: number, opts: Dict?)
	local o = opts or {}
	local time = o.time or math.clamp(studs / 60, 0.15, 0.6)
	if o.slip then
		f.iStart, f.iEnd = FX.now(), FX.now() + o.slip
	end
	if f.player then
		tell(f, "Move", { dir = dir, dist = studs, time = time, up = o.up })
	else
		FX.push(f, flat(dir).Unit, studs, math.floor(time * 60))
	end
end
-- vanish here, stand there. Stops before a wall
function A.blink(f: Fighter, dir: Vector3, studs: number): (Vector3, Vector3)
	local from = f.root.Position
	local hit = wall(from, from + dir * (studs + 2))
	local go = hit and math.max(0, (hit.Position - from).Magnitude - 2) or studs
	local to = from + dir * go
	f.root.CFrame = f.root.CFrame.Rotation + to
	show(from, "Blink", { char = f.char, from = from, to = to })
	return from, to
end
-- a place that keeps doing something. z: at (or on = fighter), radius, till, every, each(g), friends(g), ends()
function A.zone(c: Cast, z: Dict): Dict
	z.c, z.born, z.next = c, FX.now(), FX.now() + (z.wait or 0)
	z.till = z.born + z.time
	if #zones >= N.MostZones then table.remove(zones, 1) end
	table.insert(zones, z)
	show(z.at or z.on.root.Position, "Zone", { id = c.id, at = z.at, on = z.on and z.on.char, radius = z.radius, time = z.time, width = z.width, dir = z.dir, answer = z.answer })
	return z
end
function A.shield(c: Cast, g: Fighter, points: number, seconds: number)
	if c.id == "Aegis" and card(c.f, "GlassShield") then art(g).glass = { by = c.f, till = FX.now() + seconds - 0.05 } end
	S.setShield(g.char, points * c.power, seconds, c.f.player)
end
function A.unshield(g: Fighter) if g.char:GetAttribute("Shield") then S.setShield(g.char, 0, 0, nil) g.char:SetAttribute("Shield", nil) end end
-- the caster's next blows with a weapon. o: count, damage, only ("heavy"), fn(by, g, swing)
function A.next(c: Cast, seconds: number, o: Dict) o.nextBlow = true o.good = true A.mod(c.f, c.id, seconds, o) end
function A.cleanse(g: Fighter): { Dict }
	local out = {}
	for name, m in pairs(mods[g] or {}) do
		if m.bad then
			table.insert(out, m)
			A.unmod(g, name, true)
		end
	end
	return out
end
function A.recent(f: Fighter, seconds: number, by: Fighter?): number
	local sum, t = 0, FX.now()
	for _, d in ipairs(taken[f] or {}) do
		if t - d.at <= seconds and (by == nil or d.by == by) then sum += d.amount end
	end
	return sum
end
function A.readyAt(f: Fighter): { [string]: number }
	local list = ready[key(f)]
	if not list then
		list = {}
		ready[key(f)] = list
	end
	return list
end
function A.setReady(f: Fighter, id: string, at: number)
	A.readyAt(f)[id] = at
	if f.player then f.player:SetAttribute("CD_" .. id, workspace:GetServerTimeNow() + math.max(0, at - FX.now())) end
end

function A.floor(at: Vector3): Vector3
	local hit = wall(at + Vector3.new(0, 1, 0), at - Vector3.new(0, 40, 0))
	return hit and hit.Position or at - Vector3.new(0, 3, 0)
end
-- puts the caster somewhere near, looking at a point; never through a wall
function A.place(f: Fighter, at: Vector3, look: Vector3)
	local from = f.root.Position
	local hit = wall(from, at)
	if hit then at = hit.Position - (at - from).Unit * 2 end
	local face = flat(look - at)
	f.root.CFrame = if face.Magnitude > 0.1 then CFrame.lookAt(at, at + face) else f.root.CFrame.Rotation + at
	show(from, "Blink", { char = f.char, from = from, to = at })
end
-- stands open for `seconds`: a melee blow that comes is slipped, and fn(by) answers it
function A.wait(c: Cast, seconds: number, fn: (Fighter) -> (), test: ((Fighter) -> boolean)?) A.mod(c.f, c.id, seconds, { good = true, catch = fn, test = test, cast = c }) end
function A.height(f: Fighter): number
	local at = f.root.Position
	local floor = wall(at, at - Vector3.new(0, 60, 0))
	return floor and (at - floor.Position).Magnitude - 3 or 60
end
-- lets someone go who is held
function A.free(g: Fighter) if g.state == "stunned" then FX.idle(g) end end
function A.douse(g: Fighter) CARDS.cure(g, "Burning") end
function A.stanch(g: Fighter) CARDS.cure(g, "Bleeding") end
function A.eatZones(at: Vector3, radius: number, group: string): number
	local n = 0
	for _, z in ipairs(zones) do
		if z.at and z.c.def.group == group and not z.gone and flat(z.at - at).Magnitude <= radius then
			z.gone = true
			n += 1
		end
	end
	return n
end
function A.wounded(g: Fighter): boolean return LIMBS.isHurt(g.char) end
function A.mendLimbs(f: Fighter, g: Fighter, amount: number) LIMBS.treat(g.char, amount) show(g.root.Position, "Mended", { char = f.char, target = g.char }) end
function A.classOf(f: Fighter): string? return K.Mastery.Class[f.weapon] end
function A.slotOf(f: Fighter, slot: number): string?
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	return if id ~= "" then id else nil -- an empty place is nothing, for every ability that looks at its neighbour
end
function A.isSpell(id: string): boolean return Deck.ById[id].magic end
function A.kindOf(id: string): string return Deck.ById[id].kind end
function A.costOf(id: string): number return Deck.ById[id].cost end
function A.answerOf(id: string): string return Deck.ById[id].answer end
function A.windupOf(id: string): number return Deck.ById[id].windup end

-- does the way from one to the other go through a standing wall of water?
local function crosses(from: Vector3, to: Vector3, z: Dict): boolean
	local at, side = z.at, Vector3.new(-z.dir.Z, 0, z.dir.X)
	local a, b = flat(from - at):Dot(z.dir), flat(to - at):Dot(z.dir)
	if a * b > 0 or a == b then return false end
	local p = from + (to - from) * (a / (a - b))
	return math.abs(flat(p - at):Dot(side)) <= z.width / 2
end

---------------------------------------------------------------------------
-- One hit of an ability, through CombatServer: dodge, parry and block count as they do for a weapon
---------------------------------------------------------------------------
-- o: damage, poise, answer, frames (parry window), react, push, hold, on(g), back (thrown back already)
function A.blow(c: Cast, g: Fighter, o: Dict)
	local f, def = o.from or c.f, c.def
	local answer = o.answer or def.answer
	if o.grab and A.has(g, "Thrown") then return end -- nobody is grabbed again so soon
	local thrown = answer == "R" or c.deed.thrown
	local other = casts[g]
	if thrown and def.magic and not o.back and other and other.stage == "sign" and other.def.magic and other.def.group == def.group and (card(f, "FireWithFire") or card(g, "FireWithFire")) then
		-- two spells of one school meet: both are gone
		show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
		if card(f, "FireWithFire") then A.gain(f, "mana", c.paid or 0) end
		if card(g, "FireWithFire") then A.gain(g, "mana", other.paid or 0) end
		c.parried = true
		A.drop(g, "hit")
		return
	end
	local body = thrown and any(g, "wall") -- Living Shield: what is thrown hits the one held in front
	if body and body.wall ~= f and alive(body.wall) and not o.back then return A.blow(c, body.wall, o) end
	if def.group == "Storm" then
		for _, z in ipairs(zones) do
			if z.pin and z.c.f ~= f and flat(z.at - g.root.Position).Magnitude <= z.radius then
				z.stored = true
				show(z.at, "Spark", { at = z.at, id = z.c.id })
				return
			end
		end
	end
	if thrown then
		for _, z in ipairs(zones) do
			if z.stops and crosses(f.root.Position, g.root.Position, z) then return show(z.at, "Spark", { at = z.at, id = z.c.id }) end
		end
		local mirror = any(g, "sender")
		if not mirror then FX.each(function(x) if not mirror and x ~= f and (x.root.Position - g.root.Position).Magnitude <= 8 then local m = any(x, "sender") mirror = m and m.breaks and m end end) end
		if mirror then
			show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
			if not mirror.breaks and not o.back then A.blow(c, f, { from = g, damage = o.damage, poise = o.poise, answer = "R", back = true, on = o.on }) end
			return
		end
	end
	local a: Dict
	a = {
		kind = "spell", slot = "Ability", move = { id = "Ability" .. c.id }, charge = 0, dmgMul = 1, hits = {}, ability = c.id, magic = def.magic,
		atk = { Damage = o.damage * c.power, Poise = o.poise or 0, Tag = def.magic and { MAG = 100 } or nil, Fire = def.group == "Fire", Spell = def.magic and c.id or nil, Ability = c.id },
		frames = o.frames or N.ParryFrames,
		unblockable = answer == "G" or answer == "D" or c.deed.overGuard and N.Shields[g.weapon] or nil, dodgeOnly = answer == "D" or nil,
	}
	a.parried = function(target: Fighter): boolean
		c.parried = true
		show(target.root.Position, "Parried", { char = f.char, by = target.char, id = c.id })
		if o.parried then o.parried(target) end
		if c.deed.onParried then c.deed.onParried(c, target) end
		local far = (target.root.Position - f.root.Position).Magnitude
		if far <= N.Near then
			-- the caster is held for as long as the parrier needs to reach them
			a.longer = math.clamp((far - 4) / N.ReachSpeed, 0, N.LongerMost)
			return false
		end
		if thrown and not o.back and alive(f) then
			-- from afar a thrown one flies back at half its strength; parried once more it is gone
			show(target.root.Position, "Sign", { char = target.char, target = f.char, id = c.id, answer = "R", time = N.BackAfter, shape = "bolt", back = true })
			A.later(N.BackAfter, function()
				if alive(f) and alive(target) then A.blow(c, f, { from = target, damage = o.damage / 2, poise = (o.poise or 0) / 2, answer = "R", back = true, on = o.on and function(x) o.on(x) end }) end
			end)
		end
		return true
	end
	a.react = function(target: Fighter, dir: Vector3): string
		if o.grab then
			A.mod(target, "Thrown", N.GrabAgain)
			if CARDS.tearFree(target, f) then return "armor" end
		end
		local pull = def.group == "Sea" and def.magic and o.push and card(f, "Undertow")
		if o.react == "none" then return "armor" end
		if o.hold then
			A.stop(target, o.hold, dir)
			return "stagger"
		end
		if o.react == "down" then
			A.knock(target, pull and -dir or dir, pull and P.Undertow or o.push)
			return "knockdown"
		end
		local heavy = o.react == "stagger" or (o.poise or 0) >= N.StaggerPoise and o.react ~= "flinch"
		FX.stun(target, heavy and 0.55 or 0.3, heavy and "stagger" or "flinch", dir)
		if pull then A.pull(c, target, P.Undertow) elseif o.push then A.push(target, dir, o.push) end
		return heavy and "stagger" or "flinch"
	end
	a.done = function(target: Fighter, what: string)
		if what == "dodged" and def.magic then CDEEDS.slipped(target, c.id) end
		if def.magic then CARDS.answered(target, o.from or f, c.id, def.group, what) end
		if what == "hit" then
			c.landed = (c.landed or 0) + 1
			if c.landed == 1 and def.magic and not o.back then A.struck(c) end
		end
		if what == "hit" and o.on and target.state ~= "dead" then as(f, o.on, target) end
		if o.done then as(f, o.done, target, what) end
	end
	FX.hit(f, g, a)
	return a
end

---------------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------------
function A.casting(f: Fighter): Cast? return casts[f] end

local function finish(c: Cast)
	if casts[c.f] ~= c then return end
	casts[c.f] = nil
	c.f.char:SetAttribute("CastMoveMul", nil)
	c.f.char:SetAttribute("Ability", nil)
	if c.f.state == "casting" then FX.idle(c.f) end
end
function A.drop(f: Fighter, why: string): boolean
	local c = casts[f]
	if not c or c.stage == "act" and why ~= "hit" then return false end
	if why == "guard" then
		if c.stage ~= "charge" and c.stage ~= "wait" then return false end
		A.gain(f, "stamina", -N.DropCost)
	end
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return true
end
-- a light hit does not ruin a spell, it only sets the charge back
function A.setBack(f: Fighter): boolean
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic) then return false end
	c.t0 = math.min(FX.now(), c.t0 + N.SetBack)
	charging(f, c.face or c.id, FX.now() - c.t0) -- face: what False Seal lets them see
	return true
end

local ARMED = { ["Light weapons"] = "Light", ["Medium weapons"] = "Medium", ["Heavy weapons"] = "Heavy", Brawler = "Fists", Wrestler = "Fists" }
local function armedFor(f: Fighter, def: Dict): string?
	local need = ARMED[def.group]
	if not need or f.anyWeapon then return nil end
	if need == "Fists" then return f.weapon ~= "Fists" and "You need empty hands." or nil end
	return (f.weapon == "Fists" or K.Mastery.Class[f.weapon] ~= need) and ("You need a %s weapon."):format(need:lower()) or nil
end
-- Pay in Red: health in place of mana
local function red(c: Cast): boolean
	return c.def.group == "Blood" and c.def.magic and c.f.hum.Health < c.f.hum.MaxHealth * P.PayInRed.below and c.f.hum.Health > P.PayInRed.health and card(c.f, "PayInRed")
end
local function price(c: Cast): number
	local mul = c.def.magic and (c.f.char:GetAttribute("SkillSpellCost") or 1) or 1
	if c.def.magic then
		if red(c) then return 0 end
		if card(c.f, "OneSong") then mul *= 1 - P.OneSong.cost end
		if (c.def.group == "Sea" or c.def.group == "Storm") and raining() and card(c.f, "BorrowTheRain") then mul *= 1 - P.BorrowTheRain end
		if c.full and (art(c.f).quickTill or 0) > FX.now() and card(c.f, "UnfinishedSign") then mul *= 1 - P.UnfinishedSign.less end
	end
	return c.def.cost * mul * (c.perfect and 1 - N.PerfectSaves or 1) * (c.cheap or 1)
end
local function canPay(c: Cast): boolean
	if c.def.magic then
		local missing = price(c) - (c.f.char:GetAttribute("Mana") or 0)
		return c.f.char:GetAttribute("MaxMana") == nil or missing <= 0 or card(c.f, "Overdraw") and c.f.hum.Health > missing / P.Overdraw
	end
	return c.f.resolve >= price(c)
end
local function pay(c: Cast)
	local f, cost = c.f, price(c)
	c.paid = cost
	if not c.def.magic then return A.gain(f, "stamina", -cost) end
	if red(c) then f.hum.Health -= P.PayInRed.health end
	local missing = cost - (f.char:GetAttribute("Mana") or cost)
	if missing > 0 and f.char:GetAttribute("MaxMana") then f.hum.Health = math.max(1, f.hum.Health - missing / P.Overdraw) end
	return A.gain(f, "mana", -cost)
end
local function refund(c: Cast) A.gain(c.f, c.def.magic and "mana" or "stamina", c.paid or price(c)) end
local function cooldown(c: Cast): number
	return c.def.cooldown * (c.def.magic and card(c.f, "OneSong") and 1 - P.OneSong.cooldown or 1) + (c.more or 0)
end
function A.voice(_c: Cast) end -- In One Voice (GroupCards)
-- the cards of magic, as a spell is paid for: how much stronger it is. mana: the share left before paying
local function spoken(c: Cast, mana: number): number
	local f, s, t, power = c.f, art(c.f), FX.now(), 1
	if s.last == c.id and card(f, "SecondSignature") then power *= 1 + P.SecondSignature end
	s.last = c.id
	if card(f, "BurningLow") then power *= mana < 0.5 and 1 + P.BurningLow.more or 1 - P.BurningLow.less end
	if c.full and s.signs > 0 then
		if card(f, "RingOfSigns") then power *= 1 + P.RingOfSigns.each * s.signs end
		setSigns(f, 0)
	end
	s.quickTill = not c.full and t + P.UnfinishedSign.within or nil
	if card(f, "TrainOfThought") then
		if table.find(s.row, c.id) then s.row = {} end
		table.insert(s.row, c.id)
		if #s.row == 3 then
			s.row = {}
			A.gain(f, "mana", P.TrainOfThought)
		end
	end
	if c.def.group == "Storm" and card(f, "LightningInTheHeel") then s.heelTill, s.heel = t + P.LightningInTheHeel.within, {} end
	if c.def.group == "Fire" and f.char:GetAttribute("Bleeding") and f.hum.Health > P.BurnItShut and card(f, "BurnItShut") then
		A.stanch(f)
		f.hum.Health -= P.BurnItShut
	end
	return power
end
-- the first hit of a spell
function A.struck(c: Cast)
	local f = c.f
	if card(f, "RingOfSigns") then setSigns(f, math.min(P.RingOfSigns.most, art(f).signs + 1)) end
	if card(f, "ShorterBreath") then
		for id, at in pairs(A.readyAt(f)) do
			if id ~= c.id and at > FX.now() and Deck.ById[id].magic then
				A.setReady(f, id, at - P.ShorterBreath)
				tell(f, "Cooldown", { id = id, time = math.max(0, at - P.ShorterBreath - FX.now()) })
			end
		end
	end
end
-- nil when it may start, else the reason
local function refused(f: Fighter, id: string, def: Dict): string?
	if not alive(f) then return "" end
	if casts[f] then return "" end
	if not DEEDS.ById[id] then return "Using this ability comes later." end
	if f.char:GetAttribute("Swim") or f.char:GetAttribute("Skinning") or f.hum.Sit then return "Not here." end
	if A.readyAt(f)[id] and A.readyAt(f)[id] > FX.now() then return "" end
	if def.magic and any(f, "silent") then return "Your magic doesn't answer." end
	if def.magic and card(f, "OneSong") then
		local n = 0
		for slot = 1, #C.Abilities.Slots do
			local x = A.slotOf(f, slot)
			if x and x ~= "" and Deck.ById[x].magic then n += 1 end
		end
		if n > 1 then return "One Song: you can carry only one spell." end
	end
	return armedFor(f, def)
end

local function aimOf(f: Fighter, aim: any): Vector3
	if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude > 0.5 and aim.Magnitude < 2 then return aim.Unit end
	return f.root.CFrame.LookVector
end
local function level(f: Fighter, def: Dict): number
	local b = f.player and PROG.data(f.player)
	return b and (R.abilityLevel(def, b.stats)) or 1
end

-- the ability found nothing to work on: the price comes back
function A.refund(c: Cast, words: string)
	FX.say(c.f, words)
	refund(c)
	A.setReady(c.f, c.id, FX.now())
	tell(c.f, "Cooldown", { id = c.id, time = 0 })
end

local function run(c: Cast)
	local f, deed = c.f, c.deed
	c.stage = "act"
	as(f, function()
		if deed.act then deed.act(c) end
		if deed.s then A.strike(c) end
		if deed.after then deed.after(c) end
	end)
	local stay = deed.stay or (deed.s and N.Stay or 0)
	if deed.grab and not c.landed then stay = math.max(stay, N.MissedGrab) end -- a missed grab leaves you open
	stay += ((deed.n or 1) - 1) * (deed.gap or 0)
	c.stage, c.till = "stay", FX.now() + stay
	if stay <= 0 then finish(c) end
	return f
end

-- how to answer it, where and when
function A.sign(c: Cast, time: number)
	local f, def, deed = c.f, c.def, c.deed
	show(f.root.Position, "Sign", {
		char = f.char, target = deed.s == "bolt" and c.target and c.target.char or nil, id = c.id, answer = def.answer, time = time, shape = deed.s or "around",
		r = deed.w or deed.r, long = deed.r, arc = deed.dot, dir = c.dir, at = deed.s == "spot" and c.at or nil, n = deed.n, gap = deed.gap, full = c.full or nil,
	})
end
-- pays, starts the cooldown and shows the sign
local function go(c: Cast)
	local f, def = c.f, c.def
	c.full = def.magic and def.charged ~= "" and c.charge >= N.Full
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		A.drop(f, "cost")
		return
	end
	if c.full and c.deed.full then
		local merged = table.clone(c.deed)
		for k, v in pairs(c.deed.full) do merged[k] = v end
		c.deed = merged
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	if f.player then
		if def.magic then
			SPELL.state(f.player).lastCast = FX.now()
			S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
		end
		tell(f, "Cooldown", { id = c.id, time = wait })
	end
	c.power = (1 + N.PerLevel * (level(f, def) - 1)) * (c.power or 1)
	if def.magic and def.damage == 0 then c.power *= f.char:GetAttribute("SkillSpellEffect") or 1 end
	c.dir = flat(c.aim).Magnitude > 0.05 and flat(c.aim).Unit or f.root.CFrame.LookVector
	f.last = c.id -- what Mirror Lesson copies
	f.lastAt = FX.now()
	local deed = c.deed
	if deed.s or deed.pick then
		c.target = A.aimed(f, c.dir, deed.r or 8, deed.dot)
	end
	if deed.needs and not c.target then
		-- nobody there: nothing is spent
		refund(c)
		A.setReady(f, c.id, FX.now())
		FX.say(f, "Nobody there.")
		A.drop(f, "cost")
		return
	end
	if def.magic then
		c.power *= spoken(c, mana)
		A.voice(c)
	end
	if def.windup <= 0 or deed.now then return run(c) end
	c.stage, c.till = "sign", FX.now() + def.windup
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, deed.s == "spot" and deed.r or 1)
	f.char:SetAttribute("CastMoveMul", def.magic and N.SignWalk or N.BlowWalk)
	FX.speed(f)
	if not def.magic then FX.motion(f, deed.body or (def.poise >= 18 and "Heavy" or "Light"), def.windup) end
	if deed.lunge then
		local far = c.target and math.max(0, A.gap(f, c.target) - 2) or deed.lunge
		A.dash(f, c.target and flat(c.target.root.Position - f.root.Position) or c.dir, math.min(far, deed.lunge), { time = def.windup, up = deed.leap })
	end
	if deed.start then as(f, deed.start, c) end
	A.sign(c, def.windup)
end

-- the ones an ability of this shape meets now
function A.met(c: Cast): { Fighter }
	local f, d = c.f, c.deed
	local out = {}
	if d.s == "bolt" then
		local g = c.target
		if g and alive(g) and A.gap(f, g) <= d.r * N.Follow and sees(f, g) then out[1] = g end
	elseif d.s == "around" then
		out = A.near(f, f.root.Position, d.r)
	elseif d.s == "spot" then
		out = A.near(f, c.at, d.w)
	else
		local look = c.def.magic and c.dir or f.root.CFrame.LookVector
		for _, g in ipairs(A.near(f, f.root.Position, d.r)) do
			local off = flat(g.root.Position - f.root.Position)
			local along = off:Dot(look)
			local ok
			if d.s == "line" then
				ok = along > -1 and (off - look * along).Magnitude <= d.w / 2 + (g.hitRadius or N.Body)
			else
				ok = off.Magnitude < 2 or off.Unit:Dot(look) >= (d.dot or 0.5)
			end
			if ok and sees(f, g) then table.insert(out, g) end
		end
		if d.one and #out > 1 then
			table.sort(out, function(x, y) return A.gap(f, x) < A.gap(f, y) end)
			out = { out[1] }
		end
	end
	if d.low then
		for i = #out, 1, -1 do if FX.airborne(out[i]) or any(out[i], "overLow") then table.remove(out, i) end end
	end
	if d.only then
		for i = #out, 1, -1 do if not d.only(c, out[i]) then table.remove(out, i) end end
	end
	return out
end
function A.strike(c: Cast)
	local d, def, f = c.deed, c.def, c.f
	local n = d.n or 1
	local total = (type(d.damage) == "function" and d.damage(c) or d.damage or def.damage) * (c.share or 1)
	local function once(i: number)
		if c.over or i > 1 and (c.parried and not d.all or not alive(f) or f.state ~= "casting" and not d.free) then return end
		if d.each then d.each(c, i) end
		d = c.deed
		for _, g in ipairs(A.met(c)) do
			A.blow(c, g, {
				damage = total / n, poise = def.poise / n, frames = i > 1 and N.ParryFramesNext or nil, grab = d.grab,
				react = i < n and "flinch" or d.react, push = i == n and d.push or nil, hold = i == n and d.hold or nil,
				on = d.hit and function(x) d.hit(c, x, i) end,
			})
		end
	end
	once(1)
	for i = 2, n do A.later((i - 1) * (d.gap or 0.2), function() once(i) end) end
	show(f.root.Position, "Land", { char = f.char, id = c.id, shape = d.s, r = d.w or d.r, long = d.r, arc = d.dot, dir = c.dir, at = d.s == "spot" and c.at or nil,
		target = d.s == "bolt" and c.target and c.target.char or nil, n = n, gap = d.gap })
end

---------------------------------------------------------------------------
-- A spell that is not cast but carried: by a blow, a thrown weapon, the air, a friend's blade (cards)
---------------------------------------------------------------------------
-- only those that strike a body by themselves can be carried
function A.lands(id: string): boolean
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	return def ~= nil and deed ~= nil and def.magic == true and deed.s ~= nil and deed.act == nil and deed.each == nil and type(deed.damage) ~= "function" and (def.damage or 0) > 0
end
local function carry(c: Cast): Dict?
	local f, def = c.f, c.def
	if not canPay(c) then
		FX.say(f, "Not enough mana.")
		return nil
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	tell(f, "Cooldown", { id = c.id, time = wait })
	if f.player then
		SPELL.state(f.player).lastCast = FX.now()
		S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
	end
	A.voice(c)
	return { f = f, id = c.id, full = c.full, power = (1 + N.PerLevel * (level(f, def) - 1)) * spoken(c, mana) }
end
-- takes the spell f is charging out of their hand, paid for
function A.unload(f: Fighter): Dict?
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic and FX.now() - c.t0 >= N.Least) then return nil end
	if not A.lands(c.id) then
		FX.say(f, "This spell can't be carried.")
		return nil
	end
	c.charge = FX.now() - c.t0
	c.full = c.def.charged ~= "" and c.charge >= N.Full
	local load = carry(c)
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return load
end
-- Falling Star: a spell key while a heavy blow is raised
local function onBlow(f: Fighter, id: string, def: Dict): boolean
	local a = f.atk
	if not (a and a.charging and a.slot == "Heavy" and not a.star and def.magic and A.classOf(f) == "Heavy" and card(f, "FallingStar") and A.lands(id)) then return false end
	a.star = carry({ f = f, id = id, def = def, deed = DEEDS.ById[id], charge = 0 })
	if a.star then show(f.root.Position, "Spark", { target = f.char, id = id }) end
	return true
end
-- it goes off at a place; everyone it reaches may still parry, block or dodge it
function A.land(load: Dict, at: Vector3, target: Fighter?, least: number)
	local deed = table.clone(DEEDS.ById[load.id])
	if load.full and deed.full then for k, v in pairs(deed.full) do deed[k] = v end end
	deed.w = math.max(least, deed.s == "spot" and deed.w or deed.s == "around" and deed.r or 0)
	deed.s, deed.free = "spot", true
	local f = load.f
	local c: Cast = { f = f, id = load.id, def = Deck.ById[load.id], deed = deed, t0 = FX.now(), aim = f.root.CFrame.LookVector, dir = f.root.CFrame.LookVector, charge = 0, full = load.full, power = load.power, stage = "act", loose = true, at = at, target = target }
	A.strike(c)
end
-- a spell that costs nothing now, with its sign: wind(f, seconds, fn) keeps the body busy meanwhile
function A.speak(f: Fighter, id: string, aim: Vector3, full: boolean, wind: (Fighter, number, () -> ()) -> ())
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	local c: Cast = { f = f, id = id, def = def, deed = deed, dir = aim, full = full, charge = 0 }
	if full and deed.full then
		c.deed = table.clone(deed)
		for k, v in pairs(deed.full) do c.deed[k] = v end
	end
	c.target = A.aimed(f, aim, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, aim, c.deed.s == "spot" and c.deed.r or 1)
	local time = math.max(def.windup, N.Least)
	A.sign(c, time)
	wind(f, time, function() A.use(f, id, aim, full) end)
end

-- the key goes down
function A.hold(f: Fighter, slot: number, aim: any): (boolean, string?)
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	if not id or id == "" then return false, "" end
	local open = casts[f]
	if open and open.id == id and open.deed.again and open.stage == "stay" then open.deed.again(open, aimOf(f, aim)) return true, nil end
	local m = mods[f] and mods[f][id]
	if m and m.again and m.till > FX.now() then -- the second press of an ability that has one
		m.again(aimOf(f, aim))
		return true, nil
	end
	if open and CDEEDS.swapSeal(f, open, id) then return true, nil end -- False Seal
	return A.begin(f, id, aim, true)
end
function A.begin(f: Fighter, id: string, aim: any, holding: boolean): (boolean, string?)
	local def = Deck.ById[id]
	if not def then return false, "" end
	local deed = DEEDS.ById[id]
	if deed and deed.evenHeld and f.state == "stunned" and (A.has(f, "Thrown") or A.has(f, "Chained")) then A.free(f) end
	local why = refused(f, id, def)
	if why then
		if why ~= "" then FX.say(f, why) end
		return false, why
	end
	if onBlow(f, id, def) then return true, nil end
	local t = FX.now()
	if f.state ~= "idle" and not (f.atk or f.state == "dash" or f.state == "recovery") then return false, "" end
	local c: Cast = { f = f, id = id, def = def, deed = DEEDS.ById[id], t0 = t, asked = t, held = holding and def.magic, aim = aimOf(f, aim), stage = "wait", charge = 0 }
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		return false, "cost"
	end
	if deed.whileSwinging and f.state ~= "idle" then -- a step inside a chain: the swing goes on
		if f.state == "dash" then return false, "" end
		c.power, c.dir = 1, f.root.CFrame.LookVector
		A.gain(f, "stamina", -price(c))
		A.setReady(f, id, t + def.cooldown)
		tell(f, "Cooldown", { id = id, time = def.cooldown })
		deed.act(c)
		return true, nil
	end
	casts[f] = c
	if def.magic then
		charging(f, id, 0)
		CARDS.begins(f, id)
	end
	A.tick(c)
	return true, nil
end
function A.release(f: Fighter, aim: any)
	local c = casts[f]
	if not c or not c.held then return end
	c.held = false
	c.aim = aimOf(f, aim)
	c.letGo = FX.now()
	A.tick(c)
end
-- for tests, creatures and abilities that set off another one: no charging, no price
function A.use(f: Fighter, id: string, aim: any, full: boolean?, share: number?): Cast?
	local def = Deck.ById[id]
	local deed = def and DEEDS.ById[id]
	if not deed then return nil end
	local c: Cast = { f = f, id = id, def = def, deed = deed, t0 = FX.now(), aim = aimOf(f, aim), dir = aimOf(f, aim), charge = 0, full = full, power = share or 1, stage = "act", loose = true }
	c.dir = flat(c.dir).Magnitude > 0.05 and flat(c.dir).Unit or f.root.CFrame.LookVector
	if full and deed.full then
		local merged = table.clone(deed)
		for k, v in pairs(deed.full) do merged[k] = v end
		c.deed = merged
	end
	c.target = A.aimed(f, c.dir, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, c.deed.r or 1)
	if c.deed.needs and not c.target then return nil end
	as(f, function()
		if c.deed.act then c.deed.act(c) end
		if c.deed.s then A.strike(c) end
	end)
	return c
end

function A.tick(c: Cast)
	local f, t = c.f, FX.now()
	if casts[f] ~= c then return end
	if c.stage == "wait" then
		if not alive(f) or f.state == "stunned" or f.state == "knockdown" or t - c.asked > (c.def.magic and N.WaitSpell or N.WaitBlow) then return A.drop(f, "late") end
		if f.state ~= "idle" or f.blocking then return end
		c.stage = "charge"
		FX.state(f, "casting")
		f.char:SetAttribute("Ability", c.id)
		f.char:SetAttribute("CastMoveMul", c.def.magic and card(f, "WalkingWord") and 1 or N.ChargeWalk)
		FX.speed(f)
	end
	if f.state ~= "casting" then
		c.over = true
		show(f.root.Position, "Drop", { char = f.char, id = c.id })
		return finish(c)
	end
	if c.stage == "charge" then
		if not c.def.magic then return go(c) end
		c.charge = (c.letGo or t) - c.t0
		if c.held and c.charge < N.Full + N.HoldFor then return end
		if t - c.t0 < N.Least then return end
		c.charge = math.max(c.charge, N.Least)
		c.perfect = c.letGo ~= nil and math.abs(c.letGo - c.t0 - N.Full) <= N.Perfect
		if c.perfect then c.charge = math.max(c.charge, N.Full) end
		c.held = false
		go(c)
	elseif c.stage == "sign" and t >= c.till then
		run(c)
	elseif c.stage == "stay" and t >= c.till then
		finish(c)
	end
end

local zoneAt, brimAt = 0, 0
function A.step()
	local t = FX.now()
	acting = nil -- an error inside a deed may have left somebody here
	for i = #soon, 1, -1 do
		if t >= soon[i].at then
			local fn = table.remove(soon, i).fn
			local ok, err = pcall(fn)
			if not ok then warn("[Abilities] " .. tostring(err)) end
		end
	end
	for f, c in pairs(casts) do
		if f.char.Parent then
			local ok, err = pcall(A.tick, c)
			if not ok then
				warn("[Abilities] " .. tostring(err))
				finish(c)
			end
		else
			casts[f] = nil
		end
	end
	for f, s in pairs(arts) do
		if s.heelTill and f.dash and s.heelTill > t then
			for _, g in ipairs(A.near(f, f.root.Position, P.LightningInTheHeel.studs)) do
				if s.heel[g] ~= f.dash then
					s.heel[g] = f.dash
					FX.hurt(g, P.LightningInTheHeel.damage, f, { Ability = "StaticStep" })
				end
			end
		end
	end
	if t < zoneAt then return end
	zoneAt = t + N.Slowly
	if t >= brimAt then
		brimAt = t + 1
		FX.each(function(f: Fighter)
			if not (alive(f) and (f.player or f.cards)) or not card(f, "RunningOver") then return end
			local s, has = art(f), f.char:GetAttribute("Shield") or 0
			if has > (s.brim or 0) or (f.char:GetAttribute("Mana") or 0) < (f.char:GetAttribute("MaxMana") or math.huge) then
				s.brim = has <= (s.brim or 0) and has or nil
				if s.brim and s.brim > 0 then S.setShield(f.char, s.brim, 2.5, nil) end -- what was built stays, but grows no more
				return
			end
			s.brim = math.min(P.RunningOver, has + 1)
			S.setShield(f.char, s.brim, 2.5, nil)
		end)
	end
	for f, list in pairs(mods) do
		if not f.char.Parent then
			mods[f] = nil
		else
			for name, m in pairs(list) do
				if f.state == "dead" or f.state == "downed" and not m.stays then
					A.unmod(f, name, true)
				else
					if m.every and t >= (m.nextAt or 0) then
						m.nextAt = t + m.every
						m.fn(f)
					end
					if t >= m.till and list[name] == m then A.unmod(f, name, false) end
				end
			end
			if next(list) == nil then mods[f] = nil end
		end
	end
	for i = #zones, 1, -1 do
		local z = zones[i]
		local at = z.on and z.on.root.Position or z.at
		if t >= z.till or z.gone or z.on and not alive(z.on) then
			table.remove(zones, i)
			if z.ends and not z.gone then z.ends(z) end
		elseif t >= z.next then
			z.next = t + (z.every or 0.2)
			if z.each then
				for _, g in ipairs(z.width and A.near(z.c.f, at, z.radius) or A.near(z.c.f, at, z.radius)) do
					if z.gone then break end
					if not z.width or math.abs(flat(g.root.Position - at):Dot(Vector3.new(-z.dir.Z, 0, z.dir.X))) <= z.width / 2 + N.Body then as(z.c.f, z.each, g, z) end
				end
			end
			if z.friends then
				FX.each(function(g) if alive(g) and A.friendly(z.c.f, g) and flat(g.root.Position - at).Magnitude <= z.radius then z.friends(g, z) end end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- What CombatServer asks: the cards answer first, then what lies on the fighters
---------------------------------------------------------------------------
-- Fields of a mod: speed, take, takeBlow (weapon blows), deal, regen, dodgeCost (all factors); noDodge, noSprint, noGuard, silent, anchor (no pushes),
-- sturdy (nothing holds them), steady (no stagger or fall from a blow), kindsOnly, stubborn (health stops at 1); nextBlow (with count, damage, only, fn);
-- onHurt(f, by, amount), onParry(f, by, a), onDodge(f, by, into), onBlock(f, by), veil (studs), store (damage waits), every + fn, ends(early), bad / good.
function A.over(cards: any): any
	local out = setmetatable({}, { __index = cards })
	function out.speed(f: Fighter, v: number): number return cards.speed(f, v) * product(f, "speed") end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = cards.damage(f, amount, by, atk, a, blocking)
		local weapon = a ~= nil and a.kind ~= "spell" and a.kind ~= "shock"
		if by then
			local t = FX.now()
			for _, m in pairs(mods[by] or {}) do
				if m.till > t then
					if m.deal and (not m.only or m.only ~= f) then amount *= m.deal end
					if weapon and not blocking and m.nextBlow and (m.only ~= "heavy" or a.kind == "heavy") then amount += type(m.damage) == "function" and m.damage(by, f) or m.damage or 0 end
				end
			end
		end
		for _, m in pairs(mods[f] or {}) do
			if m.till > FX.now() then
				if m.take and (not m.from or m.from == by) then amount *= m.take end
				if weapon and m.takeBlow then amount *= m.takeBlow end
				if m.duel and m.duel ~= by then amount *= m.takeOther end
				if m.halve and alive(m.halve) then
					local mate = m.halve
					local half = amount * 0.5 * 0.9
					amount = half
					A.later(0, function() if alive(mate) then FX.hurt(mate, half, by, { Ill = "Shared" }) end end)
				end
			end
		end
		if a and a.magic and f.player then
			local b = PROG.data(f.player)
			if b and b.abilities[1] and Deck.ById[b.abilities[1]].group == "Godless" then amount *= N.GodlessTakes end
		end
		local store = any(f, "store")
		if store then
			store.sum = (store.sum or 0) + amount
			store.who = by
			return 0
		end
		return amount
	end
	-- a blow that someone was waiting for
	function out.caught(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "catch")
		if not m or a.kind == "spell" or m.test and not m.test(by) then return false end
		A.unmod(f, m.name, true)
		m.cast.landed = 1
		m.catch(by)
		if casts[f] == m.cast then finish(m.cast) end
		return true
	end
	function out.wideGuard(f: Fighter): boolean return any(f, "wideGuard") ~= nil end
	function out.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number return cards.poise(f, amount, by, a, blocking) * product(f, "shaken") end
	function out.setBack(f: Fighter): boolean return A.setBack(f) end
	function out.drop(f: Fighter): boolean return A.drop(f, "guard") end
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		cards.damaged(f, by, before, after)
		local glass = arts[f] and arts[f].glass
		if glass and not f.char:GetAttribute("Shield") then
			arts[f].glass = nil
			if FX.now() < glass.till then
				for _, g in ipairs(A.near(glass.by, f.root.Position, P.GlassShield.studs)) do if g ~= f then FX.hurt(g, P.GlassShield.damage, glass.by, { Ability = "Aegis" }) end end
				show(f.root.Position, "Spark", { at = f.root.Position, id = "Aegis" })
			end
		end
		local lost = before - after
		if lost <= 0 then return end
		local t = FX.now()
		if by and by ~= f then
			fought[f] = fought[f] or setmetatable({}, { __mode = "k" }) :: any
			fought[f][by] = t
		end
		local list = taken[f] or {}
		taken[f] = list
		table.insert(list, { at = t, amount = lost, by = by })
		while list[1] and t - list[1].at > N.Remember do table.remove(list, 1) end
		for _, m in pairs(mods[f] or {}) do if m.onHurt and m.till > t then m.onHurt(f, by, lost) end end
		if by then for _, m in pairs(mods[by] or {}) do if m.onDeal and m.till > t then m.onDeal(by, f, lost) end end end
	end
	function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
		if a.kind ~= "spell" and a.kind ~= "shock" then
			local c = casts[f]
			if c and c.def.magic and not c.more and A.classOf(by) == "Light" and card(by, "CutTheWord") then c.more = P.CutTheWord end
			for name, m in pairs(mods[by] or {}) do
				if m.nextBlow and m.till > FX.now() and (m.only ~= "heavy" or a.kind == "heavy") then
					m.count = (m.count or 1) - 1
					if m.fn then m.fn(by, f, a) end
					if m.count <= 0 then A.unmod(by, name, true) end
				end
			end
		end
		cards.hit(f, by, a, broke)
	end
	function out.swing(f: Fighter, a: any)
		cards.swing(f, a)
		for name, m in pairs(mods[f] or {}) do if m.onSwing then m.onSwing(f, a) end end
	end
	function out.parried(f: Fighter, by: Fighter, a: any)
		cards.parried(f, by, a)
		for _, m in pairs(mods[f] or {}) do if m.onParry and m.till > FX.now() then m.onParry(f, by, a) end end
	end
	function out.dodged(f: Fighter, by: Fighter, into: number)
		cards.dodged(f, by, into)
		for _, m in pairs(mods[f] or {}) do if m.onDodge and m.till > FX.now() then m.onDodge(f, by, into) end end
	end
	function out.blocked(f: Fighter, by: Fighter)
		cards.blocked(f, by)
		for _, m in pairs(mods[f] or {}) do if m.onBlock and m.till > FX.now() then m.onBlock(f, by) end end
	end
	function out.canDodge(f: Fighter): boolean return not any(f, "noDodge") and cards.canDodge(f) end
	function out.canSprint(f: Fighter): boolean return not any(f, "noSprint") and cards.canSprint(f) end
	function out.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
		cost = cards.dodgeCost(f, cost, pay) * product(f, "dodgeCost")
		local free = any(f, "freeDodge")
		if free then
			if pay then A.unmod(f, free.name, true) end
			return 0
		end
		return cost
	end
	function out.noGuard(f: Fighter): boolean return any(f, "noGuard") ~= nil or cards.noGuard(f) end
	function out.pushMul(f: Fighter): number return held(f) and 0 or cards.pushMul(f) end
	function out.onlyPushed(f: Fighter, dir: Vector3): boolean return any(f, "sturdy") ~= nil or any(f, "steady") ~= nil or cards.onlyPushed(f, dir) end
	function out.regen(f: Fighter): number return cards.regen(f) * product(f, "regen") end
	function out.stunFor(f: Fighter, seconds: number, reaction: string?): number
		-- what a parry or a broken guard earns is never taken away
		if reaction ~= "parried" and reaction ~= "guardbreak" and any(f, "sturdy") then return 0 end
		seconds = cards.stunFor(f, seconds, reaction)
		if seconds > 0 and reaction ~= "flinch" and arts[f] and arts[f].signs > 0 then setSigns(f, 0) end
		return seconds
	end
	function out.armored(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "steady")
		if m and (not m.kinds or m.kinds[a.kind]) then
			if m.once then A.unmod(f, m.name, true) end
			return true
		end
		return cards.armored(f, by, a)
	end
	function out.deadly(f: Fighter, by: Fighter?): boolean
		if any(f, "stubborn") then
			f.hum.Health = 1
			return true
		end
		return cards.deadly(f, by)
	end
	CDEEDS = require(ServerScriptService:WaitForChild("CardDeeds"))(A)
	A.CardDeeds = CDEEDS
	local hooks = require(ServerScriptService:WaitForChild("GroupCards"))(A, CDEEDS).over(CDEEDS.over(out))
	hooks = (require(ServerScriptService:WaitForChild("GearCards")) :: any)(A, CDEEDS).over(hooks)
	for _, name in ipairs({ "StanceService", "FearService", "StaminaService", "CampService", "RescueService", "BeastService", "LampService", "FootworkCards", "CookService" }) do -- the body: crouching, fear, running and falling; camps
		local body = require(ServerScriptService:WaitForChild(name) :: any) :: any
		body.bind(A)
		hooks = body.over(hooks)
	end
	return hooks
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function A.bind(fx: any)
	FX = fx
	A.FX = fx
	S.medicine = CARDS.medicine -- Late Medicine: healing waits
	-- what a card does to the ground
	function CARDS.shake(at: Vector3, studs: number, seconds: number)
		show(at, "Quake", { at = at, r = studs, id = "Down" })
		if seconds > 0 then show(at, "Zone", { id = "Down", at = at, radius = studs, time = seconds }) end
	end
	DEEDS = require(ServerScriptService:WaitForChild("AbilityDeeds"))(A)
	A.Deeds = DEEDS
end

local budget: { [Player]: Dict } = {}
local function allow(p: Player): boolean
	local t = os.clock()
	local b = budget[p] or { left = N.Requests, at = t }
	budget[p] = b
	b.left = math.min(N.Requests, b.left + (t - b.at) * N.RequestsPerSecond)
	b.at = t
	if b.left < 1 then return false end
	b.left -= 1
	return true
end
function A.start()
	if remote then return end
	local r = ReplicatedStorage:FindFirstChild("AbilityRemote") or Instance.new("RemoteEvent")
	r.Name = "AbilityRemote"
	r.Parent = ReplicatedStorage
	remote = r :: RemoteEvent
	;(r :: RemoteEvent).OnServerEvent:Connect(function(player: Player, what: unknown, slot: unknown, aim: unknown)
		if not allow(player) then return end
		local f = player.Character and FX.of(player.Character)
		if not f then return end
		if what == "hold" and type(slot) == "number" and C.Abilities.Slots[slot] then
			A.hold(f, slot, aim)
		elseif what == "release" then
			A.release(f, aim)
		elseif what == "card" and type(slot) == "string" then
			CDEEDS.use(f, slot, aim)
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
	RunService.Heartbeat:Connect(A.step)
end

return A
