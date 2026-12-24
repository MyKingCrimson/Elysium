--!strict
-- Purpose: what hits do to a ship: sections, leaks, fire, sails, weak points, crippled, sinking. Pure rules, no instances.
-- Dependencies: ShipConfig.
-- Public: ShipDamage.new(hullId, stats?), .hit(d, hit, t), .weakPoint(d, index, amount, t), .wave(d, slope, bearing, t), .tick(d, dt, t), .mend(d), .repair(d, share), .mods(d).

local ShipConfig = require("./ShipConfig")
local C = ShipConfig.Combat

local clamp, max, min = math.clamp, math.max, math.min

export type Hit = {
	amount: number, kind: string, -- bolt, fire, harpoon, ram, grip, tail, jaw, wave
	section: string?, brace: number?, sail: number?, burn: number?,
	side: number?, -- 1 = struck on starboard, -1 on port
}
export type Damage = {
	hull: string, health: number, maxHealth: number, sails: number, maxSails: number,
	sections: { [string]: number }, share: number, leaks: number, burning: number,
	openUntil: number, volley: number, volleyAt: number, lastHit: number,
	side: number, crippled: boolean, sinkingAt: number?, stats: { [string]: number },
}

-- how much a brace takes off, as a share of BraceCut
local BRACED: { [string]: number } = { bolt = 1, fire = 0.5, harpoon = 0, ram = 0.8, grip = 0, tail = 1, jaw = 0.4, wave = 1.2 }

local ShipDamage = {}

function ShipDamage.new(hullId: string, stats: { [string]: number }?): Damage
	local hull = ShipConfig.hull(hullId)
	local st: { [string]: number } = stats or {}
	local health = hull.hullHealth * (st.hullHealth or 1)
	local sails = hull.sailHealth * (st.sailHealth or 1)
	local sections = {}
	for _, box in hull.sections do
		sections[box.id] = 1
	end
	return {
		hull = hullId, health = health, maxHealth = health, sails = sails, maxSails = sails,
		sections = sections, share = 1.6 / #hull.sections, leaks = 0, burning = 0,
		openUntil = 0, volley = 0, volleyAt = -10, lastHit = -1000,
		side = 1, crippled = false, sinkingAt = nil, stats = st,
	}
end

local function countLeaks(d: Damage)
	d.leaks = 0
	for _, share in d.sections do
		if share < C.LeakFrom then
			d.leaks += 1
		end
	end
end

local function lose(d: Damage, amount: number, t: number)
	d.health = max(0, d.health - amount)
	if not d.crippled and d.health <= d.maxHealth * C.Crippled then
		d.crippled = true
	end
	if d.health <= 0 and not d.sinkingAt then
		d.sinkingAt = t
	end
end

-- Returns the damage really taken.
function ShipDamage.hit(d: Damage, hit: Hit, t: number): number
	if d.sinkingAt then
		return 0
	end
	local cut = clamp(C.BraceCut * (BRACED[hit.kind] or 1) * (hit.brace or 0) * (d.stats.brace or 1), 0, 0.92)
	local taken = max(0, hit.amount) * (1 - cut)
	local section = hit.section
	if section and d.sections[section] then
		d.sections[section] = max(0, d.sections[section] - taken / (d.maxHealth * d.share))
		countLeaks(d)
	end
	d.sails = max(0, d.sails - (hit.sail or 0) * (1 - cut))
	d.burning = max(d.burning, hit.burn or 0)
	d.lastHit = t
	if hit.side and hit.side ~= 0 then
		d.side = hit.side
	end
	if hit.kind == "bolt" then
		-- several bolts of one volley together tear the planking open: a weak point shows
		if t - d.volleyAt > 1.2 then
			d.volley = 0
		end
		d.volleyAt = t
		d.volley += taken
		if d.volley > d.maxHealth * 0.06 then
			d.openUntil = t + C.WeakPointOpen
		end
	end
	lose(d, taken, t)
	return taken
end

function ShipDamage.weakPoint(d: Damage, amount: number, t: number): number
	if d.sinkingAt or t > d.openUntil then
		return 0
	end
	local taken = amount * C.WeakPointFactor
	lose(d, taken, t)
	d.lastHit = t
	return taken
end

-- A breaking wave. bearing: 0 = on the bow or stern, 1 = square on the side. Taken bow on, it only soaks the crew.
function ShipDamage.wave(d: Damage, slope: number, bearing: number, brace: number, t: number): number
	local over = slope * bearing - C.WaveFrom
	if over <= 0 then
		return 0
	end
	return ShipDamage.hit(d, { amount = C.WaveDamage * min(over / 0.3, 1.5) * (d.stats.waveDamage or 1), kind = "wave", brace = brace }, t)
end

-- closing: studs/s along the line between the ships. Returns damage to the target, damage to the rammer.
function ShipDamage.ram(closing: number, ramStat: number): (number, number)
	local over = max(0, closing - C.RamFrom)
	local dealt = over * C.RamFactor * 4 * ramStat
	return dealt, dealt * C.RamSelf / ramStat
end

function ShipDamage.tick(d: Damage, dt: number, t: number)
	if d.sinkingAt then
		return
	end
	if d.burning > 0 then
		d.burning = max(0, d.burning - dt)
		lose(d, 12 * dt, t)
		d.sails = max(0, d.sails - 4 * dt)
	end
	if d.leaks > 0 then
		-- leaks alone cripple a ship but never sink it: the crew can always still fight for it
		local floor = d.maxHealth * C.Crippled * 0.5
		local loss = d.leaks * C.Flood * (d.stats.flood or 1) * dt
		if d.health > floor then
			lose(d, min(loss, d.health - floor), t)
		end
	end
end

-- Closes the leaks without healing the hull.
function ShipDamage.mend(d: Damage)
	for id, share in d.sections do
		d.sections[id] = max(share, C.LeakFrom)
	end
	countLeaks(d)
end

function ShipDamage.repair(d: Damage, share: number)
	if d.sinkingAt then
		return
	end
	d.health = min(d.maxHealth, d.health + d.maxHealth * share)
	d.sails = min(d.maxSails, d.sails + d.maxSails * share)
	for id, v in d.sections do
		d.sections[id] = min(1, v + share)
	end
	countLeaks(d)
	d.burning = 0
	d.crippled = d.health <= d.maxHealth * C.Crippled
end

-- What the damage does to the sailing, for ShipSim's mods.
function ShipDamage.mods(d: Damage, out: { [string]: number })
	out.sails = 0.45 + 0.55 * d.sails / d.maxSails
	-- crippled: her mast is over the side, she lies over and is as good as dead in the water
	out.speed = (d.stats.speed or 1) * (d.crippled and C.CrippledSpeed or 1)
	out.list = d.crippled and -C.CrippledList * d.side or 0 -- towards the side that was hit last
	out.turn = (d.stats.turn or 1) * (0.6 + 0.4 * (d.sections.stern or 1))
	out.drag = d.leaks * 0.25
end

return ShipDamage
