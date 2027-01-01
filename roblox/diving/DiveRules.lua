--!strict
-- Purpose: what the water does to a body: breath, cold, pressure, weight, the measure of what is given. Pure numbers, no instances.
-- Dependencies: DiveConfig.
-- Public: way(state, env) and pain(state, env) = what the way up costs in breath and in health; new(vigor), step(state, env, dt) -> harm (share of full health lost), band(depth) -> index, share; limit(kit), kit(counts) -> Kit,
--   drift(depth, load, armour, extra) -> studs/s, tumbled(state), struck(state), heard(heed, inside, safe, effort, lamp, dt) -> heed, kick(state) -> boolean, full(state),
--   way(state, env) -> breath the way up to the air costs from here.

local Config = require((script.Parent :: any):WaitForChild("DiveConfig")) :: any
local B, P, C, W, G = Config.Breath, Config.Pressure, Config.Cold, Config.Weight, Config.Guard

export type Kit = { press: number, cold: number, pry: number }
export type Env = {
	under: boolean, -- the mouth is under water
	wet: boolean, -- any of the body is
	depth: number, -- under the still water
	effort: number, -- 0 still, 1 swimming, 2 strong strokes
	region: string, night: boolean, byShip: boolean,
	kit: Kit,
	breath: number, cold: number, press: number, -- the goddess's boons, 1 = unchanged
	extra: number, -- finds taken past what is given
}
export type State = {
	breath: number, vigor: number, cold: number,
	greased: number, wort: number, -- seconds left
	hardy: number?, -- [ElysiumCards] a card slows the cold down
	squeezed: number, -- studs too deep
	still: number?, -- [ElysiumJobPerks] a perk makes still lungs use less
	lungs: number?, -- [ElysiumAbilities] a card makes the breath last longer
}

local Rules = {}

function Rules.new(vigor: number): State
	return { breath = math.min(B.Most, B.Full + vigor * B.PerVigor), vigor = vigor, cold = 0, greased = 0, wort = 0, squeezed = 0 }
end

local function numb(s: State): number
	return math.clamp((s.cold - C.Numb) / (1 - C.Numb), 0, 1)
end

function Rules.full(s: State): number
	local most = math.min(B.Most, B.Full + s.vigor * B.PerVigor) * (s.lungs or 1) -- [ElysiumAbilities]
	if s.wort > 0 then
		most += Config.Use.Lungwort.breath
	end
	return most * (1 + (C.NumbBreath - 1) * numb(s))
end

function Rules.speed(s: State): number
	return 1 + (C.NumbSpeed - 1) * numb(s)
end

-- Which water this is, and how far into it, 0..1.
function Rules.band(depth: number): (number, number)
	local bands = Config.Bands
	for i = #bands, 1, -1 do
		if depth >= bands[i].from then
			local after = bands[i + 1]
			return i, if after then (depth - bands[i].from) / (after.from - bands[i].from) else 1
		end
	end
	return 1, 0
end

-- The best of what the pack holds.
function Rules.kit(has: (string) -> boolean): Kit
	local kit = { press = 0, cold = 1, pry = 1 }
	for id, gives in Config.Kit :: { [string]: any } do
		if has(id) then
			kit.press = math.max(kit.press, gives.press or 0)
			kit.cold = math.min(kit.cold, gives.cold or 1)
			kit.pry = math.min(kit.pry, gives.pry or 1)
		end
	end
	return kit
end

function Rules.limit(kit: Kit, boon: number): number
	return (P.Limit + kit.press) / boon
end

function Rules.step(s: State, env: Env, dt: number): number
	local harm = 0
	s.greased, s.wort = math.max(0, s.greased - dt), math.max(0, s.wort - dt)

	if env.wet then
		local seconds = (C.Seconds :: { [string]: number })[env.region] or 400
		local rate = (1 + math.max(0, env.depth) / C.Depth) / seconds * env.kit.cold * env.cold * (s.hardy or 1) -- [ElysiumCards]
		rate *= if env.night then C.Night else 1
		rate *= if s.greased > 0 then Config.Use.GooseGrease.cold else 1
		rate *= Config.Given.Cold ^ env.extra
		s.cold = math.min(1, s.cold + rate * dt)
		if s.cold >= 1 then
			harm += C.Hurt * dt
		end
	else
		s.cold = math.max(0, s.cold - dt / C.Warm)
	end

	local full = Rules.full(s)
	s.squeezed = if env.under then math.max(0, env.depth - Rules.limit(env.kit, env.press)) else 0
	if env.under then
		local rate = if env.effort >= 2 then B.Strong elseif env.effort >= 1 then B.Swim else B.Idle * (s.still or 1) -- [ElysiumJobPerks]
		rate *= env.breath * 2 ^ (s.squeezed / P.Breath)
		s.breath = math.min(s.breath, full) - rate * dt
		if s.breath <= 0 then
			s.breath = 0
			harm += B.Drown * dt
		end
		if s.squeezed > P.HurtFrom then
			harm += P.Hurt * dt
		end
	else
		s.breath = math.min(full, s.breath + full / (if env.byShip then B.RefillByShip else B.Refill) * dt)
	end
	return harm
end

-- What the straight way up costs, in seconds of breath, with quiet strokes. Deep down that is far more than the clock says, because every breath is shorter there.
function Rules.way(s: State, env: Env): number
	local limit, speed = Rules.limit(env.kit, env.press), Config.Move.Under * Rules.speed(s)
	local near = math.min(env.depth, limit)
	local squeezed = env.depth - near
	local deep = if squeezed > 0 then P.Breath / math.log(2) * (2 ^ (squeezed / P.Breath) - 1) else 0
	return (near + deep) / speed * B.Swim * env.breath
end

-- What the straight way up still costs a crushed chest, as a share of full health.
function Rules.pain(s: State, env: Env): number
	local over = env.depth - Rules.limit(env.kit, env.press) - P.HurtFrom
	return math.max(0, over) / (Config.Move.Under * Rules.speed(s)) * P.Hurt
end

-- Falling (below 0) or rising of a body that does nothing.
function Rules.drift(depth: number, load: number, armour: number, extra: number): number
	local up = if depth < W.Even then W.Rise * (1 - depth / W.Even) else -W.Sink * math.min(1, (depth - W.Even) / W.Even)
	up -= W.Armour * math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	up -= W.Pack * math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1.5)
	return up - Config.Given.Pull * extra
end

-- Share of speed left under that weight.
function Rules.burden(load: number, armour: number): number
	local a = math.clamp((armour - W.ArmourFrom) / (W.ArmourFull - W.ArmourFrom), 0, 1)
	local p = math.clamp((load - W.PackFrom) / (1 - W.PackFrom), 0, 1)
	return 1 - W.Slow * math.max(a, p)
end

function Rules.tumbled(s: State)
	s.breath = math.max(0, s.breath - B.Tumbled)
end

-- How much the leviathan of a place has heard, after dt more. inside = in the place she holds; safe = in air under a roof, where she can't reach.
function Rules.heard(heed: number, inside: boolean, safe: boolean, effort: number, lamp: boolean, dt: number): number
	local rate = if not inside then -G.Out elseif safe or effort <= 0 then -G.Still elseif effort >= 2 then G.Strong else G.Swim
	if inside and lamp and not safe then
		rate += G.Lamp
	end
	return math.clamp(heed + rate * dt, 0, 1)
end

function Rules.struck(s: State)
	s.breath = math.max(0, s.breath - B.Struck)
end

function Rules.kick(s: State): boolean
	if s.breath <= B.Kick then
		return false
	end
	s.breath -= B.Kick
	return true
end

return Rules
