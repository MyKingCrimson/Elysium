--!strict
-- Purpose: questline "The eleventh day" (Lumengard, the Wall, and back to Hearthholm, levels 12-18): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: IX Lumengard; X The Inquisition; VI Angels of Amaria (the protocol);
-- VI The Cults of Amaria (the Thirteenth); DM notes Lumengard, Inquisition, Cults, Hearthholm.
-- Ends the long road south. Canon guards: the founding inscription is never read out (open canon); Joe's past is only
-- hinted; the Inquisition's standing order for its fallen is never stated.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "eleventh_day"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The eleventh day",
	region = "south.lumengard",
	levels = { 12, 18 },
	summary = "The player reaches Lumengard with word of the Hearthholm Angel. The Inquisition's protocol needs three "
		.. "Senior Inquisitors, a priest of Asthopholes, a reservoir component from the Wall's reserve stores and four to "
		.. "nine hours. Signing out the component takes the player onto the Wall, where a paladin on his eleventh day "
		.. "asks whether they feel it too. The convoy back north through Vessina is struck by a member of the Thirteenth "
		.. "who fought beside them the day before, and the unmaking itself is a long night of holding the keep at Hearthholm.",
	next = {},

	stages = {
		{ id = "gates", title = "Under the banner", objective = "Enter Lumengard.", canon = "book", src = "IX Lumengard" },
		{ id = "report", title = "Twelve", objective = "Report the Angel to the Inquisition.", canon = "book", src = "VI Angels of Amaria (the protocol)" },
		{ id = "component", title = "The reserve stores", objective = "Sign out a reservoir component on the Wall.", canon = "book",
			src = "VI Angels of Amaria (a reservoir component from the Wall's reserve stores)" },
		{ id = "paladin", title = "The eleventh day", objective = "Speak to the paladin at the third reservoir.", canon = "book",
			src = "DM notes Lumengard (a paladin on his eleventh day feels welcomed)" },
		{ id = "flame", title = "The First Flame", objective = "Optional: help the priest of Agni.", canon = "book",
			src = "DM notes Lumengard (the young priest of Agni)" },
		{ id = "convoy", title = "North again", objective = "Escort the convoy to Hearthholm.", canon = "derived",
			src = "IX Lumengard (supplies go the long way through Vessina)" },
		{ id = "unmaking", title = "Four to nine hours", objective = "Hold the keep while the Angel is unmade.", canon = "book",
			src = "VI Angels of Amaria (the Inquisition's protocol)" },
		{ id = "after", title = "Sleeping badly", objective = "Speak to Joe on the green.", canon = "book",
			src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
	},

	npcs = {
		{ id = "holt", name = "Senior Inquisitor Maren Holt", role = "Senior Inquisitor", people = "Human",
			place = "lumengard.inquisition_hall", greeting = "holt_hello", canon = "new", src = "X The Inquisition (ranks)",
			notes = "Thirty years holding everything down. Cold precision. Has begun, very slightly, to crack (DM hook); "
				.. "only a player close enough sees it. Knew Joe at the Wall; neither says how." },
		{ id = "venn", name = "Aldo Venn", role = "Paladin of the Wall, day eleven", people = "Human", place = "lumengard.wall.third_reservoir",
			greeting = "venn_hello", canon = "new", src = "DM notes Lumengard (a paladin on his eleventh day feels welcomed)",
			notes = "Cased in moving gold light. Good man, deeply suppressed, exactly what the Inquisition recruits." },
		{ id = "pell", name = "Sister Pell", role = "Priest of Agni at the First Flame", people = "Human",
			place = "lumengard.first_flame", greeting = "pell_hello", canon = "new",
			src = "DM notes Lumengard (the First Flame takes a soul for an avatar of fire; a young priest studies the rite with nobody left to guide her)" },
		{ id = "corwen", name = "Corwen", role = "Hired blade on the convoy", people = "Human", place = "vessina.long_road",
			greeting = "corwen_hello", canon = "new",
			src = "DM notes Cults of Amaria (a member of the Thirteenth fights beside the players with a corrupted arm grafted at the shoulder, then sabotages a Wall supply route)",
			notes = "Thirteenth. Wears a long glove over the grafted arm. Means it when he says he wants the Wall to hold." },
		{ id = "cleric", name = "Prior Anselm", role = "Priest of Asthopholes", people = "Human", place = "lumengard.convoy",
			greeting = "anselm_hello", canon = "new", src = "VI Angels of Amaria (one priest of Asthopholes)" },
	},

	dialogue = {
		gates_banner = {
			speaker = "self",
			text = "Over the gates hangs the banner of Asthopholes. Under its hem, where the wind lifts it, you glimpse "
				.. "letters cut in an old script nobody here reads aloud.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "book", src = "IX Lumengard (the inscription is still on the gates, but a banner hangs over it)",
		},
		holt_hello = {
			speaker = "holt",
			text = "Hearthholm. Of course. A ringed messenger, three weeks late by the long road. How many were in the keep?",
			replies = {
				{ text = "More than twelve. We got the rest out.", go = "holt_twelve" },
				{ text = "Why didn't you come sooner?", go = "holt_sooner" },
			},
			canon = "derived", src = "X The Inquisition; DM notes Hearthholm",
		},
		holt_sooner = {
			speaker = "holt",
			text = "Because we watch for twelve, and Hearthholm is half a day's ride we no longer have. Ask the bridge. Ask the "
				.. "vampires who weigh our crates. Then ask me again.",
			next = "holt_hello",
			canon = "derived", src = "X The Inquisition (the daily war); IX Lumengard",
		},
		holt_twelve = {
			speaker = "holt",
			effects = { { openDocument = "protocol" } },
			text = "Then it stopped growing. Good. It still has to be unmade. Three Seniors, a priest, a component from "
				.. "the reserve stores, and between four and nine hours. You'll fetch the component.",
			replies = {
				{ text = "Where are the stores?", go = "holt_stores" },
			},
			canon = "book", src = "VI Angels of Amaria (the Inquisition's protocol)",
		},
		holt_stores = {
			speaker = "holt",
			text = "On the Wall. Show this chit at the third reservoir. And Ringbearer: you'll be written down after this. "
				.. "Everyone the ring marks is.",
			effects = { { giveItem = "reserve_store_chit" }, { setStage = { quest = Q, stage = "component" } } },
			canon = "derived", src = "X Ringbearers (the ring marks its bearer to the Inquisition)",
		},

		wall_up = {
			speaker = "self",
			text = "Seven clerics kneel at a reservoir the size of a cistern, praying into it in shifts. The bed one of them "
				.. "just left is still warm. Past the parapet, the Valley is very quiet.",
			canon = "book", src = "IX Lumengard (the Wall of Light; clerics pray in teams of seven, four hours to a shift)",
		},
		venn_hello = {
			speaker = "venn",
			text = "Chit? Third rack. Take it. ...Ringbearer. Wait. Day eleven, last day. Do you feel that? Out there. "
				.. "Like someone you love just opened a door.",
			replies = {
				{ text = "I feel it. Get off the line, now.", go = "venn_off" },
				{ text = "I feel nothing. You need rest.", go = "venn_rest" },
				{ text = "I'll tell your commander.", go = "venn_report", effects = { { setFlag = "reported_venn" } } },
			},
			canon = "book", src = "DM notes Lumengard (asks a player character whether they feel it too); X The Inquisition (the rotation)",
		},
		venn_off = {
			speaker = "venn",
			text = "Twenty-eight days. Twenty-eight days and I'll be myself again. That's what the schedule's for. "
				.. "Seraphion worked it out. It works. Doesn't it?",
			effects = { { giveItem = "reservoir_component" }, { setFlag = "venn_kept_confidence" }, { setStage = { quest = Q, stage = "paladin" } } },
			canon = "derived", src = "X The Inquisition (eleven days on, twenty-eight off; unchanged in ninety years)",
		},
		venn_rest = {
			speaker = "venn",
			text = "Yes. Rest. That's all it is. Forget I said anything. Please.",
			effects = { { giveItem = "reservoir_component" }, { setFlag = "venn_kept_confidence" }, { setStage = { quest = Q, stage = "paladin" } } },
			canon = "new",
		},
		venn_report = {
			speaker = "venn",
			text = "...Right. That's right. That's what I'd do. I'd do it to anyone. Go on.",
			effects = { { giveItem = "reservoir_component" }, { setStage = { quest = Q, stage = "paladin" } } },
			-- Server: Venn is pulled from the line. What happens to him is the Inquisition's unwritten order; never shown.
			canon = "derived", src = "X The Inquisition (the standing order for its fallen is written down nowhere)",
		},

		pell_hello = {
			speaker = "pell",
			text = "The First Flame takes a soul for an avatar of fire. The last priest who knew the rite died at Midwinter, "
				.. "and his notes stop halfway. I'm not supposed to tell outsiders that.",
			replies = {
				{ text = "Where would the rest of the rite be?", go = "pell_where" },
				{ text = "Should anyone be doing this alone?", go = "pell_alone" },
			},
			canon = "book", src = "DM notes Lumengard (the First Flame; the young priest of Agni)",
		},
		pell_where = {
			speaker = "pell",
			text = "In the old library, probably. The sealed one. His library. We don't say his name.",
			effects = { { setFlag = "pell_sealed_library" } },
			canon = "book", src = "IX Lumengard (his library is sealed; the city no longer says his name)",
		},
		pell_alone = {
			speaker = "pell",
			text = "No. But the Flame's still lit, and somebody has to know how to keep it when it asks. "
				.. "It hasn't asked yet. I pray it waits till I'm ready.",
			next = "pell_hello",
			canon = "new",
		},

		corwen_hello = {
			speaker = "corwen",
			text = "Corwen. Hired blade for the convoy. You're the one who brought them out of Hearthholm? Good work. "
				.. "Cult raiders in the hills tonight. Stay by me.",
			canon = "derived", src = "DM notes Cults of Amaria (fights beside the players against another cult)",
		},
		corwen_glove = {
			speaker = "self",
			text = "In the fight his glove tears. Under it the arm is not his: smooth, pale, faintly warm, grafted at the "
				.. "shoulder with neat stitches. He sees you see it.",
			replies = {
				{ text = "What are you?", go = "corwen_what" },
			},
			canon = "book", src = "DM notes Cults of Amaria (a corrupted arm grafted at the shoulder)",
		},
		corwen_what = {
			speaker = "corwen",
			text = "Someone who wants the Wall to hold, same as you. Just not their way. Sleep well tonight, Ringbearer. "
				.. "Check the axles in the morning.",
			canon = "derived", src = "DM notes Cults of Amaria (the Thirteenth; Seraphion still wants the Wall to hold)",
		},
		axle_cut = {
			speaker = "self",
			text = "Dawn. Two wagons' axles are sawn half through, and Corwen is gone. The component crate is untouched. "
				.. "Beside it someone has chalked a thirteenth notch.",
			effects = { { setFlag = "met_thirteenth" }, { setStage = { quest = Q, stage = "convoy" } } },
			canon = "derived", src = "DM notes Cults of Amaria (next session, the same agent sabotages a Wall supply route)",
		},

		anselm_hello = {
			speaker = "cleric",
			text = "Four hours if it is young and willing. Nine if it remembers it was ever people. Hold the doors. "
				.. "Whatever it says through them, do not answer.",
			canon = "derived", src = "VI Angels of Amaria (four to nine hours; it wants to share)",
		},
		angel_through_door = {
			speaker = "self",
			text = "Through the throne room doors, many voices at once, weeping with joy, calling you by a name you had "
				.. "on the Gardens. Nobody here could know that name.",
			variants = {
				{ when = { notMarked = "hearthholm.crypt_door" }, text = "Through the gate of the keep, many voices at once, weeping with joy, "
					.. "calling you by a name you had on the Gardens. Nobody here could know that name." },
			},
			canon = "derived", src = "VI Angels of Amaria (weeping with joy from hundreds of mouths; among the most compelling things)",
		},
		holt_joe = {
			speaker = "holt",
			text = "Tavern-keeper.",
			next = "joe_holt",
			canon = "new",
		},
		joe_holt = {
			speaker = "joe",
			text = "Maren. You've gone grey.",
			canon = "new",
			-- OPEN CANON: neither says more. Never explain how they know each other.
		},
		joe_after_unmaking = {
			speaker = "joe",
			text = "It's done. You'll sleep badly for a month; we all will. They say that at the Wall. Sit. The cup's paid for. "
				.. "It's always going to be paid for, for you.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { setFlag = "restless_month" }, { reward = "eleventh_day_complete" } },
			canon = "derived", src = "VI Angels of Amaria (everyone present sleeps badly for a month); IX Hearthholm",
		},
	},

	documents = {
		protocol = {
			id = "protocol",
			head = "A field card from the Inquisition's protocol, issued to escorts",
			body = {
				"Do not engage the Angel. Engage what surrounds it. Required: three Senior Inquisitors; one priest of Asthopholes; "
					.. "one reservoir component, reserve stores; four to nine hours.",
				"The Inquisition does not watch for thousands. It watches for twelve.",
				"Confirm the burn.",
			},
			canon = "book", src = "VI Angels of Amaria (the Inquisition's protocol; the standing instruction); X The Inquisition",
		},
	},
}

return quest
