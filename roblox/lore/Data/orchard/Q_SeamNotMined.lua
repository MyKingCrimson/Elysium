--!strict
-- Purpose: questline "The seam not mined" (Astorre City at the foot of the Colum, levels 14-22): stages, NPCs,
--   dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Astorre City (the two thrones, the lift, beneath the city, the northern
-- terminus, the dragons); VIII The Dwarves of the Colum (the exiles' line, the songs); XI The dwarven agreement;
-- DM notes Astorre and the Dwarves of the Colum (a new mining guild does not know why a seam is left alone; the songs
-- below a certain depth; what lies behind the doors).
-- Canon guards: what became of the sealed dwarves is a DM truth and is NEVER said, hinted in words, or translated.
-- The player only hears a song nobody will translate and sees a silence played straight. The agreement's terms stay
-- unknown; only its effects are spoken. No dragon appears; the mountain only notices.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "seam_not_mined"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The seam not mined",
	region = "orchard.astorre",
	levels = { 14, 22 },
	summary = "A new mining guild in Astorre has found a rich seam the dwarves have never touched, and hires a "
		.. "Ringbearer to survey it because no dwarf will. The dwarves will not say why. The answer is an agreement with "
		.. "the elder dragons older than the comet, whose terms only the throne keeps; under it lies a silence nobody in "
		.. "the city will break. The player decides whether the guild breaks ground.",
	next = nil,

	stages = {
		{ id = "guild", title = "A rich seam", objective = "Hear out the mining guild in the human quarter.", canon = "book",
			src = "DM notes Astorre (a new mining guild does not know why the dwarves leave a seam alone)" },
		{ id = "survey", title = "The survey", objective = "Look at the seam above the dwarven terraces.", canon = "new" },
		{ id = "smith", title = "Ask a dwarf", objective = "Ask a dwarven smith why the seam is left alone.", canon = "derived",
			src = "VIII The Dwarves of the Colum (practical until someone asks about the doors)" },
		{ id = "library", title = "The royal library", objective = "Find someone who reads for the throne.", canon = "book",
			src = "IX Astorre City (the throne pays scholars who read from outside the seals)" },
		{ id = "choice", title = "Break ground or not", objective = "Tell the guild what you found.", canon = "new" },
		{ id = "after", title = "The lift at night", objective = "Astorre goes on. Listen to the lift.", canon = "book",
			src = "IX Astorre City (the lift's soft, regular sound at night)" },
	},

	npcs = {
		{ id = "tolliver", name = "Bram Tolliver", role = "Founded the Copper Plain mining guild", people = "Human",
			place = "astorre.lower_square", greeting = "tolliver_hello", canon = "new",
			src = "DM notes Astorre (a new mining guild)",
			notes = "Human, from the plain below. Honest, ambitious, a little proud of not being a dwarf. Not a villain." },
		{ id = "gunnhild", name = "Gunnhild Ashdelve", role = "Smith of the upper terraces", people = "Dwarf",
			place = "astorre.terraces", greeting = "gunnhild_hello", canon = "new",
			src = "IX Astorre City (forges not cold in a generation); VIII The Dwarves of the Colum",
			notes = "Practical, funny, generous with work. Goes silent at the doors. Never explains the silence." },
		{ id = "orrin", name = "Orrin Vael", role = "Reads for the throne", people = "Dwarf", place = "astorre.library",
			greeting = "orrin_hello", canon = "new", src = "IX Astorre City (the throne's scholars, mostly dwarves)",
			notes = "Has read the records behind the hidden wing. The look on his face is the only answer he gives." },
		{ id = "haggler", name = "An Aesir trader", role = "Down from the Fringe", people = "Aesir", place = "astorre.lower_square",
			greeting = "haggler_hello", canon = "derived", src = "IX Astorre City (the Aesir trade)",
			notes = "Haggling over the price of a new shoulder. Comic relief; respects anyone who has won a fight." },
	},

	dialogue = {
		tolliver_hello = {
			speaker = "tolliver",
			text = "A Ringbearer, good. There's a seam above the terraces richer than anything on the plain, and not one "
				.. "dwarf in this city will set a pick to it, or say why. I'll pay you to look at it.",
			replies = {
				{ text = "I'll look at it.", tag = "starts a quest", go = "tolliver_go",
					effects = { { startQuest = Q }, { setStage = { quest = Q, stage = "survey" } } } },
				{ text = "Why not a dwarf?", go = "tolliver_why" },
			},
			canon = "derived", src = "DM notes Astorre (the new mining guild does not know why)",
		},
		tolliver_why = {
			speaker = "tolliver",
			text = "Ask one. They're the most practical people on the continent, and they'll talk metal with you all night. "
				.. "Ask about that seam and they find something else to do.",
			next = "tolliver_hello",
			canon = "derived", src = "VIII The Dwarves of the Colum (practical until someone asks about the doors)",
		},
		tolliver_go = {
			speaker = "tolliver",
			text = "Take the lift up. Everyone does; it's half the city's income. The seam's past the last terrace, where "
				.. "the vents stop. You'll see the colour in the rock.",
			canon = "derived", src = "IX Astorre City (the lift, one of the few safe ways up the Colum)",
		},
		seam_look = {
			speaker = "self",
			text = "The ore runs bright through the rock, barely hidden. Old pick marks stop a hand's width short of it, "
				.. "all along the face, as if every miner here once agreed on the same line.",
			effects = { { setStage = { quest = Q, stage = "smith" } } },
			canon = "derived", src = "XI The dwarven agreement (the dwarves do not mine certain seams)",
		},
		gunnhild_hello = {
			speaker = "gunnhild",
			text = "Looking for work? I've always got work. Hold this. No, by the haft. There. What brings a Ringbearer "
				.. "up to the terraces?",
			variants = {
				{ when = { people = { "Dwarf" } }, text = "Kin of the Colum, welcome home. Looking for work? I've always got "
					.. "work. Hold this. No, by the haft. There. What brings you up to the terraces?" },
			},
			replies = {
				{ text = "The seam past the last terrace.", go = "gunnhild_seam", when = { stageAtLeast = { quest = Q, stage = "smith" } } },
				{ text = "Just looking at the forges.", go = "gunnhild_forges" },
			},
			canon = "derived", src = "IX Astorre City (dwarven smithing); owner's ruling (kin welcome kin)",
		},
		gunnhild_forges = {
			speaker = "gunnhild",
			text = "Not gone cold in a generation. The system's older than us, mind. Read the maker's marks closely and "
				.. "you'll see we inherited more than we invented. Don't tell the tourists.",
			canon = "book", src = "IX Astorre City (forge vents); VIII The Dwarves of the Colum (they inherited the mechanical system)",
		},
		gunnhild_seam = {
			speaker = "gunnhild",
			text = "That seam's not ours. There's an agreement with the ones up the mountain, older than the comet. We "
				.. "don't dig there, they don't close the passes. That's all a smith knows.",
			replies = {
				{ text = "Who made the agreement?", go = "gunnhild_who" },
				{ text = "And the doors under the city?", go = "gunnhild_doors" },
			},
			canon = "book", src = "XI The dwarven agreement (seams, passes, zones; terms not public)",
		},
		gunnhild_who = {
			speaker = "gunnhild",
			text = "The first of us, before the sky cracked. What they gave for it, nobody knows. The throne keeps the "
				.. "records. Try the library; ask for a reader, not a librarian.",
			effects = { { setStage = { quest = Q, stage = "library" } } },
			canon = "book", src = "XI The dwarven agreement (what the first dwarves gave, nobody knows; records in the sealed library)",
		},
		gunnhild_doors = {
			speaker = "gunnhild",
			text = "...",
			next = "gunnhild_doors_after",
			canon = "derived", src = "DM notes The Dwarves of the Colum (ask about the doors and the practicality ends; play the silence straight)",
		},
		gunnhild_doors_after = {
			speaker = "self",
			text = "She looks at the forge for a long moment, then goes back to work as if you had not spoken. You do not "
				.. "ask again.",
			effects = { { setFlag = "asked_about_doors" }, { setStage = { quest = Q, stage = "library" } } },
			canon = "derived", src = "DM notes The Dwarves of the Colum (the closest thing the city has to a wound)",
		},
		deep_song = {
			speaker = "self",
			effects = { { setFlag = "heard_deep_song" }, { openDocument = "song_fragment" } },
			text = "From a cellar that should not go this deep, a dwarf is singing, low, in a language older than the "
				.. "city. When you come closer, the song stops, and nobody is there.",
			canon = "book", src = "DM notes The Dwarves of the Colum (an old song only sung below a certain depth, overheard)",
		},
		orrin_hello = {
			speaker = "orrin",
			text = "A reader, you asked for. Yes. The throne pays a few of us to read what can be read from outside the "
				.. "seals: marker stones, inscriptions, the odd piece of metalwork. We list. We never publish.",
			replies = {
				{ text = "What does the agreement give the dragons?", go = "orrin_terms" },
				{ text = "What did you read about the halls?", go = "orrin_halls" },
			},
			canon = "book", src = "IX Astorre City (the throne's scholars; findings listed, never published)",
		},
		orrin_terms = {
			speaker = "orrin",
			text = "Its terms aren't public, and I won't make them so. Its effects are: seams, passes, zones. Break the "
				.. "first and you test the second. Tell your guildmaster that, in those words.",
			effects = { { setStage = { quest = Q, stage = "choice" } } },
			canon = "book", src = "XI The dwarven agreement (effects public, terms in the sealed library)",
		},
		orrin_halls = {
			speaker = "orrin",
			text = "...",
			next = "orrin_halls_after",
			canon = "book", src = "DM notes Astorre (the look that settles on the scholars' faces is what reading those records does)",
		},
		orrin_halls_after = {
			speaker = "self",
			text = "Whatever he has read, it has settled into his face and stayed there. He turns a page you cannot see "
				.. "and says, very gently, that you should ask about the agreement instead.",
			next = "orrin_hello",
			canon = "derived", src = "DM notes Astorre (the throne knows; its scholars wear what they read)",
			-- Canon guard: never say what is behind the doors. This is as close as the game goes.
		},
		tolliver_report = {
			speaker = "tolliver",
			text = "Well? Is it as rich as it looks?",
			replies = {
				{ text = "It's under an agreement with the dragons. Leave it.", go = "tolliver_leave",
					effects = { { setFlag = "seam_left" } } },
				{ text = "It's rich. Dig.", go = "tolliver_dig", effects = { { setFlag = "seam_dug" } } },
			},
			canon = "new",
		},
		tolliver_leave = {
			speaker = "tolliver",
			text = "Dragons. Right. I came up from the plain thinking dwarves were just stubborn. I'll draw the line where "
				.. "their pick marks stop. Here's your fee, and thank you for not letting me find out.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "seam_not_mined_complete" } },
			canon = "new",
		},
		tolliver_dig = {
			speaker = "tolliver",
			text = "Then we dig. Here's your fee. If the dwarves won't, the plain will.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "seam_not_mined_complete" } },
			next = "mountain_turns",
			canon = "new",
		},
		mountain_turns = {
			speaker = "self",
			text = "That night the lift runs late and nobody sleeps through it. High above the snowline, something very large "
				.. "has turned its head toward the city, and every dwarf in Astorre knows it.",
			canon = "derived", src = "XI The dwarven agreement (dragons do not refuse passage while the seams are left)",
			-- Consequence stays atmospheric until a dragon system exists; standing changes come from the reward.
		},
		tolliver_after = {
			speaker = "tolliver",
			text = "The guild's doing well enough on the plain. I keep a copy of your report on my desk.",
			variants = {
				{ when = { flag = "seam_dug" }, text = "The seam's paying. The dwarves won't drink with my crews, and the lift "
					.. "runs late most nights. I tell myself that's a coincidence." },
			},
			canon = "new",
		},
		haggler_hello = {
			speaker = "haggler",
			text = "Four ingots for a shoulder? I tore the last one off a frost troll myself. Look at the grain on that. "
				.. "You've fought something, Ringbearer. Tell this dwarf what a good shoulder is worth.",
			variants = {
				{ when = { people = { "Aesir" } }, text = "Kin! Down from the Fringe too? Tell this dwarf what a good shoulder "
					.. "is worth. Four ingots, he says. I tore the last one off a frost troll myself." },
			},
			canon = "derived", src = "IX Astorre City (the Aesir trade: haggling over the price of a new shoulder)",
		},
	},

	documents = {
		song_fragment = {
			id = "song_fragment",
			head = "Words you remember from a song in a cellar, in a language you do not speak",
			body = {
				"The tune went down, and down again, the way a stair does.",
				"One word came back many times. Nobody in Astorre will tell you what it means.",
			},
			canon = "derived", src = "VIII The Dwarves of the Colum (songs sung only below a certain depth, never translated)",
		},
	},
}

return quest
