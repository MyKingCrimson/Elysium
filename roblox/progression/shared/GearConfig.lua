--!strict
-- Purpose: what a single piece of gear carries with it: who made it, its own name, how worn it is; every number of wear, quality, mending and maker's marks.
-- Dependencies: none at load (CraftConfig only when a blade is judged).
-- Public API: the numbers; clean(mk), named(slot), sellable(slot), strength(wear), worn(slot), edge(def, wear), guard(armour), ward(ward), wears(def), price(def, guide, wear), title(def, slot), rows(def, slot), copy(slot), lasts(slot).

-- A slot is { id, count, dur?, mk?, wear? }: dur belongs to tools and underarmour, as before.
--   wear = 0 (new) to 100; nil is new
--   mk = { by = owner key of the maker, who = their name, job = "Smithing" | "Crafting", name = its own name, to = { key, who }, long = it lasts this many times longer, sharp = os.time until which it is freshly sharpened }
local G = {}

-- owner's choices, Jan 1 2027: gear wears slowly and never breaks; worn gear is up to 15% weaker until it is mended
G.Wear = {
	Blow = 0.05, -- a weapon, for each blow that lands: weaker after about 1000 of them
	Armour = 0.02, -- every worn piece, for each point of damage taken
	From = 50, -- weaker from here on
	Weaker = 0.15, -- at 100
	Warn = { 50, 90 }, Step = 5, -- the player hears of it at these; the screens at every step
}
-- owner's choice: a small but clear edge. Plain = an ordinary copper blade, Finest = the best there is (CraftData.stats against the type's base damage)
G.Quality = {
	Blade = 0.15, Plain = 0.775, Finest = 2.71,
	Armour = 0.2, FullArmour = 87, -- Armour of a whole suit of the finest plate
	Ward = 0.2, FullWard = 32, -- against spells: the finest robes
}
G.Mend = {
	Share = 0.15, -- of the piece's guide value, for 100 wear, at any anvil
	Value = { common = 20, uncommon = 60, rare = 200, epic = 400, legendary = 800 }, -- of pieces the market has no guide for
	Smith = 0.6, -- a player who mends it gets this share of that price
	Bars = 50, -- one bar (or strap) for every started 50 wear
	Strap = "Comp_LeatherStrap", -- what cloth, leather and unforged pieces take
	XP = 0.25, -- of the XP of making it, for 100 wear
	Near = 14, Asked = 30, -- studs between the two; seconds the question stands
}
G.Name = { Least = 2, Most = 24 } -- Signature
G.Melt = { Card = 0.7, Own = 1 } -- Back to the Fire; Nothing Lost
G.Lighter = 0.9 -- Cut to Fit, Made to Measure
G.Longer = { Tool = 1.3, Clothes = 1.2, Folded = 1 / 0.6 } -- Tool Maker, Straight Seam, Twice Folded
G.Cards = {
	Ringing = 2, LooseRivet = 1.5, -- wear of the attacker's weapon after a parry; how much faster armour wears under your hits
	Sharp = { more = 0.05, time = 3600 }, Hammer = { less = 0.3, time = 8 }, -- Fresh from the Fire; Hammer and Anvil
	Patch = { to = 40, dur = 60 }, -- Patchwork: wear comes down to this, underarmour up to this
	Pocket = 1, -- Hidden Pocket: under this weight
	Eye = { studs = 25, every = 0.3 }, -- Smith's Eye
}

local WEARS = { weapon = true, armor = true }
local JOBS = { Smithing = true, Crafting = true }

local function text(v: any, most: number): string? return type(v) == "string" and #v > 0 and #v <= most and v or nil end
-- a mark as it may come out of a save: only what belongs there
function G.clean(mk: any): any
	if type(mk) ~= "table" then return nil end
	local by, who = text(mk.by, 40), text(mk.who, 80)
	if not (by and who) then return nil end
	local to = type(mk.to) == "table" and text(mk.to.key, 40) and text(mk.to.who, 80) and { key = mk.to.key, who = mk.to.who } or nil
	local long = type(mk.long) == "number" and mk.long == mk.long and math.clamp(mk.long, 1, 2) or nil
	return { by = by, who = who, job = JOBS[mk.job] and mk.job or nil, name = text(mk.name, 4 * G.Name.Most), to = to, long = long, sharp = type(mk.sharp) == "number" and mk.sharp or nil }
