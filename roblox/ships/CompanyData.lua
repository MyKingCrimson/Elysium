--!strict
-- Purpose: every number and every word about a ship's company: harbours, posts, officers and their stories, stores, ship parts, dread. No logic.
-- Dependencies: none (plain numbers, so the offline tests run the same file).
-- Public: .Harbours, .HarbourOrder, .Posts, .PostOrder, .Officers, .OfficerOrder, .Goods, .Parts, .Items, .Ships, .Rules, .Bands, .Mood, .Whispers, .Voices.
--
-- Lore: from the sourcebook's chapters on Siren's End, AshenFell, StormWall, Onsrun and the Sunless Sea.
-- The officers are our own people. Nothing here may hint at the story's secrets.

export type Stats = { [string]: number }
export type Cost = { gold: number?, items: { [string]: number }? }
export type Need = { soundings: number?, harbour: string?, deep: boolean?, gold: number?, items: { [string]: number }? }
export type Chapter = { title: string, need: Need, asks: string, text: string }
export type Path = { label: string, text: string, stats: Stats, leaves: boolean?, keeps: Stats? }
export type Officer = {
	name: string, post: string, from: string, harbour: string, fee: number, look: string,
	hello: string, stats: Stats, note: string, chapters: { Chapter }, paths: { a: Path, b: Path },
}
export type Part = { name: string, slot: string, stats: Stats, note: string, desc: string, cost: Cost?, yard: string?, color: string, icon: string, rarity: string }
export type Harbour = {
	name: string, line: string, at: string, x: number, z: number, -- the map marker, and where to look when it is not there yet
	hulls: { string }, levels: number, repair: number, bone: boolean, funeral: boolean,
	prices: { [string]: number }, hand: number,
}

local Data = {}

-- What a captain may change on a ship, on top of ShipConfig.Stats. All are multipliers, 1 = unchanged.
-- dread: how fast fear grows. stores: how fast food and water go. lamp: oil burnt by the lantern. losses: hands lost to a blow. timber: used in repairs. calm: what a petition takes away.
Data.CompanyStats = { "dread", "stores", "lamp", "losses", "timber", "calm" }

Data.Rules = {
	Shelf = 700, -- studs from the shore within which land is in sight and fear falls
	Coast = -5, -- dread a minute with land in sight
	Harbour = -30, -- and at a pier
	Deep = 4, -- in her open ocean, times Sea.deepness
	Night = 3.5, -- in the dark, out of sight of land
	Lit = 0.42, -- a burning lantern leaves this share of both
	Hungry = 9, Short = 2, -- without stores; with fewer than half her hands
	Beast = 12, BeastRange = 700, -- one of the goddess's own beside the ship
	Lost = 1.6, -- dread for each hand lost
	Killed = -45, -- a leviathan brought down
	Break = 100, AfterBreak = 60, -- they turn the ship; what is left afterwards
	BreakHands = 0.25, BreakSeconds = 9, -- the share that takes the boat, and how long nobody obeys the wheel
	Steady = 25, -- a loyal mate talks them down once a voyage, to Break minus this
	NoiseLit = 0.25, -- a lantern is seen from below, too
	StoresPerHand = 1 / 84, -- barrels a minute
	Lamp = 1 / 2.5, -- flasks of oil a minute
	Spend = { OilBolt = 2, OilThrower = 1, OilCask = 6 }, -- flasks for each volley
	Losses = 0.5, -- share of the hands lost while the whole hull is lost: half of every crew
	HalfCrew = 0.5, HalfSpeed = 0.55, HalfReload = 0.6, -- under half her hands: speed and loading suffer
	Wage = 1, OfficerWage = 6, -- gold at every harbour, for the voyage behind them
	StoryLoyalty = 1,
	PetitionEvery = 480, PetitionDread = -20, PetitionSea = 0.75, -- the Sailor's Petition: seconds between two, what it takes away, how fear grows until the next harbour
	FuneralGold = 4, FuneralDread = 0.75, -- a loud funeral: gold for each name read; how fear grows on the next voyage
	MendShare = 0.05, MendSeconds = 3, MendTimber = 1, MendMost = 0.7, MendQuiet = 12, -- repairs at sea: each step, up to this share of the hull, so many seconds after the last blow
	MastTimber = 4, MastCanvas = 3, -- stepping a new mast at sea
	YardGold = 0.34, -- gold for one point of hull health at a yard
	Raise = 0.35, -- share of her price to raise a sunken ship
	SunkHands = 0.5,
	LoadDeep = 0.12, -- a full hold sits her deeper by this share of her draft
	LoadSlow = 0.06, -- and costs this share of her speed
	UpgradeGold = 45, UpgradeParts = 2, -- times tier and level
	WorkGold = 15, WorkParts = 2, -- small works: times tier and step
	WorkHits = 25, -- bolts into one and the same ship that still count as a deed
	WorkTell = 5, -- seconds between two fresh pages for a captain whose deeds are counting up
	Reach = 650, -- studs of water round a harbour that count as "at the pier"
	Desk = 14, -- studs from the harbour master's post within which the book opens
	RowFrom = 170, -- studs: a ship that lies further out than this is reached by her own boat, out and home
	BarClear = 1, BarStep = 20, BarLook = 3600, -- a sand bar before a harbour: studs of water she needs under her there; how finely and how far ahead the tide is looked at, in seconds
	MoorSpeed = 10, -- studs/s: slower than this she can be tied up
	Voyage = 240, -- seconds at sea that make a voyage: it goes into the log, and the hands want their wages
	TickHz = 1,
	Whisper = 45, -- seconds between two things the hands say
}

