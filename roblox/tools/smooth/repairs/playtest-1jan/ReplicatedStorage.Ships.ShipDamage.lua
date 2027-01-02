--!strict
-- Purpose: what hits do to a ship: sections, leaks, fire, sails, weak points, crippled, sinking. Pure rules, no instances.
-- Dependencies: ShipConfig.
-- Public: ShipDamage.new(hullId, stats?), .hit(d, hit, t), .weakPoint(d, index, amount, t), .wave(d, slope, bearing, t), .tick(d, dt, t), .strain(d, hull, sails, t), .mend(d), .repair(d, share), .patch(d, hull, sails, mast), .set(d, hull, sails), .flags(d), .mods(d, out).

local ShipConfig = require(script.Parent:WaitForChild("ShipConfig")) :: any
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
	side: number, crippled: boolean,
	mast: boolean, wreck: number, -- the main mast stands; seconds a broken one still hangs alongside
	mastSide: number, creak: number?, -- when the groaning mast gives way
	sinkingAt: number?, stats: { [string]: number },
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
		side = 1, crippled = false, mast = true, wreck = 0, mastSide = 1, sinkingAt = nil, stats = st,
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

local function breakMast(d: Damage)
	-- it falls to the side the blows came from
	d.mast, d.creak, d.wreck, d.mastSide = false, nil, C.MastWreck, d.side
end

-- slowly: eaten away by fire or leaks, not struck.
local function lose(d: Damage, amount: number, t: number, slowly: boolean?)
	d.health = max(0, d.health - amount)
	if not d.crippled and d.health <= d.maxHealth * C.Crippled then
		d.crippled = true
	end
	if d.mast and not ShipConfig.hull(d.hull).rowed and (d.health <= d.maxHealth * C.MastHealth or d.sails <= d.maxSails * C.MastSails) then
		if slowly then
			d.creak = d.creak or t + C.MastCreak -- so that nobody wonders why it falls
		else
			breakMast(d)
		end
	end
	if d.health <= 0 and not d.sinkingAt then
		d.sinkingAt = t
	end
end

-- A boat that is rowed has no cloth to lose.
local function tear(d: Damage, amount: number)
	if not ShipConfig.hull(d.hull).rowed then
		d.sails = max(0, d.sails - amount)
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
	tear(d, (hit.sail or 0) * (1 - cut))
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
	if d.creak and t >= d.creak then
		breakMast(d)
	end
	if not d.crippled then
		d.wreck = max(0, d.wreck - dt) -- a crippled crew has other things to do than cut it loose
	end
	if d.burning > 0 then
		d.burning = max(0, d.burning - dt)
		tear(d, 4 * dt)
		lose(d, 12 * dt, t, true)
	end
	if d.leaks > 0 then
		-- leaks alone cripple a ship but never sink it: the crew can always still fight for it
		local floor = d.maxHealth * C.Crippled * 0.5
		local loss = d.leaks * C.Flood * (d.stats.flood or 1) * dt
		if d.health > floor then
			lose(d, min(loss, d.health - floor), t, true)
		end
	end
end

-- Shares of hull and sails lost to working timbers and overdriven canvas. No blow: it neither ends "out of a fight" nor frightens anyone.
function ShipDamage.strain(d: Damage, hull: number, sails: number, t: number)
	if not d.sinkingAt then
		tear(d, d.maxSails * sails)
		lose(d, d.maxHealth * hull, t, true)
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
	if d.health > d.maxHealth * C.MastHealth and d.sails > d.maxSails * C.MastSails then
		d.mast, d.creak, d.wreck = true, nil, 0
	end
end

-- One step of repairs at sea: a little hull, a little sail, or the new mast. The worst section first, and a fire is put out.
function ShipDamage.patch(d: Damage, hull: number, sails: number, mast: boolean)
	if d.sinkingAt then
		return
	end
	d.health = min(d.maxHealth, d.health + d.maxHealth * hull)
	d.sails = min(d.maxSails, d.sails + d.maxSails * sails)
	if hull > 0 then
		local worst, least = nil :: string?, 1
		for id, v in d.sections do
			if v < least then
				worst, least = id, v
			end
		end
		if worst then
			d.sections[worst] = min(1, least + hull / d.share * 1.6)
		end
		countLeaks(d)
		d.burning = 0
	end
	d.crippled = d.health <= d.maxHealth * C.Crippled
	if mast then
		d.mast, d.creak, d.wreck = true, nil, 0
	end
end

-- How she lies in harbour is how she puts to sea.
function ShipDamage.set(d: Damage, hull: number, sails: number)
	d.health, d.sails = d.maxHealth * clamp(hull, 0.05, 1), d.maxSails * clamp(sails, 0, 1)
	for id in d.sections do
		d.sections[id] = max(clamp(hull, 0, 1), C.LeakFrom)
	end
	countLeaks(d)
	d.crippled = d.health <= d.maxHealth * C.Crippled
	d.mast = ShipConfig.hull(d.hull).rowed or d.health > d.maxHealth * C.MastHealth and d.sails > d.maxSails * C.MastSails
end

-- What everyone can see of it, as one number for the wire: 1 burning, 2 mast gone, 4 the wreck hangs alongside, 8 dead in the water, 16 it fell to port, 32 it groans and will fall.
function ShipDamage.flags(d: Damage): number
	return (d.burning > 0 and 1 or 0) + (d.mast and 0 or 2) + (d.wreck > 0 and 4 or 0) + (d.crippled and 8 or 0) + (d.mastSide < 0 and 16 or 0) + (d.creak and 32 or 0)
end

-- What the damage does to the sailing, for ShipSim's mods.
function ShipDamage.mods(d: Damage, out: { [string]: number })
	out.sails = 0.45 + 0.55 * d.sails / d.maxSails
	local way, list = 1, 0
	if d.crippled then
		way, list = C.CrippledSpeed, C.CrippledList -- she lies over and is as good as dead in the water
	elseif d.wreck > 0 then
		way, list = C.WreckSpeed, C.WreckList -- the broken mast hangs alongside and drags
	elseif not d.mast then
		way = C.MastSpeed
	end
	out.speed = (d.stats.speed or 1) * way
	out.list = -list * (d.mast and d.side or d.mastSide) -- towards the fallen mast
	out.turn = (d.stats.turn or 1) * (0.6 + 0.4 * (d.sections.stern or 1)) * (d.mast and 1 or C.MastTurn)
	out.drag = d.leaks * 0.25
end

return ShipDamage
