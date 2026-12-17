--!strict
-- Purpose: questline "Thirty names" (Auramvale, the Orchard, levels 5-10): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Auramvale (the two powers, the woman of thirty faces, the Arena, the Fey
-- Marketplace, the learned city); VIII The Changelings of Auramvale; VIII Tieflings and Aasimar; DM notes Auramvale.
-- Canon guard: the game never states that the three Mafia faces are one woman. Players may notice; NPCs never confirm.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "thirty_names"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "Thirty names",
	region = "orchard.auramvale",
	levels = { 5, 10 },
	summary = "Auramvale runs on two powers: the Merchant's Guild, led by a tiefling Ringbearer who treats her office as "
		.. "a divine appointment, and the Mafia, which does not exist on paper. The Guild Mistress asks a fellow Ringbearer "
		.. "to expose a smuggler; the player befriends a laundress, crosses a fence and is hunted by a scrivener, never "
		.. "told they are one woman. A quarrel over the river warehouses goes to the Arena, where the result was agreed "
		.. "the night before, and the only way to learn the truth of it is sold in the Fey Marketplace.",
	next = { "long_road_south" },

	stages = {
		{ id = "licence", title = "A licence", objective = "Answer the Guild Mistress's summons.", canon = "derived", src = "IX Auramvale (the two powers)" },
		{ id = "faces", title = "Three faces", objective = "Find who moves the smuggled cargo.", canon = "derived",
			src = "IX Auramvale (the woman of thirty faces); DM notes (befriend one, cross another, be hunted by a third)" },
		{ id = "market", title = "Signs in the cellar", objective = "Find the Fey Marketplace.", canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ id = "arena", title = "Agreed last night", objective = "Fight in the Arena for the river warehouses.", canon = "book",
			src = "IX Auramvale (the Arena); DM notes (a bout is a contract being signed)" },
		{ id = "hunted", title = "The scrivener", objective = "Survive Sister Ottilie's hunters.", canon = "derived", src = "DM notes Auramvale" },
		{ id = "settled", title = "Two-tiered governance", objective = "Report to the Guild Mistress.", canon = "derived", src = "IX Auramvale" },
	},

	npcs = {
		{ id = "mistress", name = "Marisol Vey, the Guild Mistress", role = "Head of the Merchant's Guild; Ringbearer",
			people = "Tiefling", place = "auramvale.guildhall", greeting = "vey_hello", canon = "derived",
			src = "IX Auramvale (a tiefling Ringbearer of considerable power, who treats the office as a divine appointment)",
			notes = "Name is new. Another Ringbearer: she came off the Carriage once too and rose high. Sees the player as "
				.. "a fellow appointee and expects them to see it the same way. Her mark was taken for corruption by "
				.. "the clergy in her first year; the Naturalist Society took her side." },
		{ id = "bettine", name = "Nonna Bettine", role = "Laundress of the Copper Steps", people = "Changeling (unknown to player)",
			place = "auramvale.copper_steps", greeting = "bettine_hello", canon = "derived",
			src = "IX Auramvale (each identity with its own name, trade, friends and family)",
			notes = "One of the thirty. The face the player befriends. Warm, nosy, feeds everyone." },
		{ id = "lucan", name = "Lucan Dray", role = "Fence on the river wharves", people = "Changeling (unknown to player)",
			place = "auramvale.river_wharves", greeting = "lucan_hello", canon = "derived", src = "IX Auramvale; DM notes",
			notes = "One of the thirty. The face the player crosses for the Guild. Shares one turn of phrase with Bettine "
				.. "('mind the step, love'); that is the only tell." },
		{ id = "ottilie", name = "Sister Ottilie", role = "Copyist at the Scriveners' Hall", people = "Changeling (unknown to player)",
			place = "auramvale.scriveners_hall", greeting = "ottilie_hello", canon = "derived", src = "IX Auramvale; DM notes",
			notes = "One of the thirty. The face that hunts the player after Lucan is exposed. Same turn of phrase." },
		{ id = "champion", name = "Brannagh the Wall", role = "Mafia champion in the Arena", people = "Orc",
			place = "auramvale.arena", greeting = "brannagh_hello", canon = "new", src = "IX Auramvale (the Mafia may field champions)",
			notes = "An orc of the Middle Cast with flashes of other lives in other arenas. Fights honestly inside an "
				.. "agreed result." },
		{ id = "stallkeeper", name = "The woman with the birds", role = "Keeps a stall in the Fey Marketplace", people = "Unknown",
			place = "auramvale.fey_market", greeting = "fey_hello", canon = "derived",
			src = "IX Auramvale (birds that speak in borrowed voices; the price is not always money)" },
	},

	dialogue = {
		vey_hello = {
			speaker = "mistress",
			effects = { { openDocument = "licence" } },
			text = "Another one off the Carriage. Sit. We were both appointed, you and I, and the god of the road does not "
				.. "appoint idly. I have work worthy of that.",
			variants = {
				{ when = { people = { "Tiefling" } }, text = "Another one off the Carriage, and marked like me. Sit. "
					.. "They'll tell you your mark is the Valley's. It isn't. I have the Society's papers to prove it. Now, to work." },
			},
			replies = {
				{ text = "What work?", go = "vey_work" },
				{ text = "Who runs this city?", go = "vey_city" },
				{ text = "Appointed? It felt like dying.", go = "vey_dying" },
			},
			canon = "derived", src = "IX Auramvale; X Ringbearers; VIII Tieflings and Aasimar",
		},
		vey_city = {
			speaker = "mistress",
			text = "The Guild, on paper. Licences, standards, the watch. There is also a Mafia, which does not exist. "
				.. "The generous call it two-tiered governance.",
			next = "vey_hello",
			canon = "book", src = "IX Auramvale (the two powers)",
		},
		vey_dying = {
			speaker = "mistress",
			text = "It was. And then it wasn't, and here we are, with rings. Most of us understand within the hour that "
				.. "we can't go home. The useful ones decide within the week what to do instead.",
			next = "vey_hello",
			canon = "derived", src = "X Ringbearers and the Carriage",
		},
		vey_work = {
			speaker = "mistress",
			text = "Unlicensed cargo leaves the river wharves every third night. Find who moves it. Bring me a name I can "
				.. "take to the Arena, not one I have to bury.",
			replies = {
				{ text = "I'll find them.", tag = "starts a quest", go = nil, effects = { { setStage = { quest = Q, stage = "faces" } } } },
			},
			canon = "derived", src = "IX Auramvale (serious quarrels are settled in the Arena)",
		},

		bettine_hello = {
			speaker = "bettine",
			text = "You look half starved, love. Sit on the step, mind the step, and eat. Nobody asks questions on an "
				.. "empty stomach in my yard.",
			replies = {
				{ text = "Thank you. Do you know the wharves?", go = "bettine_wharves" },
				{ text = "Who are you?", go = "bettine_who" },
			},
			canon = "derived", src = "IX Auramvale (identities with their own trades, friends and family)",
		},
		bettine_who = {
			speaker = "bettine",
			text = "Bettine. Forty years on the Copper Steps. Washed half this street's shirts and buried a husband. "
				.. "Or two. You lose count.",
			next = "bettine_hello",
			canon = "new",
		},
		bettine_wharves = {
			speaker = "bettine",
			text = "Everyone knows the wharves. Ask for Lucan Dray if you want something moved. Don't tell him Bettine "
				.. "sent you. Don't tell anyone anything, love. It's a habit worth having.",
			effects = { { setFlag = "met_bettine" } },
			canon = "new",
		},
		lucan_hello = {
			speaker = "lucan",
			text = "Mind the step, love. Wharf boards are rotten. You're the Guild's new Ringbearer. "
				.. "Funny. You don't look like a licence.",
			replies = {
				{ text = "I'm looking for whoever moves cargo at night.", go = "lucan_cargo" },
				{ text = "Have we met?", go = "lucan_met" },
			},
			canon = "new",
		},
		lucan_met = {
			speaker = "lucan",
			text = "Everyone's met everyone in Auramvale. Three million people and one street, really.",
			next = "lucan_hello",
			canon = "new",
		},
		lucan_cargo = {
			speaker = "lucan",
			text = "Then you've found him, and now you have a choice. Walk away and we're friends. Walk to the Guild and "
				.. "we'll meet again, in front of a crowd.",
			replies = {
				{ text = "Walk away.", go = nil, effects = { { setFlag = "spared_lucan" } } },
				{ text = "Take his name to the Guild.", go = nil, effects = { { setFlag = "named_lucan" }, { setStage = { quest = Q, stage = "market" } } } },
			},
			canon = "derived", src = "IX Auramvale (the Arena settles Guild and Mafia quarrels)",
		},

		fey_signs = {
			speaker = "self",
			text = "Chalk on a bathhouse door: a bird with a key in its beak. Below it, steps you're sure weren't there "
				.. "yesterday, going down into warm, lamplit noise.",
			canon = "derived", src = "IX Auramvale (only those who can read the signs find it; certain bathhouse cellars)",
		},
		fey_hello = {
			speaker = "stallkeeper",
			text = "You want to know what tomorrow's bout will say. My bird heard it agreed last night. It will tell you, "
				.. "in his voice. The price isn't coin.",
			replies = {
				{ text = "What is the price?", go = "fey_price" },
				{ text = "Let the bird speak.", go = "fey_bird", effects = { { setFlag = "fey_paid_memory" } } },
				{ text = "No thank you.", go = nil },
			},
			canon = "derived", src = "IX Auramvale (birds that speak in borrowed voices; buyers who leave without realising they paid)",
		},
		fey_price = {
			speaker = "stallkeeper",
			text = "You'll hardly notice it. Most don't.",
			next = "fey_hello",
			canon = "derived", src = "IX Auramvale (some buyers leave without realising they have paid)",
		},
		fey_bird = {
			speaker = "self",
			text = "The bird speaks in Lucan Dray's voice: 'The Guild's Ringbearer goes down in the third.' "
				.. "Walking out, you try to recall the laundress's name, and can't.",
			-- Server: hides Bettine's name in the player's UI (shows "the laundress") until restored by a later quest.
			canon = "derived", src = "IX Auramvale (the Fey Marketplace takes prices that are not money)",
		},

		brannagh_hello = {
			speaker = "champion",
			text = "Third round, you go down. That's the contract. I'll make it look honest, and I'll not hurt you more than "
				.. "the crowd needs. I've done this in other lives. I think.",
			replies = {
				{ text = "Agreed. Third round.", go = nil, effects = { { setFlag = "arena_throw" } } },
				{ text = "I fight to win.", tag = "starts a fight", go = nil, effects = { { setFlag = "arena_win" } } },
			},
			canon = "derived", src = "IX Auramvale (outcomes agreed the night before); X The Orcs (flashes of past lives)",
		},
		arena_after_throw = {
			speaker = "mistress",
			text = "You lost exactly when you were meant to. The warehouses go to them for a season, and the Guild owes "
				.. "you. A contract signed in blood is still a contract.",
			effects = { { setStage = { quest = Q, stage = "hunted" } } },
			canon = "derived", src = "IX Auramvale (both sides honour the result; its decisions hold)",
		},
		arena_after_win = {
			speaker = "mistress",
			text = "You won. The crowd loved it. Both sides will honour it, because they must, and neither will forgive "
				.. "it. You'll be watched now, by people who don't exist.",
			effects = { { setStage = { quest = Q, stage = "hunted" } } },
			canon = "derived", src = "IX Auramvale (both sides honour the result of every bout)",
		},
		ottilie_hello = {
			speaker = "ottilie",
			text = "Mind the step. Scriveners' Hall floors are polished for a reason. I've copied your name into three "
				.. "ledgers this week. Two of them you'd rather not be in.",
			replies = {
				{ text = "Who sent you?", go = "ottilie_sent" },
				{ text = "Strike my name out.", tag = "costs coin", go = "ottilie_strike", effects = { { setFlag = "ottilie_paid" } } },
			},
			canon = "new",
		},
		ottilie_sent = {
			speaker = "ottilie",
			text = "Nobody sends me. I'm a copyist. I copy what's true. Lucan was a friend of a friend. "
				.. "Watch the alleys after dark, Ringbearer.",
			effects = { { setFlag = "ottilie_hunt" } },
			canon = "new",
		},
		ottilie_strike = {
			speaker = "ottilie",
			text = "Struck. Ink is cheap; remembering costs more. Somebody always remembers.",
			canon = "new",
		},
		vey_done = {
			speaker = "mistress",
			text = "Two-tiered governance. You've seen the whole of it now, or as much as anyone sees. Go south if you must. "
				.. "Auramvale will remember which tier you stood in.",
			effects = { { setStage = { quest = Q, stage = "settled" } }, { reward = "thirty_names_complete" } },
			canon = "derived", src = "IX Auramvale",
		},
	},

	documents = {
		licence = {
			id = "licence",
			head = "A Guild licence, made out in the copyists' standard form",
			body = {
				"The bearer is licensed by the Merchant's Guild of Auramvale to buy, sell and carry goods within the city "
					.. "and on the four roads, under the Guild's standards and the Guild's protection.",
			},
			foot = "Sealed at the Guildhall; copied at the Scriveners' Hall",
			canon = "derived", src = "IX Auramvale (the Guild issues licences; the Scriveners' Hall sets the standard forms)",
		},
	},
}

return quest