-- What the crew looks like at each step of dread. Words for the screen and what it costs.
Data.Bands = {
	{ from = 0, name = "Steady", reload = 1, brace = 1, turn = 1 },
	{ from = 25, name = "Uneasy", reload = 1, brace = 1, turn = 1 },
	{ from = 50, name = "Afraid", reload = 1.08, brace = 0.95, turn = 1 },
	{ from = 75, name = "Haunted", reload = 1.2, brace = 0.85, turn = 0.95 },
}

-- What fear does to the air at night, for those aboard only: it closes in from Uneasy on, and a burning lantern keeps most of it off.
-- Added to the fog's own thickness (FogService); never so much that a sail within bow range is hidden.
Data.Mood = { From = 12, Full = 60, Dusk = { 18.2, 20 }, Dawn = { 4.5, 6 }, Dark = { Density = 0.2, Haze = 1.2, Tint = 0.65 }, Lit = { Density = 0.09, Haze = 0.7, Tint = 0.45 } }

-- Said on deck when a step is reached. The book: every account of the deep agrees on one thing, something looked back.
Data.Whispers = {
	[2] = { "The hands have stopped singing.", "They count the lamps. Then they count them again." },
	[3] = { "A lookout swears the horizon moved.", "Nobody goes below alone any more." },
	[4] = { "Something looked back.", "They speak to the water now, and wait for it to answer." },
}

-- What an officer aboard says instead, when the deck gets uneasy (2) or afraid (3). One voice is worth more than a rumour.
Data.Voices = {
	Sigrun = { [2] = "“Keep her head to it. The dark only feels wide.”", [3] = "“I have turned back from less. Say the word.”" },
	Corrin = { [2] = "“The water leans tonight.”", [3] = "“One loses the lantern first, then the memory. Keep the lantern.”" },
	Ashka = { [2] = "“They have stopped singing. Then I will sing, and you will all be sorry.”", [3] = "“If it wants us, let it come within reach of the bows.”" },
	Perrin = { [2] = "“That noise is the timbers. I would tell you if it were not.”", [3] = "“I have looked at the planking twice. It is not the planking.”" },
	Maelis = { [2] = "“She creaks in the key she was built in. Worry when she stops.”", [3] = "“The ribs have gone quiet. They do that when they listen.”" },
	Wick = { [2] = "“Let me light it early tonight.”", [3] = "“Do not look past the light. That is all I ask.”" },
	Anselm = { [2] = "“Two came to me with nothing wrong. I gave them something for it.”", [3] = "“Sleep is the only stitch I have for this, and nobody will take it.”" },
	Nerise = { [2] = "“She hears us. That is not the same as listening.”", [3] = "“Say her name now, or say nothing.”" },
	Bram = { [2] = "“Hot broth, all of you. Nobody is afraid with a burnt tongue.”", [3] = "“Somebody laid one place too many. It was not me.”" },
} :: { [string]: { [number]: string } }

Data.Goods = {
	stores = { name = "Stores", unit = "barrel", note = "Water, hard bread, salt fish", item = nil },
	oil = { name = "Lamp oil", unit = "flask", note = "For the lantern, and for the oil bows", item = "WhaleOil", per = 4 },
	timber = { name = "Ship's timber", unit = "baulk", note = "To mend her at sea", item = "ShipTimber", per = 1 },
	canvas = { name = "Sailcloth", unit = "bolt", note = "To patch sails and step a mast", item = "SailCanvas", per = 1 },
} :: { [string]: any }
Data.GoodsOrder = { "stores", "oil", "timber", "canvas" }

-- Hired hands and room in the hold for each hull, and what a yard asks for one.
Data.Ships = {
	Skiff = { hands = 1, hold = 4, posts = 0, gold = 30, items = {} },
	Coaster = { hands = 4, hold = 14, posts = 2, gold = 120, items = {} },
	BellTender = { hands = 6, hold = 24, posts = 2, gold = 340, items = { ShipTimber = 8, Bar_Copper = 6 } },
	StormCutter = { hands = 8, hold = 20, posts = 3, gold = 620, items = { ShipTimber = 12, SailCanvas = 8, Bar_Copper = 6 } },
	Lifter = { hands = 10, hold = 48, posts = 3, gold = 780, items = { ShipTimber = 20, Bar_Iron = 10 } },
	Cog = { hands = 12, hold = 72, posts = 4, gold = 860, items = { ShipTimber = 26, SailCanvas = 6 } },
	Longship = { hands = 20, hold = 30, posts = 4, gold = 900, items = { ShipTimber = 18, SailCanvas = 6 } },
	WhiteOak = { hands = 20, hold = 64, posts = 6, gold = 1600, items = { ShipTimber = 30, SailCanvas = 8, Bar_Iron = 6 } },
	Ironside = { hands = 24, hold = 52, posts = 6, gold = 2400, items = { ShipTimber = 28, SailCanvas = 8, Bar_Iron = 30 } },
	Jaeger = { hands = 28, hold = 80, posts = 7, gold = 3200, items = { ShipTimber = 24, SailCanvas = 12, WhaleBone = 20, WhaleSinew = 8 } },
	Bulwark = { hands = 44, hold = 150, posts = 7, gold = 5600, items = { ShipTimber = 64, SailCanvas = 18, Bar_Copper = 40, Bar_Iron = 30 } },
	Deepmaw = { hands = 40, hold = 110, posts = 7, gold = 6400, items = { ShipTimber = 44, SailCanvas = 24, WhaleBone = 45, WhaleSinew = 20 } },
} :: { [string]: any }

