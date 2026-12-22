--!strict
-- Purpose: questline "The host drinks last" (Vessina Sangrata and the River of Wine, levels 8-14): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Vessina Sangrata (the ten houses, blood and wine, three customs, the three
-- pillars); IX Sanguinius of House Sangiovessa; VII The Orchard (the River of Wine); DM notes Vessina and Sanguinius.
-- Part of the long road south: the player carries word of the Hearthholm Angel toward the Wall.
-- Canon guard: inside Sangrata his true name goes unsaid (IX Sanguinius), so no text a player reads in Vessina uses it.
-- Canon guard: Noctyr's survival is a DM truth. The game shows Sanguinius receiving a letter; it never says from whom.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "host_drinks_last"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The host drinks last",
	region = "orchard.vessina_sangrata",
	levels = { 8, 14 },
	summary = "Since the pass at Hearthholm fell, the coast's only road to the Wall goes through Vessina Sangrata, where the "
		.. "Wall's convoys load and the houses weigh every crate. The player needs a house's seal to send word of the Hearthholm Angel south on the "
		.. "next Inquisition convoy. House Aglionero offers it for burning a new wave still; the new wave offers a "
		.. "faster way for protecting it; an Inquisition agent wants House Nebbiarno's barred research on the side. "
		.. "Whatever the player chooses, the seal is finally pressed by Sanguinius himself, who is handed a letter "
		.. "while they stand there and goes very still.",
	next = { "eleventh_day" },

	stages = {
		{ id = "gates", title = "The first glass", objective = "Enter Vessina Sangrata.", canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)" },
		{ id = "seal", title = "Weighed by the crate", objective = "Find a house that will seal your message for the convoy.", canon = "derived",
			src = "IX Vessina Sangrata (the road: every convoy for the Wall negotiates with Sangrata)" },
		{ id = "still", title = "Outside the walls", objective = "Decide what becomes of the new wave's still.", canon = "book",
			src = "DM notes Vessina (a player can be hired by either side, or both)" },
		{ id = "chamber", title = "The restricted chamber", objective = "Optional: learn what House Nebbiarno keeps.", canon = "book",
			src = "DM notes Vessina (the Inquisition would pay anyone who got it)" },
		{ id = "audience", title = "He who has time", objective = "Attend House Sangiovessa.", canon = "derived", src = "IX Sanguinius" },
		{ id = "convoy", title = "South with the convoy", objective = "Join the Inquisition convoy for Lumengard.", canon = "derived",
			src = "IX Lumengard (every convoy goes the long way, west through Vessina Sangrata)" },
	},

	npcs = {
		{ id = "ilaria", name = "Ilaria Corsi", role = "Pours at the Wine Gate", people = "Human", place = "vessina.wine_gate",
			greeting = "ilaria_gate", canon = "new", src = "IX Vessina Sangrata (greeting card at the gates; humans who serve the houses)",
			notes = "Her family has given blood to House Montefalcor since the house came to the river. Proud of it." },
		{ id = "cassio", name = "Cassio of Aglionero", role = "Speaks for House Aglionero on the road", people = "Vampire",
			place = "vessina.aglionero_court", greeting = "cassio_hello", canon = "new",
			src = "IX Vessina Sangrata (House Aglionero: arrogant, dominant, openly for vampire supremacy)",
			notes = "Motto on his signet: Strength in Blood, Power in Dominion." },
		{ id = "teo", name = "Teo Marrane", role = "Runs a still for the new wave", people = "Vampire", place = "vessina.outside_walls.still",
			greeting = "teo_hello", canon = "new", src = "IX Vessina Sangrata (the new wave)",
			notes = "Young by vampire standards (eighty). Thinks the houses are a museum with teeth." },
		{ id = "livia", name = "Madonna Livia of Baroleris", role = "Broker between the houses", people = "Vampire",
			place = "vessina.baroleris_salon", greeting = "livia_hello", canon = "new",
			src = "IX Vessina Sangrata (House Baroleris: mediators; their wine famously balanced)" },
		{ id = "saule", name = "Henrik Saule", role = "A wine buyer from Lumengard, he says", people = "Human",
			place = "vessina.river_inn", greeting = "saule_hello", canon = "new",
			src = "X The Inquisition; DM notes Vessina (the Inquisition has failed to get Nebbiarno's research)",
			notes = "An Inquisition agent. Polite, tired, holds himself very still. Never says 'Inquisition' first." },
		{ id = "sanguinius", name = "The Patriarch of House Sangiovessa", role = "The last word", people = "Vampire",
			place = "vessina.sangiovessa_house", greeting = "sanguinius_audience", canon = "book", src = "IX Sanguinius",
			notes = "Measured, long-sighted. Cares whether he is right, not who gets credit. Speaks rarely and briefly. "
				.. "His true name is never said inside Sangrata. Knows Noctyr lives; never says so." },
	},

	dialogue = {
		ilaria_gate = {
			speaker = "ilaria",
			effects = { { openDocument = "greeting_card" } },
			text = "Welcome to Vessina Sangrata. Your glass. The first sip belongs to the city; the second belongs to you. "
				.. "The host drinks last. Drink.",
			replies = {
				{ text = "Drink the glass.", go = "ilaria_drunk", effects = { { setStage = { quest = Q, stage = "seal" } } } },
				{ text = "Why does the host drink last?", go = "ilaria_why" },
				{ text = "No, thank you.", go = "ilaria_refused", effects = { { setFlag = "refused_first_glass" } } },
			},
			canon = "book", src = "IX Vessina Sangrata (from the Sangratan hospitality tradition)",
		},
		ilaria_why = {
			speaker = "ilaria",
			text = "So the wine of welcome is tested against the host's own integrity before it reaches you. It's older than "
				.. "the houses. Older than the rebellion.",
			next = "ilaria_gate",
			canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)",
		},
		ilaria_refused = {
			speaker = "ilaria",
			text = "Oh. Oh, no. You have insulted the city, and the city will remember. Go in, then. Nobody will pour for you.",
			effects = { { setStage = { quest = Q, stage = "seal" } } },
			canon = "book", src = "DM notes Vessina (a guest who refuses the first glass has insulted the city)",
		},
		ilaria_drunk = {
			speaker = "ilaria",
			text = "There. Now you're a guest. Bound for the Wall? Then you'll need a house's seal, and every house "
				.. "will want something for it. Try Aglionero. They're quickest, and they never let you forget it.",
			canon = "derived", src = "IX Vessina Sangrata (the road)",
		},

		cassio_hello = {
			speaker = "cassio",
			text = "A Ringbearer with a message for the Wall. How urgent. Our seal moves a crate past every scale on the "
				.. "river by morning. Our price: there is a still outside the walls. Burn it.",
			replies = {
				{ text = "Why burn it?", go = "cassio_why" },
				{ text = "Consider it burned.", tag = "starts a task", go = nil, effects = { { setFlag = "aglionero_task" }, { setStage = { quest = Q, stage = "still" } } } },
				{ text = "I'll find another house.", go = nil },
			},
			canon = "derived", src = "IX Vessina Sangrata (House Aglionero; the houses prosecute the new wave)",
		},
		cassio_why = {
			speaker = "cassio",
			text = "It is theft. Every bottle on the river belongs to a house. The young think the monopoly is a habit. "
				.. "It is property, and property is strength.",
			next = "cassio_hello",
			canon = "book", src = "IX Vessina Sangrata (prosecuted as a crime against property)",
		},
		teo_hello = {
			speaker = "teo",
			text = "Aglionero sent you, I can smell it. Before you light anything: taste this. Pear and black pepper, "
				.. "eighty days in oak. No house on the river makes anything like it.",
			replies = {
				{ text = "Taste it.", go = "teo_taste" },
				{ text = "Sorry. Orders.", tag = "starts a fight", go = nil, effects = { { setFlag = "burned_still" } } },
				{ text = "What would you give me to leave it?", go = "teo_offer" },
			},
			canon = "derived", src = "IX Vessina Sangrata (the new wave make liquors of their own)",
		},
		teo_taste = {
			speaker = "teo",
			text = "See? The houses would rather the river stood still for a thousand years. Half the money in Sangrata "
				.. "already buys from us. They just do it through a cousin.",
			next = "teo_hello",
			canon = "book", src = "IX Vessina Sangrata (the shrewdest money buys into both)",
		},
		teo_offer = {
			speaker = "teo",
			text = "A barge. Ours goes downriver past the scales at night, with no seal at all. Your message reaches the "
				.. "convoy a day ahead of Aglionero's. Or tell him it's burned, and take both.",
			replies = {
				{ text = "Take the barge.", go = nil, effects = { { setFlag = "new_wave_barge" } } },
				{ text = "Tell Cassio it burned, and take the barge.", go = nil, effects = { { setFlag = "new_wave_barge" }, { setFlag = "lied_to_aglionero" } } },
			},
			canon = "book", src = "DM notes Vessina (hired by either side, or both)",
		},

		saule_hello = {
			speaker = "saule",
			text = "Henrik Saule. I buy wine for Lumengard. Mostly. You're carrying word south about Hearthholm. "
				.. "Don't look surprised. Everyone who matters reads the convoy lists.",
			replies = {
				{ text = "Who are you really?", go = "saule_real" },
				{ text = "What do you want?", go = "saule_want" },
			},
			canon = "derived", src = "X The Inquisition; X Ringbearers (the Inquisition notices ringed people)",
		},
		saule_real = {
			speaker = "saule",
			text = "Someone who counts to twelve for a living. Leave it there.",
			next = "saule_hello",
			canon = "derived", src = "X The Inquisition (the order that counts to twelve)",
		},
		saule_want = {
			speaker = "saule",
			text = "House Nebbiarno studies what blood remembers. They found something that frightened the other nine. "
				.. "We've failed to get it for years. A guest might simply be shown it.",
			replies = {
				{ text = "I'll see what I'm shown.", tag = "starts a task", go = nil, effects = { { setStage = { quest = Q, stage = "chamber" } } } },
				{ text = "I'm a guest here. I won't spy.", go = nil, effects = { { setFlag = "refused_saule" } } },
			},
			canon = "book", src = "IX Vessina Sangrata (the restricted research); DM notes (the Inquisition would pay)",
		},
		nebbiarno_door = {
			speaker = "self",
			text = "A door of black iron in a Nebbiarno cellar, and a scholar asleep beside it with a pen in his hand. "
				.. "The latch is warm. Whatever is in there, nine houses agreed nobody should read it.",
			replies = {
				{ text = "Leave it shut.", go = nil, effects = { { setFlag = "left_chamber_shut" } } },
				{ text = "Open it.", go = nil, effects = { { setFlag = "opened_chamber" } } },
			},
			-- Opening it reveals nothing readable in this arc: what Nebbiarno found is OPEN CANON.
			canon = "derived", src = "IX Vessina Sangrata (the restricted chamber; open canon: what the blood-lore found)",
		},

		livia_hello = {
			speaker = "livia",
			text = "Everyone in the city knows what you did outside the walls, and everyone is pretending not to. "
				.. "That is what balance tastes like. Come. Sangiovessa will see you.",
			effects = { { setStage = { quest = Q, stage = "audience" } } },
			canon = "derived", src = "IX Vessina Sangrata (House Baroleris: brokers between caution and ambition)",
		},
		sanguinius_audience = {
			speaker = "sanguinius",
			text = "An Angel at Hearthholm. The Wall will want to know before it is a hundred. Your message goes on the "
				.. "morning convoy under my seal. You owe the house nothing. Remember that we said so.",
			replies = {
				{ text = "Thank you.", go = "sanguinius_letter" },
				{ text = "Why help me?", go = "sanguinius_why" },
			},
			canon = "derived", src = "IX Sanguinius (measured and long-sighted; cares whether he is right)",
		},
		sanguinius_why = {
			speaker = "sanguinius",
			text = "Because the Wall feeds this city, and this city feeds the Wall, and I have watched what happens when "
				.. "one hand forgets the other. I have time. I prefer to spend it well.",
			next = "sanguinius_letter",
			canon = "derived", src = "IX Vessina Sangrata (the three pillars); IX Sanguinius (He who has time)",
		},
		sanguinius_letter = {
			speaker = "self",
			text = "A servant brings a letter on a silver tray. The Patriarch breaks the seal, reads one line, and goes so still "
				.. "the candle flames stop moving. 'Leave us,' he says, very quietly.",
			effects = { { setFlag = "saw_sanguinius_letter" }, { setStage = { quest = Q, stage = "convoy" } }, { reward = "host_drinks_last_complete" } },
			canon = "book", src = "DM notes Sanguinius (something reaches him that only Noctyr could have written)",
		},
	},

	documents = {
		greeting_card = {
			id = "greeting_card",
			head = "A greeting card given out at the Vessina gates",
			body = {
				"In our city, the guest is served first. The host drinks last. The host drinks last because the wine of "
					.. "welcome must be tested against the host's own integrity before it reaches the guest's lips.",
				"You will be poured a glass when you arrive. Drink it. The first sip belongs to the city. The second belongs to you.",
			},
			foot = "From the Sangratan hospitality tradition",
			canon = "book", src = "IX Vessina Sangrata (quoted, abridged)",
		},
		toll_slip = {
			id = "toll_slip",
			head = "A road-toll slip, stamped at the river scales",
			body = {
				"One crate, sealed, for Lumengard. Weighed. Billed to the Inquisition by weight. "
					.. "Viaticum road-toll levied and protested, as usual.",
			},
			canon = "derived", src = "IX Vessina Sangrata (the houses bill the Inquisition by weight; the Viatics find the toll objectionable)",
		},
	},
}

return quest
