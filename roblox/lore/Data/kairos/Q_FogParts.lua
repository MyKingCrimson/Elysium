--!strict
-- Purpose: questline "The fog parts" (the City of Kairos, levels 30-38): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX The City of Kairos (the ferry, the four districts, the three manners, the
-- jellyfish, the undead upper class, Thinking Machines and Hounds, beneath the spire, the rebellion); IX Luprecal;
-- X The Contract of Second Life; DM notes Kairos and Luprecal (who pays for the rebellion; outsiders are not yet watched).
-- Canon guards: Kairos never appears in person (only his sixty-four statues). Luprecal never admits anything; a player
-- who works out the truth holds "the most dangerous secret in Kairos" (flag knows_dead_file) and nobody confirms it.
-- The rebellion's leaders stay titled (the Heartless Commander, the Soulful Dead). Thane is never named in game.
-- Ties to the undeath system: signing the Contract here sets flag second_life_signed (SecondLife.lua reads it later).

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "fog_parts"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The fog parts",
	region = "kairos",
	levels = { 30, 38 },
	summary = "Every dock keeps one berth empty. A Ringbearer who ties up in it pays the ferryman one obol and wakes in "
		.. "the green twilight of Kairos, where three manners matter more than laws and every visitor is offered the "
		.. "Contract of Second Life before nightfall. In the Third Ring a Houndmaster wants an outsider's eyes, and a "
		.. "rebellion wants an outsider's hands, because outsiders are not yet watched. Whichever way the player turns, "
		.. "the report they carry ends in a dead file, and the dead files lead to the most loyal lich in the city.",

	stages = {
		{ id = "berth", title = "The empty berth", objective = "Pay the ferryman one obol.", canon = "book",
			src = "IX The City of Kairos (the ferry: one empty berth at every dock; one obol)" },
		{ id = "fog", title = "The fog parts", objective = "Go into the fog and speak with the clerk of the Outer Ring.", canon = "derived",
			src = "IX The City of Kairos (the fog parts for those the Lord wishes to receive)" },
		{ id = "nightfall", title = "Before nightfall", objective = "Hear the Contract of Second Life in the Second Ring.", canon = "book",
			src = "IX The City of Kairos (before nightfall every visitor is offered the Contract)" },
		{ id = "outsider", title = "Not yet watched", objective = "Find the Houndmaster in the Third Ring.", canon = "derived",
			src = "DM notes Kairos (the rebellion needs people from outside, because outsiders are not yet watched)" },
		{ id = "courier", title = "A sealed vial", objective = "Carry the vial to the prosthetic atelier and see who collects it.", canon = "new" },
		{ id = "dead_file", title = "The dead files", objective = "Ask the archive what became of your report.", canon = "derived",
			src = "DM notes Luprecal (twice he has stopped a purge by sending the intelligence to a dead file)" },
		{ id = "court", title = "The court of heads", objective = "Attend Luprecal at the edge of the high court.", canon = "derived",
			src = "IX Luprecal" },
		{ id = "after", title = "One obol home", objective = "Take the ferry when you are ready.", canon = "derived",
			src = "IX The City of Kairos (the ferry)" },
	},

	npcs = {
		{ id = "ferryman", name = "The ferryman", role = "Does not announce his arrivals", people = "Unknown",
			place = "auramvale.river_wharves", greeting = "ferryman_berth", canon = "book", src = "IX The City of Kairos (the ferry)",
			notes = "Never spawned as a rig: he speaks through the empty berth object. Says almost nothing." },
		{ id = "hesper", name = "Hesper Valk", role = "Clerk of welcome, Outer Ring", people = "Human", place = "kairos.outer_ring",
			greeting = "hesper_welcome", canon = "new", src = "IX The City of Kairos (the Outer Ring: the living commune)",
			notes = "Living, came willingly for the medicine. Warm, exact. Recites the manners like a prayer she likes." },
		{ id = "corvin", name = "Notary Corvin Ashe", role = "Contracts of the Second Ring", people = "Human", place = "kairos.second_ring",
			greeting = "corvin_offer", canon = "new", src = "X The Contract of Second Life; IX The City of Kairos (the Second Ring)",
			notes = "Undead (continued) for ninety years. Never hurries. Treats a refusal as a postponement." },
		{ id = "ysolde", name = "Houndmaster Ysolde Marr", role = "Handler of a tracking Hound", people = "Human", place = "kairos.third_ring",
			greeting = "ysolde_hello", canon = "new", src = "IX The City of Kairos (Hounds and Houndmasters)",
			notes = "Living. Her Hound extends her judgement and never overrides it; she speaks to it like a colleague." },
		{ id = "nim", name = "Nim Calloway", role = "Apprentice at a prosthetic atelier", people = "Human", place = "kairos.atelier",
			greeting = "nim_collect", canon = "new", src = "IX The City of Kairos (prosthetic ateliers in the Third Ring); the rebellion",
			notes = "Living, from the Outer Ring. Carries for the rebellion. Frightened and stubborn." },
		{ id = "soulful", name = "The Soulful Dead", role = "Keeps everything his brother lost", people = "Human", place = "kairos.mortuary",
			greeting = "soulful_hello", canon = "book", src = "IX The City of Kairos (the rebellion)",
			notes = "Undead, and more alive than anyone in the city. Never named. Never says who pays." },
		{ id = "sorter", name = "A Thinking Machine", role = "Sorts the dead files", people = "Unknown", place = "kairos.archive",
			greeting = "sorter_hello", canon = "derived", src = "IX The City of Kairos (Thinking Machines: some sort a library for a century)",
			notes = "Grafted flesh, exactly as much will as its task needs. Answers what is asked, literally." },
		{ id = "luprecal", name = "Luprecal", role = "First student of his Lordship", people = "Unknown", place = "kairos.high_court",
			greeting = "luprecal_hello", canon = "book", src = "IX Luprecal",
			notes = "The most loyal lich to anyone who watches. Fawning in public, patient beyond measure. Never admits. "
				.. "Viatic rule: do not approach, warn or threaten him." },
	},

	dialogue = {
		-- The berth (a quest object at a dock) ----------------------------------------------------------------------
		ferryman_berth = {
			speaker = "ferryman",
			text = "A long boat lies in the berth nobody uses, with a cloaked figure at the stern. A hand comes out, palm up. "
				.. "It wants one obol, the common coin of the road. Nothing else is said.",
			replies = {
				{ text = "Put an obol in the hand.", tag = "costs an obol", go = "ferryman_paid",
					effects = { { reward = "kairos_ferry" }, { setFlag = "kairos_ferry_paid" }, { setStage = { quest = Q, stage = "fog" } } } },
				{ text = "Step back onto the dock.", },
			},
			canon = "book", src = "IX The City of Kairos (the ferry; the ferryman charges one obol)",
		},
		ferryman_paid = {
			speaker = "self",
			text = "The boat goes down instead of out. Tunnels pass overhead that are on no chart, lit by drifting jellyfish. "
				.. "When it rises again, the air is green and the fog is already parting.",
			canon = "derived", src = "IX The City of Kairos (underwater tunnels on no chart; the jellyfish light; green twilight)",
		},

		-- The Outer Ring -------------------------------------------------------------------------------------------------
		fog_enter = {
			speaker = "self",
			text = "A ring of fog lit from inside by green fire that gives no warmth. It parts for you, politely, the way a "
				.. "servant steps aside. Behind it the streets are clean and the twilight never changes.",
			canon = "book", src = "IX The City of Kairos (fog ring lit by green fell-fire that gives no warmth; permanent green twilight)",
		},
		hesper_welcome = {
			speaker = "hesper",
			effects = { { openDocument = "manners" } },
			text = "You've come a long way. The fog parts for those the Lord wishes to receive, and it has parted for you. "
				.. "Welcome. Three manners, guest, and they matter more than our laws.",
			replies = {
				{ text = "Tell me the manners.", go = "hesper_manners" },
				{ text = "Who is the Lord?", go = "hesper_lord" },
			},
			canon = "book", src = "IX The City of Kairos (the welcome; the manners enforced more strictly than the laws)",
		},
		hesper_lord = {
			speaker = "hesper",
			text = "His Lordship. Look up: the spire is visible from every district, and so are his statues. Sixty-four of "
				.. "them. You'll learn to say his name warmly. Everyone does.",
			next = "hesper_manners",
			canon = "book", src = "IX The City of Kairos (the obsidian spire; sixty-four identities; manner three)",
		},
		hesper_manners = {
			speaker = "hesper",
			text = "Do not remark on the lineage of any citizen of rank. Do not study the jellyfish. Do not speak of his "
				.. "Lordship with indifference. Guests without manners leave by the fog that brought them.",
			replies = {
				{ text = "Why not study the jellyfish?", go = "hesper_jelly" },
				{ text = "I'll keep them.", go = "hesper_contract", effects = { { setStage = { quest = Q, stage = "nightfall" } } } },
			},
			canon = "book", src = "IX The City of Kairos (the three manners)",
		},
		hesper_jelly = {
			speaker = "hesper",
			text = "They were the first creatures to reach immortality, and his Lordship reveres them. As for why no one may "
				.. "study them: no reason has ever been given in public. I wouldn't ask twice.",
			replies = {
				{ text = "Then I won't.", go = "hesper_manners" },
				{ text = "I'd like a closer look at one all the same.", tag = "breaks a manner", go = "walked_out" },
			},
			canon = "book", src = "IX The City of Kairos (the jellyfish; the decree has no public reason)",
		},
		hesper_contract = {
			speaker = "hesper",
			text = "Then before nightfall, a notary of the Second Ring will offer you the Contract. Every visitor hears it. "
				.. "It isn't rude to refuse. It's only rude not to listen.",
			canon = "book", src = "IX The City of Kairos (before nightfall every visitor is offered the Contract of Second Life)",
		},

		-- The Second Ring: the Contract -----------------------------------------------------------------------------
		corvin_offer = {
			speaker = "corvin",
			effects = { { openDocument = "contract_summary" } },
			text = "The Contract of Second Life. If you die finally, you wake here instead, in this ring, continued. Your "
				.. "term is set by what you are; your citizenship comes after. Read it. I've time.",
			replies = {
				{ text = "I'll sign.", tag = "Contract of Second Life", go = "corvin_signed",
					effects = { { setFlag = "second_life_signed" } } },
				{ text = "What does it cost?", go = "corvin_cost" },
				{ text = "Not tonight.", go = "corvin_later" },
			},
			canon = "derived", src = "X The Contract of Second Life; IX The City of Kairos (the Second Ring); lore SecondLife.lua (default terms)",
		},
		corvin_cost = {
			speaker = "corvin",
			text = "Less than it costs the rich, who pay for extensions with money that outlives them. The oldest of us were "
				.. "continued before the Wall was lit. You didn't hear that from me.",
			next = "corvin_offer",
			canon = "book", src = "IX The City of Kairos (the undead upper class: saying it in public is punished by exile)",
		},
		corvin_signed = {
			speaker = "corvin",
			text = "Signed and witnessed. Go and live, guest. You're expected in the Third Ring; a Houndmaster asked for an "
				.. "outsider, and you're the only one we have this week.",
			effects = { { setStage = { quest = Q, stage = "outsider" } } },
			canon = "new",
		},
		corvin_later = {
			speaker = "corvin",
			text = "Postponed, then. Nobody refuses; they postpone. You're expected in the Third Ring. A Houndmaster asked "
				.. "for an outsider, and you're the only one we have this week.",
			effects = { { setFlag = "second_life_postponed" }, { setStage = { quest = Q, stage = "outsider" } } },
			canon = "new",
		},

		-- The Third Ring: the Hound and the vial ----------------------------------------------------------------------
		ysolde_hello = {
			speaker = "ysolde",
			text = "You're the outsider. Good: nobody watches you yet. Something leaves the atelier on Wire Street every "
				.. "week and my Hound loses it at the door. Carry this vial there and see who takes it.",
			replies = {
				{ text = "Why can't your Hound follow it?", go = "ysolde_hound" },
				{ text = "I'll carry it.", tag = "takes a sealed vial", go = "ysolde_go",
					effects = { { setStage = { quest = Q, stage = "courier" } } } },
			},
			canon = "new", src = "IX The City of Kairos (Hounds are built towards one mastery; outsiders not yet watched)",
		},
		ysolde_hound = {
			speaker = "ysolde",
			text = "She tracks, and she's the best in the ring. But a Hound extends my judgement; she never overrides it. "
				.. "If she loses a trail, someone taught it to be lost. That's what worries me.",
			next = "ysolde_hello",
			canon = "derived", src = "IX The City of Kairos (each Hound extends its Houndmaster's judgement and never overrides it)",
		},
		ysolde_go = {
			speaker = "ysolde",
			text = "Come back and tell me a face. Only a face; I'll do the rest. And guest: in this ring we don't ask what "
				.. "the clinics are for.",
			canon = "new",
		},
		nim_collect = {
			speaker = "nim",
			text = "That's mine. Please. It's for a man in the Second Ring who isn't supposed to need medicine, and does. "
				.. "If the Houndmaster sent you, then you've already seen my face. What will you tell her?",
			replies = {
				{ text = "Nothing. Take it and go.", go = "nim_warned", effects = { { setFlag = "warned_courier" }, { setStage = { quest = Q, stage = "dead_file" } } } },
				{ text = "Your face. It's my job.", go = "nim_reported", effects = { { setFlag = "reported_courier" }, { setStage = { quest = Q, stage = "dead_file" } } } },
				{ text = "Who is the man?", go = "nim_who" },
			},
			canon = "new", src = "IX The City of Kairos (the rebellion builds; the Soulful Dead)",
		},
		nim_who = {
			speaker = "nim",
			text = "Someone who kept everything his brother lost. That's all I'll say to a stranger with a Hound behind them.",
			next = "nim_collect",
			canon = "derived", src = "IX The City of Kairos (the Soulful Dead kept everything his brother lost)",
		},
		nim_warned = {
			speaker = "nim",
			text = "Then come to the mortuary architect's on Lamp Row, after. Someone wants to thank you. Don't bring the "
				.. "Houndmaster's question with you.",
			canon = "new",
		},
		nim_reported = {
			speaker = "self",
			text = "You give Ysolde the face. She writes it down, thanks you, and files the page. Two days later the purge she "
				.. "promised has not happened, and nobody in the ring will say why.",
			canon = "derived", src = "DM notes Luprecal (twice he stopped a purge of a rebel cell by sending the intelligence to a dead file)",
		},
		soulful_hello = {
			speaker = "soulful",
			text = "You let Nim go. Thank you. My brother would have asked what you want for it; he can't help asking. I'll "
				.. "only say that someone inside this city warns us, and we have never learned who.",
			replies = {
				{ text = "How do the warnings come?", go = "soulful_how" },
				{ text = "I'll keep your secret.", effects = { { setFlag = "met_soulful" } } },
			},
			canon = "derived", src = "IX The City of Kairos (the rebellion; the brothers); DM notes Kairos (someone inside pays)",
		},
		soulful_how = {
			speaker = "soulful",
			text = "A file goes missing, a purge goes quiet, two people meet who never should have. The archive calls those "
				.. "pages dead. Ask it, if you like. It only answers what it is asked.",
			effects = { { setFlag = "met_soulful" } },
			canon = "derived", src = "DM notes Luprecal (information, arranged meetings, intelligence sent to a dead file)",
		},

		-- The archive -------------------------------------------------------------------------------------------------
		sorter_hello = {
			speaker = "sorter",
			text = "Files: living, continued, dead. Which file is asked for.",
			replies = {
				{ text = "The Houndmaster's report on Wire Street.", go = "sorter_dead", when = { flag = "reported_courier" } },
				{ text = "The pages that go quiet.", go = "sorter_dead", when = { flag = "met_soulful" } },
				{ text = "Nothing. Thank you.", },
			},
			canon = "derived", src = "IX The City of Kairos (Thinking Machines: exactly as much will as the task needs)",
		},
		sorter_dead = {
			speaker = "sorter",
			text = "Dead file. Transferred by order of an office of the high court. Seal: a lich's seal. The office is "
				.. "asked for. The office is the First Student's. No further question is asked.",
			effects = { { setFlag = "knows_dead_file" }, { setStage = { quest = Q, stage = "court" } } },
			canon = "derived", src = "DM notes Luprecal (the dead files are his doing)",
		},

		-- The high court ----------------------------------------------------------------------------------------------
		luprecal_hello = {
			speaker = "luprecal",
			text = "A Ringbearer, in our city, with manners. How rare, and how welcome. His Lordship's hospitality is the "
				.. "finest on Aster Eve; I have had a very long time to be certain of it.",
			replies = {
				{ text = "You were his first student.", go = "luprecal_student" },
				{ text = "The dead files carry your seal.", go = "luprecal_files", when = { flag = "knows_dead_file" } },
				{ text = "Thank you for the welcome.", go = "luprecal_farewell" },
			},
			canon = "derived", src = "IX Luprecal (the most outwardly loyal, most fawning lich in the network)",
		},
		luprecal_public = {
			speaker = "luprecal",
			text = "Welcome, welcome. Have you seen the statues? Sixty-four, and every one a likeness. His Lordship is "
				.. "generous with his faces. Enjoy the city, Ringbearer.",
			canon = "derived", src = "IX Luprecal (fawning in public); IX The City of Kairos (sixty-four statues)",
		},
		luprecal_student = {
			speaker = "luprecal",
			text = "His first, and I like to think his most grateful. He opened a door to a cold child once. Some people "
				.. "spend their whole lives deciding what that was worth. I have decided.",
			next = "luprecal_hello",
			canon = "derived", src = "IX Luprecal (a foundling on the spire's doorstep; kept for a likeness)",
		},
		luprecal_files = {
			speaker = "luprecal",
			text = "Do they? Then the office is careless, and I'll speak to it. A failed thing has still happened, you "
				.. "know. Its happening changes what a city is. Good evening, Ringbearer.",
			effects = { { setFlag = "luprecal_knows_you_know" } },
			next = "luprecal_farewell",
			canon = "derived", src = "DM notes Luprecal (a rebellion that fails has still happened, and its happening changes what the city is)",
			-- Canon guard: he admits nothing. The line is his reasoning, never a confession.
		},
		luprecal_farewell = {
			speaker = "luprecal",
			text = "Go gently. The fog will part for you again; it remembers manners. And it remembers the other thing too.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "fog_parts_complete" } },
			canon = "new",
		},

		-- Exile: a broken manner (the jellyfish question) --------------------------------------------------------------
		walked_out = {
			speaker = "self",
			text = "Two of the watch, both dead, take your elbows without unkindness and walk you back into the fog. When it "
				.. "thins, you are on a dock you don't recognise, beside one empty berth.",
			effects = { { setFlag = "kairos_exiled" } },
			canon = "book", src = "IX The City of Kairos (guests without manners leave by the fog; the watch is entirely undead)",
		},
	},

	documents = {
		manners = {
			id = "manners",
			head = "A card pressed into a guest's hand at the edge of the fog",
			body = {
				"His Lordship welcomes you. The city keeps three manners:",
				"1. Do not remark on the lineage of any citizen of rank.",
				"2. Do not study the jellyfish.",
				"3. Do not speak of his Lordship with indifference.",
			},
			foot = "Guests without manners are encouraged to leave by the same fog that brought them.",
			canon = "book", src = "IX The City of Kairos (the manners)",
		},
		contract_summary = {
			id = "contract_summary",
			head = "The Contract of Second Life, as a notary reads it aloud",
			body = {
				"On the final death of the undersigned, the Contract acts: the undersigned wakes in the Second Ring of the "
					.. "City of Kairos, continued.",
				"The term of continuance is set by the nature of the undersigned. Citizenship follows the term.",
				"Extensions may be purchased.",
			},
			foot = "Witnessed under the spire.",
			canon = "derived", src = "X The Contract of Second Life; lore SecondLife.lua (default terms, owner-approved Dec 15)",
		},
	},
}

return quest
