--!strict
-- Purpose: questline "The second pour" (Brewham, the Orchard, levels 3-5): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Brewham; VII The Orchard and the Gilded Path (its upkeep; the tavern song);
-- IX Vessina Sangrata (humans in long debt to the houses; House Montefalcor); X The Viatics.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "second_pour"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The second pour",
	region = "orchard.brewham",
	levels = { 3, 5 },
	summary = "Brewham mistrusts strangers on principle and defends its neighbours at any cost. The night the player "
		.. "arrives, the tavern-keepers' road fund, which pays the Viatics to keep Brewham's stretch of the Path, is stolen, "
		.. "and the stranger is the first suspect. The thief is a neighbour in long debt to House Montefalcor. "
		.. "How the player handles it decides whether Brewham ever pours them a second glass.",
	next = { "thirty_names" },

	stages = {
		{ id = "first_pour", title = "The first pour", objective = "Take a drink at the Barley Mow.", canon = "derived",
			src = "IX Brewham (strangers mistrusted on principle)" },
		{ id = "fund_gone", title = "The fund", objective = "Answer Rosamund Hale.", canon = "derived",
			src = "IX Brewham (the tavern-keepers keep the road fund)" },
		{ id = "trail", title = "Wet barley", objective = "Find where the fund chest went.", canon = "new" },
		{ id = "debt", title = "In debt to the river", objective = "Speak to Wat Fenner.", canon = "derived",
			src = "IX Vessina Sangrata (humans employed by the houses, married into them, or in long debt to them)" },
		{ id = "factor", title = "The factor", objective = "Deal with House Montefalcor's factor.", canon = "derived",
			src = "IX Vessina Sangrata (House Montefalcor uses the people's affection ruthlessly)" },
		{ id = "choice", title = "Neighbours", objective = "Bring the fund back to the Barley Mow.", canon = "derived",
			src = "IX Brewham (neighbours defended at any cost)" },
		{ id = "second_pour", title = "The second pour", objective = "Drink with Brewham.", canon = "new" },
	},

	npcs = {
		{ id = "rosamund", name = "Rosamund Hale", role = "Keeps the Barley Mow; holds the road fund", people = "Human",
			place = "brewham.barley_mow", greeting = "rosa_hello", canon = "new", src = "IX Brewham (its tavern-keepers)",
			notes = "Among the richest commoners in the Orchard and does not look it. Mistrusts strangers on principle, "
				.. "not out of malice. Would burn the town down for a neighbour." },
		{ id = "wat", name = "Wat Fenner", role = "Brewer, third of his name", people = "Human", place = "brewham.fenner_maltings",
			greeting = "wat_hello", canon = "new", src = "IX Brewham; IX Vessina Sangrata (long debt to the houses)",
			notes = "His father borrowed from House Montefalcor's factor to rebuild after a bad harvest. The debt has grown "
				.. "every year since. Stole the fund to pay one instalment, meaning to put it back." },
		{ id = "corrado", name = "Corrado Vell", role = "Factor of House Montefalcor", people = "Human",
			place = "brewham.river_road_inn", greeting = "corrado_hello", canon = "new",
			src = "IX Vessina Sangrata (House Montefalcor: stewards of mortal labourers, best liked, ruthless with it)",
			notes = "A mortal employee of the house, polite, warm and exact. Never threatens. Never forgives a figure." },
		{ id = "ancel", name = "Brother Ancel Marsh", role = "Road priest of the Viaticum", people = "Human",
			place = "brewham.barley_mow", greeting = "ancel_brewham", canon = "new", src = "X The Viatics",
			notes = "Same NPC as in The road remembers. Never refuses a Brewham ale; nobody has ever written down why." },
	},

	dialogue = {
		rosa_hello = {
			speaker = "rosamund",
			text = "One cup. Strangers get one cup in Brewham, and they pay for it. Don't take it to heart. "
				.. "Nobody here trusts anyone they didn't grow up next to.",
			variants = {
				{ when = { flag = "brewham_friend" }, text = "Sit down, neighbour. You know where the second cask is." },
			},
			replies = {
				{ text = "Pay for the cup.", tag = "costs coin", go = "rosa_cup", effects = { { setStage = { quest = Q, stage = "fund_gone" } } } },
				{ text = "Why the mistrust?", go = "rosa_why" },
				{ text = "What's the second pour?", go = "rosa_second" },
			},
			canon = "derived", src = "IX Brewham (strangers mistrusted on principle)",
		},
		rosa_why = {
			speaker = "rosamund",
			text = "Because a stranger leaves. A neighbour stays and has to look you in the eye for forty years. "
				.. "We'll fight to the last for the ones who stay.",
			next = "rosa_hello",
			canon = "derived", src = "IX Brewham (famously bad-tempered and famously loyal)",
		},
		rosa_second = {
			speaker = "rosamund",
			text = "The second pour's for friends. You'll hear the song after it, if you ever hear it. Most strangers don't.",
			next = "rosa_hello",
			canon = "new", src = "VII (the Brewham tavern song, sung especially after the second pour)",
		},
		rosa_cup = {
			speaker = "rosamund",
			text = "Wait. The chest. The road fund chest was under this bar an hour ago. Every tavern in town paid into it. "
				.. "And you're the only face in here I don't know.",
			replies = {
				{ text = "I didn't take it. Let me find it.", go = "rosa_find" },
				{ text = "Search me if you like.", go = "rosa_search" },
			},
			canon = "derived", src = "IX Brewham (the tavern-keepers keep the fund that pays the Viatics)",
		},
		rosa_search = {
			speaker = "rosamund",
			text = "Hm. Nothing. That doesn't make you innocent, it makes you careful. Go on, then. Find it.",
			next = "rosa_find",
			canon = "new",
		},
		rosa_find = {
			speaker = "rosamund",
			text = "That fund keeps our stretch of the Path smooth. Miss a season and the coins wear dull, and then the road "
				.. "stops looking after us. Bring it back by morning.",
			effects = { { setStage = { quest = Q, stage = "trail" } } },
			canon = "derived", src = "VII (where the coins can no longer be felt, the protection has thinned)",
		},
		trail_barley = {
			speaker = "self",
			text = "Behind the Barley Mow, the mud holds a cart's track and a scatter of wet malted barley. "
				.. "It leads toward the maltings on the river road.",
			effects = { { setStage = { quest = Q, stage = "debt" } } },
			canon = "new",
		},

		wat_hello = {
			speaker = "wat",
			text = "You're the stranger from the Mow. I know why you're here. It's under the malt. All of it. "
				.. "I was going to put it back before anyone counted.",
			replies = {
				{ text = "Why take it?", go = "wat_why" },
				{ text = "Who do you owe?", go = "wat_who" },
				{ text = "Give it to me.", go = "wat_give" },
			},
			canon = "new",
		},
		wat_why = {
			speaker = "wat",
			text = "My father borrowed from the river after a black harvest. Twenty years I've paid, and it's bigger than "
				.. "when he signed. One payment's due at dawn. Miss it and they take the maltings.",
			next = "wat_hello",
			canon = "derived", src = "IX Vessina Sangrata (long debt; in Sangratan accounting the three are not exclusive)",
		},
		wat_who = {
			speaker = "wat",
			text = "House Montefalcor. They're the kind ones. Everyone says so. Their factor's at the river road inn, "
				.. "waiting for me.",
			next = "wat_hello",
			canon = "derived", src = "IX Vessina Sangrata (House Montefalcor, best liked by the human population)",
		},
		wat_give = {
			speaker = "wat",
			text = "Take it. Rosamund will have me out of Brewham. Unless... they'd never do that to a neighbour. "
				.. "Would they? I don't know any more.",
			effects = { { giveItem = "brewham_road_fund" }, { setStage = { quest = Q, stage = "factor" } } },
			canon = "new",
		},

		corrado_hello = {
			speaker = "corrado",
			text = "You're not Master Fenner. A friend of his? How good of you. The house is fond of Brewham. "
				.. "It's fond of everyone who owes it.",
			replies = {
				{ text = "How much does he owe?", go = "corrado_figure" },
				{ text = "Pay his instalment myself.", tag = "costs coin", go = "corrado_paid", effects = { { setFlag = "paid_wat_debt" } } },
				{ text = "Give him another season.", go = "corrado_season" },
			},
			canon = "derived", src = "IX Vessina Sangrata (House Montefalcor uses that affection ruthlessly)",
		},
		corrado_figure = {
			speaker = "corrado",
			text = "Less than his father borrowed, if you count in kindness. More, if you count in coin. "
				.. "The house counts in coin. It's how it stays kind.",
			next = "corrado_hello",
			canon = "new",
		},
		corrado_season = {
			speaker = "corrado",
			text = "A season can be arranged. Seasons are always arranged. The house will remember the favour, and so "
				.. "will Master Fenner, for a long time.",
			effects = { { setFlag = "wat_season" } },
			canon = "derived", src = "IX Vessina Sangrata (credit on terms that give long-term leverage)",
		},
		corrado_paid = {
			speaker = "corrado",
			text = "Settled, for this year. You'll find the house writes your name down beside his now. "
				.. "We keep good books.",
			canon = "new",
		},

		rosa_return = {
			speaker = "rosamund",
			text = "That's the chest. Every coin? Then who had it? Tell me, and Brewham deals with it.",
			replies = {
				{ text = "Wat Fenner took it. He owes House Montefalcor.", go = "rosa_named", effects = { { setFlag = "named_wat" } } },
				{ text = "I found it. Who took it doesn't matter now.", go = "rosa_unnamed", effects = { { setFlag = "shielded_wat" } } },
			},
			canon = "new",
		},
		rosa_named = {
			speaker = "rosamund",
			text = "Wat. Of course it's Wat. Fool. Why didn't he come to us? We'd have paid the river ourselves. "
				.. "Nobody takes a Brewham neighbour's maltings. Nobody.",
			next = "rosa_second_pour",
			canon = "derived", src = "IX Brewham (neighbours defended at any cost)",
		},
		rosa_unnamed = {
			speaker = "rosamund",
			text = "You know, and you won't say. Somebody's neighbour, then. That's the most Brewham thing a stranger's "
				.. "ever done in this room.",
			next = "rosa_second_pour",
			canon = "new",
		},
		rosa_second_pour = {
			speaker = "rosamund",
			text = "Sit down. No, not there. Here, by the cask. That's the second pour. Don't spill it; they'll sing.",
			effects = { { setFlag = "brewham_friend" }, { setStage = { quest = Q, stage = "second_pour" } }, { reward = "second_pour_complete" } },
			canon = "new",
		},

		ancel_brewham = {
			speaker = "ancel",
			text = "Brother Ancel, again. Yes, I'm drinking. The Order never refuses a Brewham ale. Nobody has written "
				.. "down why, and I'd thank you not to be the first.",
			canon = "book", src = "IX Brewham (by long arrangement the Viatics never refuse a Brewham ale; it is not written down)",
		},
	},

	documents = {
		fund_ledger = {
			id = "fund_ledger",
			head = "The road fund ledger, inside the chest lid",
			body = {
				"Barley Mow, two crowns. The Cooper's Rest, two crowns. Old Hob's, one crown and a cask. "
					.. "The Fennerhouse, one crown, owing.",
				"Paid to the Viaticum for the Brewham stretch, spring and autumn. Received with thanks, A. M.",
			},
			canon = "new", src = "IX Brewham (the fund that pays the Viatics to maintain their stretch)",
		},
		tavern_song = {
			id = "tavern_song",
			head = "The Brewham song, sung after the second pour",
			body = {
				"Step you light upon the gilded road, / step you light, the toll is owed. / Drop you copper, drop you gold, / "
					.. "the road remembers what is told.",
			},
			canon = "book", src = "VII The Orchard and the Gilded Path (a Brewham tavern song)",
		},
	},
}

return quest
