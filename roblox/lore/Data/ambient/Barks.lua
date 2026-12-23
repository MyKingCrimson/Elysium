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
export type Bark = { text: string, when: When?, src: string?, canon: Canon }

-- How barks play (numbers are proposals for the client config, here only as guidance for writers).
local rules = {
	length = "One line, 70 characters at most. Overhead bubble in prose face, fades after a few seconds.",
	voice = "The world's voice: what this person would actually mutter. Never interface words, never quest hints by name.",
	repeat_ = "An NPC never repeats a line to the same player within a session; a place cycles its lines before reusing.",
	range = "Said only to the nearest passing player, within a few studs, and only in the player's own client.",
}

local places: { [string]: { Bark } } = {
	-- Hearthholm --------------------------------------------------------------------------------------------
	hearthholm = {
		{ text = "Warm your hands at the hearth. It's free. It's always been free.", canon = "book", src = "IX Hearthholm (the hearth on the green)" },
		{ text = "Four times they've relaid that hearth. Never once let it go out.", canon = "book", src = "IX Hearthholm" },
		{ text = "Don't look at the keep. Just... don't.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "My mother's in there. My mother's in the keep.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Joe hasn't slept in three days. Somebody make him sit.", when = { stageBefore = { quest = "sealed_keep", stage = "hold_green" } }, canon = "derived", src = "IX Hearthholm" },
		{ text = "Shutters closed and the light's coming in like morning. At midnight.", when = { time = "night", stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (the signs)" },
		{ text = "The cows won't go near the keep wall. Won't, and I don't blame them.", when = { stageBefore = { quest = "sealed_keep", stage = "aftermath" } }, canon = "book", src = "VI Angels of Amaria (livestock behaving strangely)" },
		{ text = "You brought them out. You brought my boy out.", when = { stageAtLeast = { quest = "sealed_keep", stage = "aftermath" } }, canon = "new" },
		{ text = "You look like you haven't slept. None of us have, since the Inquisition came.", when = { flag = "restless_month" }, canon = "book", src = "VI Angels of Amaria (everyone present sleeps badly for a month)" },
		{ text = "Sixty years since the bridge went. Sixty years of the long way round.", canon = "book", src = "IX Hearthholm (the broken pass)" },
		{ text = "One road out now. North, to Vessina. Mind the second glass.", when = { marked = "hearthholm.graveyard" }, canon = "derived", src = "Owner, Dec 22 (the course of the roads); IX Vessina Sangrata (the hospitality tradition)" },
		{ text = "Joe's a tavern-keeper. That's all. Don't ask him about the Wall.", canon = "book", src = "IX Hearthholm (the tavern)" },
		{ text = "Off the Carriage? Thought so. You've got that look.", canon = "derived", src = "X Ringbearers (most understand within the hour)" },
		{ text = "Mind the Brannocks' anvil. That forge hasn't gone cold since my granddad.", canon = "derived", src = "IX Hearthholm (the dwarven smithy, three generations)" },
		{ text = "Another dwarf on the green! Haldor'll be pleased, see if he isn't.", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},

	-- The Gilded Path ------------------------------------------------------------------------------------
	gilded_path = {
		{ text = "Look at it glow. Hour before dawn, every day. Never gets old.", when = { time = "dawn" }, canon = "book", src = "VII (in the hour before dawn it glows very faintly)" },
		{ text = "Stay on the stones after dark, friend.", when = { time = "dusk" }, canon = "book", src = "VII (step off the road and you step out of his protection)" },
		{ text = "Drop you copper, drop you gold, the road remembers what is told...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "One for the road. It was my mother's, and she'd have wanted it here.", canon = "derived", src = "II The Warden of the Way (the offering)" },
		{ text = "Step you light upon the gilded road, step you light, the toll is owed...", canon = "book", src = "VII (the Brewham tavern song)" },
		{ text = "Horse coming. Mind your side.", canon = "new" },
		{ text = "Astorre to Auramvale to the Wall. No road shines like it.", canon = "derived", src = "Owner, Dec 22 (the trade road that supplies the Wall)" },
		{ text = "Pressed my last copper at the Vessina crossroads. Never felt safer.", when = { marked = "gilded_path.vessina_road" }, canon = "book", src = "II The Warden of the Way (the offering)" },
		{ text = "Loaded at Vessina, bound for the Wall. They weighed every crate.", canon = "book", src = "IX Lumengard (the vampire houses bill the Inquisition by weight)" },
		{ text = "Shelter, a meal and a blessing, they say. Never once turned anyone away.", canon = "book", src = "X The Viatics (the waystations)" },
		{ text = "Paladin coming home. Twenty-eight days off. Look at his eyes.", canon = "book", src = "X The Inquisition (eleven days on, twenty-eight off)" },
		{ text = "This stretch is worn smooth. Can't feel the coins. Walk faster.", when = { flag = "worn_stretch_open" }, canon = "book", src = "VII (its upkeep)" },
	},

	-- Where a Viatic crew works on the Path -------------------------------------------------------------
	road_works = {
		{ text = "Mortar, stone, coin. Mortar, stone, coin.", canon = "book", src = "VII (its upkeep: mortar, stone and embedded coin)" },
		{ text = "Not there. That one's still setting.", canon = "new" },
		{ text = "Five months in, and not one complaint. My knees don't count.", canon = "derived", src = "X The Viatics (joining)" },
		{ text = "Somebody's last copper, this one. Set it where it shows.", canon = "derived", src = "X The Viatics (the road-coin)" },
		{ text = "Feel that underfoot? That's how it should be.", canon = "derived", src = "VII (its upkeep)" },
	},

	-- Brewham ---------------------------------------------------------------------------------------------
	brewham = {
		{ text = "Don't know you.", canon = "book", src = "IX Brewham (strangers mistrusted on principle)" },
		{ text = "Stranger. Keep your hands where Rosamund can see them.", canon = "derived", src = "IX Brewham" },
		{ text = "Our ale goes up to Astorre and down to the Wall. Yours doesn't.", canon = "book", src = "IX Brewham (its ales travel the Path)" },
		{ text = "A Viatic never says no to a Brewham ale. Don't ask why. Nobody wrote it down.", canon = "book", src = "IX Brewham" },
		{ text = "Barley's good this year. Tell the river houses we're not selling.", canon = "new" },
		{ text = "Evening, neighbour.", when = { flag = "brewham_friend" }, canon = "derived", src = "IX Brewham (neighbours defended at any cost)" },
		{ text = "That's the one who brought back the fund. Pour them one.", when = { flag = "brewham_friend" }, canon = "new" },
	},

	-- Auramvale ---------------------------------------------------------------------------------------------
	auramvale = {
		{ text = "Hear that? Three hundred shutters. The city remembering it's alive.", when = { time = "dawn" }, canon = "book", src = "IX Auramvale (at sunrise three hundred shopfronts open together)" },
		{ text = "Ten on the Guild's man. No, wait, what did you hear last night?", canon = "book", src = "IX Auramvale (betting; outcomes agreed the night before)" },
		{ text = "Licence? I've got a licence. I've got two. One from each.", canon = "book", src = "IX Auramvale (two-tiered governance)" },
		{ text = "There's no such thing as the Mafia. My cousin says so. He's in it.", canon = "derived", src = "IX Auramvale (the Mafia does not exist, on paper)" },
		{ text = "A bird spoke to me in my father's voice. I paid for it. I think.", canon = "book", src = "IX Auramvale (the Fey Marketplace)" },
		{ text = "Mind the step, love.", canon = "new", src = "Thirty names (the shared turn of phrase)" },
		{ text = "The University wants rocks from the Colum. Good money. Go on.", canon = "derived", src = "IX Auramvale (the learned city)" },
		{ text = "Scholars and smugglers, same tavern, same table. That's Auramvale.", canon = "book", src = "IX Auramvale" },
		{ text = "The Guild Mistress came off a Carriage too, you know. Look at her now.", canon = "book", src = "X Ringbearers (the head of the Guild is a Ringbearer)" },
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
		{ text = "My family's served Montefalcor since the house came to the river.", canon = "book", src = "IX Vessina Sangrata (donors from families that have served one house)" },
		{ text = "Have you tasted the new wave's stuff? Don't tell anyone I asked.", canon = "book", src = "IX Vessina Sangrata (the new wave)" },
		{ text = "Aglionero's men again. Step aside and let them pass.", canon = "derived", src = "IX Vessina Sangrata (House Aglionero, arrogant and dominant)" },
		{ text = "A Syrahvorra duel at the fountain. Someone insulted a vintage.", canon = "derived", src = "IX Vessina Sangrata (House Syrahvorra's duellists)" },
		{ text = "That's the one who refused the glass. Don't pour for them.", when = { flag = "refused_first_glass" }, canon = "book", src = "DM notes Vessina (refusing the first glass insults the city)" },
		{ text = "Sangiovessa's shutters stayed closed all day. Something's happened up there.", when = { flag = "saw_sanguinius_letter" }, canon = "new" },
		{ text = "Welcome home, cousin of the blood.", when = { people = { "Vampire" } }, canon = "derived", src = "VIII The Blooded Nations (home: Vessina Sangrata)" },
	},

	-- Lumengard -------------------------------------------------------------------------------------------------
	lumengard = {
		{ text = "Look. The Wall's gold against the dusk. Every evening.", when = { time = "dusk" }, canon = "book", src = "IX Lumengard (from the high towers the Wall glows gold)" },
		{ text = "Seven to a team, four hours to a shift. The bed's still warm when you lie down.", canon = "book", src = "IX Lumengard (the reservoirs)" },
		{ text = "Day nine. Two more and I'm off the line.", canon = "book", src = "IX Lumengard (eleven days on, twenty-eight off)" },
		{ text = "Confirm the burn.", canon = "book", src = "X The Inquisition (every report ends)" },
		{ text = "Don't stare at the statue. The one with no face. The paladins notice.", canon = "book", src = "IX Lumengard; VI The Four Horsemen (two paladins at his statue)" },
		{ text = "What does it say under the banner? Nobody reads it aloud any more.", canon = "book", src = "IX Lumengard (the inscription under the banner)" },
		{ text = "A ring. They'll have written you down already, Ringbearer.", canon = "book", src = "X Ringbearers (the Inquisition notices)" },
		{ text = "They watch for twelve. Twelve's nothing. Twelve fits in a barn.", canon = "book", src = "X The Inquisition (the daily war: arithmetic)" },
	},

	-- Siren's End ---------------------------------------------------------------------------------------------
	sirens_end = {
		{ text = "LOUDER! He can't hear you from the seabed if you whisper!", canon = "book", src = "IX Siren's End (the city survives by being heard)" },
		{ text = "Wind's from the east. Noon'll be dim today.", canon = "book", src = "IX Siren's End (daylight depends on the wind)" },
		{ text = "Great-grandmother's marrying my cousin off on Sunday. She's been dead forty years.", canon = "book", src = "IX Siren's End (the continuous dead)" },
		{ text = "Ferry came for the crew again. Sealed. They never come back.", canon = "book", src = "IX Siren's End (the common crew go to Kairos)" },
		{ text = "A man killed a leviathan with his bare hands, they say. Ha!", canon = "book", src = "IX Siren's End (the story the hunters dismiss)" },
		{ text = "Fifteen years on a Jaeger before they'll look at you for a Titan.", canon = "book", src = "IX Siren's End (the fleet)" },
		{ text = "Feel the hull? It's beating. Faint, but it's beating.", canon = "book", src = "IX Siren's End (a Titan's hull pulses)" },
	},

	-- The fishing bay below the golden road (invented place: lines about their own day only) ---------------------
	fishing_bay = {
		{ text = "Lean back! The sea leans harder.", canon = "new", src = "fishing bay (map thread's idea, liked by the user Dec 23)" },
		{ text = "Full net. We eat, and the road eats.", canon = "new", src = "fishing bay" },
		{ text = "Everyone here wears a float. If you fall in, we know whose you are.", canon = "new", src = "fishing bay (the orange float on their cords)" },
		{ text = "Mind the rope. It's older than I am.", canon = "new", src = "fishing bay" },
		{ text = "They dry in two days when the wind's off the hill. Four when it isn't.", canon = "new", src = "fishing bay (the fish racks)" },
		{ text = "The bones were here before us. They hold a net well.", canon = "new", src = "fishing bay (the whale's ribs)" },
	},

	timber_river = {
		{ text = "Three pines and a wave. If it's on the log, it's ours.", canon = "new", src = "the timber river's crew (their mark)" },
		{ text = "Pull. Don't push. The saw knows the difference.", canon = "new", src = "the timber river's crew (the two-handed saw)" },
		{ text = "It's all going down to Auramvale. Shops, stairs, the lot.", canon = "derived", src = "IX (the western river ports send timber to Auramvale)" },
		{ text = "Never stand below a log. Never. Not even for a song.", canon = "new", src = "the timber river's crew" },
		{ text = "The river does the walking. I only argue with it.", canon = "new", src = "the timber river's crew (the raft)" },
		{ text = "Stew's on. It was on yesterday, too.", canon = "new", src = "the timber river's crew (the camp pot)" },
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
		{ text = "Aesir in the square again, trading. Mind your elbows.", canon = "book", src = "IX Astorre City (the Aesir trade)" },
		{ text = "The deeper doors? Nobody goes to the deeper doors.", canon = "book", src = "IX Astorre City (beneath the city)" },
		{ text = "Forge hasn't gone cold in a generation up there. Listen to it.", canon = "book", src = "IX Astorre City (forge vents)" },
		{ text = "Dwarf stone, human stone: the scales don't care. Neither do I.", canon = "new", src = "Astorre's square (the weigher)" },
		{ text = "Hold still. A shoulder that pinches here bites you on the road.", canon = "new", src = "Astorre's square (the armour fitter)" },
		{ text = "Going up? Ticket first. The lift is patient. I'm not.", canon = "new", src = "Astorre's square (the great lift's ticket seller)" },
		{ text = "The coins stay. People gave them to the road. I keep them bright.", canon = "new", src = "Astorre's square (the washer; the coins are offerings, IX the Golden Road)" },
		{ text = "There. Now they know the hour up on the terraces, too.", canon = "new", src = "Astorre's square (the bell-ringer of the waystation)" },
		{ text = "Feel the edge. Go on. Cheap cloth goes soft there first.", canon = "new", src = "Astorre's square (the cloth seller)" },
		{ text = "I turn the glass and I shut the gates. In between I look stern.", canon = "new", src = "Astorre's square (the warden: the square's gates, never doors below)" },
		{ text = "Welcome home, kin of the Colum!", when = { people = { "Dwarf" } }, canon = "derived", src = "Owner's ruling: kin welcome kin" },
	},
}

return { rules = rules, places = places }
