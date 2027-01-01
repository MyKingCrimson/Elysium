--!strict
-- Purpose: where Amaria's corrupted live, how somebody slips one stage a night, what they leave behind: every number and item of it, and the rules that need no world.
-- Dependencies: none. ItemData merges Items (so the pack, F2 Give and GiveItem know them); AmariaPlaces (server) and AmariaPatches (client) read the rest.
-- Public: CFG, Places, Items, new(), night(state, roll), fallen(state), saved(state), burned(state), out(place, stage, clock), drops(id, stage, roll), kindOf(id, stage).
local AmariaLife = {}

export type State = {
	stage: number, -- 0: nobody, or somebody who only wishes (wish)
	wish: boolean,
	honest: boolean, -- lived openly: stops at II
	rest: number, -- nights until the next one may begin to wish
	patch: boolean, -- the lines of the last one still lie there
}
export type Place = { id: string, marker: string, name: string, family: string, night: { number }, signs: string }

AmariaLife.CFG = {
	Most = 4, -- the last stage
	Honest = 0.5, -- how many of them lived openly and stop at II
	Honest2 = 0.25, -- chance each night that one who stopped at II finds peace by themselves
	Rest = { Fallen = 2, Saved = 3 }, -- nights a place stays quiet
	Near = 220, Far = 300, -- studs: it stands there only while somebody is this near; beyond Far it is put away
	Unseen = 90, -- studs: it changes its stage, goes home and comes out only while nobody is this near
	EverySeconds = 2, -- how often the places look who is near
	Night = { 18, 6 }, -- III leaves its home only now, where its place says so
	-- I and II greet: they turn to you, and strike only if struck, if somebody strikes beside them, or if you stay close
	Greet = { Upto = 2, See = 16, Close = 7, Patience = 4, Forgive = 20 },
	-- what is left lying there, to be burned
	Patch = { Radius = 4.6, Gap = 1.5, Wide = 0.17, Edge = 0.30, Burn = 3.5, Hold = 2.5, Reach = 10, Draw = 120, Wine = Color3.fromHex("#3A0816"), Linen = Color3.fromHex("#CFC4B2"), Ash = Color3.fromHex("#4A4540") },
	-- on the cloak of whoever carries a wish: threads at these heights of the sheet (0 shoulders, 1 hem), how many by quality level, aslant, from where to where across; Rim and Linen where the cloth is dark (Dark: how bright) or red (Red: how much redder than green and blue)
	Cloak = { Kinds = { "Cape", "FoldedCape", "TornCape", "ScarfCape" }, Lines = { [0] = 3, 4, 4, 4 }, First = 0.26, Last = 0.86, Slant = 0.22, Ends = { { 0.07, 0.93 }, { 0.07, 0.64 }, { 0.10, 0.93 }, { 0.38, 0.93 } },
		Wide = 0.024, Thick = 0.02, Over = 0.045, Gather = 0.10, Spread = 0.38, Crease = 0.016, Fold = 0.28, Rim = 0.008, Dark = 0.36, Red = 0.22, BackLines = 3, BackEnds = { { -0.72, 0.72 }, { -0.72, 0.30 }, { -0.40, 0.72 } }, OverBack = 0.012, MostArmour = 0.45, Draw = 90, Look = 0.5,
		Wine = Color3.fromHex("#3A0816"), Linen = Color3.fromHex("#CFC4B2") },
	Sign = { Radius = 2.6 }, -- the same lines at their door, from the wish on; they cannot be burned
	Room = { Unseen = 60 }, -- what has changed inside the house: a marker of its own (the place's name with ".room": on the floor, its front to whoever comes in); set up and cleared while nobody is this near
	Stay = { Hold = 6, Reach = 8 }, -- "Stay a while": what saves somebody who only wishes
	Coins = { 3, 6, 10, 18 }, -- Path Coins by stage
	Keepsake = { 0, 0.35, 1, 1 }, Cloth = { 0, 0, 1, 2 }, Wish = { 0, 0, 0, 1 },
	Standing = { Saved = 30, Burned = 10, Returned = 40, HandedIn = 40 }, -- with the family's people, or the Inquisition
	Inquisition = { faction = "inquisition", marker = "amaria.inquisition" },
}
local CFG = AmariaLife.CFG

-- A place counts once the map has its marker (workspace.ElysiumMap.Locations). Never on the golden road, in a safe camp, or between Lumengard and the Wall.
AmariaLife.Places = {
	{ id = "Back", marker = "amaria.back", name = "Hearthholm, the lane by the graveyard", family = "hearthholm", night = { 3 }, signs = "The table inside is laid for two." },
	{ id = "Held", marker = "amaria.held", name = "Hearthholm, under the sealed keep", family = "hearthholm", night = {}, signs = "It is warm at this door, and there is morning light in the shutter." },
	{ id = "Seen", marker = "amaria.seen", name = "Aurumvale, the wards far from the golden road", family = "mafia", night = { 3 }, signs = "Every chair has been turned to face one spot." },
	{ id = "Known", marker = "amaria.known", name = "Lumengard, by the Inquisition's watch houses", family = "asthopholean", night = {}, signs = "Every drawer and every shutter stands open." },
	{ id = "Rest", marker = "amaria.rest", name = "Lumengard, the clerics' sleeping hall", family = "asthopholean", night = { 3 }, signs = "Every candle here has burned down, and nobody has slept." },
} :: { Place }

local function hex(s: string): Color3
	return Color3.fromHex(s)
end

local KEEPSAKE = { Back = "SecondBowl", Held = "MittensOnACord", Seen = "BlankMirror", Known = "NamedButton", Rest = "CandleEnd" }
local WISH = { Back = "WishBack", Held = "WishHeld", Seen = "WishSeen", Known = "WishKnown", Rest = "WishRest" }
AmariaLife.Keepsake, AmariaLife.Wish = KEEPSAKE, WISH

local function keepsake(name: string, icon: string, colour: string, of: string, desc: string): any
	return { name = name, kind = "material", rarity = "uncommon", stack = 1, weight = 0.3, icon = icon, iconColor = hex(colour), caption = "Keepsake", keepsakeOf = of, desc = desc }
end
local function wish(name: string, of: string, desc: string): any
	return { name = name, kind = "material", rarity = "legendary", stack = 1, weight = 0, icon = "charm", iconColor = hex("#5B1028"), caption = "Wish", wishOf = of, desc = desc }
end
AmariaLife.Items = {
	SecondBowl = keepsake("The Second Bowl", "loaf", "#A9825E", "Back", "Never chipped, never used, washed every day. Somebody in Hearthholm would know whose it was."),
	MittensOnACord = keepsake("Mittens on a Cord", "roll", "#8E7B6A", "Held", "Two mittens on one cord, so that neither could be lost without the other."),
	BlankMirror = keepsake("Blank Hand Mirror", "coin", "#B9B2A6", "Seen", "Held up so often that the silver has worn away. It shows whoever looks nothing at all."),
	NamedButton = keepsake("Coat Button", "coin", "#6E5A44", "Known", "Plain horn. On the inside, where nobody would ever have looked, there is a name."),
	CandleEnd = keepsake("Candle End", "horn", "#CDBD9A", "Rest", "It was set beside a bed every evening. The wick is still white."),
	LinedCloth = {
		name = "Lined Cloth", kind = "material", rarity = "rare", stack = 10, weight = 0.4, icon = "roll", iconColor = hex("#D9CDB8"), caption = "Material",
		desc = "Linen with dark red lines in it, straight and evenly spaced. They are not dyed, not woven, and they do not wash out.",
	},
	WishBack = wish("To Have Her Back", "Back", "It weighs nothing. Whoever carries it lays a second place at the table without noticing."),
	WishHeld = wish("To Be Held", "Held", "It weighs nothing, and it is warm."),
	WishSeen = wish("To Be Seen", "Seen", "It weighs nothing. Strangers look up as you pass."),
	WishKnown = wish("To Be Known", "Known", "It weighs nothing. You catch yourself about to say something you never told anybody."),
	WishRest = wish("To Rest", "Rest", "It weighs nothing. Your shadow is a little slower than you are."),
} :: { [string]: any }

function AmariaLife.kindOf(id: string, stage: number): string
	return "Amaria" .. id .. stage
end

function AmariaLife.new(): State
	return { stage = 0, wish = false, honest = false, rest = 0, patch = false }
end

-- One night has passed over a place, and nobody was fighting there. Returns what changed, nil if nothing did.
function AmariaLife.night(s: State, roll: () -> number): string?
	if s.stage == 0 and not s.wish then
		if s.rest > 0 then
			s.rest -= 1
			return nil
		end
		s.honest = roll() < CFG.Honest
		if s.patch then -- nobody burned the ground: the next one begins one stage further
			s.patch, s.stage = false, 1
			return "stage"
		end
		s.wish = true
		return "wish"
	elseif s.wish then
		s.wish, s.stage = false, 1
		return "stage"
	elseif s.stage == 2 and s.honest then
		if roll() >= CFG.Honest2 then return nil end
		s.stage, s.rest = 0, CFG.Rest.Saved
		return "peace"
	elseif s.stage < CFG.Most then
		s.stage += 1
		return if s.stage == CFG.Most then "last" else "stage"
	end
	return nil
end

function AmariaLife.fallen(s: State)
	s.stage, s.wish, s.rest, s.patch = 0, false, CFG.Rest.Fallen, true
end

function AmariaLife.saved(s: State): boolean
	if not s.wish then return false end
	s.wish, s.rest = false, CFG.Rest.Saved
	return true
end

function AmariaLife.burned(s: State): boolean
	if not s.patch then return false end
	s.patch = false
	return true
end

-- Is it to be met at this hour? Some leave their home only at night in stage III.
function AmariaLife.out(place: Place, stage: number, clock: number): boolean
	if stage < 1 then return false end
	if not table.find(place.night, stage) then return true end
	return clock >= CFG.Night[1] or clock < CFG.Night[2]
end

-- Only what the person owned, never anything of the body.
function AmariaLife.drops(id: string, stage: number, roll: () -> number): { { id: string, count: number } }
	local list = { { id = "PathCoin", count = CFG.Coins[stage] } }
	if roll() < CFG.Keepsake[stage] then table.insert(list, { id = KEEPSAKE[id], count = 1 }) end
	if CFG.Cloth[stage] > 0 then table.insert(list, { id = "LinedCloth", count = CFG.Cloth[stage] }) end
	if CFG.Wish[stage] > 0 then table.insert(list, { id = WISH[id], count = 1 }) end
	return list
end

return AmariaLife
