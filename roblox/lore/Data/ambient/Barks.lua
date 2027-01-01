--!strict
-- Purpose: ambient one-liners ("barks") that townsfolk say when a player walks past, by place, with optional
-- conditions (time of day, weather, quest stage, the player's people, flags). Pure flavour: no effects.
-- Dependencies: none (pure data). Server only: LoreCore.barks sends a player the lines they may hear.
-- Public API: returns { rules, places: { [placeId]: { Bark } } }.
-- Source: Elysium, The First Sourcebook, Books VII to X; each line's src names the fact it rests on.

export type Canon = "book" | "derived" | "new"
export type When = {
	time: ("dawn" | "day" | "dusk" | "night")?,
	weather: ("rain" | "storm" | "fog")?,
	stageBefore: { quest: string, stage: string }?,  -- only before the player reaches this stage
	stageAtLeast: { quest: string, stage: string }?,
	people: { string }?,                             -- the passing player's people
	flag: string?,
}
-- by = only these people say it (NpcWorld ids), never = everybody of the place but these; without either anybody there does.
export type Bark = { text: string, when: When?, by: { string }?, never: { string }?, src: string?, canon: Canon }

-- How barks play (numbers are proposals for the client config, here only as guidance for writers).
local rules = {
	length = "One line, 70 characters at most. Overhead bubble in prose face, fades after a few seconds.",
	speaker = "A line that only fits one trade or one life names who says it (by); one about a person is never said by them (never).",
	voice = "The world's voice: what this person would actually mutter. Never interface words, never quest hints by name.",
	repeat_ = "An NPC never repeats a line to the same player within a session; a place cycles its lines before reusing.",
	range = "Said only to the nearest passing player, within a few studs, and only in the player's own client.",
}

local places: { [string]: { Bark } } = {
	-- Hearthholm --------------------------------------------------------------------------------------------
	hearthholm = {
		{ text = "Warm your hands at the hearth. It's free. It's always been free.", canon = "book", src = "IX Hearthholm (the hearth on the green)" },
		{ text = "Four times they've relaid that hearth. Never once let it go out.", never = { "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm" },
		{ text = "Don't look at the keep. Just... don't.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "My mother's in there. My mother's in the keep.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_villager_2", "hh_farmhand", "hh_child_1", "hh_child_2" }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Joe hasn't slept in three days. Somebody make him sit.", when = { stageBefore = { quest = "sealed_keep", stage = "hold_green" } }, never = { "joe" }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Shutters closed and the light's coming in like morning. At midnight.", when = { time = "night", stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (the signs)" },
		{ text = "The cows won't go near the keep wall. Won't, and I don't blame them.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_farmhand", "hh_oldman", "hh_carrier" }, canon = "book", src = "VI Angels of Amaria (livestock behaving strangely)" },
		{ text = "You brought them out. You brought my boy out.", when = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }, by = { "hh_villager_1", "hh_villager_2", "hh_talker_1", "hh_talker_2", "hh_waller", "hh_oldman" }, canon = "new" },
		{ text = "You look like you haven't slept. None of us have, since the Inquisition came.", when = { flag = "restless_month" }, canon = "book", src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
		{ text = "Sixty years since the bridge went. Sixty years of the long way round.", never = { "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm (the broken pass)" },
		{ text = "One road out now. North, to Vessina. Mind the second glass.", when = { marked = "hearthholm.graveyard" }, canon = "derived", src = "Owner, Dec 22 (the course of the roads); IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "Joe's a tavern-keeper. That's all. Don't ask him about the Wall.", never = { "joe", "hh_child_1", "hh_child_2" }, canon = "book", src = "IX Hearthholm (the tavern)" },
		{ text = "Off the Carriage? Thought so. You've got that look.", canon = "derived", src = "X Ringbearers (most understand within the hour)" },
		{ text = "Mind the Brannocks' anvil. That forge hasn't gone cold since my granddad.", never = { "smith" }, canon = "derived", src = "IX Hearthholm (the dwarven smithy, three generations)" },
		{ text = "Another dwarf on the green! Haldor'll be pleased, see if he isn't.", when = { people = { "Dwarf" } }, never = { "smith" }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},

	-- The Gilded Path ------------------------------------------------------------------------------------
	gilded_path = {
		{ text = "Look at it glow. Hour before dawn, every day. Never gets old.", when = { time = "dawn" }, canon = "book", src = "VII (in the hour before dawn it glows very faintly)" },
		{ text = "Stay on the stones after dark, friend.", when = { time = "dusk" }, canon = "book", src = "VII (step off the road and you step out of his protection)" },
		{ text = "Drop you copper, drop you gold, the road remembers what is told...", by = { "tr_singer", "tr_elf", "gp_pilgrim", "tr_pilgrim", "gp_carter" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "One for the road. It was my mother's, and she'd have wanted it here.", by = { "gp_pilgrim", "tr_pilgrim", "tr_singer", "tr_elf", "tr_trader" }, canon = "derived", src = "II The Warden of the Way (the offering)" },
		{ text = "Step you light upon the gilded road, step you light, the toll is owed...", by = { "tr_singer", "tr_elf", "gp_pilgrim", "tr_pilgrim", "gp_carter" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "Horse coming. Mind your side.", canon = "new" },
		{ text = "Astorre to Auramvale to the Wall. No road shines like it.", canon = "derived", src = "Owner, Dec 22 (the trade road that supplies the Wall)" },
		{ text = "Pressed my last copper at the Vessina crossroads. Never felt safer.", when = { marked = "gilded_path.vessina_road" }, by = { "gp_pilgrim", "tr_pilgrim", "tr_singer", "tr_elf" }, canon = "book", src = "II The Warden of the Way (the offering)" },
		{ text = "Loaded at Vessina, bound for the Wall. They weighed every crate.", by = { "wine_drover", "goods_drover", "tr_carter", "gp_carter", "ws_carter", "tr_trader" }, canon = "book", src = "IX Lumengard (the vampire houses bill the Inquisition by weight)" },
		{ text = "Shelter, a meal and a blessing, they say. Never once turned anyone away.", never = { "ws_priest", "tr_priest", "aldith", "hild", "perrin", "berit" }, canon = "book", src = "X The Viatics (the waystations)" },
		{ text = "Paladin coming home. Twenty-eight days off. Look at his eyes.", never = { "ws_paladin", "tr_paladin_out", "tr_paladin_home" }, canon = "book", src = "X The Inquisition (eleven days on, twenty-eight off)" },
		{ text = "This stretch is worn smooth. Can't feel the coins. Walk faster.", when = { flag = "worn_stretch_open" }, canon = "book", src = "VII (its upkeep)" },
	},

	-- Where a Viatic crew works on the Path -------------------------------------------------------------
	road_works = {
		{ text = "Mortar, stone, coin. Mortar, stone, coin.", canon = "book", src = "VII (its upkeep: mortar, stone and embedded coin)" },
		{ text = "Not there. That one's still setting.", canon = "new" },
		{ text = "Five months in, and not one complaint. My knees don't count.", by = { "rw_novice" }, canon = "derived", src = "X The Viatics (joining)" },
		{ text = "Somebody's last copper, this one. Set it where it shows.", by = { "rw_coinlayer", "rw_novice", "dorrin" }, canon = "derived", src = "X The Viatics (the road-coin)" },
		{ text = "Feel that underfoot? That's how it should be.", canon = "derived", src = "VII (its upkeep)" },
	},

	-- Brewham ---------------------------------------------------------------------------------------------
	brewham = {
		{ text = "Don't know you.", canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
		{ text = "Stranger. Keep your hands where Rosamund can see them.", never = { "rosamund" }, canon = "derived", src = "IX Brewham" },
		{ text = "Our ale goes up to Astorre and down to the Wall. Yours doesn't.", canon = "book", src = "IX Brewham (its ales travel the Path)" },
		{ text = "A Viatic never says no to a Brewham ale. Don't ask why. Nobody wrote it down.", canon = "book", src = "IX Brewham" },
		{ text = "Barley's good this year. Tell the river houses we're not selling.", by = { "br_maltster", "br_cooper", "br_drinker", "wat", "br_buyer" }, canon = "new" },
		{ text = "Evening, neighbour.", when = { flag = "brewham_friend" }, canon = "derived", src = "IX Brewham (neighbours defended at any cost)" },
		{ text = "That's the one who brought back the fund. Pour them one.", when = { flag = "brewham_friend" }, never = { "rosamund", "br_child_1", "br_child_2" }, canon = "new" },
	},

	-- Axholm ------------------------------------------------------------------------------------------------
	-- Nobody says what the ships are for; whoever asks the sail mender gets stitches. The stranger at the hall never speaks.
	axholm = {
		{ text = "Cold hands? The fire's behind the hall. It's always lit.", never = { "ax_child_1", "ax_child_2", "ax_chalk" }, canon = "derived", src = "IX Axholm (the northern frontier)" },
		{ text = "Cloven bends. Sawn breaks. Ask any plank.", by = { "ax_splitter" }, canon = "derived", src = "IX Axholm (pines felled for Dalbry's shipyards)" },
		{ text = "Every oar I make has a partner. I never see them again.", by = { "ax_oarmaker" }, canon = "new" },
		{ text = "Stand upwind, friend. You'll want to wear that again.", by = { "ax_tar" }, canon = "new" },
		{ text = "Hear that? That one rings. That one goes to Dalbry.", by = { "ax_buyer" }, canon = "derived", src = "IX Axholm (pines felled for Dalbry's shipyards)" },
		{ text = "Pines in by the gate, planks out by the gate. That's my day.", by = { "ax_hauler" }, canon = "new" },
		{ text = "Work the timber, eat at the hall. Nobody asks for your name first.", by = { "ax_cook" }, canon = "new" },
		{ text = "I'm paid by the month. This month I like the town.", by = { "ax_guard" }, canon = "derived", src = "IX The northern frontier (its lords hire strangers)" },
		{ text = "Three seals or it stays here. Houlgate's, Dalbry's and ours.", by = { "ax_clerk" }, canon = "derived", src = "IX The northern frontier" },
		{ text = "Fox, marten, beaver, hare. Don't ask me for wolf.", by = { "ax_furs" }, canon = "derived", src = "IX The northern frontier (wolves are holy)" },
		{ text = "Two hundred and six. Don't talk to me. Two hundred and seven.", by = { "ax_sail" }, canon = "new" },
		{ text = "If it has pines on the hem, it came off these needles.", by = { "ax_knitter" }, canon = "new" },
		{ text = "Forty years on the river. My boats are smaller now.", by = { "ax_raftsman" }, canon = "new" },
		{ text = "One out by the gate, one in the ground. I'm still behind.", by = { "ax_planter" }, canon = "new" },
		{ text = "Everything we eat has to fit inside the palisade.", by = { "ax_gardener_1" }, canon = "new" },
		{ text = "If you see a hen in here, you didn't.", by = { "ax_gardener_2" }, canon = "new" },
		{ text = "Fire, tar and dry wood. Somebody has to carry the water.", by = { "ax_water" }, canon = "new" },
		{ text = "Thirty stacks. Winter always finds the thirty-first.", by = { "ax_stacker" }, canon = "new" },
		{ text = "Holes in pots I can mend. Bring me the pot, not the story.", by = { "ax_tinker" }, canon = "derived", src = "VIII Orcs (the Dum'Un)" },
		{ text = "Stay there. I'm drawing you. Smaller.", by = { "ax_chalk" }, canon = "new" },
		{ text = "My uncle's on the river. This one's going all the way to the sea!", by = { "ax_child_1" }, canon = "new" },
		{ text = "You can't catch me. Nobody can. Try.", by = { "ax_child_2" }, canon = "new" },
		{ text = "The road wears out faster from here on. So I walk it slowly.", by = { "ax_priest" }, canon = "derived", src = "IX The Gilded Path (the Viatic look after the road)" },
	},

	-- Auramvale ---------------------------------------------------------------------------------------------
	auramvale = {
		{ text = "Hear that? Three hundred shutters. The city remembering it's alive.", when = { time = "dawn" }, canon = "book", src = "IX Auramvale (at sunrise three hundred shopfronts open together)" },
		{ text = "Ten on the Guild's man. No, wait, what did you hear last night?", by = { "au_porter", "au_sweeper", "au_cask_1", "au_cask_2", "au_baker" }, canon = "book", src = "IX Auramvale (betting; outcomes agreed the night before)" },
		{ text = "Licence? I've got a licence. I've got two. One from each.", by = { "au_baker", "au_bookmaker" }, canon = "book", src = "IX Auramvale (two-tiered governance)" },
		{ text = "There's no such thing as the Mafia. My cousin says so. He's in it.", never = { "au_watch", "au_watch_1", "au_watch_2", "mistress" }, canon = "derived", src = "IX Auramvale (the Mafia does not exist, on paper)" },
		{ text = "A bird spoke to me in my father's voice. I paid for it. I think.", never = { "mistress", "au_watch", "au_watch_1", "au_watch_2", "au_trader" }, canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ text = "Mind the step, love.", canon = "new", src = "Thirty names (the shared turn of phrase)" },
		{ text = "The University wants rocks from the Colum. Good money. Go on.", by = { "au_clerk", "au_mapmaker" }, canon = "derived", src = "IX Auramvale (the learned city)" },
		{ text = "Scholars and smugglers, same tavern, same table. That's Auramvale.", canon = "book", src = "IX Auramvale" },
		{ text = "The Guild Mistress came off a Carriage too, you know. Look at her now.", never = { "mistress" }, canon = "book", src = "X Ringbearers (the head of the Guild is a Ringbearer)" },
		{ text = "Don't let a priest tell you your mark's the Valley's. It isn't.", when = { people = { "Tiefling" } }, canon = "book", src = "VIII Tieflings and Aasimar" },
	},

	-- Sedgecombe (quiet village) -------------------------------------------------------------------------
	sedgecombe = {
		{ text = "Bread comes up at dusk.", canon = "derived", src = "XI Mindflayers (dependence)" },
		{ text = "Afternoon.", canon = "derived", src = "DM notes Mindflayers (incurious)" },
		{ text = "No need to go past the hedge.", canon = "derived", src = "XI Mindflayers (limiting movement)" },
		{ text = "Did you say something? No? I thought... no.", canon = "new" },
		{ text = "I asked my wife what she wanted for supper. She cried.", when = { stageAtLeast = { quest = "quiet_village", stage = "after" } }, canon = "new" },
	},

	-- Vessina Sangrata ---------------------------------------------------------------------------------------
	vessina = {
		{ text = "Drink the first glass. The first sip belongs to the city.", canon = "book", src = "IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "The host drinks last. Always. Remember it.", canon = "book", src = "IX Vessina Sangrata" },
		{ text = "Look at the river. Red for miles tonight.", when = { time = "dusk" }, canon = "book", src = "VII (the River of Wine runs red at certain sunsets)" },
		{ text = "Collectors come round tomorrow. Needle or gold, your choice.", canon = "book", src = "IX Vessina Sangrata (the Blood Tax)" },
		{ text = "My family's served Montefalcor since the house came to the river.", by = { "ve_servant", "ve_guard", "ve_picker_1", "ve_picker_2" }, canon = "book", src = "IX Vessina Sangrata (donors from families that have served one house)" },
		{ text = "Have you tasted the new wave's stuff? Don't tell anyone I asked.", by = { "ve_dusk_1", "ve_dusk_2", "ve_seller" }, canon = "book", src = "IX Vessina Sangrata (the new wave)" },
		{ text = "Aglionero's men again. Step aside and let them pass.", never = { "ve_guard" }, canon = "derived", src = "IX Vessina Sangrata (House Aglionero, arrogant and dominant)" },
		{ text = "A Syrahvorra duel at the fountain. Someone insulted a vintage.", canon = "derived", src = "IX Vessina Sangrata (House Syrahvorra's duellists)" },
		{ text = "That's the one who refused the glass. Don't pour for them.", when = { flag = "refused_first_glass" }, canon = "book", src = "DM notes Vessina (refusing the first glass insults the city)" },
		{ text = "Sangiovessa's shutters stayed closed all day. Something's happened up there.", when = { flag = "saw_sanguinius_letter" }, canon = "new" },
		{ text = "Welcome home, cousin of the blood.", when = { people = { "Vampire" } }, canon = "derived", src = "VIII The Blooded Nations (home: Vessina Sangrata)" },
	},

	-- Lumengard -------------------------------------------------------------------------------------------------
	lumengard = {
		{ text = "Look. The Wall's gold against the dusk. Every evening.", when = { time = "dusk" }, canon = "book", src = "IX Lumengard (from the high towers the Wall glows gold)" },
		{ text = "Seven to a team, four hours to a shift. The bed's still warm when you lie down.", by = { "lu_guard", "lu_guard_2" }, canon = "book", src = "IX Lumengard (the reservoirs)" },
		{ text = "Day nine. Two more and I'm off the line.", by = { "lu_guard" }, canon = "book", src = "IX Lumengard (eleven days on, twenty-eight off)" },
		{ text = "Confirm the burn.", by = { "lu_guard", "lu_guard_2", "venn" }, canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Don't stare at the statue. The one with no face. The paladins notice.", never = { "lu_guard", "lu_guard_2" }, canon = "book", src = "IX Lumengard; VI The Four Horsemen (two paladins at his statue)" },
		{ text = "What does it say under the banner? Nobody reads it aloud any more.", canon = "book", src = "IX Lumengard (the inscription under the banner)" },
		{ text = "A ring. They'll have written you down already, Ringbearer.", canon = "book", src = "X Ringbearers (the Inquisition notices)" },
		{ text = "They watch for twelve. Twelve's nothing. Twelve fits in a barn.", by = { "lu_guard", "lu_guard_2", "venn" }, canon = "book", src = "X The Inquisition (the daily war: arithmetic)" },
		{ text = "Seven camps, one wall, and everybody wants their stone first.", by = { "ma_master" }, canon = "new" },
		{ text = "Plumb is plumb. I don't ask who it prays to.", by = { "ma_master" }, canon = "new" },
		{ text = "Keep to the red line. The stone forgives nothing after that.", by = { "ma_cut" }, canon = "new" },
		{ text = "This one goes to the Wall. They all go to the Wall.", by = { "ma_cut" }, canon = "derived", src = "IX Lumengard (supplies the Wall)" },
		{ text = "Mind your eyes. Lime doesn't care that it's sorry.", by = { "ma_lime" }, canon = "new" },
		{ text = "Too wet and it slumps, too dry and it cracks. Like the council.", by = { "ma_lime" }, canon = "new" },
		{ text = "Ten at a time. Ask my shoulders how many make a wall.", by = { "ma_hod" }, canon = "new" },
		{ text = "Somebody up there keeps using them. I just keep bringing them.", by = { "ma_hod" }, canon = "new" },
		{ text = "Flour, oil, rope. Flour again. They eat well, at the Wall.", by = { "ca_load" }, canon = "new" },
		{ text = "One chalk stroke a sack. I've run out of sleeve.", by = { "ca_load" }, canon = "new" },
		{ text = "It's a long road to the Wall. Longer coming back empty.", by = { "ca_driver" }, canon = "new" },
		{ text = "Seven ribbons, seven gates. Lose one and you drive round.", by = { "ca_driver" }, canon = "new" },
		{ text = "The green camp wants nails and the red camp wants hay!", by = { "ca_run" }, canon = "new" },
		{ text = "I know all seven gates. I know who's asleep at them, too.", by = { "ca_run" }, canon = "new" },
		{ text = "A wheel that's nearly round is a wagon in a ditch.", by = { "lu_wheel" }, canon = "new" },
		{ text = "The Warden watches roads. I watch what rolls on them.", by = { "lu_wheel" }, canon = "derived", src = "VI The Warden" },
		{ text = "Short, long, longer. Point at my apron, don't describe it.", by = { "lu_nail" }, canon = "new" },
		{ text = "Every door in this camp hangs on something I made.", by = { "lu_nail" }, canon = "new" },
		{ text = "Sixty baskets. The fire's hungrier than the army.", by = { "lu_coal" }, canon = "new" },
		{ text = "Don't shake my hand. You'll be washing for a week.", by = { "lu_coal" }, canon = "new" },
		{ text = "Sit. Nobody pays here, and nobody's sent away.", by = { "lu_kitchen" }, canon = "book", src = "VI The Warden (shelter and meal never sold or refused)" },
		{ text = "Seven spoons, all borrowed. I want them back clean.", by = { "lu_kitchen" }, canon = "new" },
		{ text = "Straw collar. If it itches me, it'd itch him.", by = { "lu_groom" }, canon = "new" },
		{ text = "They pull the whole Wall, this lot. Nobody cuts them a name.", by = { "lu_groom" }, canon = "new" },
		{ text = "It held herring once. Now it holds stone.", by = { "lu_net" }, canon = "new" },
		{ text = "Same knots. The sea never complained about the weight.", by = { "lu_net" }, canon = "new" },
		{ text = "Salt it twice. It has to last as far as the Wall.", by = { "lu_salt" }, canon = "derived", src = "IX Siren's End; IX Lumengard (supplies the Wall)" },
		{ text = "You get used to the smell. Others don't get used to you.", by = { "lu_salt" }, canon = "new" },
		{ text = "Four hours. Then the next one's hands, then the next one's.", by = { "lu_noon" }, canon = "book", src = "IX Lumengard (the reservoirs: four hours a shift)" },
		{ text = "Seven of us to a vessel. You lean on the other six.", by = { "lu_noon" }, canon = "book", src = "IX Lumengard (the reservoirs: teams of seven)" },
		{ text = "Breathe out on the last word. Again.", by = { "in_train" }, canon = "derived", src = "X The Inquisition (trains the clerics)" },
		{ text = "I don't teach them to believe. I teach them to last.", by = { "in_train" }, canon = "derived", src = "X The Inquisition (trains the clerics)" },
		{ text = "Quietly. Forty of them are asleep in there.", by = { "lu_beds" }, canon = "derived", src = "IX Lumengard (the beds are still warm)" },
		{ text = "It's never cold, this bed. That's the part I mind.", by = { "lu_beds" }, canon = "book", src = "IX Lumengard (the beds are still warm)" },
		{ text = "A coal from the First Flame. Carry it, don't own it.", by = { "lu_flame" }, canon = "derived", src = "VI Agni (the First Flame)" },
		{ text = "No senior priest for two generations. So you get me.", by = { "lu_flame" }, canon = "book", src = "VI Agni (no senior flame priest for two generations)" },
		{ text = "Show me. No, the hand you're hiding.", by = { "lu_heal" }, canon = "new" },
		{ text = "I leave this at your roots and ask nothing.", by = { "lu_heal" }, canon = "book", src = "VI Aranyi (her prayer)" },
		{ text = "By hand. A name is owed that much.", by = { "lu_cut" }, canon = "book", src = "VI Thanatos (names cut by hand)" },
		{ text = "Spell it for me slowly. I only get to cut it once.", by = { "lu_cut" }, canon = "new" },
		{ text = "He cut the letters, I paint them. He'd have hurried me.", by = { "lu_widow" }, canon = "new" },
		{ text = "This red has to be seen from the road.", by = { "lu_widow" }, canon = "new" },
		{ text = "He is not the dark. He is the door in it.", by = { "lu_line" }, canon = "book", src = "VI Thanatos" },
		{ text = "Stand, if you like. It's long today.", by = { "lu_line" }, canon = "new" },
	},
	-- the court behind High Hall: the council, the grey keep, whoever waits at the door
	lumengard_hall = {
		{ text = "Somebody is praying while we argue. Remember that.", by = { "co_noon" }, canon = "derived", src = "IX Lumengard (six shifts a day)" },
		{ text = "They hear me coming. That's what the bells are for.", by = { "co_noon" }, canon = "new" },
		{ text = "They made this mantle for somebody older.", by = { "co_flame" }, canon = "derived", src = "VI Agni (no senior flame priest for two generations)" },
		{ text = "You can't ration fire. I've tried telling them.", by = { "co_flame" }, canon = "new" },
		{ text = "Ask what it cost them to give it. Then vote.", by = { "co_way" }, canon = "book", src = "VI The Warden (the offering is weighed by what it cost)" },
		{ text = "I never unpacked. The road might want me back.", by = { "co_way" }, canon = "new" },
		{ text = "You can't hurry a root. You can't hurry this lot either.", by = { "co_root" }, canon = "new" },
		{ text = "The seat has put out a new leaf. I call that a good session.", by = { "co_root" }, canon = "new" },
		{ text = "First the names. Then you may talk about bread.", by = { "co_door" }, canon = "derived", src = "VI Thanatos (the names of the dead)" },
		{ text = "The grey keep burns them. I ask who they were first.", by = { "co_door" }, canon = "book", src = "VI Thanatos (quarrel with the Inquisition over burning the dead)" },
		{ text = "The sea feeds this camp and it still sits in the draught.", by = { "co_tide" }, canon = "new" },
		{ text = "I lost a boat with better manners than this council.", by = { "co_tide" }, canon = "new" },
		{ text = "I don't need to be liked. I need to be told.", by = { "co_grey" }, canon = "new" },
		{ text = "Twelve. That's all I ever ask them to count to.", by = { "co_grey" }, canon = "book", src = "X The Inquisition (they watch for twelve)" },
		{ text = "Sealed. No, I don't know. No, I can't ask.", by = { "in_init" }, canon = "derived", src = "X The Inquisition (the reports)" },
		{ text = "Two years of running. Then they let you hold a pen.", by = { "in_init" }, canon = "new" },
		{ text = "Name, road, reason. It won't take long.", by = { "in_agent" }, canon = "derived", src = "X The Inquisition (the registers)" },
		{ text = "I've seen you before. I'm only deciding where.", by = { "in_agent" }, canon = "new" },
		{ text = "The council has the last word. We have all the others.", by = { "in_coat" }, canon = "derived", src = "IX Lumengard (the council has the last say)" },
		{ text = "Twelve clasps. Always in the same order.", by = { "in_coat" }, canon = "new" },
		{ text = "Confirm the burn.", by = { "in_burn" }, canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Grey all the way through. Then it's finished.", by = { "in_burn" }, canon = "derived", src = "X The Inquisition (burns the dead)" },
		{ text = "WHAT? Oh. Felt. Say it again.", by = { "lu_bell" }, canon = "new" },
		{ text = "If I oversleep, the whole Wall does.", by = { "lu_bell" }, canon = "derived", src = "IX Lumengard (six shifts a day)" },
		{ text = "I didn't plant this one. It asked me to move over.", by = { "lu_root" }, canon = "new" },
		{ text = "Ask nothing of it. That's the whole prayer.", by = { "lu_root" }, canon = "book", src = "VI Aranyi (ask nothing)" },
		{ text = "Not what it's worth. What it cost.", by = { "lu_tally" }, canon = "book", src = "VI The Warden (the offering is weighed by what it cost)" },
		{ text = "Coins go in, they don't come out. Write that down.", by = { "lu_tally" }, canon = "book", src = "VI The Warden (coins pressed in are never taken out)" },
		{ text = "This coin and this fish and this name.", by = { "lu_cradle" }, canon = "book", src = "VI Thalasys (the petition)" },
		{ text = "The door opens when it opens. The fish can't wait as long.", by = { "lu_cradle" }, canon = "new" },
	},

	-- Siren's End ---------------------------------------------------------------------------------------------
	sirens_end = {
		{ text = "LOUDER! He can't hear you from the seabed if you whisper!", by = { "se_caller", "se_hauler", "se_docker_1", "se_docker_2", "se_fishwife" }, canon = "book", src = "IX Siren's End (the city survives by being heard)" },
		{ text = "Wind's from the east. Noon'll be dim today.", canon = "book", src = "IX Siren's End (daylight depends on the wind)" },
		{ text = "Great-grandmother's marrying my cousin off on Sunday. She's been dead forty years.", by = { "se_fishwife", "se_mender", "se_hauler", "se_docker_1", "se_docker_2" }, canon = "book", src = "IX Siren's End (the continuous dead)" },
		{ text = "Ferry came for the crew again. Sealed. They never come back.", never = { "se_child_1", "se_child_2" }, canon = "book", src = "IX Siren's End (the common crew go to Kairos)" },
		{ text = "A man killed a leviathan with his bare hands, they say. Ha!", canon = "book", src = "IX Siren's End (the story the hunters dismiss)" },
		{ text = "Fifteen years on a Jaeger before they'll look at you for a Titan.", never = { "se_child_1", "se_child_2" }, canon = "book", src = "IX Siren's End (the fleet)" },
		{ text = "Feel the hull? It's beating. Faint, but it's beating.", by = { "se_shipwright" }, canon = "book", src = "IX Siren's End (a Titan's hull pulses)" },
	},

	-- The fishing bay below the golden road (invented place: lines about their own day only) ---------------------
	fishing_bay = {
		{ text = "Lean back! The sea leans harder.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, canon = "new", src = "fishing bay (map thread's idea, liked by the user Dec 23)" },
		{ text = "Full net. We eat, and the road eats.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc" }, canon = "new", src = "fishing bay" },
		{ text = "Everyone here wears a float. If you fall in, we know whose you are.", by = { "bay_elder", "bay_mender", "bay_woman", "bay_fisher" }, canon = "new", src = "fishing bay (the orange float on their cords)" },
		{ text = "Mind the rope. It's older than I am.", by = { "bay_woman", "bay_fisher", "bay_youth", "bay_orc", "bay_child_1", "bay_child_2" }, canon = "new", src = "fishing bay" },
		{ text = "They dry in two days when the wind's off the hill. Four when it isn't.", by = { "bay_elder", "bay_woman" }, canon = "new", src = "fishing bay (the fish racks)" },
		{ text = "The bones were here before us. They hold a net well.", by = { "bay_mender" }, canon = "new", src = "fishing bay (the whale's ribs)" },
	},

	timber_river = {
		{ text = "Three pines and a wave. If it's on the log, it's ours.", by = { "ti_forewoman" }, canon = "new", src = "the timber river's crew (their mark)" },
		{ text = "Pull. Don't push. The saw knows the difference.", by = { "ti_sawyer_1", "ti_sawyer_2" }, canon = "new", src = "the timber river's crew (the two-handed saw)" },
		{ text = "It's all going down to Auramvale. Shops, stairs, the lot.", by = { "ti_barker" }, canon = "derived", src = "IX (the western river ports send timber to Auramvale)" },
		{ text = "Never stand below a log. Never. Not even for a song.", by = { "ti_roller" }, canon = "new", src = "the timber river's crew" },
		{ text = "The river does the walking. I only argue with it.", by = { "ti_raftsman" }, canon = "new", src = "the timber river's crew (the raft)" },
		{ text = "Stew's on. It was on yesterday, too.", by = { "ti_cook" }, canon = "new", src = "the timber river's crew (the camp pot)" },
	},

	-- Woods and fields along the golden road -----------------------------------------------------------------
	wood_six = {
		{ text = "Step you not into the wood: what waits there hungered long, and would.", by = { "wo_warner" }, canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "No further, love. The stones end here, and so does he.", by = { "wo_warner" }, canon = "derived", src = "VII (step off the road and you step out of his protection)" },
		{ text = "A rag for every one who turned back. Let me tie yours.", by = { "wo_warner" }, canon = "new", src = "Owner, Dec 23 (the old woman's story)" },
		{ text = "We were two on this road once. Go home.", by = { "wo_warner" }, canon = "new", src = "Owner, Dec 23 (the old woman's story)" },
	},

	war_wood = {
		{ text = "My grandmother brought them first. Now it's my walk.", by = { "ow_flowers" }, canon = "new", src = "Owner, Dec 23 (the woman with the flowers)" },
		{ text = "One flower on the shawl for every year. There's room yet.", by = { "ow_flowers" }, canon = "new", src = "Owner, Dec 23 (her grandmother's shawl)" },
		{ text = "Nobody kept her name. So we bring her flowers.", by = { "ow_flowers" }, canon = "derived", src = "VI (the mother without a name; the end of the war)" },
		{ text = "Rain takes the ribbon off the spear. I bring a new one.", by = { "ow_flowers" }, canon = "new", src = "the old war's wood (the spear at the road's end)" },
	},

	fields = {
		{ text = "They won't pass the last hedge. Sheep know more than most.", by = { "fi_shepherd" }, canon = "new", src = "the fields (the flock keeps away from the wood)" },
		{ text = "This fleece goes to Astorre. Best stall on the square.", by = { "fi_shepherd" }, canon = "new", src = "the fields (the cloth seller of Astorre)" },
		{ text = "One more row. It's always one more row.", by = { "fi_binder" }, canon = "new", src = "the fields (the harvest)" },
		{ text = "He's a sheaf behind. He's been a sheaf behind since spring.", by = { "fi_binder" }, canon = "new", src = "the fields (the loader)" },
		{ text = "Auramvale's baker wants it dry. So we load it dry.", by = { "fi_loader" }, canon = "new", src = "the fields (grain for the coin road's baker)" },
	},

	working_wood = {
		{ text = "A knot for every layer. Lose count, lose the lot.", by = { "ww_stacker" }, canon = "new", src = "the working wood (his knotted string)" },
		{ text = "Cut it low and the stump sprouts. My gran cut this same tree.", by = { "ww_stacker" }, canon = "new", src = "the working wood (they cut their own trees and the stumps sprout again)" },
		{ text = "White smoke's good. Blue smoke, you run.", by = { "ww_watcher" }, canon = "new", src = "the working wood (the burning mound)" },
		{ text = "One hole, and three weeks go up in a night.", by = { "ww_watcher" }, canon = "new", src = "the working wood (turf for every hole)" },
		{ text = "Astorre's forges eat it faster than I can rake it.", by = { "ww_raker" }, canon = "derived", src = "IX Astorre (the forges)" },
		{ text = "Slowly. They don't mind you if you don't hurry.", by = { "ww_beekeeper" }, canon = "new", src = "the working wood (the hives)" },
		{ text = "The waystations' candles start here. Wax first, prayers after.", by = { "ww_beekeeper" }, canon = "new", src = "the working wood (wax for the waystations)" },
	},

	-- The City of Kairos ------------------------------------------------------------------------------------
	kairos = {
		{ text = "The Third Ring keeps no hours. Neither do the doctors.", canon = "book", src = "IX The City of Kairos (the Third Ring)" },
		{ text = "Is it evening? It's always this green. You stop asking.", canon = "book", src = "IX The City of Kairos (permanent green twilight)" },
		{ text = "A Hound went by. Don't look at the Houndmaster, look at the Hound.", canon = "derived", src = "IX The City of Kairos (Hounds and Houndmasters)" },
		{ text = "His Lordship is very generous. Very. Say so.", canon = "book", src = "IX The City of Kairos (do not speak of his Lordship with indifference)" },
		{ text = "Don't look at the jellyfish too long. People talk.", canon = "book", src = "IX The City of Kairos (do not study the jellyfish)" },
		{ text = "They'll offer you the Contract before nightfall. Everyone gets offered.", when = { time = "dusk" }, canon = "book", src = "X The Contract of Second Life" },
		{ text = "Treatment's free. You only pay later. Or after.", canon = "derived", src = "IX The City of Kairos (costs nothing at the point of treatment)" },
		{ text = "Sixty-four statues and I still can't tell which face is the real one.", canon = "book", src = "IX The City of Kairos (sixty-four identities)" },
		{ text = "Mind the Hound. It isn't being rude. It's listening.", canon = "derived", src = "IX The City of Kairos (Hounds built for interrogation or watching)" },
		{ text = "Welcome back, citizen.", when = { flag = "kairos_citizen" }, canon = "derived", src = "X The Contract (citizenship)" },
	},

	-- Astorre City ----------------------------------------------------------------------------------------
	astorre = {
		{ text = "Hear the lift? Soft as a heartbeat. Can't sleep without it now.", when = { time = "night" }, canon = "book", src = "IX Astorre City (the lift)" },
		{ text = "Two thrones, one family. Second cousins, this lot.", canon = "book", src = "IX Astorre City (the two thrones)" },
		{ text = "Aesir in the square again, trading. Mind your elbows.", never = { "haggler", "as_aesir" }, canon = "book", src = "IX Astorre City (the Aesir trade)" },
		{ text = "The deeper doors? Nobody goes to the deeper doors.", canon = "book", src = "IX Astorre City (beneath the city)" },
		{ text = "Forge hasn't gone cold in a generation up there. Listen to it.", canon = "book", src = "IX Astorre City (forge vents)" },
		{ text = "Dwarf stone, human stone: the scales don't care. Neither do I.", by = { "as_weigher" }, canon = "new", src = "Astorre's square (the weigher)" },
		{ text = "Hold still. A shoulder that pinches here bites you on the road.", by = { "as_fitter" }, canon = "new", src = "Astorre's square (the armour fitter)" },
		{ text = "Going up? Ticket first. The lift is patient. I'm not.", by = { "as_liftman" }, canon = "new", src = "Astorre's square (the great lift's ticket seller)" },
		{ text = "The coins stay. People gave them to the road. I keep them bright.", by = { "as_washer" }, canon = "new", src = "Astorre's square (the washer; the coins are offerings, IX the Golden Road)" },
		{ text = "There. Now they know the hour up on the terraces, too.", by = { "as_bellringer" }, canon = "new", src = "Astorre's square (the bell-ringer of the waystation)" },
		{ text = "Feel the edge. Go on. Cheap cloth goes soft there first.", by = { "as_clothseller" }, canon = "new", src = "Astorre's square (the cloth seller)" },
		{ text = "Mind your toes! It rolls where it likes on these stones.", by = { "as_porter" }, canon = "new", src = "Astorre's square (the porter's barrels)" },
		{ text = "Water, iron, water again. One day I hold the hammer.", by = { "as_apprentice" }, canon = "new", src = "Astorre's square (the armour fitter's apprentice)" },
		{ text = "Still warm. The end piece goes to whoever asks nicely.", by = { "as_baker" }, canon = "new", src = "Astorre's square (the bread stall)" },
		{ text = "I turn the glass and I shut the gates. In between I look stern.", by = { "as_warden" }, canon = "new", src = "Astorre's square (the warden: the square's gates, never doors below)" },
		{ text = "Welcome home, kin of the Colum!", when = { people = { "Dwarf" } }, never = { "haggler", "as_aesir", "as_student", "as_washer", "as_clothseller", "as_market", "as_buyer", "as_weigher", "as_bellringer", "as_liftman", "as_baker", "as_porter", "as_apprentice", "as_neighbour" }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},
}

return { rules = rules, places = places }