end
function G.wearOf(v: any): number? return type(v) == "number" and v == v and v > 0 and math.min(100, v) or nil end
-- the slot on its way into a save, a bag on the ground, or onto a body and back
function G.copy(s: any): any return { id = s.id, count = s.count, dur = type(s.dur) == "number" and s.dur or nil, mk = G.clean(s.mk), wear = G.wearOf(s.wear) } end

function G.named(s: any): boolean return s ~= nil and s ~= false and type(s.mk) == "table" and s.mk.name ~= nil end
-- the market sells goods by kind: a piece with its own name, or a worn one, is not one of them
function G.sellable(s: any): boolean return not G.named(s) and (s.wear or 0) < 1 end
function G.wears(def: any): boolean return def ~= nil and WEARS[def.kind] == true and def.slot ~= "Underarmor" and def.slot ~= "Accessory" end
function G.lasts(s: any): number return type(s.mk) == "table" and s.mk.long or 1 end
function G.strength(wear: number?): number
	local w = G.Wear
	return 1 - w.Weaker * math.clamp(((wear or 0) - w.From) / (100 - w.From), 0, 1)
end

local config: any = nil
local function types(): any
	if not config then config = (require :: any)(game:GetService("ReplicatedStorage"):WaitForChild("Craft"):WaitForChild("CraftConfig")) end
	return config.Smithing.Types
end
-- what the metal and the grade add to a blade's damage: 0 to Quality.Blade
function G.better(def: any): number
	local q, craft = G.Quality, def and def.craft
	local T = craft and def.kind == "weapon" and types()[craft.type]
	local base, now = T and T.base and T.base.Damage, def and def.stats and def.stats.Damage
	if not (base and now) then return 0 end
	return q.Blade * math.clamp((now / base - q.Plain) / (q.Finest - q.Plain), 0, 1)
end
function G.edge(def: any, wear: number?): number return (1 + G.better(def)) * G.strength(wear) end
function G.guard(armour: number): number return G.Quality.Armour * math.clamp(armour / G.Quality.FullArmour, 0, 1) end
function G.ward(ward: number): number return G.Quality.Ward * math.clamp(ward / G.Quality.FullWard, 0, 1) end

function G.price(def: any, guide: number, wear: number?): number
	if not G.wearOf(wear) then return 0 end
	local value = guide > 0 and guide or G.Mend.Value[def.rarity] or G.Mend.Value.common
	return math.max(1, math.ceil(value * G.Mend.Share * (wear :: number) / 100))
end

---------------------------------------------------------------------------
-- For the screens
---------------------------------------------------------------------------
function G.title(def: any, s: any): string return G.named(s) and s.mk.name or def and def.name or "" end
function G.state(wear: number?): string
	local w = math.floor(wear or 0)
	return w < 1 and "Whole" or w < G.Wear.From and ("%d%% worn"):format(w) or ("%d%% worn, %d%% weaker"):format(w, math.floor((1 - G.strength(w)) * 100 + 0.5))
end
-- lines for an item's card: { { label, words } }
function G.rows(def: any, s: any): { { string } }
	local out: { { string } } = {}
	if not (def and s) then return out end
	if G.named(s) then table.insert(out, { "Is a", def.name }) end
	if def.kind == "weapon" and G.better(def) >= 0.005 then table.insert(out, { "Edge", ("+%.0f%% damage"):format(G.better(def) * 100) }) end
	if G.wears(def) and (s.wear or 0) >= 1 then table.insert(out, { "Worn", (G.state(s.wear):gsub(" worn", "")) }) end
	if s.mk then
		table.insert(out, { "Made by", s.mk.who })
		if s.mk.to then table.insert(out, { "Made for", s.mk.to.who }) end
	end
	return out
end

return G
