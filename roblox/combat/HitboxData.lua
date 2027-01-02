--!strict
-- Purpose: what every attack hits and when: shape, size, contact frames, and the pauses that leave time for a parry. One table for all threads.
-- Dependencies: none (numbers only). Rules in words: HITBOX-RULES.md.
-- Public: Time, Weapons[weapon], Strings[weapon], Body, Margin, bodyGap(segDist, cf, scale, stance, p0, p1), radius(weapon, src), opens(weapon, step, count),
--   last(now, weapon, step, count), wait(last, now, startup, weapon, step, count), startup(row), sight(row), gap(row, next).

-- A weapon's blow. Frames at 60 a second: travel (into the raised pose), pause (held), active (contact, the only frames that wound), recovery.
-- src: what wounds (Kinematics.striker): the blade when nil, else a limb or the shaft's other end ("Butt"); at: how far into the contact frames it lands (nil: the middle).
export type Row = { id: string, travel: number, pause: number, active: number, recovery: number, src: string?, at: number? }
export type Weapon = { radius: number, light: { Row }, heavy: Row, crit: { Row } }

local HitboxData = {}
local LIMBS = { RFist = true, LFist = true, RFoot = true, LFoot = true, RKnee = true, LKnee = true, RElbow = true, LElbow = true, Head = true, Shoulder = true }

-- Every number a person's eyes and hands ask for.
HitboxData.Time = {
	Sight = 18, -- frames the raised pose of a blow that opens a string is seen before it lands, at least: 0.25 s to react and 3 frames to spare
	Quick = 22, -- frames between the contacts of two blows inside a string, at least: 18 of flinch, then the guard can still come up
	Pause = 48, -- frames between the contacts of the last blow of a string and the first of the next, at least: 18 of flinch, 0.25 s to react, and time to choose
	Ending = 66, -- the same after the last blow of the chain, at least
	Limb = 0.4, -- half the width of a fist, foot, knee, elbow or shoulder that strikes
}

