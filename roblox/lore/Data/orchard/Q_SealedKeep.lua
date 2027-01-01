--!strict
-- Purpose: the first questline, "The Sealed Keep" (Hearthholm, the Orchard, levels 1-3): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Hearthholm, X Ringbearers and the Carriage, VI Angels of Amaria,
-- VI Corruption, II The Warden of the Way, II Aranyi, VII The Orchard and the Gilded Path, DM notes for each.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "sealed_keep"
-- While the map has no rooms (it marks no way down into the crypt), the search happens outside: the lord lies in the
-- graveyard, the household comes out at the keep's side door, and Isolde meets the player before the gate.
local ROOMS = "hearthholm.crypt_door"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The sealed keep",
	region = "orchard.hearthholm",
	levels = { 1, 3 },
	summary = "The Carriage of Appointment sets the player down at Hearthholm three days after Joe posted his notice. "
		.. "The lord is dead, his wife has sealed the keep with the elders, children and wounded inside, "
		.. "and a nascent Angel of Amaria is forming in the throne room. Joe will lead anyone who is willing. "
		.. "The aim is to get out everyone who is still themselves before they join it.",
	next = { "long_road_south" },

	stages = {
		{ id = "carriage", title = "The Carriage", objective = "Take the ring from the black box.",
			canon = "book", src = "X Ringbearers and the Carriage" },
		{ id = "notice", title = "A notice on the door", objective = "Read the notice on the tavern door.",
			canon = "book", src = "IX Hearthholm" },
		{ id = "first_cup", title = "The first cup", objective = "Speak to Joe at the tavern.",
			canon = "book", src = "IX Hearthholm" },
		{ id = "prepare", title = "Before the door", objective = "See the smith and the keeper of Aranyi's shrine.",
			canon = "derived", src = "IX Hearthholm (the people)" },
		{ id = "hold_green", title = "Hold the green", objective = "Hold the green with Joe. Burn the fallen.",
			canon = "derived", src = "IX Hearthholm; VI Corruption (after death)" },
		{ id = "mansion", title = "The lord's manor", objective = "Search the lord's manor and its grounds for the way down to the crypt.",
			variants = { { when = { notMarked = ROOMS }, title = "The lord's key", objective = "Find the lord in the graveyard behind his manor." } },
			canon = "new", src = "Owner's ruling, Dec 15: the way in runs through the lord's house and the crypt; owner's battlemap, Dec 22" },
		{ id = "crypt", title = "The crypt", objective = "Cross the crypt under the rise. Burn what you find there.",
			variants = { { when = { notMarked = ROOMS }, title = "The unlit pyre", objective = "Lay the lord to rest and light his pyre." } },
			canon = "new", src = "Owner's ruling, Dec 15; VI Corruption (after death)" },
		{ id = "household", title = "The household", objective = "Find everyone in the keep who is still themselves.",
			variants = { { when = { notMarked = ROOMS }, objective = "Unlock the side door of the keep. Lead out everyone who is still themselves." } },
			canon = "derived", src = "VI Angels of Amaria (the signs); IX Hearthholm" },
		{ id = "throne_room", title = "The throne room", objective = "Stop Lady Isolde.",
			variants = { { when = { notMarked = ROOMS }, title = "Before the gate", objective = "Stop Lady Isolde at the gate of the keep." } },
			canon = "derived", src = "IX Hearthholm; DM notes Hearthholm" },
		{ id = "aftermath", title = "Confirm the burn", objective = "Speak to Joe on the green.",
			canon = "derived", src = "X The Inquisition; VI Corruption" },
	},

	npcs = {
		{ id = "joe", name = "Joe", role = "Keeps the tavern", people = "Human", place = "hearthholm.tavern",
			greeting = "joe_hello", canon = "book", src = "IX Hearthholm (the tavern)",
			notes = "Was a paladin at the Wall and stopped. Never says so. Rarely drinks. Will not talk about Lumengard. "
				.. "Gives advice freely, orders nobody. Who he is and why he left are OPEN CANON: hint, never state." },
		{ id = "lady", name = "Isolde Varrow", role = "Lady of Hearthholm", people = "Human", place = "hearthholm.keep.throne",
			greeting = "lady_hello", canon = "book", src = "IX Hearthholm (what has happened)",
			notes = "Unnamed in the book; name proposed Dec 15, pending owner OK. Estranged, came back already in Amaria's service, prepared for twenty years. "
				.. "Speaks with kindness: corruption is love at scale, not evil. People: assumed human (book does not say)." },
		{ id = "shrinekeeper", name = "Mother Wenna", role = "Keeps Aranyi's shrine", people = "Human",
			place = "hearthholm.shrine_aranyi", greeting = "shrine_hello", canon = "book", src = "IX Hearthholm (the people)",
			notes = "An old woman whose knowledge of the forest goes well beyond her training. Unnamed in the book; name proposed Dec 15, pending owner OK." },
		{ id = "smith", name = "Haldor Brannock", role = "Third of the Brannocks at the forge", people = "Dwarf",
			place = "hearthholm.smithy", greeting = "smith_hello", canon = "book", src = "IX Hearthholm (the people)",
			notes = "One dwarven family has run the smithy for three generations. Unnamed in the book; name proposed Dec 15, pending owner OK. Written as 'he' "
				.. "for now, change freely. Trainer and vendor hook for the crafting system." },
		{ id = "lord", name = "Edmund Varrow", role = "Lord of Hearthholm, dead", people = "Human", place = "hearthholm.crypt",
			greeting = "lord_body", canon = "new", src = "IX Hearthholm (what has happened); X Ringbearers",
			notes = "Ringbearer of Auramvale stock, sent south twenty years ago. Competent, handy with a sword, did not love the "
				.. "place. Unnamed in the book; name proposed Dec 15. Speaks only through his ledger. His wife laid him in the "
				.. "crypt unburned, so his flesh is still Amaria's (VI Corruption): he is the crypt's guardian fight." },
		{ id = "carriage", name = "The Carriage of Appointment", role = "", people = "None", place = "hearthholm.carriage",
			greeting = "carriage_ask", canon = "book", src = "X Ringbearers and the Carriage",
			notes = "The driver is invisible and never speaks or answers. Horse count differs every time it is counted." },
	},

	dialogue = {
		-- The Carriage --------------------------------------------------------------------------------
		carriage_wake = {
			speaker = "self",
			text = "The last thing you remember is the moment before you died. Then this: a carriage, already moving, "
				.. "and a black box at its centre.",
			variants = {
				{ when = { people = { "Orc" } }, text = "The moment before you died, and under it, older moments: other lives, "
					.. "other deaths, all of them yours. Then this: a carriage, already moving, and a black box at its centre." },
			},
			next = "carriage_box",
			canon = "book", src = "X Ringbearers and the Carriage",
		},
		carriage_box = {
			speaker = "self",
			text = "In the box lies a ring. It is warm, and it is yours, the way your own hand is yours.",
			replies = {
				{ text = "Take the ring.", go = nil, effects = {
					{ giveItem = "ring_of_potential" },
					{ setStage = { quest = Q, stage = "notice" } },
				} },
			},
			canon = "derived", src = "X Ringbearers and the Carriage (the ring)",
		},
		carriage_ask = {
			speaker = "self",
			text = "Nobody answers. You count the horses ahead, and lose the count, and count again.",
			effects = { { setFlag = "counted_horses" } },
			canon = "book", src = "X Ringbearers and the Carriage; DM notes (count the horses)",
		},

		-- The notice on the tavern door (opened by the notice board in NpcWorld) ---------------------------------
		notice_door = {
			speaker = "self",
			text = "A notice is nailed to the tavern door. The ink is three days old and the hand is steady.",
			effects = {
				{ openDocument = "joes_notice" },
				{ setFlag = "read_joes_notice" },
				{ setStage = { quest = Q, stage = "first_cup" } },
			},
			canon = "derived", src = "IX Hearthholm (the notice)",
		},

		-- Joe -----------------------------------------------------------------------------------------
		joe_hello = {
			speaker = "joe",
			text = "You came in off the Carriage. Sit down. The first cup is paid for. I wrote that, and I meant it.",
			replies = {
				{ text = "I read your notice.", go = "joe_notice", when = { flag = "read_joes_notice" } },
				{ text = "Where am I?", go = "joe_where" },
				{ text = "What is this ring?", go = "joe_ring" },
				{ text = "Not now.", go = nil },
			},
			canon = "book", src = "IX Hearthholm (the notice)",
		},
		joe_where = {
			speaker = "joe",
			text = "Hearthholm. End of the coast road, with the sea below us and a broken pass behind. Most who come off that "
				.. "Carriage ask me the way home next. I can't help with that one.",
			variants = { -- until the village stands on the coast
				{ when = { notMarked = "hearthholm.graveyard" }, text = "Hearthholm. A broken pass on one side, the long road on the other. "
					.. "Most who come off that Carriage ask me the way home next. I can't help with that one." },
			},
			next = "joe_hello",
			canon = "derived", src = "IX Hearthholm; X Ringbearers (nobody can reach the Gardens); owner, Dec 22 (the village lies on the south-west coast, off the Gilded Path)",
		},
		joe_ring = {
			speaker = "joe",
			text = "It's yours. Nobody can wear it but you, and nobody can take it to any use. It also means everything "
				.. "that watches this world can see you. Get used to that.",
			next = "joe_hello",
			canon = "derived", src = "X Ringbearers and the Carriage (the ring)",
		},
		joe_notice = {
			speaker = "joe",
			text = "Then you know most of it. The lord is dead. His wife sealed the doors with our elders and children "
				.. "inside, and something is forming in the throne room.",
			replies = {
				{ text = "What is forming in there?", go = "joe_angel" },
				{ text = "Why not send for the Inquisition?", go = "joe_inquisition" },
				{ text = "I'll go in with you.", tag = "starts a quest", go = "joe_accept" },
				{ text = "Why should I?", go = "joe_why" },
			},
			canon = "book", src = "IX Hearthholm",
		},
		joe_angel = {
			speaker = "joe",
			text = "An Angel of Amaria. When enough of the corrupted want to belong at once, they run together into one "
				.. "thing. The Inquisition watches for twelve. There are more than twelve in that keep.",
			next = "joe_notice",
			canon = "derived", src = "VI Angels of Amaria; DM notes Hearthholm",
		},
		joe_inquisition = {
			speaker = "joe",
			text = "The pass was half a day's ride to the Wall. Sixty years ago the bridge went into the ravine with half "
				.. "the cliff. The long road runs through Vessina Sangrata. Nobody would be left to save.",
			next = "joe_notice",
			canon = "derived", src = "IX Hearthholm (the broken pass)",
		},
		joe_why = {
			speaker = "joe",
			text = "I won't give you a reason. I don't order anyone through that door. If you come, come because you chose to.",
			next = "joe_notice",
			canon = "derived", src = "IX Hearthholm (the notice); DM notes (he will not order anyone)",
		},
		joe_accept = {
			speaker = "joe",
			text = "Good. Get your kit seen to at the smithy. Then go to the old woman at Aranyi's shrine. "
				.. "She knows the signs better than I do. They come up from the wharf at dusk.",
			variants = {
				{ when = { people = { "Aesir" } }, text = "You were watching how I hold the sword. Most here don't notice. "
					.. "Get your kit seen to at the smithy, then go to the old woman at Aranyi's shrine. They come up from the wharf at dusk." },
			},
			effects = { { setStage = { quest = Q, stage = "prepare" } } },
			canon = "derived", src = "IX Hearthholm (the tavern; what has happened)",
		},
		joe_lumengard = {
			-- Shown if the player asks about the Wall or Lumengard at any point after first_cup.
			speaker = "joe",
			text = "I don't talk about Lumengard.",
			canon = "book", src = "IX Hearthholm (the tavern)",
		},

		-- The shrine-keeper ---------------------------------------------------------------------------
		shrine_hello = {
			speaker = "shrinekeeper",
			text = "Joe sent you. Sit, then. You'll want to know what you're walking into, and nobody at the Wall ever "
				.. "tells it straight.",
			variants = {
				{ when = { people = { "Werewolf" } }, text = "Ah. She marked your line, long ago, and the rage went out of it "
					.. "when the debt was paid. She still remembers her wolves. Sit. Joe sent you." },
				{ when = { people = { "Tiefling" } }, text = "Don't mind the looks the village gives you. Your mark is a scar "
					.. "from a devil's feeding, generations back. It has nothing to do with the Valley. Sit. Joe sent you." },
				{ when = { people = { "Vanir" } }, text = "You hear the green, don't you. Most who come off that Carriage "
					.. "can't. Sit. Joe sent you." },
			},
			replies = {
				{ text = "What is the corruption?", go = "shrine_corruption" },
				{ text = "How do I know it's close?", go = "shrine_signs" },
				{ text = "What do I do with the dead?", go = "shrine_dead" },
				{ text = "I'm ready.", go = "shrine_done" },
			},
			canon = "derived", src = "IX Hearthholm; II Aranyi (the wolves); VIII Tieflings and Aasimar",
		},
		shrine_corruption = {
			speaker = "shrinekeeper",
			text = "It isn't cruel. That's the trouble. It finds what a person wants most, makes it bigger, and gives it "
				.. "all at once. It never asks what that costs them.",
			next = "shrine_corruption_2",
			canon = "derived", src = "VI Corruption",
		},
		shrine_corruption_2 = {
			speaker = "shrinekeeper",
			text = "Those who lived honest come through it strange but whole. Those who buried what they were come out "
				.. "as something nobody would know. Remember that when you see faces you knew.",
			next = "shrine_hello",
			canon = "derived", src = "VI Corruption (the honest and the suppressed)",
		},
		shrine_signs = {
			speaker = "shrinekeeper",
			text = "Warmth in a shut room. Light through the shutters like morning, whatever the hour. Beasts that won't "
				.. "settle by the walls. And people who say they only want to belong.",
			next = "shrine_hello",
			canon = "book", src = "VI Angels of Amaria (the signs)",
		},
		shrine_dead = {
			speaker = "shrinekeeper",
			text = "Burn them. Their flesh stays hers after the heart stops, and it sours the ground it lies in. "
				.. "The Inquisition ends every fight with three words. Confirm the burn.",
			next = "shrine_hello",
			canon = "book", src = "VI Corruption (after death)",
		},
		shrine_done = {
			speaker = "shrinekeeper",
			text = "Then go with the green's blessing. When you come to the golden road, press a coin into it, "
				.. "if you have one to spare. Better if you don't.",
			effects = { { setFlag = "saw_shrinekeeper" } },
			canon = "derived", src = "II The Warden of the Way (the offering)",
		},

		-- The smith -----------------------------------------------------------------------------------
		smith_hello = {
			speaker = "smith",
			text = "Three generations my family has kept this forge, and the keep's iron with it. Joe says you're going in. "
				.. "Let's see what you're carrying.",
			variants = {
				{ when = { people = { "Dwarf" } }, text = "Well. Colum blood, and off the Carriage, of all roads. Sit by the fire, kin; you're among family here. "
					.. "Now, Joe says you're going in. Let's see what you're carrying." },
			},
			replies = {
				{ text = "Look over my gear.", tag = "opens the forge", go = nil, effects = { { setFlag = "saw_smith" } } },
				{ text = "Can the keep doors be opened?", go = "smith_doors" },
				{ text = "It's good to see another dwarf.", when = { people = { "Dwarf" } }, go = "smith_kin" },
				{ text = "Later.", go = nil },
			},
			canon = "new", src = "IX Hearthholm (the people: the dwarven smithy)",
		},
		smith_kin = {
			speaker = "smith",
			text = "Where you came from, I'd guess there weren't many of us. Here there are plenty, and the Colum is a "
				.. "long walk north. When this is done, you'll eat at my table.",
			next = "smith_hello",
			canon = "derived", src = "Owner's ruling, Dec 15: non-humans are common on Aster Eve, rare on the Gardens",
		},
		smith_doors = {
			speaker = "smith",
			text = "My grandfather hung those doors, and she's barred them from inside. No iron of mine moves them from out here. "
				.. "But the old crypt runs under the rise, and its stair comes up in the keep's undercroft.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "My grandfather hung those doors, and she's barred them from inside. No iron of mine "
					.. "moves them. But there's a small door in the keep's side, and that one only has a lock." },
			},
			next = "smith_crypt",
			canon = "new", src = "Owner's ruling, Dec 15 (the way in)",
		},
		smith_crypt = {
			speaker = "smith",
			text = "The way down is in the graveyard behind the lord's manor. The grate under the grave house is our work. "
				.. "The lord kept the key, so look in his house.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "The lord wore the key. They carried him out to the graveyard behind his manor and built "
					.. "him a pyre, and nobody has had the heart to light it. Find him. Do that much for him, and take the key." },
			},
			effects = { { setFlag = "saw_smith" } },
			canon = "new", src = "Owner's ruling, Dec 15 (the way in); owner's battlemap, Dec 22 (graveyard behind the manor)",
		},

		-- The lord's manor ----------------------------------------------------------------------------
		mansion_enter = {
			speaker = "self",
			text = "The house has been shut for days, and it is warm. Light lies across the floor through the shutters, "
				.. "the colour of early morning. It is past midnight.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "The lord's house is locked and dark, and its walls are warm to the hand. Behind it a path "
					.. "runs down to the graveyard." },
			},
			effects = { { setStage = { quest = Q, stage = "mansion" } } },
			canon = "derived", src = "VI Angels of Amaria (the signs: warmth in closed rooms, a morning light through shutters)",
		},
		mansion_box = {
			speaker = "self",
			text = "On the lord's desk, a small box lined with cloth, shaped to hold something the size of a hen's egg. "
				.. "It is empty. The cloth is still warm. Beside it lies an iron key with the Brannock mark.",
			variants = {
				{ when = { flag = "found_crypt_key" }, text = "On the lord's desk, a small box lined with cloth, shaped to hold "
					.. "something the size of a hen's egg. It is empty. The cloth is still warm." },
			},
			replies = {
				{ text = "Take the key.", when = { notFlag = "found_crypt_key" }, go = nil, effects = {
					{ setFlag = "found_crypt_key" }, { giveItem = "key_crypt_grate" }, { openDocument = "lords_ledger" },
				} },
				{ text = "Read the papers.", when = { flag = "found_crypt_key" }, go = nil, effects = { { openDocument = "lords_ledger" } } },
				{ text = "Leave it.", go = nil },
			},
			canon = "derived", src = "IX Hearthholm (the cursed crystal he found on the shore)",
		},
		grave_house = {
			speaker = "self",
			text = "Among the graves stands a small stone house. Inside, a stair goes down into the rock, and at its foot is an "
				.. "iron grate with the Brannock mark.",
			replies = {
				{ text = "Unlock the grate.", when = { flag = "found_crypt_key" }, go = nil, effects = {
					{ setStage = { quest = Q, stage = "crypt" } },
				} },
				{ text = "Leave it for now.", go = nil },
			},
			canon = "new", src = "Owner's ruling, Dec 15 (the way in); owner's battlemap, Dec 22 (graveyard behind the manor)",
		},

		-- The crypt -----------------------------------------------------------------------------------
		crypt_enter = {
			speaker = "self",
			text = "Old lords of the keep lie in niches along the walls, bones and dust. The newer dead were laid out on the "
				.. "floor, whole and unburned. The ground around them is soft and dark.",
			canon = "derived", src = "VI Corruption (after death: unburned flesh sours the ground it lies in)",
		},
		lord_body = {
			speaker = "self",
			text = "Lord Edmund Varrow, laid out in his best coat, unburned. His ring is still on his hand. It will not come "
				.. "off, and you understand it would be no use to you if it did.",
			next = "crypt_burned", -- played after the guardian falls (QuestFlow foe lord_guardian)
			canon = "derived", src = "X Ringbearers (the ring cannot be passed on or stolen to any use); IX Hearthholm",
		},
		crypt_burned = {
			speaker = "self",
			text = "The fire takes. The soft ground hisses and goes still. The undercroft stair is ahead.",
			effects = { { setFlag = "crypt_burned" }, { setStage = { quest = Q, stage = "household" } } },
			canon = "derived", src = "VI Corruption (confirm the burn)",
		},

		-- Outside, while the map has no rooms ---------------------------------------------------------
		lord_bier = {
			speaker = "self",
			text = "Lord Edmund Varrow lies under a white sheet, on a pyre nobody has lit. The ground around it is soft and warm. "
				.. "Under the sheet, he sits up.",
			replies = {
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setStage = { quest = Q, stage = "crypt" } } } },
				{ text = "Step back.", go = nil },
			},
			canon = "derived", src = "VI Corruption (after death: the flesh stays hers after the heart stops)",
		},
		lord_pyre = {
			speaker = "self",
			text = "You light the pyre, and it burns tall and clean. The ground goes still. On a post beside it hang his coat, a small "
				.. "iron key, and some loose leaves from a ledger.",
			effects = { { setFlag = "crypt_burned" }, { openDocument = "lords_ledger" }, { setStage = { quest = Q, stage = "household" } } },
			canon = "derived", src = "VI Corruption (confirm the burn)",
		},
		side_door = {
			speaker = "self",
			text = "The key turns. Warm air comes out, and a light like early morning. Three people stand just inside, holding on to "
				.. "one another. Behind them, nobody else answers.",
			effects = { { setFlag = "side_door_open" } },
			canon = "derived", src = "VI Angels of Amaria (the signs)",
		},
		lady_comes_out = {
			speaker = "self",
			text = "The great gate opens by itself. Morning light falls across the steps. Lady Isolde walks out alone, smiling, and "
				.. "the gate shuts behind her.",
			canon = "derived", src = "VI Angels of Amaria (the signs); IX Hearthholm",
		},

		-- Lady Isolde -----------------------------------------------------------------------------
		lady_hello = {
			speaker = "lady",
			text = "You came alone, didn't you. Everyone off that Carriage comes alone. Nobody in this room will ever be "
				.. "alone again.",
			variants = {
				{ when = { notMarked = ROOMS }, text = "You came alone, didn't you. Everyone off that Carriage comes alone. Nobody behind this "
					.. "gate will ever be alone again." },
			},
			replies = {
				{ text = "Let them go.", go = "lady_go" },
				{ text = "Your husband is dead.", go = "lady_husband" },
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setFlag = "lady_fight" } } },
			},
			canon = "derived", src = "IX Hearthholm; VI Angels of Amaria",
		},
		lady_go = {
			speaker = "lady",
			text = "Go where? Back to the green, to wait for help that can't come down the old road? They wanted something "
				.. "strong enough to keep them safe. I gave it to them.",
			next = "lady_hello",
			canon = "derived", src = "IX Hearthholm (what has happened)",
		},
		lady_husband = {
			speaker = "lady",
			text = "Edmund found her gift on the shore, and even with it in his hands he held himself apart. Twenty years "
				.. "he lived here and never loved it. I loved it enough for both of us.",
			next = "lady_hello",
			canon = "derived", src = "IX Hearthholm (what has happened)",
		},

		-- Aftermath -----------------------------------------------------------------------------------
		joe_after = {
			speaker = "joe",
			text = "Confirm the burn, they'd say at the Wall. We've done that. What's in the throne room isn't something "
				.. "we can burn, and it won't grow now. Nobody's left in there to join it.",
			next = "joe_after_2",
			canon = "derived", src = "VI Angels of Amaria (unmaking); X The Inquisition",
		},
		joe_after_2 = {
			speaker = "joe",
			text = "The Inquisition has to unmake it. That means the long road. North to Vessina Sangrata, then the golden road "
				.. "down to the Wall. I can't leave the village. You can.",
			replies = {
				{ text = "I'll carry word to the Wall.", tag = "starts a quest", go = nil, effects = {
					{ setStage = { quest = Q, stage = "aftermath" } },
					{ startQuest = "long_road_south" },
					{ reward = "sealed_keep_complete" },
				} },
				{ text = "Not yet.", go = nil },
			},
			canon = "derived", src = "IX Hearthholm (the broken pass); owner, Dec 22 (the course of the roads)",
		},
	},

	documents = {
		joes_notice = {
			id = "joes_notice",
			head = "A notice posted outside Joe's tavern",
			body = {
				"To any traveller reading this who is willing and able: the keep doors are sealed. The lord is dead. "
					.. "The lord's wife is responsible. There is, by every account I trust, an Angel of Amaria in the "
					.. "throne room, and the people we love are inside with it.",
				"I have held this village for as long as I am able. I cannot enter the keep alone. I will not order "
					.. "anyone here to follow me. If you are willing, find me at the tavern. The first cup is paid for.",
			},
			foot = "Joe. Posted three days before the carriage arrived",
			canon = "book", src = "IX Hearthholm (quoted whole)",
		},
		lords_ledger = {
			id = "lords_ledger",
			head = "Loose leaves in the lord's tax ledger",
			body = {
				"Taxes in. The Orchard council asks for the same figures as last year, in a different order.",
				"Found a crystal on the shore below the wharf. Clear as water and warm in the hand. Kept it.",
				"The dream again. Wings, and arms around me, and nobody asking anything of me ever again.",
				"She has come back. Twenty years, and she walks in as if she had stepped out for an hour. "
					.. "The household likes her better than they ever liked me.",
			},
			canon = "derived", src = "IX Hearthholm (what has happened): crystal on the shore, visions of an angel's embrace, estranged wife",
		},
	},
}

return quest