Data.Post = { Wood = Color3.fromRGB(74, 62, 50), Rope = Color3.fromRGB(128, 112, 84), Light = Color3.fromRGB(255, 196, 120) }
Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
-- A pier or landing without a yard, above or below: somebody there sells a skiff, fetches a laid-up ship, raises a sunk one and patches her, dearer than a yard. No improvements, no goods, no hands.
Data.Landing = { hulls = { "Skiff" }, repair = 1.4 }

Data.Harbours = {
	hearthholm = {
		name = "Hearthholm wharf", line = "A plain wharf. They will sell you a skiff, a coaster or a cog, and wish you a dull life.", at = "hearthholm.wharf", x = -6700, z = 5250,
		hulls = { "Skiff", "Coaster", "Cog" }, levels = 1, repair = 1.1, bone = false, funeral = false, hand = 5,
		prices = { stores = 3, oil = 11, timber = 5, canvas = 5 },
	},
	dalbry = {
		name = "Dalbry", line = "Boats drawn up under the longhouses. Onsrun crews put in here to trade.", at = "dalbry.harbour", x = -13173, z = -6282,
		hulls = { "Skiff", "Coaster", "Longship", "WhiteOak" }, levels = 3, repair = 0.85, bone = false, funeral = false, hand = 6,
		prices = { stores = 3, oil = 12, timber = 3, canvas = 5 },
	},
	ashenfell = {
		name = "AshenFell", line = "Quiet people, seasoned hardwood, iron tempered in the volcano.", at = "ashenfell.harbour", x = 2870, z = -10263,
		hulls = { "Skiff", "Coaster", "Lifter", "Ironside" }, levels = 4, repair = 0.8, bone = false, funeral = false, hand = 8,
		prices = { stores = 5, oil = 10, timber = 4, canvas = 6 },
	},
	stormwall = {
		name = "StormWall", line = "Granite, green copper and weather. They read the sky for a fee and never look up to do it.", at = "stormwall.harbour", x = -17223, z = -4866,
		hulls = { "Skiff", "Coaster", "BellTender", "StormCutter", "Bulwark" }, levels = 3, repair = 1, bone = false, funeral = false, hand = 7,
		prices = { stores = 4, oil = 11, timber = 6, canvas = 3 },
	},
	sirens_end = {
		name = "Siren's End", line = "Piers on the thigh-bones of leviathans. Loud at every hour, loudest for the dead.", at = "sirens_end.quay", x = 5060, z = -3400,
		hulls = { "Skiff", "Coaster", "BellTender", "Jaeger", "Deepmaw" }, levels = 5, repair = 0.9, bone = true, funeral = true, hand = 9,
		prices = { stores = 5, oil = 6, timber = 6, canvas = 5 },
	},
} :: { [string]: Harbour }

Data.PostOrder = { "mate", "bows", "wright", "lamp", "surgeon", "petition", "cook" }
Data.Posts = {
	mate = { name = "Mate", note = "Keeps the hands at their work, and in their right mind." },
	bows = { name = "Bow-warden", note = "Answers for every bow and every shaft." },
	wright = { name = "Shipwright", note = "Keeps the sea on the outside." },
	lamp = { name = "Lampkeeper", note = "Tends the light and watches the weather." },
	surgeon = { name = "Surgeon", note = "Fewer names for the wall." },
	petition = { name = "Petitioner", note = "Speaks to the water for all of you." },
	cook = { name = "Cook", note = "Makes a barrel last." },
} :: { [string]: { name: string, note: string } }