HitboxData.Weapons = {
	Dagger = {
		radius = 0.12,
		light = {
			{ id = "1 Stab", travel = 8, pause = 17, active = 3, recovery = 7 },
			{ id = "2 Backhand", travel = 7, pause = 5, active = 3, recovery = 7 },
			{ id = "3 Rising stab", travel = 7, pause = 5, active = 3, recovery = 15 },
			{ id = "4 Long stab", travel = 10, pause = 24, active = 3, recovery = 7 },
			{ id = "5 Push kick", travel = 9, pause = 5, active = 4, recovery = 40, src = "RFoot" },
		},
		heavy = { id = "Heavy Thrust", travel = 14, pause = 16, active = 4, recovery = 26 },
		crit = { { id = "Critical Slip", travel = 18, pause = 18, active = 4, recovery = 6 }, { id = "Critical Stick", travel = 0.5, pause = 0.5, active = 4, recovery = 36 } },
	},
	Katana = {
		radius = 0.1,
		light = {
			{ id = "1 Kesa", travel = 11, pause = 26, active = 3, recovery = 7 },
			{ id = "2 Return", travel = 7, pause = 5, active = 3, recovery = 19 },
			{ id = "3 Flat", travel = 10, pause = 26, active = 4, recovery = 6 },
			{ id = "4 Thrust", travel = 8, pause = 5, active = 3, recovery = 42, at = 0.7 },
		},
		heavy = { id = "Heavy Jodan", travel = 15, pause = 18, active = 5, recovery = 30 },
		crit = { { id = "Critical The draw", travel = 22, pause = 22, active = 5, recovery = 40 } },
	},
	Greatsword = {
		radius = 0.18,
		light = {
			{ id = "1 Sweep", travel = 18, pause = 20, active = 5, recovery = 18 },
			{ id = "2 Return", travel = 11, pause = 30, active = 6, recovery = 12 },
			{ id = "3 Fall", travel = 13, pause = 7, active = 7, recovery = 50 },
		},
		heavy = { id = "Heavy Pendulum", travel = 18, pause = 20, active = 8, recovery = 38, at = 0.55 },
		crit = { { id = "Critical Mowing circle", travel = 20, pause = 20, active = 14, recovery = 7, at = 0.16 }, { id = "Critical Fall", travel = 6, pause = 16, active = 6, recovery = 46 } },
	},
	Sword = {
		radius = 0.17,
		light = {
			{ id = "1 Shoulder cut", travel = 10, pause = 18, active = 3, recovery = 8 },
			{ id = "2 Rising cut", travel = 8, pause = 6, active = 3, recovery = 16 },
			{ id = "3 Falling cut", travel = 11, pause = 24, active = 4, recovery = 8 },
			{ id = "4 Thrust", travel = 8, pause = 5, active = 3, recovery = 42, at = 0.7 },
		},
		heavy = { id = "Heavy From the tail", travel = 16, pause = 18, active = 5, recovery = 32 },
		crit = { { id = "Critical Wrath cut", travel = 20, pause = 20, active = 5, recovery = 38 } },
	},
	Spear = {
		radius = 0.17,
		light = {
			{ id = "1 Long thrust", travel = 13, pause = 20, active = 3, recovery = 11, at = 0.7 },
			{ id = "2 High thrust", travel = 11, pause = 9, active = 3, recovery = 20, at = 0.7 },
			{ id = "3 Shove", travel = 13, pause = 26, active = 5, recovery = 41, src = "Butt" },
		},
		heavy = { id = "Heavy Over the rim", travel = 17, pause = 20, active = 4, recovery = 34, at = 0.7 },
		crit = { { id = "Critical Pin", travel = 20, pause = 22, active = 5, recovery = 46, at = 0.7 } },
	},
	Rapier = {
		radius = 0.1,
		light = {
			{ id = "1 Thrust", travel = 9, pause = 17, active = 3, recovery = 7, at = 0.7 },
			{ id = "2 Under the guard", travel = 7, pause = 6, active = 3, recovery = 7, at = 0.7 },
			{ id = "3 Whip cut", travel = 7, pause = 7, active = 3, recovery = 15 },
			{ id = "4 Long lunge", travel = 13, pause = 26, active = 4, recovery = 44, at = 0.7 },
		},
		heavy = { id = "Heavy From above", travel = 15, pause = 18, active = 4, recovery = 34, at = 0.7 },
		crit = { { id = "Critical The salute", travel = 20, pause = 22, active = 4, recovery = 44, at = 0.7 } },
	},
	Longsword = {
		radius = 0.15,
		light = {
			{ id = "1 Wrath cut", travel = 12, pause = 18, active = 4, recovery = 9 },
			{ id = "2 Thwart cut", travel = 9, pause = 7, active = 4, recovery = 15 },
			{ id = "3 Ox thrust", travel = 12, pause = 26, active = 3, recovery = 8, at = 0.7 },
			{ id = "4 Rising cut", travel = 9, pause = 8, active = 4, recovery = 16 },
			{ id = "5 Parting blow", travel = 12, pause = 26, active = 4, recovery = 46 },
		},
		heavy = { id = "Heavy From the left tail", travel = 17, pause = 19, active = 6, recovery = 36 },
		crit = { { id = "Critical Winding thrust", travel = 20, pause = 20, active = 4, recovery = 8, at = 0.7 }, { id = "Critical Crown cut", travel = 13, pause = 13, active = 6, recovery = 44 } },
	},
	Mace = {
		radius = 0.35,
		light = {
			{ id = "1 Shoulder blow", travel = 12, pause = 20, active = 4, recovery = 22 },
			{ id = "2 Backswing", travel = 12, pause = 22, active = 4, recovery = 10 },
			{ id = "3 Rising blow", travel = 10, pause = 8, active = 4, recovery = 18 },
			{ id = "4 Crown blow", travel = 14, pause = 25, active = 5, recovery = 50 },
		},
		heavy = { id = "Heavy Bell swing", travel = 18, pause = 20, active = 6, recovery = 38 },
		crit = { { id = "Critical Knee", travel = 18, pause = 20, active = 4, recovery = 8 }, { id = "Critical Crown", travel = 13, pause = 13, active = 5, recovery = 46 } },
	},
	Sabre = {
		radius = 0.13,
		light = {
			{ id = "1 Riding cut", travel = 10, pause = 18, active = 3, recovery = 20 },
			{ id = "2 Backhand", travel = 11, pause = 23, active = 3, recovery = 9 },
			{ id = "3 Level cut", travel = 8, pause = 6, active = 3, recovery = 8 },
			{ id = "4 Wheel", travel = 8, pause = 7, active = 4, recovery = 44 },
		},
		heavy = { id = "Heavy At the gallop", travel = 16, pause = 18, active = 5, recovery = 36 },
		crit = { { id = "Critical Charge", travel = 20, pause = 20, active = 4, recovery = 8 }, { id = "Critical Second wheel", travel = 8, pause = 8, active = 4, recovery = 42 } },
	},
	Greataxe = {
		radius = 0.4,
		light = {
			{ id = "1 Shoulder chop", travel = 14, pause = 22, active = 5, recovery = 22 },
			{ id = "2 Reaping hook", travel = 13, pause = 26, active = 5, recovery = 22 },
			{ id = "3 Waist chop", travel = 13, pause = 27, active = 5, recovery = 14 },
			{ id = "4 Splitting blow", travel = 14, pause = 8, active = 6, recovery = 54 },
		},
		heavy = { id = "Heavy Felling cut", travel = 18, pause = 21, active = 6, recovery = 40 },
		crit = { { id = "Critical Up from the mud", travel = 21, pause = 22, active = 7, recovery = 48 } },
	},
	Bo = {
		radius = 0.17,
		light = {
			{ id = "1 Long end", travel = 10, pause = 18, active = 3, recovery = 8 },
			{ id = "2 Short end", travel = 8, pause = 7, active = 3, recovery = 8, src = "Butt" },
			{ id = "3 Over the top", travel = 8, pause = 7, active = 4, recovery = 18 },
			{ id = "4 Shin sweep", travel = 11, pause = 23, active = 3, recovery = 9 },
			{ id = "5 Thrust", travel = 8, pause = 6, active = 3, recovery = 45, at = 0.7 },
		},
		heavy = { id = "Heavy Roof beam", travel = 16, pause = 18, active = 5, recovery = 36 },
		crit = { { id = "Critical From the ground", travel = 18, pause = 20, active = 4, recovery = 8, src = "Butt" }, { id = "Critical Falling beam", travel = 12, pause = 12, active = 5, recovery = 46 } },
	},
	-- (second group of the later weapons: not in the first installer)
	Battleaxe = {
		radius = 0.6,
		light = {
			{ id = "1 Gut ripper", travel = 13, pause = 22, active = 5, recovery = 22 },
			{ id = "2 Skull chop", travel = 13, pause = 26, active = 5, recovery = 12 },
			{ id = "3 Backhand", travel = 11, pause = 9, active = 5, recovery = 12 },
			{ id = "4 Into the ground", travel = 13, pause = 9, active = 6, recovery = 50 },
		},
		heavy = { id = "Heavy Shoulder first", travel = 17, pause = 20, active = 6, recovery = 40 },
		crit = { { id = "Critical Up through him", travel = 18, pause = 21, active = 5, recovery = 9 }, { id = "Critical Down the same road", travel = 12, pause = 12, active = 6, recovery = 48 } },
	},
	Qiang = {
		radius = 0.17,
		light = {
			{ id = "1 Out of the ring", travel = 12, pause = 18, active = 3, recovery = 8, at = 0.7 },
			{ id = "2 Butt from below", travel = 10, pause = 8, active = 3, recovery = 18, src = "Butt" },
			{ id = "3 Falling shaft", travel = 12, pause = 24, active = 4, recovery = 9 },
			{ id = "4 The dragon lifts its head", travel = 9, pause = 7, active = 3, recovery = 45, at = 0.7 },
		},
		heavy = { id = "Heavy Back turned", travel = 19, pause = 19, active = 4, recovery = 38, at = 0.7 },
		crit = { { id = "Critical Iron broom", travel = 18, pause = 20, active = 4, recovery = 8 }, { id = "Critical Nine suns", travel = 12, pause = 12, active = 4, recovery = 46, at = 0.7 } },
	},
	Moonglaive = {
		radius = 0.3,
		light = {
			{ id = "1 Waxing", travel = 13, pause = 19, active = 4, recovery = 10 },
			{ id = "2 Quarter moon", travel = 11, pause = 9, active = 4, recovery = 10 },
			{ id = "3 Waning", travel = 11, pause = 9, active = 4, recovery = 22 },
			{ id = "4 Gibbous", travel = 13, pause = 25, active = 4, recovery = 48 },
		},
		heavy = { id = "Heavy Full moon", travel = 17, pause = 20, active = 5, recovery = 38 },
		crit = { { id = "Critical New moon", travel = 19, pause = 21, active = 4, recovery = 9 }, { id = "Critical The moon falls", travel = 12, pause = 13, active = 5, recovery = 46 } },
	},
} :: { [string]: Weapon }

