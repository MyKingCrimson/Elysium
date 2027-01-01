--!strict
-- Purpose: every number of the mark, the hunt, the carcass and the sea goddess's favour (data only).
-- Dependencies: none, so the server, the client and the offline tests read the same table.
-- Public: the table below. Lengths in studs, times in seconds.
local C = {}

C.Tick = 0.1 -- seconds between two thoughts of a leviathan
C.MaxHunts = 3 -- at once on one server

C.Mark = {
	Deep = 0.55, -- Sea.deepness from which she notices a captain
	Need = 40, -- seconds in her own waters before the hush begins
	Quick = 18, -- the same for a captain she has refused, one who is already marked, or one at the heart of her realm
	Far = 150, -- the same in the open deep between the realms: time enough to cross a lane
	Own = 0.3, -- Sea.deepness that is enough inside her own border
	Reach = 1600, -- ships this close belong to the same hunt as onlookers and witnesses
}
C.Stage = { hush = 16, mark = 12, shadow = 45, measure = 34, slack = 28, slackAgain = 40, carcass = 480 }
C.Shelf = { Deep = 0.12, Longest = 240, Forget = 900 } -- hold the shelf until the tide turns, at most Longest
C.Realm = { Border = 350, Chase = 1500, Turn = 40, Yield = 6 } -- studs past the border before it counts as left; studs beyond it, and seconds out there, after which she turns back; seconds in the Storm Sovereign's water until she yields
C.Notice = { Loud = 0.62, Quicken = 1.8 } -- noise that cuts the shadow short, and by how much

C.Hit = {
	Closed = 0.08, -- share of a hit on a shut zone
	Broken = 0.25, -- share of a hit on a broken zone that still reaches the heart's strength
	Tire = 1 / 32, -- tiredness a second on a harpoon line
	Rest = 1 / 90, -- and what she wins back without one
	TireBreak = 0.22, -- tiredness from a broken zone
	Edge = 0.7, -- share of a blow lost at the edge of its reach
	Longest = 4000, -- more than this in one hit is a mistake or a cheat
}
C.Low = 3.5 -- seconds a blow leaves her down at the water, where bows reach her
C.Lure = 2400 -- studs from which she turns to a light, a sound or burning oil
C.Pull = { hunt = 0.7, slack = 0.12, other = 0.35 } -- how hard she hauls on a harpoon line, 0..1
C.Rage = { { left = 0.33, rest = 0.62 }, { left = 0.66, rest = 0.8 } } -- the less heart left, the shorter her rests

C.Carcass = { Shares = 8, Free = 5, Reach = 60 }

C.Favour = {
	Tiers = { -- lowest points for each step
		{ id = "refused", name = "Refused", from = -math.huge }, { id = "trespassing", name = "Trespassing", from = -250 },
		{ id = "unmet", name = "Unmet", from = 0 }, { id = "notrefused", name = "Not refused", from = 60 },
		{ id = "acknowledged", name = "Acknowledged", from = 600 }, { id = "known", name = "Known by name", from = 2000 },
	},
	Unmet = 3, -- where everyone begins
	Low = -1000, High = 6000,
	Deed = { offering = 15, letgo = 80, words = 60, silent = -200, waste = -90, slain = 120, heart = 500, crossed = -20, name_returned = 10, offering_robbed = -60 },
	OfferingRest = 1200, -- one offering counts in this time
	Names = { Most = 6, Rest = 3600 }, -- this many returned names count in this time, so nobody farms them
	Carry = { boon = 3, skill = 2, leave = 1, trophy = 1, gift = 1 }, -- one of each from the leviathans, whoever gave it
	LetGoPeace = 1800, -- seconds that sea leaves the captain alone
	SlainPeace = 3600,
}
-- Her blessing is the only time she shows herself, and she stays in the sea: the swimmer goes to her.
C.Bless = {
	Deep = 0.3, -- Sea.deepness she needs
	Under = 10, -- studs below the surface
	Seconds = 14, -- how long the swimmer is hers; nothing can hurt them meanwhile
	Clear = 900, -- no hunt this close
}
C.Standing = { heart = 400, pristane = 600, witnessed = 250 } -- with the bloc sirens_end and House Pristane
C.Offerings = { "PathCoin", "Ration", "WhaleOil" } -- what the sea takes, first one carried
C.Rail = { Hold = 2.5, Reach = 45 } -- seconds to cut a share, studs from the heart
C.Net = { Asks = 4, Interest = 6000 }

-- What a blow touches (LeviathanHitbox): solid shapes on the bones, then the water they throw up.
C.Living = { Up = 9.5, Back = 18, Hole = 8, Leap = 13, Free = { Lotan = { tail = 5.7, coil = 8.1, bolt = 3.5 } }, Squeeze = { { 1.1, 6 }, { 2.2, -6 } }, Lift = { coil = { radius = 210, height = 18, late = 3, long = 6.4 }, tail = { radius = 260, height = 9, late = 1, long = 4 } }, Ring = { stones = { radius = 190, height = 30, speed = 130, long = 9, late = 0 }, drink = { radius = 260, height = 15, speed = 70, long = 12, late = 2.5 } }, Gone = 1, Burst = 3.5, Bulge = { radius = 170, height = 16 }, Wave = { radius = 110, height = 13, speed = 85 }, Drag = { radius = 120, height = 7 } } -- seconds a living body needs to rise, and to dive, swim round and rise again after a blow; for one who lives in holes: to come up in the next one (for the ring: to go down and open elsewhere), to be gone from the last, and from the order to break out of the next; seconds until the serpent can strike again after a blow she gives standing, seconds after the coil shut and how hard it heels the ship over, the sea that lifts the ship between her backs and over her tail; the water that lifts over him first, the wave he leaves, and how far the feelers draw a hull down
C.Contact = {
	Beam = 24, Length = 90, -- a hull that doesn't say how big it is
	Core = 0.85, -- of a limb's thickness: fins, hair and spines brush past, the hard middle strikes
	Step = 1 / 60, -- seconds between two looks at a moving shape
	Wide = 260, -- studs round the warning in which her body can still touch something
	High = 40, Under = 80, -- thrown water reaches this high and this deep
	Water = 0.5, -- share of the push in the water a solid part throws up. It wounds nobody: only the limb does
	Person = { Down = 1.9, Up = 1.2, Radius = 1.1 }, -- the body that is struck, from the root (HITBOX-RULES.md: 0.9 and 0.2 for lag)
	Body = 0.25, BodyMost = 80, -- somebody in the water: share of the blow, and no more than this
	Throw = 2.2, -- how hard thrown water pushes somebody swimming
}

return C
