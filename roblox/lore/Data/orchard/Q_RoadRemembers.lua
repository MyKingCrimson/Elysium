--!strict
-- Purpose: questline "The road remembers" (the Gilded Path, from the Vessina road north toward Auramvale, levels 2-5): stages, NPCs, dialogue, documents.
-- Dependencies: LoreTypes (types only). Pure data, read by a future QuestService / DialogueService on the server.
-- Public API: returns a LoreTypes.QuestLine.
-- Source: Elysium, The First Sourcebook: II The Warden of the Way; X The Viatics; VII The Orchard and the Gilded Path;
-- VI Corruption; DM notes for the Warden, the Viatics and the Orchard.
-- Game hook for systems: the seven-steps rule is the in-world reason the Gilded Path is a no-PvP road.

local LoreTypes = require(script.Parent.Parent.LoreTypes)

local Q = "road_remembers"

local quest: LoreTypes.QuestLine = {
	id = Q,
	title = "The road remembers",
	region = "orchard.gilded_path_south",
	levels = { 2, 5 },
	summary = "The road out of Hearthholm runs north to Vessina, where the first coins lie, and on to the crossroads of the "
		.. "Gilded Path. There the player learns "
		.. "how the Path works: an offering is weighed by what it cost the giver, the Viatics shelter anyone, and whoever attacks a traveller loses the road within "
		.. "seven steps. A worn stretch has let bandits in, and a Viatic has stopped writing letters. Finding him ends "
		.. "with the Order's offer: walk the road as a novice.",
	next = { "viatic_novice" },

	stages = {
		{ id = "offering", title = "What it cost you", objective = "Take the road north, and press a coin into the golden road.",
			canon = "book", src = "II The Warden of the Way (the offering); DM notes (a last coin)" },
		{ id = "waystation", title = "Shelter, a meal, a blessing", objective = "Rest at the waystation, a little way north on the golden road.",
			canon = "book", src = "X The Viatics (the waystations)" },
		{ id = "worn_stretch", title = "The worn stretch", objective = "Find where the coins can no longer be felt.",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep); DM notes" },
		{ id = "seven_steps", title = "Seven steps", objective = "Stop the ambush on the worn stretch.",
			canon = "book", src = "II The Warden of the Way; DM notes (count the steps)" },
		{ id = "relay", title = "Mend the road", objective = "Help the road crew press the stretch anew.",
			canon = "derived", src = "VII The Orchard and the Gilded Path (Viatic crews keep it smooth)" },
		{ id = "letters", title = "The letters stopped", objective = "Find Brother Tobin Reeve.",
			canon = "book", src = "X The Viatics (the one sent to find the Viatic who stopped writing)" },
		{ id = "off_road", title = "Off the road", objective = "Follow Tobin's trail into the wood.",
			canon = "derived", src = "VII The Orchard (danger: the wild country off the road)" },
		{ id = "report", title = "What you report", objective = "Report to Aldith at the waystation.",
			canon = "book", src = "X The Viatics (joining: what you report decides what you become)" },
	},

	npcs = {
		{ id = "ancel", name = "Brother Ancel Marsh", role = "Road priest of the Viaticum", people = "Human",
			place = "gilded_path.vessina_road", greeting = "ancel_hello", canon = "new",
			src = "X The Viatics", notes = "Name and the 'Brother' address are proposals; the book gives no Viatic forms of address. "
				.. "Walks the Path without stopping. Never judges an offering. Treats pride as a small infection." },
		{ id = "aldith", name = "Aldith Crane", role = "Keeps the Fallowmere waystation", people = "Half-elf",
			place = "gilded_path.waystation_fallowmere", greeting = "aldith_hello", canon = "new",
			src = "X The Viatics (the waystations); DM notes (a keeper who remembers everyone)",
			notes = "Remembers every traveller she has sheltered, including people being hunted. Sells nothing, refuses no one. "
				.. "Waystation name Fallowmere is new." },
		{ id = "tobin", name = "Brother Tobin Reeve", role = "Road priest, missing", people = "Human",
			place = "orchard.wood_east_of_path", greeting = "tobin_found", canon = "new",
			src = "X The Viatics", notes = "Left the road to walk a corrupted traveller toward help. Stayed with him." },
		{ id = "harl", name = "Harl", role = "Leads the ambush", people = "Human",
			place = "gilded_path.worn_stretch", greeting = "harl_ambush", canon = "new",
			src = "II The Warden of the Way (those who attack travellers)", notes = "Bandit who thinks the worn stretch makes "
				.. "him safe. He is wrong about the next stretch. His fate is shown once, from a distance; never described up close." },
		{ id = "crew_lead", name = "Mags Oakley", role = "Viatic road crew", people = "Dwarf",
			place = "gilded_path.worn_stretch", greeting = "crew_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)" },
		-- The other waystations and the road works (owner, Dec 22): short talks, no part of the quest
		{ id = "hild", name = "Hild Stannard", role = "Keeps the Astorre waystation", people = "Dwarf",
			place = "gilded_path.waystation_astorre", greeting = "hild_hello", canon = "new",
			src = "IX Astorre City (the waystation in the south square)", notes = "Counts priests out toward Beleth and back in again." },
		{ id = "perrin", name = "Perrin Locke", role = "Keeps the Halfway waystation", people = "Human",
			place = "gilded_path.waystation_halfway", greeting = "perrin_hello", canon = "new",
			src = "X The Viatics (the waystations); IX Brewham (the road fund)", notes = "Where the Brewham road meets the Path. The station name is new." },
		{ id = "berit", name = "Berit Sand", role = "Keeps the Last Lantern", people = "Aesir",
			place = "gilded_path.waystation_last_lantern", greeting = "berit_hello", canon = "new",
			src = "X The Viatics (the waystations); VII (every cleric and paladin on the way to the Wall)", notes = "The last bed before Lumengard. The station name is new." },
		{ id = "dorrin", name = "Dorrin Pike", role = "Foreman of the Viatic road crew", people = "Orc",
			place = "gilded_path.works_sirens_end", greeting = "dorrin_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)", notes = "Builds the unfinished end of the road toward Siren's End." },
		{ id = "sefa", name = "Sefa Reddick", role = "Foreman of the Viatic road crew", people = "Human",
			place = "gilded_path.works_wall_road", greeting = "sefa_hello", canon = "new",
			src = "VII The Orchard and the Gilded Path (its upkeep)", notes = "Mends the trade road to the Wall, which the supply wagons wear down." },
	},

	dialogue = {
		-- Brother Ancel: the offering ------------------------------------------------------------------
		ancel_hello = {
			speaker = "ancel",
			text = "Up from the coast? Then you felt the coins begin at Vessina. This is the Gilded Path proper. It will carry you, "
				.. "if you ask it. Press a coin into it. Any coin. The road doesn't count what it's worth.",
			variants = { -- until the new road stands
				{ when = { notMarked = "gilded_path.vessina_road" }, text = "Heading north? The road will carry you, if you ask it. Press a coin into "
					.. "it. Any coin. The road doesn't count what it's worth." },
			},
			replies = {
				{ text = "What does it count, then?", go = "ancel_weight" },
				{ text = "Press a coin into the road.", tag = "costs coin", go = "ancel_pressed",
					effects = { { setFlag = "pressed_coin" }, { reward = "road_blessing_by_cost" } } },
				{ text = "Who do the coins go to?", go = "ancel_who" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "II The Warden of the Way",
		},
		ancel_weight = {
			speaker = "ancel",
			text = "What it cost you. A rich man's spare gold buys him less than he thinks. A frightened mother's last "
				.. "copper buys the Warden's whole attention on that stretch.",
			next = "ancel_hello",
			canon = "book", src = "II The Warden of the Way (the offering); VII The Orchard (its protection)",
		},
		ancel_who = {
			speaker = "ancel",
			text = "To the road. They stay where you press them, with the prayer in them. We only keep the surface smooth "
				.. "so the next traveller can feel them underfoot.",
			next = "ancel_feet",
			canon = "derived", src = "X The Viatics (the road-coin); VII (its upkeep)",
		},
		ancel_feet = {
			speaker = "ancel",
			text = "So it shines where people walk. Astorre to Auramvale to Lumengard, that's the road that feeds the Wall, "
				.. "and it's bright as a hearth. Down toward your coast you'll find a coin here and there.",
			variants = { -- until the new road stands
				{ when = { notMarked = "gilded_path.vessina_road" }, text = "So it shines where people walk. Astorre to Auramvale to Lumengard, that's the "
					.. "road that feeds the Wall, and it's bright as a hearth." },
			},
			next = "ancel_hello",
			canon = "derived", src = "Owner, Dec 22 (as golden as the travellers are many; the trade road that supplies the Wall)",
		},
		ancel_pressed = {
			speaker = "ancel",
			text = "There. Did you feel it take hold? There's a bed at Fallowmere, a little way north. Stay on the road after "
				.. "dark. The Warden's word stops at the edge of the stones.",
			variants = {
				{ when = { flag = "last_coin" }, text = "That was the last one in your purse. I saw. So did he. "
					.. "There's a bed at Fallowmere, a little way north. Whatever waits in the wood won't touch you here." },
			},
			effects = { { setStage = { quest = Q, stage = "waystation" } } },
			canon = "derived", src = "VII The Orchard (step off the road...); DM notes Warden (the road takes it seriously)",
		},

		-- Aldith Crane: the waystation -----------------------------------------------------------------
		aldith_hello = {
			speaker = "aldith",
			text = "Come in out of the weather. There's a bed, there's stew, and there's a blessing for the road. "
				.. "None of it costs anything and none of it's refused. Sit.",
			replies = {
				{ text = "Why give it all away?", go = "aldith_why" },
				{ text = "Have you seen trouble on the road?", go = "aldith_trouble" },
				{ text = "Do you remember everyone who stops here?", go = "aldith_remember" },
				{ text = "I'll rest.", go = "aldith_rest" },
			},
			canon = "book", src = "X The Viatics (every waystation offers shelter, a meal, a blessing)",
		},
		aldith_why = {
			speaker = "aldith",
			text = "A road that's safe for only some travellers has a gate on it. A gate isn't a road. I've fed a king on "
				.. "an unmarked horse and a man with a price on his head, at the same table.",
			next = "aldith_hello",
			canon = "book", src = "X The Viatics (neutrality; the waystations)",
		},
		aldith_remember = {
			speaker = "aldith",
			text = "Every face. It's the only thing I'm proud of, and Brother Ancel says I should watch that. "
				.. "If you're hunting someone, don't ask me. I won't say no. I'll only remember you asked.",
			next = "aldith_hello",
			canon = "derived", src = "DM notes Viatics (a keeper who remembers everyone, including someone being hunted)",
		},
		aldith_trouble = {
			speaker = "aldith",
			text = "North of here the stretch is worn so smooth you can't feel the coins. Two carters were robbed on it "
				.. "this month. And Brother Tobin's letters stopped. Ten days now. He never misses.",
			effects = { { setStage = { quest = Q, stage = "worn_stretch" } } },
			canon = "derived", src = "VII (where the coins can no longer be felt, the protection has thinned); X The Viatics",
		},
		aldith_rest = {
			speaker = "aldith",
			text = "Road ahead of you, roof above you, and the Warden at your back. Sleep.",
			effects = { { setFlag = "rested_fallowmere" } },
			canon = "derived", src = "X The Viatics (a blessing for the road ahead)",
		},

		-- The worn stretch and the seventh step --------------------------------------------------------
		worn_feel = {
			speaker = "self",
			text = "Underfoot, the stones are polished smooth. You can see the coins, dull rounds in the mortar, but you can't "
				.. "feel them. The road feels like any road.",
			canon = "book", src = "VII (its upkeep); DM notes Orchard (worn smooth enough that the coins can't be felt)",
		},
		harl_ambush = {
			speaker = "harl",
			text = "Purse on the stones, Ringbearer. Nobody's watching this stretch. Ask the carters.",
			replies = {
				{ text = "You're standing on the Warden's road.", go = "harl_laugh" },
				{ text = "Here. Take it.", tag = "costs coin", go = nil, effects = { { setFlag = "paid_harl" } } },
				{ text = "Draw your blade.", tag = "starts a fight", go = nil, effects = { { setFlag = "harl_fight" } } },
			},
			canon = "derived", src = "II The Warden of the Way; DM notes Orchard",
		},
		harl_laugh = {
			speaker = "harl",
			text = "Worn road, worn god. Nothing's happened to us here yet.",
			next = "harl_ambush",
			canon = "derived", src = "DM notes Orchard (travellers on it are not as safe as they think)",
		},
		harl_flees = {
			-- Shown when Harl breaks and runs north onto the next, sound stretch. The player is told to watch, not follow.
			speaker = "crew_lead",
			text = "Don't chase him. Count. He's on good stones now. Three. Four. Five. Six.",
			next = "harl_seventh",
			canon = "book", src = "DM notes Warden (count the attackers' steps; on the seventh the road forgets them)",
		},
		harl_seventh = {
			speaker = "self",
			text = "On the seventh step the road forgets him. Something comes out of the trees. You look away before it's "
				.. "finished, and the wood goes quiet again.",
			effects = { { setStage = { quest = Q, stage = "relay" } }, { setFlag = "saw_seventh_step" } },
			canon = "book", src = "II The Warden of the Way; DM notes Orchard (the players should see it once, from a distance)",
		},
		crew_hello = {
			speaker = "crew_lead",
			text = "Mags Oakley, road crew. We walk it and we never stop. This stretch got ahead of us. Grab a trowel. "
				.. "Mortar, stone, coin. Press it in like you mean it.",
			replies = {
				{ text = "Show me how.", tag = "starts a task", go = nil, effects = { { setFlag = "crew_task" } } },
				{ text = "What happened to that man?", go = "crew_seventh", when = { flag = "saw_seventh_step" } },
			},
			canon = "derived", src = "VII (Viatic crews who walk it without stopping)",
		},
		crew_seventh = {
			speaker = "crew_lead",
			text = "The road forgot him, and the wood remembered. We don't describe it. We press a coin where it happened "
				.. "and walk on.",
			effects = { { setFlag = "coin_for_harl" } },
			canon = "book", src = "II The Warden of the Way (they press a coin into the dirt where the road forgot)",
		},
		crew_done = {
			speaker = "crew_lead",
			text = "Feel that? Coins underfoot again. Good work. Aldith's worried about Tobin. If you're going north, "
				.. "his last letter came from the mile-post by the old orchard wall.",
			effects = { { setStage = { quest = Q, stage = "letters" } } },
			canon = "new",
		},

		-- Brother Tobin ---------------------------------------------------------------------------------
		tobin_trail = {
			speaker = "self",
			text = "At the mile-post, a road-coin pressed into the dirt beside the stones, off the road. Then another, "
				.. "farther in. Someone left the Path and marked the way.",
			effects = { { setStage = { quest = Q, stage = "off_road" } } },
			canon = "new",
		},
		tobin_found = {
			speaker = "tobin",
			text = "Quietly, please. He's sleeping. He came to Aldith's sick, and she took him in, as she should. "
				.. "I said I'd walk him to the Wall. He couldn't bear the road any more.",
			replies = {
				{ text = "What's wrong with him?", go = "tobin_sick" },
				{ text = "Aldith sent me. You stopped writing.", go = "tobin_letters" },
				{ text = "Look at his hands.", go = "tobin_hands" },
			},
			canon = "derived", src = "X The Viatics (keepers have sheltered corrupted travellers who had not yet understood)",
		},
		tobin_sick = {
			speaker = "tobin",
			text = "He's warm all the time. He says he dreams of being held. He wants to go south, not to the Wall. "
				.. "Past it. I told him we'd go to the Wall first.",
			next = "tobin_found",
			canon = "derived", src = "VI Corruption; IX Hearthholm (visions of an angel's embrace)",
		},
		tobin_letters = {
			speaker = "tobin",
			text = "I couldn't write that I'd left the road. A Viatic doesn't leave the road. But he couldn't walk on "
				.. "the stones any more. They burned his feet.",
			next = "tobin_found",
			canon = "new",
		},
		tobin_hands = {
			speaker = "self",
			text = "The sleeping man's fingers have run together at the tips, smooth and pale, and there is a faint light "
				.. "under the skin, like morning through a shutter.",
			replies = {
				{ text = "Tobin, he's past the Wall's help.", go = "tobin_choice" },
			},
			canon = "derived", src = "VI Corruption; VI Angels of Amaria (the signs)",
		},
		tobin_choice = {
			speaker = "tobin",
			text = "I know. I've known for days. I kept walking because the Order doesn't refuse anyone. "
				.. "Will you do it, so I don't have to? And then help me burn him.",
			replies = {
				{ text = "I'll do it.", go = "tobin_after", effects = { { setFlag = "ended_traveller" } } },
				{ text = "You should do it. He's yours to carry.", go = "tobin_after_self", effects = { { setFlag = "tobin_ended_him" } } },
			},
			canon = "derived", src = "VI Corruption (after death: confirm the burn)",
		},
		tobin_after = {
			speaker = "tobin",
			text = "Thank you. Confirm the burn, they say at the Wall. I'll press a coin here when it's done, and then I'll "
				.. "go back to the road. Tell Aldith I'm sorry about the letters.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "derived", src = "VI Corruption; II The Warden of the Way (a coin pressed where it happened)",
		},
		tobin_after_self = {
			speaker = "tobin",
			text = "You're right. He came to me, not to you. Stay while I do it. Then help me with the fire, and tell "
				.. "Aldith I'm sorry about the letters.",
			effects = { { setStage = { quest = Q, stage = "report" } } },
			canon = "derived", src = "VI Corruption",
		},

		-- The report and the Order's offer --------------------------------------------------------------
		aldith_report = {
			speaker = "aldith",
			text = "He's alive, then. And he left the road for a stranger, and stayed with him to the end. "
				.. "Tell me all of it. How you tell it matters to the Order more than you know.",
			replies = {
				{ text = "Tell it plainly, as it happened.", go = "aldith_offer", effects = { { setFlag = "report_plain" } } },
				{ text = "Leave out that he left the road.", go = "aldith_offer", effects = { { setFlag = "report_shielded" } } },
			},
			canon = "book", src = "X The Viatics (what they report at the end, and how, decides what they become)",
		},
		aldith_offer = {
			speaker = "aldith",
			text = "The Order takes anyone who can walk the road six months without complaint. A purse of road-coins, "
				.. "a map of two hundred broken miles, and six months. Interested?",
			replies = {
				{ text = "I'll walk it.", tag = "starts a quest", go = nil, effects = {
					{ startQuest = "viatic_novice" }, { reward = "road_remembers_complete" },
				} },
				{ text = "My road goes south first.", go = nil, effects = { { reward = "road_remembers_complete" } } },
			},
			canon = "book", src = "X The Viatics (joining); DM notes Viatics (a player can be a Viatic novice)",
		},

		-- The other waystations ------------------------------------------------------------------------
		hild_hello = {
			speaker = "hild",
			text = "Bed, stew and a blessing, and the throne helps pay for the roof. If you're walking on into Beleth, draw "
				.. "your stores here. North of the gate the road thins, and his protection thins with it.",
			replies = {
				{ text = "How far north does the road go?", go = "hild_north" },
				{ text = "I'll rest.", go = "hild_rest" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "IX Astorre City (the waystation); VII The Orchard and the Gilded Path",
		},
		hild_north = {
			speaker = "hild",
			text = "Until it's a goat track. The priests who go on sign my book on the way out. I like it best when they "
				.. "sign it again on the way back.",
			next = "hild_hello",
			canon = "derived", src = "IX Astorre City (a supply house for the priests who walk on into Beleth)",
		},
		hild_rest = {
			speaker = "hild",
			text = "Boots by the door, bowl by the fire. Nobody will ask you where you're going.",
			canon = "derived", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		perrin_hello = {
			speaker = "perrin",
			text = "Halfway, whichever end you started from. Sit. It's barley soup again. Brewham sends the sacks.",
			replies = {
				{ text = "Who pays for all this?", go = "perrin_pays" },
				{ text = "I'll rest.", go = "perrin_rest" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		perrin_pays = {
			speaker = "perrin",
			text = "Brewham's tavern-keepers have a fund for their stretch, and the throne in Astorre pays toward the north."
				.. " You pay nothing. If you want to give something, give it to the road.",
			next = "perrin_hello",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep)",
		},
		perrin_rest = {
			speaker = "perrin",
			text = "Take the bed by the wall. Shelter, a meal, a blessing. That's all three, and you don't owe me for any of"
				.. " them.",
			canon = "book", src = "X The Viatics (the waystations: shelter, a meal, a blessing)",
		},
		berit_hello = {
			speaker = "berit",
			text = "Last bed before the Wall. The paladins sleep here going out and coming home. They get the same stew both"
				.. " ways, and the same blessing.",
			replies = {
				{ text = "Are they different when they come home?", go = "berit_home" },
				{ text = "I'll take the blessing.", go = "berit_blessing" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "X The Viatics (the waystations); VII (every cleric and paladin travels the Path)",
		},
		berit_home = {
			speaker = "berit",
			text = "Quieter. I don't ask. I fill the bowl and leave the lamp lit.",
			next = "berit_hello",
			canon = "new", src = "Owner, Dec 22 (waystations and works along the road)",
		},
		berit_blessing = {
			speaker = "berit",
			text = "May you leave well and arrive well. That's the whole of it. The hours between are his.",
			canon = "derived", src = "II The Warden of the Way (god of leaving, of arriving, and of the long hours between)",
		},
		-- The road works ------------------------------------------------------------------------------
		dorrin_hello = {
			speaker = "dorrin",
			text = "Mind the string, the mortar's wet. This is as far as the Path goes. Past my last stone it's dirt, and "
				.. "nobody can promise you anything on dirt.",
			replies = {
				{ text = "Why isn't it finished?", go = "dorrin_why" },
				{ text = "Are you the only crew?", go = "dorrin_crews" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "VII The Orchard and the Gilded Path (its upkeep, its protection); Owner, Dec 22 (waystations and works along the road)",
		},
		dorrin_why = {
			speaker = "dorrin",
			text = "A road gets built by the people who walk it, and not many walk to Siren's End. We can lay the stone. We "
				.. "can't press their coins for them.",
			next = "dorrin_hello",
			canon = "derived", src = "Owner, Dec 22 (as golden as the travellers are many)",
		},
		dorrin_crews = {
			speaker = "dorrin",
			text = "Mags Oakley has the worn stretch south of Auramvale. Sefa Reddick has the wagons and the shouting. I've "
				.. "got the quiet end, and I'm not complaining. That's the rule.",
			next = "dorrin_hello",
			canon = "new", src = "X The Viatics (joining: six months on the road without complaint)",
		},
		sefa_hello = {
			speaker = "sefa",
			text = "Keep to the left, the right's still setting. Supply wagons for the Wall, day and night. They wear the "
				.. "coins flat faster than we can press new ones.",
			replies = {
				{ text = "What happens if they wear away?", go = "sefa_worn" },
				{ text = "Walk on.", go = nil },
			},
			canon = "derived", src = "VII The Orchard and the Gilded Path (its upkeep); Owner, Dec 22 (the trade road that supplies the Wall)",
		},
		sefa_worn = {
			speaker = "sefa",
			text = "Then you can't feel the coins underfoot, and he can't feel you. So we walk it, and we don't stop.",
			next = "sefa_hello",
			canon = "book", src = "VII The Orchard and the Gilded Path (its upkeep)",
		},
	},

	documents = {
		works_notice = {
			id = "works_notice",
			head = "A board where the paving stops",
			body = {
				"The Path ends here for now. Past this board you walk without it. A gate is not a road, so nobody will stop "
					.. "you. Every coin pressed here brings the next stone sooner.",
			},
			foot = "The Viaticum",
			canon = "derived", src = "X The Viatics (a gate is not a road); VII (its protection)",
		},
		tavern_song = {
			id = "tavern_song",
			head = "A Brewham tavern song, chalked on the waystation wall",
			body = {
				"Step you light upon the gilded road, / step you light, the toll is owed. / Drop you copper, drop you gold, / "
					.. "the road remembers what is told.",
				"Step you sure where coins lie deep, / where the road's own watchers keep. / Step you not into the wood: / "
					.. "what waits there hungered long, and would.",
			},
			foot = "Sung throughout the central Orchard, especially after the second pour",
			canon = "book", src = "VII The Orchard and the Gilded Path (quoted whole)",
		},
		first_lesson = {
			id = "first_lesson",
			head = "The Viatic's first lesson, nailed inside the waystation door",
			body = {
				"You will be tempted to judge those who cannot afford much. Do not. You are not the god. You are the priest "
					.. "who keeps the surface of the god's working. The god accepts all coin honestly offered. So do you. "
					.. "So does the road.",
			},
			foot = "Taught to every novice",
			canon = "book", src = "II The Warden of the Way (quoted, first paragraph)",
		},
		tobin_letter = {
			id = "tobin_letter",
			head = "Brother Tobin's last letter to Fallowmere",
			body = {
				"Aldith. Walking north with the man you sheltered. He is slow, and warm to the touch, and he will not eat. "
					.. "I will see him to someone who can help him. Press one for us at the mile-post if you pass. T.",
			},
			canon = "new",
		},
	},
}

return quest