-- Officers. Each brings a bonus at once, tells three chapters, and ends with a choice that changes the bonus for good.
Data.OfficerOrder = { "Sigrun", "Corrin", "Ashka", "Perrin", "Maelis", "Wick", "Anselm", "Nerise", "Bram" }
Data.Officers = {
	Sigrun = {
		name = "Sigrun Halld", post = "mate", from = "Onsrun", harbour = "dalbry", fee = 90, look = "Tall, wind-burnt, one glove.",
		hello = "“The Sea is a room, not a road. Tell me you know where the door is.”",
		stats = { accel = 1.08, dread = 0.92 }, note = "Gathers way 8% faster. Dread grows 8% slower.",
		chapters = {
			{ title = "The other glove", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "She wears one glove. The other is on her father's hand, aboard a white-oak hull that rounded the eastern volcanoes nine winters ago and did not come back along the coast." },
			{ title = "What he wrote", need = { soundings = 2, harbour = "ashenfell" }, asks = "Two more entries, then AshenFell",
				text = "The harbour clerk still has the entry. Fair wind, full crew, cargo of iron. Under it, in her father's hand: turned out from the land at dusk to look at a light." },
			{ title = "The place", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "She stands at the rail for an hour. There is no light. There is only the sort of dark that makes a man want one. “So that was all,” she says. “He was curious.”" },
		},
		paths = {
			a = { label = "“Then we keep the coast.”", text = "She throws the glove in. After that she never lets the land out of her reckoning, and the hands sleep better for it.", stats = { accel = 1.08, dread = 0.78 } },
			b = { label = "“Then we go and look.”", text = "She keeps the glove. She sets more sail than you asked for, and does not explain.", stats = { accel = 1.15, speed = 1.05, dread = 1 } },
		},
	},
	Corrin = {
		name = "Corrin Vael", post = "mate", from = "the broken villages of the east", harbour = "hearthholm", fee = 60, look = "Grey, patient, listens with the head on one side.",
		hello = "“I had a village. It is still there. You would need to hold your breath.”",
		stats = { turn = 1.05, dread = 0.95 }, note = "Turns 5% better. Dread grows 5% slower.",
		chapters = {
			{ title = "By lantern, by memory", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Corrin steers by lantern, by memory, and by a third thing. “The water leans,” Corrin says, “before it does anything.” Asked how one learns that: “One loses the first two.”" },
			{ title = "The bell", need = { soundings = 2, items = { SailCanvas = 2 } }, asks = "Two more entries, and two bolts of sailcloth",
				text = "The sailcloth is for a parcel. In the parcel is the clapper of a bell. The bell itself hangs forty feet under, where the village was, and rings when the tide turns. Corrin took the clapper out so that it would stop." },
			{ title = "The third thing", need = { harbour = "stormwall" }, asks = "Put in at StormWall",
				text = "A weather-reader holds the clapper and hands it back quickly. “It is not finished,” the reader says. “It is only waiting for someone to be sorry.”" },
		},
		paths = {
			a = { label = "“Hang it on our mast.”", text = "It rings a moment before every bad sea. Nobody aboard has touched it.", stats = { turn = 1.05, waveDamage = 0.85, dread = 0.95 } },
			b = { label = "“Give it back to the water.”", text = "It goes down without a splash. Corrin laughs, once, and steers like someone twenty years younger.", stats = { turn = 1.12, dread = 0.9 } },
		},
	},
	Ashka = {
		name = "Ashka Drune", post = "bows", from = "Siren's End", harbour = "sirens_end", fee = 140, look = "Scarred forearms, laughs before the volley.",
		hello = "“Loud, or not at all. That goes for bows, too.”",
		stats = { damage = 1.08 }, note = "Bolts strike 8% harder.",
		chapters = {
			{ title = "The sums of the hunt", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "Every child of Siren's End learns the sums of the hunt. So many boats, so many lines, so many who come home. Ashka's mother taught them at a table laid for six. By the end it was laid for two." },
			{ title = "An aspirant house", need = { items = { WhaleBone = 6 } }, asks = "Bring six lengths of dwarf whale bone",
				text = "Her family wants a name in the Rolls of the Cradle. A Jaeger first, then the rite. They are nine bones short of a Jaeger, and short of everything else for the rite. She takes yours without a word and carves nothing on them." },
			{ title = "The empty line", need = { harbour = "sirens_end", soundings = 2 }, asks = "Two more entries, then Siren's End",
				text = "The clerk of the Rolls shows her the line kept free for her house. It has been free for sixty years. The paper there has gone a different colour." },
		},
		paths = {
			a = { label = "“Write it. We will earn it after.”", text = "She writes it, small. From then on she shoots as if someone were reading over her shoulder.", stats = { damage = 1.16 } },
			b = { label = "“Leave it empty. Come home instead.”", text = "The table is laid for three that night, and you are the third. Her crews load like a family at a meal.", stats = { damage = 1.08, reload = 0.9 } },
		},
	},
	Perrin = {
		name = "Perrin Oake", post = "wright", from = "AshenFell", harbour = "ashenfell", fee = 110, look = "Forty and looks sixty. Breathes with care.",
		hello = "“I work the wood my mother worked. I thought I should see some of it float.”",
		stats = { timber = 0.7, flood = 0.9 }, note = "Repairs at sea need 30% less timber. Leaks run 10% slower.",
		chapters = {
			{ title = "Measured shipments", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "Every shipwright of AshenFell takes the medicine. It arrives in measured shipments and it is never for sale. Perrin walked out of the yard with forty doses in a tool bag. There is a row of scratches over the bunk. You count thirty-one." },
			{ title = "The shift creed", need = { items = { ShipTimber = 6 } }, asks = "Bring six baulks of ship's timber",
				text = "Perrin wants the timber for no purpose anyone can see, and planes it by lantern light. “I do not expect to see the ship sail,” goes the creed. Perrin says it, looks up at your sails, and stops halfway." },
			{ title = "Two walls", need = { harbour = "ashenfell" }, asks = "Put in at AshenFell",
				text = "The temple has a long wall for shipwrights who died of the work. It has a smaller one for those who refused the medicine and died when nature meant them to. Perrin has two doses left, and is reading the smaller wall." },
		},
		paths = {
			a = { label = "“Go in and sign for more.”", text = "Perrin signs. The next shipment is three days early, as if it had been waiting. Nothing is said about the tool bag, and your hull has never been tighter.", stats = { timber = 0.45, flood = 0.7, hullHealth = 1.05 } },
			b = { label = "“Finish your plank.”", text = "It takes eleven days. The plank goes in under the wheel, where you will stand on it. The name goes up on the smaller wall. Nobody has found a leak in that part of the ship since, or looked for one.", stats = {}, leaves = true, keeps = { hullHealth = 1.12, flood = 0.85 } },
		},
	},
	Maelis = {
		name = "Maelis Orrin", post = "wright", from = "the bone-shipwrights of Siren's End", harbour = "sirens_end", fee = 160, look = "Resin-stained hands, listens to hulls.",
		hello = "“Your ship is dead. That is no insult. Most are.”",
		stats = { hullHealth = 1.06, flood = 0.9 }, note = "Hull 6% stronger. Leaks run 10% slower.",
		chapters = {
			{ title = "Part anatomy", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "The guild is older than the houses it serves. Its craft is part carpentry, part anatomy and part priesthood. Maelis was put out for asking which part the masters refuse to discuss." },
			{ title = "The resin", need = { items = { WhaleSinew = 4, WhaleOil = 2 } }, asks = "Bring four coils of whale sinew and two flasks of oil",
				text = "It cooks for three nights and smells of low tide. On the third the seams of the hull draw together with a sound like someone settling into a chair." },
			{ title = "The pulse", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "Maelis lies down with an ear to the keelson and stays there through a watch. “Very faint,” Maelis says. “It might be the sea. It is never the sea twice in the same place.”" },
		},
		paths = {
			a = { label = "“Feed it.”", text = "The hull drinks what it is given. She heals a little, in the nights. The hands have agreed not to mention it.", stats = { hullHealth = 1.12, flood = 0.6, dread = 1.08 } },
			b = { label = "“Let it sleep.”", text = "Maelis packs the resin away and does honest carpentry. It is very good honest carpentry.", stats = { hullHealth = 1.12, timber = 0.7 } },
		},
	},
	Wick = {
		name = "Wick", post = "lamp", from = "StormWall", harbour = "stormwall", fee = 80, look = "Small, quick, has not slept.",
		hello = "“Is it always this quiet out here? How do you bear it?”",
		stats = { lamp = 0.75, waveDamage = 0.92 }, note = "The lantern burns 25% less oil. Waves hurt the hull 8% less.",
		chapters = {
			{ title = "The silence", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Those born in StormWall hear the storm the way others hear wind. They cannot sleep without it. Wick has taken to lying under the pump." },
			{ title = "A rod for the mast", need = { items = { Bar_Copper = 3 } }, asks = "Bring three copper bars",
				text = "The smiths who keep the city's lightning rods pass the method from parent to child and have refused every offer for it. Wick makes one in an afternoon, humming. “My mother talked in her sleep,” says Wick." },
			{ title = "Weather coming", need = { harbour = "stormwall", soundings = 2 }, asks = "Two more entries, then StormWall",
				text = "The guild knows about the rod. They are waiting on the pier, very polite, with a hammer. They would like it back, or they would like Wick back." },
		},
		paths = {
			a = { label = "“The rod stays. So does Wick.”", text = "They leave. The rod sings in bad weather, and Wick sleeps under it like a child.", stats = { lamp = 0.75, waveDamage = 0.78 } },
			b = { label = "“Give them the rod.”", text = "They break it on the pier, and one of them presses a flask into Wick's hand: oil, the city's own. There is a recipe on the label.", stats = { lamp = 0.45, waveDamage = 0.92, dread = 0.92 } },
		},
	},
	Anselm = {
		name = "Brother Anselm", post = "surgeon", from = "the Viatics", harbour = "hearthholm", fee = 100, look = "Road-mender's back, small neat stitches.",
		hello = "“I kept a road for twenty years. People still found ways to leave it.”",
		stats = { losses = 0.7 }, note = "A blow costs 30% fewer hands.",
		chapters = {
			{ title = "The book of names", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "He writes down everyone the ship loses: name, town, what they were carrying. He asks you for the ones before his time. You are ashamed of how short your answer is." },
			{ title = "A clean table", need = { gold = 60, items = { Bandage = 5 } }, asks = "Bring five bandages and sixty gold",
				text = "He scrubs the mess table white and forbids anyone to eat at it. The hands object until the first of them is carried to it and walks away again." },
			{ title = "The names read out", need = { harbour = "sirens_end" }, asks = "Put in at Siren's End",
				text = "In Siren's End grief is done at the top of one's voice. Brother Anselm stands on the pier with his book, and has never raised his in his life." },
		},
		paths = {
			a = { label = "“Read them. Loudly.”", text = "He reads until dark. By the end the whole pier is answering. The hands would follow him over the side, and he has asked them not to.", stats = { losses = 0.7, dread = 0.85 } },
			b = { label = "“Read them to the water.”", text = "He kneels and reads them so low that you hear only the sea. His hands are steadier after it than any you have seen.", stats = { losses = 0.45 } },
		},
	},
	Nerise = {
		name = "Nerise of the Cradle", post = "petition", from = "the deep-water clergy", harbour = "sirens_end", fee = 120, look = "Salt-white robe, wet at the hem on dry days.",
		hello = "“I will not ask her for anything. That is why she lets me ask.”",
		stats = { calm = 1.35 }, note = "The Sailor's Petition calms the hands 35% more.",
		chapters = {
			{ title = "Coin, fish and name", need = { soundings = 2 }, asks = "Two new entries in the log",
				text = "The coin is for the crossing and the fish is for courtesy. The name is the part that costs. Nerise has given hers so often that she looks up a moment late when it is called." },
			{ title = "No answer", need = { deep = true }, asks = "Take her out over deep water, out of sight of land",
				text = "She lowers an empty bowl on a line and draws it up full. That is all. “Did she answer?” asks a deckhand. “She did not refuse,” says Nerise, and she is weeping, and very happy." },
			{ title = "What the clergy cannot work out", need = { soundings = 3, items = { PathCoin = 3 } }, asks = "Three more entries, and three Path Coins",
				text = "Centuries of clergy have tried to learn by what rule ships are judged. Nerise has a theory. It fits on one side of a coin. She will show it to you, or she will sink it." },
		},
		paths = {
			a = { label = "“Show me.”", text = "You read it. You wish it were longer. The hands see your face and grow calm, which was perhaps the theory.", stats = { calm = 1.35, dread = 0.82 } },
			b = { label = "“Sink it.”", text = "She lets it go, and the water closes without a ring. Your petitions carry further than they used to.", stats = { calm = 1.8 } },
		},
	},
	Bram = {
		name = "Bram Hollis", post = "cook", from = "Brewham", harbour = "hearthholm", fee = 50, look = "Wide, red, permanently offended.",
		hello = "“I have cooked for worse people. Not many.”",
		stats = { stores = 0.78 }, note = "Stores last 22% longer.",
		chapters = {
			{ title = "Principle", need = { soundings = 1 }, asks = "One new entry in the log",
				text = "Bram mistrusts strangers on principle, and the ship is full of them. He serves them last, he serves them cold, and he knows by the third day who cannot eat onions." },
			{ title = "The small beer", need = { items = { Ration = 4 }, gold = 20 }, asks = "Bring four rations and twenty gold",
				text = "There is a cask behind the flour that is not in your books. By the smell it will be ready on Thursday. By his face you have not seen it." },
			{ title = "Neighbours", need = { harbour = "dalbry", soundings = 1 }, asks = "One more entry, then Dalbry",
				text = "Somebody on the pier calls your crew something. You do not catch the word. Bram does. It takes four people to get the ladle back, and one of them is you." },
		},
		paths = {
			a = { label = "“Open the cask.”", text = "It is the best thing any of you has drunk. There is singing. There is singing the next night as well.", stats = { stores = 0.78, dread = 0.86 } },
			b = { label = "“Double the soup.”", text = "He grumbles for a week and never serves a cold plate again.", stats = { stores = 0.55 } },
		},
	},
} :: { [string]: Officer }

-- Small works: earned by what a captain has done at sea, then paid for ship by ship at any yard. Every step is seen on her (meshes Fit_Work_<id><step>).
-- need: the count for each step; stat: what it changes, by `per` a step; takes: what the yard wants, times tier and step (Rules.WorkGold, WorkParts).
Data.WorkOrder = { "Caulking", "StemBands", "BoltRacks", "TakenBoards", "RunningGear", "DeckLamps", "LashedBarrels", "Grapnels", "StormLines", "SandBuckets" }
Data.Works = {
	Caulking = { name = "Caulking", deed = "Repairs made at sea", need = { 15, 50, 140 }, stat = "flood", per = -0.05, does = "Water through leaks", takes = "ShipTimber", looks = { "a few new planks", "larger planks all over", "one long strake with the tally cut in" }, desc = "Fresh oak let into old planks, and tar in every seam." },
	StemBands = { name = "Stem Bands", deed = "Ships rammed", need = { 3, 10, 30 }, stat = "ram", per = 0.05, does = "Ramming", takes = "Bar_Iron", looks = { "one iron band", "three iron bands", "an iron stem and a ram, notched" }, desc = "Iron bent hot around the stem, one band for each lesson." },
	BoltRacks = { name = "Bolt Racks", deed = "Bolts that struck home", need = { 40, 180, 600 }, stat = "reload", per = -0.02, does = "Loading time", takes = "ShipTimber", looks = { "one rack on deck", "three racks on deck", "heavy bolts along the rail, tagged in clay" }, desc = "Spare bolts within reach of the bows." },
	TakenBoards = { name = "Taken Boards", deed = "Ships sunk or taken", need = { 2, 8, 25 }, stat = "dread", per = -0.04, does = "Growing dread", takes = "ShipTimber", looks = { "two boards a side", "six boards a side", "the name board of the greatest" }, desc = "A plank from each ship you have beaten, nailed up by the stern." },
	RunningGear = { name = "Running Gear", deed = "Minutes under full sail", need = { 15, 60, 180 }, stat = "accel", per = 0.03, does = "Gathers way", takes = "SailCanvas", looks = { "new coils on deck", "coils fore and aft", "great blocks and wind ribbons aloft" }, desc = "Good blocks, new rope, and every coil where a hand expects it." },
	DeckLamps = { name = "Deck Lamps", deed = "Minutes at sea after dark", need = { 10, 40, 120 }, stat = "lamp", per = -0.06, does = "Lantern oil used", takes = "Bar_Iron", looks = { "two lamps aft", "four more along the rail", "two great lamps at the bow" }, desc = "Small lamps at the rail, so the great one need not burn so high." },
	LashedBarrels = { name = "Lashed Barrels", deed = "Voyages finished", need = { 3, 10, 30 }, stat = "stores", per = -0.05, does = "Stores used", takes = "ShipTimber", looks = { "two barrels", "a crate and a stack", "clay seals from Siren's End" }, desc = "Water and salt meat, roped down where the sea cannot have them." },
	Grapnels = { name = "Grapnels", deed = "Ships boarded", need = { 2, 6, 18 }, stat = "board", per = 0.07, does = "Boarding reach", takes = "Bar_Iron", looks = { "one hook a side", "two more a side", "the great boarding hook" }, desc = "Hooks on long lines, hung ready along the rail." },
	StormLines = { name = "Storm Lines", deed = "Great waves outlived", need = { 10, 40, 120 }, stat = "waveDamage", per = -0.04, does = "Harm from waves", takes = "SailCanvas", looks = { "lines amidships", "lines fore and aft", "storm ribbons and a carved wave" }, desc = "Lines stretched along the deck. Whoever holds one stays aboard." },
	SandBuckets = { name = "Sand Buckets", deed = "Fires outlived", need = { 3, 10, 25 }, stat = "burn", per = -0.07, does = "Fires last", takes = "Bar_Iron", looks = { "one stand of buckets", "three stands", "a row outside, over charred boards" }, desc = "Sand for oil, water for everything else." },
} :: { [string]: { name: string, deed: string, need: { number }, stat: string, per: number, does: string, takes: string, desc: string } }

-- Parts for the slots any yard can fit. The great parts cut from leviathans (LeviathanItems.Fittings) join them at Siren's End.
Data.PartOrder = { "IronBeak", "DeepKeel", "PaintedEyes", "DrakeSkull", "WaxedSails", "StormCanvas", "IronStrakes", "HidePlating", "RedLantern", "SeamLantern", "AshBowArms", "ShodRudder", "BogOakKeel", "CopperSheath", "WreckBell", "BoardingBridge", "WaveBoard", "OilKettle", "ThornRail", "WetHides" }
Data.Parts = {
	IronBeak = { name = "Iron Beak", slot = "ram", stats = { ram = 1.15, speed = 0.99 }, note = "Ramming +15%, speed -1%", yard = "ashenfell", color = "#77706A", icon = "charm", rarity = "uncommon",
		cost = { gold = 110, items = { Bar_Iron = 6 } }, desc = "Volcano-tempered iron over the stem. AshenFell makes them plain and makes them once." },
	DeepKeel = { name = "Deep Keel", slot = "keel", stats = { slopePull = 0.92, accel = 0.98 }, note = "Climbs waves 8% better, gathers way 2% slower", yard = "dalbry", color = "#6B5236", icon = "charm", rarity = "uncommon",
		cost = { gold = 90, items = { ShipTimber = 8, Bar_Lead = 3 } }, desc = "A hand's breadth more oak and a seam of lead. She goes up a sea like something with an opinion." },
	PaintedEyes = { name = "Painted Eyes", slot = "figurehead", stats = { dread = 0.94 }, note = "Dread grows 6% slower", yard = "dalbry", color = "#E9E3D9", icon = "charm", rarity = "common",
		cost = { gold = 35, items = { ShipTimber = 2 } }, desc = "Two eyes on the bow, so that the ship sees the water before the water sees the ship." },
	DrakeSkull = { name = "Salt-drake Skull", slot = "figurehead", stats = { dread = 0.88, ram = 1.05 }, note = "Dread grows 12% slower, ramming +5%", yard = "sirens_end", color = "#B6AE97", icon = "charm", rarity = "rare",
		cost = { gold = 240, items = { WhaleBone = 6, WhaleSinew = 2 } }, desc = "Hunted in the Cradle, boiled in seawater, lashed under the bowsprit. It has seen worse than you will." },
	WaxedSails = { name = "Waxed Sails", slot = "sails", stats = { sailHealth = 1.25 }, note = "Sails 25% tougher", yard = "dalbry", color = "#D9CDB4", icon = "roll", rarity = "uncommon",
		cost = { gold = 80, items = { SailCanvas = 8 } }, desc = "Wool and wax, sewn in long bands. Bolts go through them and leave only holes." },
	StormCanvas = { name = "Storm Canvas", slot = "sails", stats = { speed = 1.04, sailHealth = 1.1 }, note = "Speed +4%, sails 10% tougher", yard = "stormwall", color = "#5F6B73", icon = "roll", rarity = "rare",
		cost = { gold = 220, items = { SailCanvas = 12, Bar_Copper = 2 } }, desc = "Cut by people who have never had a calm day, and see no reason to plan for one." },
	IronStrakes = { name = "Iron Strakes", slot = "plating", stats = { hullHealth = 1.12, speed = 0.97 }, note = "Hull +12%, speed -3%", yard = "ashenfell", color = "#77706A", icon = "charm", rarity = "uncommon",
		cost = { gold = 180, items = { Bar_Iron = 10, ShipTimber = 4 } }, desc = "Bands of iron along the waterline, riveted hot and quenched in the harbour." },
	HidePlating = { name = "Leviathan-hide Skin", slot = "plating", stats = { hullHealth = 1.1, flood = 0.75 }, note = "Hull +10%, leaks run 25% slower", yard = "sirens_end", color = "#39422F", icon = "roll", rarity = "legendary",
		cost = { gold = 260, items = { LeviathanHide = 6, WhaleSinew = 4 } }, desc = "Olive black, stretched wet over the planking. Holes in it close halfway, out of habit." },
	RedLantern = { name = "Red Lantern", slot = "lantern", stats = { dread = 0.88 }, note = "Dread grows 12% slower", yard = "sirens_end", color = "#8F3C3C", icon = "flask", rarity = "uncommon",
		cost = { gold = 95, items = { Bar_Iron = 2, WhaleOil = 3 } }, desc = "A deep-water lantern of Siren's End. The flame is dark red and does not mind being under water." },
	SeamLantern = { name = "Seam-plate Lantern", slot = "lantern", stats = { lamp = 0.5, noise = 0.9, dread = 0.94 }, note = "Burns half the oil, heard 10% less, dread 6% slower", yard = "sirens_end", color = "#A9D6DE", icon = "flask", rarity = "legendary",
		cost = { gold = 280, items = { SeamPlate = 4, Bar_Silver = 2 } }, desc = "Panes cut from her side-plates. Cold light, pale and thin, and it goes on when the oil has not." },
	AshBowArms = { name = "Ash Bow-arms", slot = "bows", stats = { reload = 0.93 }, note = "Loads 7% faster", yard = "dalbry", color = "#A07C50", icon = "roll", rarity = "uncommon",
		cost = { gold = 120, items = { ShipTimber = 6, WhaleSinew = 3 } }, desc = "Limbs of mountain ash over the bone. Lighter to draw, quicker to forgive." },
	ShodRudder = { name = "Iron-shod Rudder", slot = "rudder", stats = { turn = 1.07 }, note = "Turns 7% better", yard = "ashenfell", color = "#5A3B2E", icon = "charm", rarity = "uncommon",
		cost = { gold = 100, items = { Bar_Iron = 4, ShipTimber = 3 } }, desc = "Longer in the blade and shod at the heel. It answers before you have finished asking." },
	-- made from what divers bring up (roblox/diving)
	BogOakKeel = { name = "Bog-oak Keel", slot = "keel", stats = { slopePull = 0.9, waveDamage = 0.92 }, note = "Climbs waves 10% better, 8% less hurt by them", yard = "dalbry", color = "#2E2823", icon = "charm", rarity = "rare",
		cost = { gold = 180, items = { BogOak = 6, Bar_Lead = 3 } }, desc = "Oak that lay in the dark until it turned black and heavy as iron. It has already been sunk, and is done with it." },
	CopperSheath = { name = "Copper Sheathing", slot = "plating", stats = { speed = 1.04, flood = 0.9 }, note = "Speed +4%, leaks run 10% slower", yard = "stormwall", color = "#A8693F", icon = "charm", rarity = "rare",
		cost = { gold = 210, items = { CopperSheathing = 8, Bar_Copper = 2 } }, desc = "Old sheets off old hulls, beaten flat again. Weed finds nothing to hold on to." },
	WreckBell = { name = "Wreck Bell", slot = "figurehead", stats = { dread = 0.84, noise = 1.08 }, note = "Dread grows 16% slower, heard 8% further", yard = "sirens_end", color = "#5F7F72", icon = "charm", rarity = "rare",
		cost = { gold = 260, items = { ShipsBell = 1, WhaleSinew = 2 } }, desc = "Rung for one crew already. Yours would rather hear it than the quiet." },
	-- gear that changes how she fights, and that everyone else sees coming
	BoardingBridge = { name = "Boarding Bridges", slot = "deck", stats = { board = 1.7, accel = 0.95 }, note = "Her lines reach 70% further, gathers way 5% slower", yard = "ashenfell", color = "#8A6A48", icon = "charm", rarity = "rare",
		cost = { gold = 190, items = { ShipTimber = 10, Bar_Iron = 4 } }, desc = "Two gangways with iron claws, stood on end at the rail. They come down once, and then it is one deck." },
	WaveBoard = { name = "Wave-board", slot = "deck", stats = { waveDamage = 0.8, speed = 0.98 }, note = "Waves hurt the hull 20% less, half as much water on deck, speed -2%", yard = "stormwall", color = "#7A6450", icon = "charm", rarity = "uncommon",
		cost = { gold = 130, items = { ShipTimber = 8, Bar_Copper = 2 } }, desc = "A plough of planks on the foredeck. What comes over the bow is shown the door on both sides." },
	OilKettle = { name = "Oil Kettle", slot = "deck", stats = { oil = 0.5, burn = 1.3 }, note = "Oil volleys use half the oil, she burns 30% longer", yard = "sirens_end", color = "#A8693F", icon = "flask", rarity = "rare",
		cost = { gold = 230, items = { Bar_Copper = 5, Bar_Iron = 3, WhaleOil = 4 } }, desc = "Whale oil kept on the boil over a dark red fire. Thin oil goes further. The hands do not lean on it twice." },
	ThornRail = { name = "Thorn Rail", slot = "plating", stats = { boarded = 0.5, turn = 0.97 }, note = "Others must come twice as near to throw their lines, turns 3% worse", yard = "ashenfell", color = "#6B5236", icon = "charm", rarity = "uncommon",
		cost = { gold = 140, items = { ShipTimber = 6, Bar_Iron = 6 } }, desc = "Stakes as long as a man, shod with iron, leaning out over the water. It says no before anyone asks." },
	WetHides = { name = "Wet Hides", slot = "plating", stats = { burn = 0.5, speed = 0.98 }, note = "Fires on board go out in half the time, speed -2%", yard = "dalbry", color = "#5E4636", icon = "roll", rarity = "uncommon",
		cost = { gold = 85, items = { SailCanvas = 4, WhaleSinew = 2 } }, desc = "Raw hides hung over the rail and soaked every watch. They smell of it. Fire does not care for them." },
} :: { [string]: Part }

-- Building stuff for ships, in ItemData's shape. The parts above join them (ShipItems does it).
Data.Items = {
	ShipTimber = { name = "Ship's Timber", kind = "material", rarity = "common", stack = 20, icon = "charm", weight = 4, color = "#6B5236", caption = "Ship material",
		desc = "Seasoned oak, squared and marked with a yard's brand." },
	SailCanvas = { name = "Sailcloth", kind = "material", rarity = "common", stack = 20, icon = "roll", weight = 2, color = "#D9CDB4", caption = "Ship material",
		desc = "Heavy cloth, sold by the bolt. It smells of rain before it has ever been in any." },
	WhaleBone = { name = "Dwarf Whale Bone", kind = "material", rarity = "uncommon", stack = 20, icon = "charm", weight = 5, color = "#B6AE97", caption = "Ship material",
		desc = "Hunted in the Cradle. Siren's End builds its working fleet of it." },
	WhaleSinew = { name = "Whale Sinew", kind = "material", rarity = "uncommon", stack = 20, icon = "roll", weight = 1, color = "#7D7053", caption = "Ship material",
		desc = "Dried, split and twisted. It wants to be short again, which is the whole secret of a rib bow." },
} :: { [string]: any }

return Data
