--!strict
-- Purpose: questline "The quiet village" (Sedgecombe, southern Orchard, levels 6-10): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: XI Mindflayers; XI The Jellyfish of Elysium; DM notes for both
-- ("a village in the southern Orchard has grown quiet, dependent and strangely incurious over two generations";
-- "a mindflayer brought to speak tells the truth, and nothing you did not ask for"; a sting tells what Athazagora
-- wants half remembered). Open canon kept: why mindflayers avoid the Valley is never answered.
-- STORY SECRET (owner's canon, Dec 22; server only, players only get the hint in flayer_before):
-- mindflayers were parasites attached to whatever form Amaria had in the void. She transformed, so they need new hosts.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "quiet_village"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The quiet village",
	region = "orchard.south.sedgecombe",
	levels = { 6, 10 },
	summary = "Sedgecombe, off the Path in the southern Orchard, has grown quiet, dependent and incurious over two "
		.. "generations. Nobody goes past the hedge; bread comes up from the cellars; nobody asks the stranger's name. "
		.. "Something in the tunnels under it is farming the village's minds. A Ringbearer's mind, sharp and marked, is "
		.. "the best crop it has seen in years.",
	next = {},

	stages = {
		{ id = "hedge", title = "Past the hedge", objective = "Visit Sedgecombe.", canon = "new" },
		{ id = "questions", title = "Nobody asks", objective = "Find someone in Sedgecombe who asks questions.", canon = "derived",
			src = "DM notes Mindflayers (strangely incurious)" },
		{ id = "sting", title = "A moment's confusion", objective = "Follow the glow by the well.", canon = "derived",
			src = "XI The Jellyfish (breed in forgotten places; the sting); DM notes Jellyfish" },
		{ id = "tunnels", title = "The field below", objective = "Go down the well into the tunnels.", canon = "book",
			src = "XI Mindflayers (the tunnels under the southern Orchard)" },
		{ id = "speak", title = "Brought to speak", objective = "Question the mindflayer.", canon = "book",
			src = "DM notes Mindflayers (tells the truth, and nothing you did not ask for)" },
		{ id = "after", title = "What the village does now", objective = "Return to Nell Atwood.", canon = "new" },
	},

	npcs = {
		{ id = "nell", name = "Nell Atwood", role = "Twelve, and still asks questions", people = "Human",
			place = "sedgecombe.green", greeting = "nell_hello", canon = "new", src = "XI Mindflayers",
			notes = "The one mind in Sedgecombe that still knows itself loudly; the farm is saving her for later." },
		{ id = "reeve", name = "Old Barnaby Cole", role = "Reeve of Sedgecombe", people = "Human",
			place = "sedgecombe.green", greeting = "reeve_hello", canon = "new",
			src = "XI Mindflayers (limited movement, dependence, learned helplessness)",
			notes = "Content, kind and blank. Has not left the village in forty years and cannot say why." },
		{ id = "flayer", name = "The one who keeps the field", role = "", people = "Mindflayer", place = "sedgecombe.tunnels.deep",
			greeting = "flayer_cornered", canon = "derived", src = "XI Mindflayers",
			notes = "Answers only exactly what is asked, always truthfully, never more. Never volunteers. Describes people "
				.. "as a farmer describes a field. Never says why mindflayers avoid the Valley (open canon)." },
	},

	dialogue = {
		reeve_hello = {
			speaker = "reeve",
			text = "Afternoon. You'll want the bread? It comes up from the cellars at dusk. There's always enough. "
				.. "No need to go anywhere.",
			replies = {
				{ text = "Who bakes it?", go = "reeve_bread" },
				{ text = "When did you last leave the village?", go = "reeve_leave" },
				{ text = "Don't you want to know who I am?", go = "reeve_name" },
			},
			canon = "derived", src = "XI Mindflayers (increasing their dependence)",
		},
		reeve_bread = {
			speaker = "reeve",
			text = "Bakes it? It comes up. It always has. My father ate it. Funny, I've never thought to ask.",
			next = "reeve_hello",
			canon = "derived", src = "XI Mindflayers (learned helplessness, kept up for generations)",
		},
		reeve_leave = {
			speaker = "reeve",
			text = "Past the hedge? Oh, there's nothing past the hedge we need. My grandmother went to market at Auramvale "
				.. "once, I think. Or that was a story.",
			next = "reeve_hello",
			canon = "derived", src = "XI Mindflayers (limiting their movement)",
		},
		reeve_name = {
			speaker = "reeve",
			text = "Should I? You're here now. That's enough, isn't it. Have some bread.",
			effects = { { setStage = { quest = Q, stage = "questions" } } },
			canon = "derived", src = "DM notes Mindflayers (strangely incurious)",
		},
		nell_hello = {
			speaker = "nell",
			text = "You're from outside! What's it like? Is the sea real? Why is your ring like that? Why does nobody here "
				.. "ask things? Do you know where the bread comes from?",
			replies = {
				{ text = "Where do you think it comes from?", go = "nell_bread" },
				{ text = "Have you seen anything strange?", go = "nell_strange" },
			},
			canon = "new",
		},
		nell_bread = {
			speaker = "nell",
			text = "From under the well. I heard knocking down there. When I told Mam, she forgot by supper. "
				.. "She forgets everything I tell her that matters.",
			next = "nell_hello",
			canon = "new",
		},
		nell_strange = {
			speaker = "nell",
			text = "There's a glowing thing that floats by the well at night, like a jelly in the air. It's always there. "
				.. "It's the only thing here that looks at me properly.",
			effects = { { setStage = { quest = Q, stage = "sting" } } },
			canon = "derived", src = "XI The Jellyfish (they breed in forgotten places; every one is an eye of Athazagora)",
		},
		jelly_sting = {
			speaker = "self",
			text = "It drifts down and touches your wrist. A moment's confusion, a glowing mark. Then something you never "
				.. "learned, half remembered: the well goes down farther than any water does.",
			effects = { { setFlag = "stung_by_watcher" }, { setStage = { quest = Q, stage = "tunnels" } } },
			canon = "derived", src = "XI The Jellyfish (the sting); DM notes (something the Forgotten God wants half remembered)",
		},
		tunnels_enter = {
			speaker = "self",
			text = "Below the waterline the well opens into dry tunnels, smooth as gullets. Ovens. Racks of bread. "
				.. "And in side passages, villagers asleep on their feet, faces slack, as if being listened to.",
			canon = "derived", src = "XI Mindflayers (they feed on thought itself; farm thinking peoples)",
		},

		flayer_meet = {
			-- Only with the creature's own body in the place: its head closes over its victim's, it has no mouth, and it
			-- speaks through the sleeper (owner, Dec 22).
			speaker = "self",
			text = "Someone from the village stands asleep in the dark. A pale head has closed over theirs, as gently as a "
				.. "hood. It has no mouth. When the voice comes, it is the sleeper's.",
			next = "flayer_cornered",
			canon = "new", src = "Owner, Dec 22 (how it holds its victims)",
		},
		flayer_cornered = {
			speaker = "flayer",
			text = "You may ask.",
			replies = {
				{ text = "What are you doing to them?", go = "flayer_doing" },
				{ text = "How long have you been here?", go = "flayer_long" },
				{ text = "What do you want with me?", go = "flayer_me" },
				{ text = "Enough. It ends here.", tag = "starts a fight", go = nil, effects = { { setFlag = "flayer_fight" } } },
			},
			canon = "book", src = "DM notes Mindflayers (a mindflayer brought to speak tells the truth)",
		},
		flayer_doing = {
			speaker = "flayer",
			text = "Feeding. A mind that knows itself gives off what we eat. We keep the field from wandering and keep it "
				.. "fed. It yields each night.",
			next = "flayer_cornered",
			canon = "book", src = "XI Mindflayers (feed on thinking; farm by limiting movement, increasing dependence)",
		},
		flayer_long = {
			speaker = "flayer",
			text = "Two of your generations.",
			replies = {
				{ text = "And before that?", go = "flayer_before" },
				{ text = "Something else.", go = "flayer_cornered" },
			},
			canon = "book", src = "DM notes Mindflayers (over two generations)",
		},
		flayer_before = {
			speaker = "flayer",
			-- The owner approved this hint (Dec 22). It never says whom it held to, and no other line may name her.
			text = "We held to one large enough for all of us. She changed. There was nothing left to hold.",
			next = "flayer_cornered",
			canon = "new",
		},
		flayer_me = {
			speaker = "flayer",
			text = "Your mind knows itself very loudly. The ring makes it louder. One season of you would equal the whole "
				.. "field for a year.",
			next = "flayer_cornered_2",
			canon = "derived", src = "XI Mindflayers; X Ringbearers (the ring marks its bearer)",
		},
		flayer_cornered_2 = {
			speaker = "flayer",
			text = "You may ask.",
			replies = {
				{ text = "If you die, do they wake?", go = "flayer_wake" },
				{ text = "Are there more of you?", go = "flayer_more" },
				{ text = "Why don't you go south, into the Valley?", go = "flayer_valley" },
				{ text = "Enough. It ends here.", tag = "starts a fight", go = nil, effects = { { setFlag = "flayer_fight" } } },
			},
			canon = "book", src = "DM notes Mindflayers",
		},
		flayer_wake = {
			speaker = "flayer",
			text = "Slowly. They will not know how to want anything for some years. Some will never learn.",
			next = "flayer_cornered_2",
			canon = "derived", src = "XI Mindflayers (learned helplessness)",
		},
		flayer_more = {
			speaker = "flayer",
			text = "Yes.",
			-- It answers only what is asked. The player must ask where, how many, to learn more (later quests).
			next = "flayer_cornered_2",
			canon = "book", src = "DM notes Mindflayers (nothing you did not ask for); XI (a large population under the southern Orchard)",
		},
		flayer_valley = {
			speaker = "flayer",
			text = "We do not go there now.",
			-- OPEN CANON: never say why. Asking "why" again gets the same answer.
			next = "flayer_cornered_2",
			canon = "book", src = "XI Mindflayers (the Valley they avoid; open canon)",
		},

		nell_after = {
			speaker = "nell",
			text = "Mam asked me what I wanted for supper. She's never asked me what I wanted. She cried after, and "
				.. "she didn't know why. Is that good? I think it's good.",
			effects = { { setStage = { quest = Q, stage = "after" } }, { reward = "quiet_village_complete" } },
			canon = "new",
		},
		reeve_after = {
			speaker = "reeve",
			text = "The bread didn't come up. I don't know how to make bread. I'm seventy-one and I don't know how to make "
				.. "bread. What do we do now?",
			canon = "derived", src = "XI Mindflayers (dependence kept up for generations)",
		},
	},

	documents = {
		university_note = {
			id = "university_note",
			head = "A Naturalist Society survey card, found in the tunnels",
			body = {
				"Sedgecombe. Population steady for sixty years; no births recorded at Auramvale; no market visits. "
					.. "Recommend a visit. Recommend the visitor go armed, and ask the villagers nothing, and listen.",
			},
			foot = "Auramvale Naturalist Society, field series; the surveyor's name is torn away",
			canon = "new", src = "IX Auramvale (the Naturalist Society)",
		},
	},
}

return quest
