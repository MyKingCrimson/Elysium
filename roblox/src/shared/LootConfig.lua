--!strict
-- Purpose: every number and look for loot bags on the ground (dropped items, death pouches), read by server and client.
-- Dependencies: ElysiumTheme (colours, through the world tone).
-- Public: the config table: Reach, Seconds, MaxEntries, MaxBags, MergeRadius, RateLimit, Look, Prompt, Marks, Remote, Folder, Tag.

local Theme = require(script.Parent:WaitForChild("ElysiumTheme"))

local LootConfig = {
	Remote = "LootRemote", -- RemoteEvent in ReplicatedStorage
	Folder = "LootBags", -- Folder in workspace that holds every bag model
	Tag = "LootBag", -- CollectionService tag on every bag model
	BagAttribute = "LootBagId", -- number attribute: the bag's id, the only thing the client sends back

	-- how far (studs, from the root to the bag) a player may open or take from a bag;
	-- a little over the prompt's range so lag does not refuse a fair take
	Reach = 12,
	-- how long a bag lies on the ground before it and what is left in it are gone
	-- (a death pouch keeps ItemData.DeathLoss.PouchSeconds)
	Seconds = { Drop = 300, Admin = 300 },
	-- most item stacks in one bag; a drop next to your own full bag starts a new one
	MaxEntries = 24,
	-- most bags one player may have lying about from drops (death pouches do not count);
	-- past it a drop is refused, so nobody can push other people's bags out
	MaxOwnBags = 12,
	-- most bags in the server at once; past it the oldest bag goes first
	MaxBags = 300,
	-- a drop within this many studs of your own recent bag goes into that bag
	MergeRadius = 6,
	-- drop and take requests per player: at most Burst at once, refilled at PerSecond
	RateLimit = { Burst = 8, PerSecond = 4 },
	-- seconds between housekeeping passes (expiry); one loop for every bag
	HousekeepSeconds = 5,
	-- how far in front of the body a dropped item lands, and how far down we look for ground
	DropAhead = 3.5,
	GroundProbe = 12,

	Prompt = {
		ActionText = "Search",
		HoldDuration = 0.25,
		MaxActivationDistance = 9,
		KeyboardKeyCode = Enum.KeyCode.E,
		GamepadKeyCode = Enum.KeyCode.ButtonX,
	},

	-- what marks a sack for players near it (LootMarks, client): an outline on the nearest one in reach,
	-- and how many items it holds over each of the nearest few. Seconds = how often the nearest are found.
	Marks = {
		OutlineRange = 24, CountRange = 40, MaxCounts = 6, Seconds = 0.2,
		Outline = Theme.Color.Ink, DeathOutline = Theme.Color.Wine, OutlineFill = 0.88,
		BadgeHeight = 2.6, -- studs over the sack's top
	},

	-- the bag model: a tied sack in four anchored parts, no collision, no shadow.
	-- Colours pass through the world tone so the bag sits in the painted map.
	Look = {
		Sack = Theme.worldTone(Color3.fromRGB(184, 146, 98)),
		DeathSack = Theme.worldTone(Color3.fromRGB(128, 88, 70)),
		Cord = Theme.Color.Wax,
		Material = Enum.Material.Fabric,
		Size = Vector3.new(1.7, 1.35, 1.6), -- the sack's body
	},
}

return LootConfig