-- The light chain of every weapon: how many blows each quick string has. Between two strings lies the pause in which the defender parries, after the last one the
-- chain is over. quick, pause, ending: frames between two contacts, at least. The type sets the measure, the weapon its own turn of it. (Proposed, but for the rule itself.)
export type Chain = { strings: { number }, quick: number, pause: number, ending: number }
local function chain(strings: { number }, quick: number, pause: number, ending: number): Chain
	return { strings = strings, quick = quick, pause = pause, ending = ending }
end
HitboxData.Strings = {
	Dagger = chain({ 3, 2 }, 22, 52, 66), Karambit = chain({ 2, 3 }, 22, 50, 66),
	Sword = chain({ 2, 2 }, 25, 54, 72), Rapier = chain({ 3, 1 }, 23, 54, 70), Katana = chain({ 2, 2 }, 22, 58, 74), Sabre = chain({ 1, 3 }, 24, 52, 72), Gladius = chain({ 2, 2 }, 22, 48, 66),
	Longsword = chain({ 2, 2, 1 }, 27, 56, 78), Greatsword = chain({ 1, 2 }, 37, 64, 92), Twinsun = chain({ 2, 2 }, 34, 64, 90),
	Spear = chain({ 2, 1 }, 34, 62, 78), Qiang = chain({ 2, 2 }, 28, 54, 74), Hoplite = chain({ 1, 3 }, 26, 54, 74), Moonglaive = chain({ 3, 1 }, 34, 60, 82), Bo = chain({ 3, 2 }, 24, 54, 74),
	Greataxe = chain({ 1, 1, 2 }, 38, 64, 94), Battleaxe = chain({ 1, 3 }, 37, 62, 88), VikingAxe = chain({ 2, 2 }, 28, 56, 78), Mace = chain({ 1, 2, 1 }, 32, 60, 84),
	Kali = chain({ 4, 1 }, 22, 54, 70), TwinBlades = chain({ 2, 4 }, 22, 56, 76), Fists = chain({ 3, 1 }, 22, 50, 66),
} :: { [string]: Chain }

