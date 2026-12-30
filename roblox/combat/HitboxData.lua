--!strict
-- Purpose: what every attack hits and when: shape, size, contact frames, and the pauses that leave time for a parry. One table for all threads.
-- Dependencies: none (numbers only). Rules in words: HITBOX-RULES.md.
-- Public: Time, Weapons[weapon], Body, Margin, bodyGap(segDist, cf, scale, stance, p0, p1), radius(weapon, src), wait(last, now, startup, weapon), startup(row), sight(row), gap(row, next).

-- A weapon's blow. Frames at 60 a second: travel (into the raised pose), pause (held), active (contact, the only frames that wound), recovery.
-- src: what wounds (Kinematics.striker): the blade when nil, else a limb; at: how far into the contact frames it lands (nil: the middle).
export type Row = { id: string, travel: number, pause: number, active: number, recovery: number, src: string?, at: number? }
export type Weapon = { radius: number, light: { Row }, heavy: Row, crit: { Row } }

local HitboxData = {}
local LIMBS = { RFist = true, LFist = true, RFoot = true, LFoot = true, RKnee = true, LKnee = true, RElbow = true, LElbow = true, Head = true, Shoulder = true }

-- Every number a person's eyes and hands ask for.
HitboxData.Time = {
	Sight = 18, -- frames a light blow's raised pose is seen before it lands, at least: 0.25 s to react and 3 frames to spare
	Gap = 38, -- frames between the contacts of two light blows, at least, whatever is pressed or cancelled in between: 0.3 s of flinch and time to act
	Limb = 0.4, -- half the width of a fist, foot, knee, elbow or shoulder that strikes
}

HitboxData.Weapons = {
	Dagger = {
		radius = 0.12,
		light = {
			{ id = "1 Stab", travel = 8, pause = 17, active = 3, recovery = 14 },
			{ id = "2 Backhand", travel = 8, pause = 17, active = 3, recovery = 12 },
			{ id = "3 Rising stab", travel = 8, pause = 17, active = 3, recovery = 12 },
			{ id = "4 Push kick", travel = 10, pause = 18, active = 4, recovery = 30, src = "RFoot" },
		},
		heavy = { id = "Heavy Thrust", travel = 14, pause = 16, active = 4, recovery = 26 },
		crit = { { id = "Critical Slip", travel = 18, pause = 18, active = 4, recovery = 6 }, { id = "Critical Stick", travel = 0.5, pause = 0.5, active = 4, recovery = 36 } },
	},
	Katana = {
		radius = 0.1,
		light = {
			{ id = "1 Kesa", travel = 11, pause = 18, active = 3, recovery = 18 },
			{ id = "2 Return", travel = 7, pause = 18, active = 3, recovery = 15 },
			{ id = "3 Flat", travel = 7, pause = 18, active = 4, recovery = 15 },
			{ id = "4 Thrust", travel = 7, pause = 18, active = 3, recovery = 15, at = 0.7 },
			{ id = "5 Draw", travel = 12, pause = 20, active = 5, recovery = 40, at = 0.6 },
		},
		heavy = { id = "Heavy Jodan", travel = 15, pause = 18, active = 5, recovery = 30 },
		crit = { { id = "Critical The draw", travel = 22, pause = 22, active = 5, recovery = 40 } },
	},
	Greatsword = {
		radius = 0.18,
		light = {
			{ id = "1 Sweep", travel = 18, pause = 20, active = 5, recovery = 24 },
			{ id = "2 Return", travel = 9, pause = 20, active = 6, recovery = 20 },
			{ id = "3 Rising", travel = 7, pause = 20, active = 5, recovery = 20 },
			{ id = "4 Fall", travel = 12, pause = 22, active = 7, recovery = 44 },
		},
		heavy = { id = "Heavy Pendulum", travel = 18, pause = 20, active = 8, recovery = 38, at = 0.55 },
		crit = { { id = "Critical Mowing circle", travel = 20, pause = 20, active = 14, recovery = 7, at = 0.16 }, { id = "Critical Fall", travel = 6, pause = 16, active = 6, recovery = 46 } },
	},
} :: { [string]: Weapon }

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

-- Frames between two light contacts of this weapon, at least: the quickest pair of its own string, never under Time.Gap.
local rhythm: { [string]: number } = {}
for name, w in HitboxData.Weapons do
	local least = math.huge
	for i = 1, #w.light - 1 do least = math.min(least, HitboxData.gap(w.light[i], w.light[i + 1])) end
	rhythm[name] = math.max(HitboxData.Time.Gap, least)
end

-- Seconds a light blow has to wait before it may start (0: now). last: when the last light blow began to wound; startup: seconds until this one does.
-- Whatever was cancelled, dashed, jumped or swapped in between, the next contact never comes sooner than the weapon's rhythm.
function HitboxData.wait(last: number?, now: number, startup: number, weapon: string): number
	if not last then return 0 end
	return math.max(0, last + (rhythm[weapon] or HitboxData.Time.Gap) / 60 - (now + startup))
end

return HitboxData
