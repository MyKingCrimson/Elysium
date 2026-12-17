--!strict
-- Purpose: lore data for undeath through the Contract of Second Life: how a raising goes, the term of service by people,
-- what undeath gives and takes. Names and wording only; every number (term lengths, odds, bonuses) lives in the future
-- SecondLifeService config, never here.
-- Dependencies: none (pure data). Read by a future SecondLifeService on the server.
-- Public API: returns { contract, grades, termByPeople, boons, costs, lines }.
-- Source: Elysium, The First Sourcebook: X The Contract of Second Life; IX The City of Kairos; IX Siren's End;
-- II Kairos; DM notes for each. canon: "book" | "derived" (book facts, game wording) | "new" (needs owner OK).

export type Canon = "book" | "derived" | "new"

local contract = {
	name = "The Contract of Second Life",
	byname = "the Kairos contract",
	offeredAt = "kairos.outer_ring",       -- every visitor is offered it before nightfall (needs the fog to part)
	alsoBy = { "bloc:sirens_end" },        -- Titan-house members dying at sea or on duty are covered by their house's contract
	voidable = false,                      -- there is no clause for voiding; the Alabaster Arbiter saw to that
	canon = "book",
	src = "X The Contract of Second Life; IX The City of Kairos (the manners); IX Siren's End (the Kairos contract)",
}

-- How complete a raising is. The service rolls one when the network collects a body; the body's state
-- (limbs lost, burned, long unrecovered) weights the roll. Odds live in config.
local grades = {
	{ id = "style", name = "A matter of style", canon = "book",
		text = "You are wholly yourself. The difference between living and undead, you find, is a matter of style.",
		src = "X The Contract (the most complete raisings)" },
	{ id = "slow", name = "Slow to feel", canon = "book",
		text = "You are plainly yourself. Months later you notice that one feeling comes slowly now.",
		src = "X The Contract (certain feelings come slowly)" },
	{ id = "gone", name = "A feeling gone", canon = "book",
		text = "You are plainly yourself, except that one feeling no longer comes at all.",
		src = "X The Contract (or not at all); DM notes (a certain feeling no longer comes)" },
	{ id = "botched", name = "Botched", canon = "derived",
		text = "The raising went wrong. Kairos's physicians put in what was missing. Your family would not know you.",
		src = "IX The City of Kairos (the Heartless Commander, left by a botched raising with a mechanical heart)" },
}

-- The term of service "scaled to how hard the raising was and to how their people feel the passing of time".
-- The book gives only human, elven and Aesir as differing; the other weights are proposals (canon = "new").
-- weight 1 = the human term. A long-lived people counts a decade as less, so owes more of them.
local termByPeople = {
	Human = { weight = 1, canon = "book" },
	HighElf = { weight = 3, canon = "derived", note = "An elven decade is counted differently (book); size is a proposal" },
	SwampbornElf = { weight = 3, canon = "derived", note = "As the High Elves" },
	Aesir = { weight = 2, canon = "derived", note = "An Aesir decade is counted differently again (book); size is a proposal" },
	Vanir = { weight = 2, canon = "new", note = "Made people like the Aesir" },
	Dwarf = { weight = 2, canon = "new" },
	Werewolf = { weight = 1, canon = "new" },
	Tiefling = { weight = 1, canon = "new" },
	Orc = { weight = 1, canon = "new", note = "Owner, Dec 15: raising stops the orc's rebirth cycle until the undeath wears off; "
		.. "then the soul goes on to its next rebirth" },
	Vampire = { weight = 2, canon = "new", note = "Owner, Dec 15: vampirism is a cursed undeath. Proposal: a vampire's raising "
		.. "is easier (the curse has done half the work), so better grades are likelier and the term is not lengthened by difficulty" },
}