-- What a blow has to reach: somebody of ordinary size, seen from the HumanoidRootPart (feet at -3, crown at 2.1). Arms and weapon do not count.
export type Part = { from: Vector3, to: Vector3, radius: number }
local V3 = Vector3.new
HitboxData.Body = {
	stand = {
		{ from = V3(0, 1.4, 0), to = V3(0, 1.5, 0), radius = 0.6 }, -- head
		{ from = V3(-0.3, 0.2, 0), to = V3(0.3, 0.2, 0), radius = 0.75 }, -- chest and hips
		{ from = V3(0, -0.8, 0), to = V3(0, -2.2, 0), radius = 0.8 }, -- legs
	},
	low = { { from = V3(0, -0.5, 0), to = V3(0, -2.2, 0), radius = 0.8 } }, -- a slide under the blow
	lying = { { from = V3(0, -1.4, 0), to = V3(0, -2.7, 0), radius = 2.1 } }, -- which way somebody fell is not known to the server
} :: { [string]: { Part } }
HitboxData.Margin = 0.2 -- studs added all round: between two reports of a moving body its true place is uncertain by about this much
-- Somebody who stands inside the blade (two chests meet at 1 stud, the hilt is further out than that): the forearm and the hilt strike as well.
-- Range: studs between the two roots, over the ground; Ahead: the least share of that which lies straight ahead; Same: nearer than this there is no direction.
HitboxData.Close = { Range = 1.8, Ahead = 0.5, Same = 0.6 }

