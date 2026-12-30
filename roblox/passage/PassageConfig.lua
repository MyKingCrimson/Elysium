--!strict
-- Purpose: every number of the Passage service, and the ways of the world with their planned places.
-- Dependencies: none.
-- Public: a table. Heights marked PLANNED come from WORLD-JOINS-PLAN-v3-1.md and are read again in Studio.

export type Way = {
	kind: string, -- "Bend" (walked, closed, exists twice) | "Cabin" (closed lift, exists twice) | "Open" (a floor that really moves)
	from: Vector3?, to: Vector3?, -- PLANNED places, for whoever builds the two models
	link: number?, core: { number }?, width: number?, -- Bend, see Bend below
	length: number?, shortest: number?, -- Cabin and Open: studs of shaft, seconds the ride lasts at least
	radius: number?, -- studs round the exit that must be there: 320 for a room or street, 640 for a view
}

local Config = {
	Folder = "Passages", -- Workspace.Passages.<id> with the models A and B
	CarryTag = "PassageCarry", -- things that go through with people: foes, carts, loot bags
	-- what counts when a machine compares its world with the server's: only what the map puts there
	MapRoots = { "ElysiumMap", "LiveCities", "Passages" },

	-- PLANNED heights of the layers. The four lowest are proposals of the underground sea thread. Nothing reads them yet but
	-- the map builders. Everything under Workspace.FallenPartsDestroyHeight is destroyed: it has to be FallHeight first.
	Layers = {
		MineFloor = -366, UnderRoof = -2640, UnderWater = -3000, UnderFloor = -3240, UnderDeepest = -3400, CoreWater = -6400, CoreFloor = -8000,
		FallHeight = -9000,
	},

	Ask = 100, -- studs from a way at which its far end starts to load
	LetGo = 200, -- studs at which the far end is let go again
	NearEvery = 0.5, -- seconds between looks at who is near a way
	Tick = 0.1, -- seconds between decisions inside a way, only while somebody is in one
	TwinShare = 0.95, -- share of the server's parts that must be on a player's machine
	CountEvery = 60, -- seconds the server keeps a count of the parts round an exit
	ReadyEvery = 0.5, -- seconds between checks on the player's machine
	Radius = 320,

	Bend = {
Link = 90, -- studs: people closer than this along the way are brought into one copy. The longest sight inside may be 45: two
		-- riders racing at each other come 45 nearer before both machines have made the change
		Margin = 45, -- studs of way before and after the core that exist twice as well
		Width = 14, -- studs from the middle line that still count as inside
		Stick = 15, -- studs by which another gap must be larger before a long row of people is cut there instead
		Patience = 0.8, -- seconds a group waits for one of them whose machine has not loaded the other copy
	},
	Shift = {
		Lead = { 0.15, 0.5 }, -- seconds between the order and the move: the slowest ping plus LeadExtra, within these
		LeadExtra = 0.08,
		Wait = 1, -- seconds a player's machine gets to move itself before the server does it
		Cover = 1.5, -- seconds somebody else is drawn in the right copy while their own move is still on its way
		Near = 25, -- studs within which an incoming position is believed
	},
	Ride = {
		Cruise = 16, Slow = 6, -- studs a second
		Closing = 1.2, -- seconds the doors need
		Grace = 10, -- seconds a cabin waits at the end for the slowest once somebody is ready
		GiveUp = 45, -- seconds late after which it goes back: a fault, and logged
		Rings = 12, -- studs between two rings of a shaft that slides past
	},

	Ways = {
		AxholmGallery = { kind = "Bend", from = Vector3.new(-12250, -366, -2900), to = Vector3.new(-12250, -2640, -2900) },
		RopeWinch = { kind = "Open", from = Vector3.new(-12400, -2640, -2400), to = Vector3.new(-12400, -2980, -2400), length = 340, shortest = 13, radius = 640 },
		LongStair = { kind = "Bend", to = Vector3.new(-1710, -3000, -6150) },
		DrownedStair = { kind = "Bend", to = Vector3.new(-5990, -2960, 4040) },
		SmugglersRope = { kind = "Bend", to = Vector3.new(1232, -2856, -2590) },
		WallLift = { kind = "Open", length = 320, shortest = 5 },
		HearthholmDelve = { kind = "Cabin", length = 130, shortest = 8 }, -- the first test in the playtest file
	} :: { [string]: Way },
}

return Config