-- What undeath gives. Each one grows from a book fact; the game effect is a proposal.
local boons = {
	{ id = "kept", name = "Kept", canon = "derived", effect = "The character survives what would have ended it",
		src = "X The Contract (raising gives back awareness, memory and personality)" },
	{ id = "citizen", name = "Citizen of Kairos", canon = "book", effect = "Once the term is served: full freedom and citizenship; Spire standing never falls below Citizen",
		src = "X The Contract (ends in full freedom and citizenship)" },
	{ id = "grafts", name = "Third Ring grafts", canon = "derived", effect = "Undead bodies take Third Ring enhancements and prosthetics the living cannot",
		src = "IX The City of Kairos (shops of bodily enhancement, prosthetic ateliers)" },
	{ id = "dulled", name = "Dulled wanting", canon = "derived", effect = "Slow or lost feelings make Amaria's corruption and Deimos's fear grip less",
		src = "VI Corruption (it grows a person's desire); X The Three Cults of Deimos; X The Contract (feelings come slowly)" },
	{ id = "continuous", name = "The continuous dead", canon = "book", effect = "Siren's End treats the raised as ordinary; Titan houses will take an undead captain",
		src = "IX Siren's End (the continuous dead)" },
	{ id = "extension", name = "Extension", canon = "book", effect = "Undeath wears off in time; further extensions, bought at great cost, "
		.. "hold it and can buy back a second death",
		src = "IX The City of Kairos (money pays for further extensions)" },
}

-- What it costs.
local costs = {
	{ id = "wears_off", name = "It wears off", canon = "derived", effect = "Undeath lasts a span (config); unextended, it ends and so does the character. "
		.. "An orc's soul then returns to its rebirth cycle (owner, Dec 15)",
		src = "IX The City of Kairos (money pays for further extensions); owner's ruling on orcs" },
	{ id = "term", name = "The term", canon = "book", effect = "Service to the Spire before freedom: contracts the Spire assigns",
		src = "X The Contract (a term of service)" },
	{ id = "no_void", name = "No clause for voiding", canon = "book", effect = "Signing is permanent; the flag never clears",
		src = "X The Contract (the missing clause)" },
	{ id = "hounds", name = "The Hounds", canon = "derived", effect = "Fleeing the term flags the player for Houndmaster contracts (PvP faction mission)",
		src = "IX The City of Kairos (Hounds built for tracking)" },
	{ id = "hollow", name = "What does not come back", canon = "book", effect = "Grades below 'A matter of style' remove or slow one feeling: fewer feeling-driven boons and patrons",
		src = "X The Contract; XI The Devils and Angels (patrons feed on feeling)" },
	{ id = "manners", name = "The manners", canon = "book", effect = "Breaking the three manners as a citizen costs far more than as a visitor",
		src = "IX The City of Kairos (the manners)" },
	{ id = "stares", name = "A fairy tale walking", canon = "derived", effect = "Outside Kairos and Siren's End most people think the city a fairy tale; some NPCs react to the raised",
		src = "IX The City of Kairos (most of the world thinks it a fairy tale)" },
}

-- Dialogue and documents in the world's voice.
local lines = {
	welcome = { speaker = "clerk", canon = "book", src = "II Kairos (the citizen's welcome)",
		text = "You have come a long way. The fog parts for those the Lord wishes to receive, and the fog has parted for you. Welcome." },
	offer = { speaker = "clerk", canon = "derived", src = "X The Contract; IX The City of Kairos",
		text = "Before nightfall you are offered the Contract of Second Life. Accept or decline; neither answer changes how we receive you." },
	offer_reply_ask_void = { speaker = "clerk", canon = "derived", src = "X The Contract (the missing clause)",
		text = "Voiding? There is no clause for it. The Arbiter judged the first draft himself. He has never said why." },
	wake = { speaker = "self", canon = "derived", src = "X The Contract; IX The City of Kairos (the Second Ring)",
		text = "You wake in a narrow room in the Second Ring, cold to your own touch, with a term of service written in a hand you do not know." },
	sirens_plate = { speaker = "document", canon = "book", src = "IX Siren's End (Captain Veranth Levithar's letter)",
		text = "Either way, I will be at the next family dinner. Set my plate. Pour me a glass." },
}

return { contract = contract, grades = grades, termByPeople = termByPeople, boons = boons, costs = costs, lines = lines }