-- How near the line p0 p1 comes to a body at `cf`; 0 or less: it touches. segDist: Kinematics.segDist.
function HitboxData.bodyGap(segDist: any, cf: CFrame, scale: number, stance: string, p0: Vector3, p1: Vector3): number
	local least = math.huge
	for _, part in HitboxData.Body[stance] do
		local d = segDist(p0, p1, cf * (part.from * scale), cf * (part.to * scale))
		least = math.min(least, d - part.radius * scale)
	end
	return least - HitboxData.Margin
end

-- Half the width of what strikes, for the weapons without a style of their own yet: a blade or stick, and the thick heads.
local PLAIN = 0.15
local HEADS: { [string]: number } = { Mace = 0.35, Fists = 0 }

-- half the width of what strikes
function HitboxData.radius(weapon: string?, src: string?): number
	if src and LIMBS[src] then return HitboxData.Time.Limb end
	local w = weapon and HitboxData.Weapons[weapon]
	return if w then w.radius else HEADS[weapon or ""] or PLAIN
end

local function contact(row: Row): number return row.active * (row.at or 0.5) end
-- frames from the button to the first frame that wounds
function HitboxData.startup(row: Row): number return row.travel + row.pause end
-- frames the raised pose is seen before the blow lands
function HitboxData.sight(row: Row): number return row.pause + contact(row) end
-- frames between the contacts of one blow and the next in the string
function HitboxData.gap(row: Row, next: Row): number return row.active - contact(row) + row.recovery + next.travel + next.pause + contact(next) end

-- For a moveset with another number of blows than the table expects (today's katana has five, its new style four): the same rule, a pause in the middle.
local PLAIN_CHAINS: { { number } } = { { 1 }, { 1, 1 }, { 1, 2 }, { 2, 2 }, { 2, 3 }, { 3, 3 } }
local OTHER = chain({ 2, 2 }, 26, 56, 76)

-- Does this blow begin a string? Then the pause lies before it. count: how many light blows the moveset has.
function HitboxData.opens(weapon: string, step: number, count: number): boolean
	local strings = (HitboxData.Strings[weapon] or OTHER).strings
	local sum = 0
	for _, n in strings do sum += n end
	if sum ~= count then strings = PLAIN_CHAINS[count] or OTHER.strings end
	local first = 1
	for _, n in strings do
		if step == first then return true end
		first += n
	end
	return step >= first
end

-- What a light contact leaves behind. step: its place in the chain, nil for a blow out of a run or a jump.
export type Last = { at: number, weapon: string, step: number?, ended: boolean }
function HitboxData.last(now: number, weapon: string, step: number?, count: number): Last
	return { at = now, weapon = weapon, step = step, ended = step ~= nil and step >= count }
end

-- Seconds a light blow has to wait before it may start (0: now). startup: seconds until it wounds.
-- Only the next blow of the same string may follow quickly. Whatever else is done (cancel, dash, jump, feint, another weapon, starting again), the pause is owed.
function HitboxData.wait(last: Last?, now: number, startup: number, weapon: string, step: number?, count: number): number
	if not last then return 0 end
	local rhythm = HitboxData.Strings[last.weapon] or OTHER
	local owed = rhythm.pause
	if last.ended then
		owed = rhythm.ending
	elseif weapon == last.weapon and step and last.step and step == last.step + 1 and not HitboxData.opens(weapon, step, count) then
		owed = rhythm.quick
	end
	return math.max(0, last.at + owed / 60 - (now + startup))
end

return HitboxData
