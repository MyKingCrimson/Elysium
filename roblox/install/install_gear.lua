-- Elysium: Gear installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[GearInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(NEW, { path = 'ReplicatedStorage.Progression.GearConfig', class = 'ModuleScript', source = [=[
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
]=] })
table.insert(NEW, { path = 'ServerScriptService.GearService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: single pieces of gear: the maker's mark, a name of their own, wear from fighting, mending (at an anvil, by your own hand, by a player beside you), melting down, sharpening, the hidden pocket.
-- Dependencies: GearConfig (numbers), ProgressionService (job perks, cards), CraftService (gold, levels, packs), SmithingService (stations), CardEffects (messages), GameServer hands in the character (init).
-- Public API: init(api), made(player, c, station, rec, id, qty, give) -> boxed, publish(player), held(player) -> slot, def, key(player), wearHeld(player, n), wearWorn(player, damage, faster), lighter(player) -> (slot, def) -> share, wornLighter(player, c) -> weight, pocketed(player, c, slot), quote(player, list) -> gold, request(player, a), admin(player, how).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")

local Folder = ReplicatedStorage:WaitForChild("Progression")
local G = require(Folder:WaitForChild("GearConfig")) :: any
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local DEF = ITEMS.Items

type Dict = { [any]: any }
local M = {}
local api: Dict = {} -- current(player), sync(player), notify(player, words), refresh(player): what is worn changed

-- asked for late: these look back at this one
local mods: Dict = {}
local function mod(name: string): any
	if not mods[name] then mods[name] = (require :: any)(ServerScriptService:WaitForChild(name)) end
	return mods[name]
end
local function craft(): any return mod("CraftService") end

function M.init(a: Dict) api = a end

local function nameOf(player: Player): string return tostring(player:GetAttribute("CharacterName") or player.DisplayName) end
local function keyOf(player: Player): string? return craft().ownerKey(player) end
local function near(a: Player, b: Player, studs: number): boolean
	local p = a.Character and a.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local q = b.Character and b.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return p ~= nil and q ~= nil and (p.Position - q.Position).Magnitude <= studs
end
local function busy(player: Player): boolean
	local char = player.Character
	local state = char and char:GetAttribute("CombatState")
	return not char or state ~= nil and state ~= "idle" or PROG.inFight(player)
end

---------------------------------------------------------------------------
-- Made by hand: the mark
---------------------------------------------------------------------------
-- gives what was just made. give() is the way things were given before; it is still used for everything without a mark.
function M.made(player: Player, c: Dict, station: string, rec: Dict, id: string, qty: number, give: () -> number): number
	local def = DEF[id]
	local key = api.current and api.current(player) == c and keyOf(player)
	if not (def and key and qty == 1 and def.stack == 1) then return give() end
	local mk: Dict = { by = key, who = nameOf(player), job = rec.skill }
	if rec.skill == "Crafting" and PROG.jobPerk(player, "Straight Seam") then mk.long = G.Longer.Clothes end
	if def.slot == "Underarmor" then -- it goes to the wardrobe
		local list = c.wardrobe
		local before = list and #list or 0
		local boxed = give()
		if c.wardrobe and #c.wardrobe > before then c.wardrobe[#c.wardrobe].mk = mk end
		return boxed
	end
	if not (def.kind == "weapon" or def.kind == "armor" or def.kind == "tool") then return give() end
	if def.kind == "tool" and PROG.jobPerk(player, "Tool Maker") then mk.long = G.Longer.Tool end
	if def.kind == "weapon" and PROG.awake(player, "TwiceFolded") then mk.long = G.Longer.Folded end
	for i, s in ipairs(c.inv.bag) do
		if not s then
			c.inv.bag[i] = { id = id, count = 1, mk = mk }
			api.sync(player)
			return 0
		end
	end
	local boxed = give() -- the box at the station keeps counts, not pieces
	if boxed > 0 then api.notify(player, "Your pack was full, so this piece went to the box without your mark.") end
	return boxed
end

---------------------------------------------------------------------------
-- Weight
---------------------------------------------------------------------------
local function fits(key: string?, own: boolean, s: any, def: any): boolean
	local mk = s and s.mk
	if not (mk and key and def and def.kind == "armor") then return false end
	return mk.to ~= nil and mk.to.key == key or own and mk.by == key and mk.job == "Smithing"
end
function M.lighter(player: Player?): (any, any) -> number
	local key = player and keyOf(player)
	local own = player ~= nil and PROG.awake(player, "CutToFit")
	return function(s: any, def: any): number return fits(key, own, s, def) and G.Lighter or 1 end
end
-- how much less the worn pieces weigh, before the share at which worn gear counts
function M.wornLighter(player: Player?, c: Dict): number
	local share, less = M.lighter(player), 0
	for _, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def then less += (def.weight or 0) * (1 - share(s, def)) end
	end
	return less
end

---------------------------------------------------------------------------
-- Wear
---------------------------------------------------------------------------
M.key = keyOf
function M.held(player: Player): (any, any)
	local c = api.current and api.current(player)
	local s = c and c.inv and c.inv.bar[c.inv.active]
	local def = s and DEF[s.id]
	if def and def.kind == "weapon" then return s, def end
	return nil, nil
end
local function average(c: Dict): number
	local sum, n = 0, 0
	for _, s in pairs(c.equipment or {}) do
		if type(s) == "table" and G.wears(DEF[s.id]) then
			sum += s.wear or 0
			n += 1
		end
	end
	return n > 0 and sum / n or 0
end
-- what a fight asks for, on the character: the blade's edge, and how worn weapon and armour are (Smith's Eye)
function M.publish(player: Player)
	local char, c = player.Character, api.current and api.current(player)
	if not (char and c) then return end
	local s, def = M.held(player)
	local function put(name: string, v: any) if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end end
	put("GearEdge", s and G.edge(def, s.wear) or nil)
	put("WeaponWear", s and math.floor(s.wear or 0) or nil)
	put("ArmourWear", math.floor(average(c)))
end
-- returns whether the screens should hear of it
local function wear(player: Player, s: any, def: any, n: number): boolean
	local before = s.wear or 0
	local after = math.min(100, before + n / G.lasts(s))
	if after == before then return false end
	s.wear = after
	for _, at in ipairs(G.Wear.Warn) do
		if before < at and after >= at then api.notify(player, at >= 90 and ("%s is nearly worn through. Have it mended."):format(G.title(def, s)) or ("%s is wearing down. An anvil or a smith can mend it."):format(G.title(def, s))) end
	end
	return math.floor(before / G.Wear.Step) ~= math.floor(after / G.Wear.Step)
end
function M.wearHeld(player: Player, n: number)
	local s, def = M.held(player)
	if s and wear(player, s, def, n) then api.sync(player) end
end
function M.wearWorn(player: Player, damage: number, faster: number?)
	local c = api.current and api.current(player)
	if not c or damage <= 0 then return end
	local told = false
	for _, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) then told = wear(player, s, def, damage * G.Wear.Armour * (faster or 1)) or told end
	end
	if told then api.refresh(player) end
end

---------------------------------------------------------------------------
-- Mending, melting, naming
---------------------------------------------------------------------------
local function guide(id: string): number return craft().D.guideValue(id) or 0 end
local function cost(s: any, def: any): number return G.price(def, guide(s.id), s.wear) end
-- the anvil's own "Repair" counts these too: adds { slot, cost } to the list, returns the gold
function M.quote(player: Player, list: { any }): number
	local c = api.current and api.current(player)
	local sum = 0
	local function look(s: any)
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) and (s.wear or 0) >= 1 then
			local n = cost(s, def)
			sum += n
			table.insert(list, { slot = s, cost = n })
		end
	end
	if c then
		for _, l in ipairs({ c.inv.bar, c.inv.bag }) do for _, s in ipairs(l) do look(s) end end
		for _, s in pairs(c.equipment or {}) do look(s) end
	end
	return sum
end
function M.mended(player: Player) if api.refresh then api.refresh(player) end end

-- what mending by hand takes: the job, its level, the material, how many
local function handwork(s: any, def: any): (string, number, string, number)
	local D = craft().D
	local info = D.parse(s.id)
	local n = math.max(1, math.ceil((s.wear or 0) / G.Mend.Bars))
	if info then return "Smithing", def.craft and def.craft.lvl or 1, D.materialItem(info.mat), n end
	return (def.kind == "weapon" or def.look and (def.look.style == "plate" or def.look.style == "mail")) and "Smithing" or "Crafting", 1, G.Mend.Strap, n
end
local function practice(player: Player, s: any, job: string, worn: number)
	local D = craft().D
	local info = D.parse(s.id)
	local xp = (info and D.forgeXP(info.type, info.mat, info.gem) or 20) * G.Mend.XP * worn / 100
	if xp >= 1 then craft().addXP(player, job, math.floor(xp)) end
end

-- the piece a request names: in the pack, on the hotbar, or worn
local function piece(player: Player, a: Dict): (any, any, any, any)
	local c = api.current and api.current(player)
	if not c then return nil end
	local list = a.where == "bag" and c.inv.bag or a.where == "bar" and c.inv.bar or a.where == "worn" and c.equipment or nil
	if not list or type(a.i) ~= (a.where == "worn" and "string" or "number") then return nil end
	local s = list[a.i]
	local def = type(s) == "table" and DEF[s.id]
	if not def then return nil end
	return s, def, list, c
end
local function station(player: Player, part: any, does: string): boolean
	local kind = mod("SmithingService").atStation(player, part)
	if not kind then return false end
	local st = craft().C.Smithing.Stations[kind]
	return does == "forge" and kind == "Anvil" or st ~= nil and st.does == does
end
-- the bars that come back out of a piece
local function melts(player: Player, s: any): (string?, number)
	local D = craft().D
	local info = D.parse(s.id)
	if not info then return nil, 0 end
	local bar = D.materialItem(info.mat)
	local n = D.forgeInputs(info.type, info.mat, info.gem)[bar] or 0
	local share = s.mk and s.mk.by == keyOf(player) and PROG.jobPerk(player, "Nothing Lost") and G.Melt.Own or PROG.awake(player, "BackToTheFire") and G.Melt.Card or 0
	return bar, math.floor(n * share + 0.5)
end
local function pocketable(s: any, def: any): boolean return (def.weight or 0) * (s.count or 1) < G.Cards.Pocket end
function M.pocketed(player: Player, c: Dict, s: any): boolean
	local book = c.craft and c.craft.book
	if not book or book.pocket ~= s.id then return false end
	for _, other in ipairs(c.inv.bag) do -- one of them, not all of a kind
		if other == s then break end
		if other and other.id == s.id then return false end
	end
	return pocketable(s, DEF[s.id]) and PROG.awake(player, "HiddenPocket")
end

type Ask = { from: Player, s: any, c: any, pay: number, till: number }
local asks: { [Player]: { [Player]: Ask } } = {}
local naming: { [Player]: boolean } = {}
local last: { [Player]: number } = {}
Players.PlayerRemoving:Connect(function(p)
	asks[p], naming[p], last[p] = nil, nil, nil
	for _, mine in pairs(asks) do mine[p] = nil end
end)

-- a piece and everything that can be done with it, for the window
local function look(player: Player, a: Dict): Dict?
	local c = api.current and api.current(player)
	if not c then return nil end
	local worn = {}
	for slot, s in pairs(c.equipment or {}) do
		local def = type(s) == "table" and DEF[s.id]
		if def and G.wears(def) then table.insert(worn, { i = slot, name = G.title(def, s), wear = s.wear }) end
	end
	table.sort(worn, function(x, y) return x.i < y.i end)
	local out: Dict = { worn = worn }
	local s, def = piece(player, a)
	if not s then return out end
	local key = keyOf(player)
	local own = s.mk ~= nil and s.mk.by == key
	local p: Dict = { where = a.where, i = a.i, id = s.id, title = G.title(def, s), rows = G.rows(def, s), caption = def.caption or def.kind, wear = s.wear }
	if G.wears(def) and (s.wear or 0) >= 1 then
		local job, level, bar, n = handwork(s, def)
		p.price, p.job, p.level, p.bar, p.bars = cost(s, def), job, level, DEF[bar] and DEF[bar].name or bar, n
		p.able = craft().level(player, job) >= level
		p.pay = math.max(1, math.floor(p.price * G.Mend.Smith + 0.5))
		p.smiths = {}
		for _, o in ipairs(Players:GetPlayers()) do
			if o ~= player and near(player, o, G.Mend.Near) and api.current(o) and craft().level(o, job) >= level then table.insert(p.smiths, { id = o.UserId, name = nameOf(o) }) end
		end
	end
	p.sign = own and not s.mk.name and PROG.jobPerk(player, "Signature")
	if own and not s.mk.to and s.mk.job == "Crafting" and def.kind == "armor" and PROG.jobPerk(player, "Made to Measure") then
		p.fit = { { id = player.UserId, name = nameOf(player) } }
		for _, o in ipairs(Players:GetPlayers()) do if o ~= player and near(player, o, G.Mend.Near) and api.current(o) then table.insert(p.fit, { id = o.UserId, name = nameOf(o) }) end end
	end
	if a.where ~= "worn" then
		local bar, n = melts(player, s)
		if bar and n > 0 then p.melt = { n = n, name = DEF[bar] and DEF[bar].name or bar } end
		if PROG.awake(player, "HiddenPocket") and pocketable(s, def) then p.pocket = M.pocketed(player, c, s) and "in" or "out" end
	end
	p.sharpen = def.kind == "weapon" and own and PROG.awake(player, "FreshFromTheFire")
	out.piece = p
	return out
end

local OPS: { [string]: (Player, Dict) -> (boolean, string?) } = {}
function OPS.look() return true, nil end
function OPS.sign(player, a)
	local s, def = piece(player, a)
	if not s or naming[player] then return false, nil end
	if not (s.mk and s.mk.by == keyOf(player)) then return false, "Only its maker can name it." end
	if s.mk.name then return false, "It has a name already." end
	if not PROG.jobPerk(player, "Signature") then return false, "You need the job perk Signature." end
	local words = type(a.text) == "string" and a.text:gsub("%c", ""):gsub("%s+", " "):match("^%s*(.-)%s*$") or ""
	local length = utf8.len(words)
	if not length or length < G.Name.Least or length > G.Name.Most then return false, ("A name has %d to %d letters."):format(G.Name.Least, G.Name.Most) end
	naming[player] = true -- the check takes a moment: one at a time
	local ok, clean = pcall(function() return TextService:FilterStringAsync(words, player.UserId):GetNonChatStringForBroadcastAsync() end)
	naming[player] = nil
	if not ok then return false, "The name could not be checked. Try again." end
	if clean ~= words then return false, "That name can't be used." end
	if piece(player, a) ~= s or s.mk.name then return false, "The piece is not there any more." end
	s.mk.name = words
	return true, ("It is called %s from now on."):format(words)
end
function OPS.fit(player, a)
	local s, def = piece(player, a)
	local to = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	if not (s and to) then return false, nil end
	if not (s.mk and s.mk.by == keyOf(player) and s.mk.job == "Crafting" and def.kind == "armor") then return false, "Only clothes you made yourself." end
	if s.mk.to then return false, "It was made for somebody already." end
	if not PROG.jobPerk(player, "Made to Measure") then return false, "You need the job perk Made to Measure." end
	local key = keyOf(to)
	if not key or to ~= player and not near(player, to, G.Mend.Near) then return false, "They have to stand beside you." end
	s.mk.to = { key = key, who = nameOf(to) }
	return true, ("It fits %s now, and weighs 10%% less on them."):format(s.mk.to.who)
end
function OPS.pocket(player, a)
	local s, def, _, c = piece(player, a)
	if not s or a.where == "worn" then return false, nil end
	if not PROG.awake(player, "HiddenPocket") then return false, "You need the card Hidden Pocket." end
	if M.pocketed(player, c, s) then
		c.craft.book.pocket = nil
		return true, "Out of the pocket again."
	end
	if not pocketable(s, def) then return false, "That is too heavy for a pocket." end
	c.craft.book.pocket = s.id
	return true, "It stays with you when you die."
end
function OPS.melt(player, a)
	local s, def, list, c = piece(player, a)
	if not s or a.where == "worn" then return false, nil end
	if not station(player, a.part, "smelt") then return false, "Stand at a furnace." end
	local bar, n = melts(player, s)
	if not bar or n < 1 then return false, "You can't melt this down." end
	if list == c.inv.bar and a.i == c.inv.active then return false, "Put it out of your hand first." end
	-- the piece goes first: the place it leaves is room for the bars
	list[a.i] = false
	local left = craft().add(player, bar, n)
	if left > 0 then
		if left < n then craft().remove(player, bar, n - left, true) end
		list[a.i] = s
		return false, "Your pack is full."
	end
	return true, ("%d x %s out of the fire."):format(n, DEF[bar] and DEF[bar].name or bar)
end
function OPS.sharpen(player, a)
	local s, def = piece(player, a)
	if not s then return false, nil end
	if not (def.kind == "weapon" and s.mk and s.mk.by == keyOf(player) and PROG.awake(player, "FreshFromTheFire")) then return false, "Only a weapon you forged yourself." end
	if not station(player, a.part, "forge") then return false, "Stand at an anvil." end
	s.mk.sharp = os.time() + G.Cards.Sharp.time
	return true, "Sharp for an hour: 5% more damage to monsters."
end
-- by your own hand at an anvil or a workbench
local function bench(player: Player, part: any, job: string): boolean
	if job == "Smithing" then return station(player, part, "forge") end
	return mod("SmithingService").atStation(player, part) == "Workbench" or station(player, part, "forge")
end
function OPS.mend(player, a)
	local s, def = piece(player, a)
	if not s or not G.wears(def) or (s.wear or 0) < 1 then return false, "It needs no mending." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(player, job) < level then return false, ("You need %s %d."):format(job, level) end
	if not bench(player, a.part, job) then return false, job == "Smithing" and "Stand at an anvil." or "Stand at a workbench or an anvil." end
	if not craft().remove(player, bar, n, true) then return false, ("You need %d %s."):format(n, DEF[bar] and DEF[bar].name or bar) end
	local worn = s.wear
	s.wear = nil
	practice(player, s, job, worn)
	return true, ("%s is whole again."):format(G.title(def, s))
end
function OPS.askMend(player, a)
	local s, def, _, c = piece(player, a)
	local smith = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	if not (s and smith) or smith == player then return false, nil end
	if not G.wears(def) or (s.wear or 0) < 1 then return false, "It needs no mending." end
	if busy(player) or busy(smith) then return false, "Not during a fight." end
	if not near(player, smith, G.Mend.Near) then return false, "They have to stand beside you." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(smith, job) < level then return false, "They can't mend this." end
	local mine = asks[smith] or {}
	asks[smith] = mine
	if mine[player] and mine[player].till > os.clock() then return false, "They are still thinking about it." end
	local pay = math.max(1, math.floor(cost(s, def) * G.Mend.Smith + 0.5))
	if craft().gold(player) < pay then return false, ("You need %d gold."):format(pay) end
	mine[player] = { from = player, s = s, c = c, pay = pay, till = os.clock() + G.Mend.Asked }
	mod("CardEffects").send(smith, "GearAsk", { id = player.UserId, name = nameOf(player), item = G.title(def, s), pay = pay, bar = DEF[bar] and DEF[bar].name or bar, n = n, time = G.Mend.Asked, job = job })
	return true, ("You asked %s. It costs %d gold."):format(nameOf(smith), pay)
end
-- does this character still have that very piece?
local function has(c: Dict, s: any): boolean
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do if table.find(list, s) then return true end end
	for _, e in pairs(c.equipment or {}) do if e == s then return true end end
	return false
end
function OPS.mendNo(player, a)
	local from = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	local mine = asks[player]
	if from and mine and mine[from] then
		mine[from] = nil
		api.notify(from, nameOf(player) .. " would rather not.")
	end
	return true, nil
end
function OPS.mendYes(player, a)
	local from = Players:GetPlayerByUserId(tonumber(a.id) or 0)
	local mine = asks[player]
	local ask = from and mine and mine[from]
	if not (from and ask) or ask.till + 2 < os.clock() then return false, "They are not asking any more." end
	local s, def = ask.s, DEF[ask.s.id]
	if api.current(from) ~= ask.c or not has(ask.c, s) or (s.wear or 0) < 1 then
		mine[from] = nil
		return false, "The piece is not there any more."
	end
	if not near(player, from, G.Mend.Near) then return false, "They are too far away." end
	local job, level, bar, n = handwork(s, def)
	if craft().level(player, job) < level then return false, "You can't mend this." end
	if not bench(player, a.part, job) then return false, job == "Smithing" and "Stand at an anvil, then say yes." or "Stand at a workbench, then say yes." end
	if craft().count(player, bar) < n then return false, ("You need %d %s."):format(n, DEF[bar] and DEF[bar].name or bar) end
	if craft().gold(from) < ask.pay then return false, "They don't have the gold any more." end
	-- nothing below waits for anything: all of it happens, or none
	mine[from] = nil
	if not craft().spendGold(from, ask.pay) then return false, "They don't have the gold any more." end
	craft().remove(player, bar, n, true)
	craft().addGold(player, ask.pay)
	local worn = s.wear
	s.wear = nil
	practice(player, s, job, worn)
	api.refresh(from)
	api.notify(from, ("%s mended %s for %d gold."):format(nameOf(player), G.title(def, s), ask.pay))
	return true, ("%d gold for mending %s."):format(ask.pay, G.title(def, s))
end

local FREE = { look = true, mendNo = true }
function M.request(player: Player, a: any): (boolean, string?, Dict?)
	a = type(a) == "table" and a or {}
	local op = type(a.op) == "string" and OPS[a.op]
	if not op or not (api.current and api.current(player)) then return false, nil, nil end
	local t = os.clock()
	if t - (last[player] or 0) < 0.1 then return false, nil, nil end
	last[player] = t
	if not FREE[a.op] and busy(player) then return false, "Not during a fight.", look(player, a) end
	local ok, words = op(player, a)
	if ok and not FREE[a.op] and a.op ~= "askMend" then api.refresh(player) end
	return ok, words, look(player, a)
end

-- Patchwork: cloth and leather, anywhere
function M.patch(player: Player): boolean
	local c = api.current and api.current(player)
	if not c or busy(player) then return false end
	local n = 0
	local P = G.Cards.Patch
	local function one(s: any)
		local def = type(s) == "table" and DEF[s.id]
		if not def then return end
		if def.slot == "Underarmor" then
			if s.dur and s.dur < P.dur then
				s.dur = P.dur
				n += 1
			end
		elseif def.kind == "armor" and def.look and (def.look.style == "cloth" or def.look.style == "leather") and (s.wear or 0) > P.to then
			s.wear = P.to
			n += 1
		end
	end
	for _, s in pairs(c.equipment or {}) do one(s) end
	for _, list in ipairs({ c.inv.bar, c.inv.bag }) do for _, s in ipairs(list) do one(s) end end
	if n == 0 then return false end
	api.refresh(player)
	api.notify(player, n == 1 and "One piece patched up." or ("%d pieces patched up."):format(n))
	return true
end

-- F2: try it without an hour at the anvil
function M.admin(player: Player, how: any): (boolean, string)
	local c = api.current and api.current(player)
	if not c then return false, "Play a character first." end
	if how == "mark" then
		local s, def = M.held(player)
		if not s then return false, "Hold a weapon first." end
		s.mk = { by = keyOf(player), who = nameOf(player), job = "Smithing" }
		api.refresh(player)
		return true, ("%s now bears your mark."):format(def.name)
	elseif how == "wear" or how == "mend" then
		for _, list in ipairs({ c.inv.bar, c.inv.bag, c.equipment or {} }) do
			for _, s in pairs(list) do if type(s) == "table" and G.wears(DEF[s.id]) then s.wear = how == "wear" and 80 or nil end end
		end
		api.refresh(player)
		return true, how == "wear" and "All your gear is 80% worn." or "All your gear is whole."
	end
	return false, "Nothing of that name."
end

return M
]=] })
table.insert(NEW, { path = 'ServerScriptService.GearCards', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: what gear does in a fight: the edge of a good blade, armour and ward, wear from blows, and the cards about them.
-- Dependencies: GearConfig, GearService (the pieces), AbilityService and CardDeeds (handed in), CardEffects (who has which card).
-- Public API: require(GearCards)(AbilityService, CardDeeds) -> { over(hooks) -> hooks }. CombatServer already calls every hook used here.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local G = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("GearConfig")) :: any
local GEAR = require(ServerScriptService:WaitForChild("GearService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any

type Fighter = any

return function(A: any, CDEEDS: any): any
	local M = {}
	local has, N = CARDS.has, G.Cards
	local open: { [Fighter]: number } = setmetatable({}, { __mode = "k" }) :: any -- until when somebody's armour counts for less (Hammer and Anvil)
	local function num(f: Fighter, name: string): number return tonumber(f.char:GetAttribute(name)) or 0 end
	local function forged(f: Fighter): any -- the weapon in the hand, if its holder made it
		if not f.player then return nil end
		local s = GEAR.held(f.player)
		return s and s.mk and s.mk.by == GEAR.key(f.player) and s or nil
	end

	CDEEDS.Keyed.Patchwork = function(f: Fighter): boolean
		if f.player and GEAR.patch(f.player) then return true end
		A.FX.say(f, "Nothing to patch up now.")
		return false
	end

	function M.over(hooks: any): any
		local out = setmetatable({}, { __index = hooks })
		-- a: the swing of a weapon; a spell has its own kind
		function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
			amount = hooks.damage(f, amount, by, atk, a, blocking)
			if not by or by == f or amount <= 0 then return amount end
			local spell = a ~= nil and a.magic or atk ~= nil and (atk.Spell ~= nil or atk.Tag ~= nil and (atk.Tag.MAG or 0) > 0)
			if a and not a.ability then
				local edge = num(by, "GearEdge")
				if edge > 0 then amount *= edge end
				if f.creature and has(by, "FreshFromTheFire") then
					local s = forged(by)
					if s and (s.mk.sharp or 0) > os.time() then amount *= 1 + N.Sharp.more end
				end
			end
			local stops = spell and G.ward(num(f, "GearWard")) or G.guard(num(f, "GearArmor"))
			if (open[f] or 0) > A.now() then stops *= 1 - N.Hammer.less end
			return amount * (1 - stops)
		end
		function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
			hooks.hit(f, by, a, broke)
			if by.player and not a.ability then GEAR.wearHeld(by.player, G.Wear.Blow) end
		end
		function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
			hooks.damaged(f, by, before, after)
			if f.player and by and by ~= f and after < before then GEAR.wearWorn(f.player, before - math.max(0, after), has(by, "LooseRivet") and N.LooseRivet or 1) end
		end
		function out.parried(f: Fighter, by: Fighter, a: any)
			hooks.parried(f, by, a)
			if by.player and not a.ability and has(f, "RingingSteel") and forged(f) then GEAR.wearHeld(by.player, N.Ringing) end
		end
		function out.guardBroken(f: Fighter, by: Fighter)
			hooks.guardBroken(f, by)
			if has(by, "HammerAndAnvil") then
				open[f] = A.now() + N.Hammer.time
				A.show(f.root.Position, "Spark", { target = f.char, id = "HammerAndAnvil" })
			end
		end
		return out
	end
	return M
end
]=] })
table.insert(NEW, { path = 'StarterPlayer.StarterPlayerScripts.GearClient', class = 'LocalScript', source = [=[
--!strict
-- Purpose: one piece of gear seen closer: who made it, its name, how worn it is, and what can be done with it here; the question of somebody who wants a piece mended; Smith's Eye.
-- Dependencies: GearService (SkillRemote "gear"; CardRemote "GearAsk"), GearConfig, ElysiumUI; InventoryClient opens the window through _G.GearUI.
-- Public API: _G.GearUI.open(where, i).

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer :: Player
local G = require(ReplicatedStorage:WaitForChild("Progression"):WaitForChild("GearConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local skills = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local remote = ReplicatedStorage:WaitForChild("CardRemote") :: RemoteEvent
local Col = UI.Color
local U, off, V2 = UDim2.new, UDim2.fromOffset, Vector2.new
local CUT, RIGHT, CENTRE = Enum.TextTruncate.AtEnd, Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local CFG = { Window = { 460, 780 }, Order = 30, CardOrder = 8, Line = 56, EyeHigh = 5 }

type Dict = { [string]: any }

-- the station you stand at: its prompt is on the screen (the server looks at the distance itself)
local part: Instance? = nil
ProximityPromptService.PromptShown:Connect(function(p) if p:GetAttribute("Station") then part = p.Parent end end)
ProximityPromptService.PromptHidden:Connect(function(p) if p.Parent == part then part = nil end end)

-- on a phone the 1080p design is drawn at half size: what a finger has to hit gets its size back
local function finger(screen: any): number
	local scale = screen:FindFirstChildOfClass("UIScale")
	return UI.isTouch() and math.clamp(1 / (scale and scale.Scale or 1), 1, 2) or 1
end

---------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumGear", CFG.Order)
gui.Enabled = false
local window = UI.panel({ Name = "Gear", Size = off(CFG.Window[1], CFG.Window[2]), Visible = false, Parent = root })
local dock = UI.dock(window, "right", CFG.Window[1], CFG.Window[2])
UI.padding(window, 18, 22)
local title = UI.text("WindowTitle", "", { Size = U(1, -100, 0, 28), TextTruncate = CUT, Parent = window })
local notice = UI.text("Small", "", { Name = "Notice", Position = off(0, 32), Size = U(1, -100, 0, 18), TextTruncate = CUT, Parent = window })
local windowScale = UI.new("UIScale", { Parent = window })
local open, where, index = false, "bag", 1 :: any
local state: Dict? = nil
local asking, sure = false, false -- sure: melting was pressed once
local setOpen: (boolean) -> ()
local render: () -> ()
local close = UI.button("Close", function() setOpen(false) end, { AnchorPoint = V2(1, 0), Position = U(1, 0, 0, -6), Size = off(88, 44), Parent = window })
local page = UI.new("ScrollingFrame", {
	Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0, Position = off(0, 54), Size = U(1, 0, 1, -54), CanvasSize = U(0, 0, 0, 0),
	AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Rule, Parent = window,
})
UI.list(page, 6)
UI.new("UIPadding", { PaddingLeft = UDim.new(0, 2), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2), Parent = page }) -- room for the edges

local function fit()
	local s = finger(root)
	local cam = workspace.CurrentCamera
	local own = root:FindFirstChildOfClass("UIScale")
	local high = (cam and cam.ViewportSize.Y or 1080) / (own and own.Scale or 1) / s
	windowScale.Scale = s
	window.Size = off(CFG.Window[1], math.min(CFG.Window[2], high - 2 * UI.Size.HudMargin / s))
end
local said = 0
local function say(words: string, bad: boolean?)
	if not open then return UI.toast("Gear", words, nil, bad and "warn" or nil, 4) end
	said += 1
	local this = said
	notice.Text, notice.TextColor3 = words, bad and Col.Alarm or Col.Ink
	task.delay(6, function() if said == this then notice.Text = "" end end)
end
local function ask(op: string, more: Dict?)
	if asking then return end
	asking, sure = true, false
	local a: Dict = { op = op, where = where, i = index, part = part }
	for k, v in pairs(more or {}) do a[k] = v end
	task.spawn(function()
		local sent, ok, words, now = pcall(function(): (any, any, any) return skills:InvokeServer("gear", a) end)
		asking = false
		if not sent then return end
		if words then say(words, not ok) end
		if now and open then
			state = now
			render()
		end
	end)
end

local order = 0
local function nextO(): number order += 1 return order end
local function prose(kind: string, words: string) UI.text(kind, words, { Size = U(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextWrapped = true, LayoutOrder = nextO(), Parent = page }) end
local function heading(words: string) UI.text("Eyebrow", words, { Size = U(1, -8, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = nextO(), Parent = page }) end
local function fact(label: string, words: string)
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, -8, 0, 22), LayoutOrder = nextO(), Parent = page })
	UI.text("Body", label, { Size = UDim2.fromScale(0.32, 1), TextColor3 = Col.InkSoft, Parent = f })
	UI.text("Body", words, { Position = UDim2.fromScale(0.32, 0), Size = UDim2.fromScale(0.68, 1), TextXAlignment = RIGHT, TextColor3 = Col.Ink, TextTruncate = CUT, Parent = f })
end
-- one line: what, a word under it, and the button that does it
local function line(name: string, note: string?, button: string, act: () -> (), primary: boolean?)
	local f = UI.panel({ Size = U(1, -8, 0, CFG.Line), LayoutOrder = nextO(), Parent = page }, { raised = true })
	UI.text("CardTitle", name, { Position = off(12, note and 8 or 18), Size = U(1, -140, 0, 20), TextTruncate = CUT, Parent = f })
	if note then UI.text("Small", note, { Position = off(12, 30), Size = U(1, -140, 0, 16), TextTruncate = CUT, Parent = f }) end
	UI.button(button, act, { AnchorPoint = V2(1, 0.5), Position = U(1, -4, 0.5, 0), Size = off(116, 44), Parent = f }, primary and "primary" or nil)
end
local function naming()
	heading("Give it a name")
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, -8, 0, 46), LayoutOrder = nextO(), Parent = page })
	local box = UI.new("TextBox", {
		Name = "NameBox", Position = off(1, 1), Size = U(1, -130, 0, 44), BackgroundColor3 = Col.Bg, BorderSizePixel = 0, ClearTextOnFocus = false, FontFace = UI.Font.Display, TextSize = 18,
		TextColor3 = Col.Ink, PlaceholderText = "Its name, once and for all", PlaceholderColor3 = Col.InkFaint, Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = f,
	})
	UI.new("UIPadding", { PaddingLeft = UDim.new(0, 12), Parent = box })
	UI.corner(box, UI.Radius)
	UI.stroke(box, Col.Rule)
	UI.button("Name it", function() ask("sign", { text = box.Text }) end, { AnchorPoint = V2(1, 0), Position = U(1, -4, 0, 1), Size = off(116, 44), Parent = f }, "primary")
	prose("Small", ("%d to %d letters. It can't be changed later, and a piece with a name can't go to the market."):format(G.Name.Least, G.Name.Most))
end

function render()
	if not open then return end
	for _, x in ipairs(page:GetChildren()) do if x:IsA("GuiObject") then x:Destroy() end end
	order = 0
	local p: Dict? = state and state.piece
	title.Text = p and p.title or "Gear"
	if p then
		for _, r in ipairs(p.rows) do fact(r[1], r[2]) end
		if #p.rows == 0 then prose("Body", "Nothing is known about who made it.") end
		if p.price then
			heading("Mend it")
			local need = ("%d x %s, at %s"):format(p.bars, p.bar, p.job == "Smithing" and "an anvil" or "a workbench")
			line("With your own hands", p.able and need or ("Needs %s %d"):format(p.job, p.level), "Mend", function() ask("mend") end, p.able)
			for _, o in ipairs(p.smiths) do line(o.name, ("For %d gold"):format(p.pay), "Ask", function() ask("askMend", { id = o.id }) end) end
			prose("Small", ("Any anvil mends everything you have for gold, this piece for %d. Another player's hand costs %d."):format(p.price, p.pay))
		end
		if p.sign then naming() end
		if p.fit then
			heading("Made to measure")
			for _, o in ipairs(p.fit) do line(o.id == player.UserId and o.name .. " (you)" or o.name, "Weighs 10% less on them, for good", "Fit", function() ask("fit", { id = o.id }) end) end
		end
		if p.sharpen or p.pocket or p.melt then heading("What else you can do") end
		if p.sharpen then line("Sharpen it", "At an anvil: +5% to monsters for an hour", "Sharpen", function() ask("sharpen") end) end
		if p.pocket then line("Hidden pocket", p.pocket == "in" and "It stays with you when you die" or "One small thing that death leaves you", p.pocket == "in" and "Take out" or "Hide", function() ask("pocket") end) end
		if p.melt then line("Melt it down", ("At a furnace: it turns into %d x %s"):format(p.melt.n, p.melt.name), sure and "Yes, melt" or "Melt", function()
			if sure then return ask("melt") end
			sure = true -- it can't be undone: asked twice
			render()
		end, sure) end
	end
	local worn = state and state.worn or {}
	if #worn > 0 then
		heading("What you wear")
		for _, w in ipairs(worn) do
			if not (where == "worn" and index == w.i) then
				line(w.name, G.state(w.wear), "Look", function()
					where, index = "worn", w.i
					ask("look")
				end)
			end
		end
	end
	if UI.isGamepad() then UI.select(close) end
end
function setOpen(on: boolean)
	if on == open or on and (player:GetAttribute("CharacterName") == nil or UI.anyOverlay("Gear")) then return end
	open = on
	notice.Text = ""
	UI.setOverlay("Gear", on)
	if on then
		gui.Enabled = true
		fit()
		state = nil
		render()
		dock.show()
		ask("look")
	else
		dock.hide()
		if UI.isGamepad() then UI.clearSelection() end
		task.delay(UI.dur(UI.Motion.Panel) + 0.05, function() if not open then gui.Enabled = false end end)
	end
end
_G.GearUI = { open = function(at: any, i: any)
	where, index = at, i
	setOpen(true)
end }
game:GetService("UserInputService").InputBegan:Connect(function(input)
	if open and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then setOpen(false) end
end)
player:GetAttributeChangedSignal("CharacterName"):Connect(function() if player:GetAttribute("CharacterName") == nil then setOpen(false) end end)

---------------------------------------------------------------------------
-- Somebody asks you to mend a piece
---------------------------------------------------------------------------
local hud = UI.screen("GearHUD", CFG.CardOrder)
local KEYS = "GearAnswer"
local queue: { Dict } = {}
local card = UI.panel({ Name = "Mending", AnchorPoint = V2(1, 0.5), Position = U(1, -UI.Size.HudMargin, 0.5, 0), Size = off(340, 146), Visible = false, Parent = hud }, { plate = true })
UI.padding(card, 14, 16)
local cardScale = UI.new("UIScale", { Parent = card })
local cardTitle = UI.text("CardTitle", "", { Size = U(1, 0, 0, 22), TextTruncate = CUT, Parent = card })
local cardNote = UI.text("Small", "", { Position = off(0, 23), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local cardHow = UI.text("Small", "", { Position = off(0, 42), Size = U(1, 0, 0, 18), TextTruncate = CUT, Parent = card })
local keys = {}
local showCard: () -> ()
local function drop(d: Dict)
	local at = table.find(queue, d)
	if at then table.remove(queue, at) end
	showCard()
end
local busy = false
local function answer(yes: boolean)
	local d = queue[1]
	if not d or busy then return end
	busy = true
	task.spawn(function()
		local sent, ok, words = pcall(function(): (any, any) return skills:InvokeServer("gear", { op = yes and "mendYes" or "mendNo", id = d.id, part = part }) end)
		busy = false
		if sent and words then UI.toast("Gear", words, nil, not ok and "warn" or nil, 4) end
		if ok or not yes then drop(d) end -- not at the anvil yet: the question stands
	end)
end
UI.button("Mend it", function() answer(true) end, { Position = off(0, 74), Size = off(148, 44), Parent = card }, "primary")
UI.button("Not now", function() answer(false) end, { Position = off(160, 74), Size = off(148, 44), Parent = card })
for i, letter in ipairs({ "Y", "N" }) do keys[i] = UI.keycap(letter, { AnchorPoint = V2(1, 0), Position = off(i == 1 and 148 or 308, 66), ZIndex = 3, Parent = card }) end
local bound = false
function showCard()
	local d = queue[1]
	card.Visible = d ~= nil
	if d then
		cardScale.Scale = finger(hud)
		cardTitle.Text = ("%s asks: mend %s"):format(d.name, d.item)
		cardNote.Text = ("You get %d gold and use %d x %s."):format(d.pay, d.n, d.bar)
		cardHow.Text = UI.isGamepad() and "At your station: D-pad up is yes, down is no." or d.job == "Smithing" and "Stand at an anvil to say yes." or "Stand at a workbench to say yes."
		for _, k in ipairs(keys) do k.Visible = not (UI.isTouch() or UI.isGamepad()) end
	end
	-- the keys belong to the card while it stands
	if d and not bound then
		bound = true
		ContextActionService:BindActionAtPriority(KEYS, function(_, press: Enum.UserInputState, input: InputObject)
			if UI.anyOverlay("GearHUD") then return Enum.ContextActionResult.Pass end
			if press == Enum.UserInputState.Begin then answer(input.KeyCode == Enum.KeyCode.Y or input.KeyCode == Enum.KeyCode.DPadUp) end
			return Enum.ContextActionResult.Sink
		end, false, Enum.ContextActionPriority.High.Value, Enum.KeyCode.Y, Enum.KeyCode.N, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadDown)
	elseif not d and bound then
		bound = false
		ContextActionService:UnbindAction(KEYS)
	end
end
remote.OnClientEvent:Connect(function(kind: string, d: any)
	if kind ~= "GearAsk" or type(d) ~= "table" then return end
	for _, q in ipairs(table.clone(queue)) do if q.id == d.id then drop(q) end end
	table.insert(queue, d)
	showCard()
	task.delay(d.time or G.Mend.Asked, function() drop(d) end)
end)
UI.InputModeChanged:Connect(showCard)

---------------------------------------------------------------------------
-- Smith's Eye: how worn the gear of the one nearest to you is
---------------------------------------------------------------------------
local eye, eyeText: any = nil, nil
local looking = 0
local function nearest(): Model?
	local here = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, far = nil :: Model?, G.Cards.Eye.studs
	if not here then return nil end
	for _, p in ipairs(Players:GetPlayers()) do
		local r = p ~= player and p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local d = r and (r.Position - here.Position).Magnitude or math.huge
		if d < far then best, far = p.Character, d end
	end
	return best
end
local function look()
	local char = nearest()
	if not char then
		if eye then eye.Enabled = false end
		return
	end
	if not eye then
		eye = UI.new("BillboardGui", { Name = "SmithsEye", Size = off(260, 20), StudsOffsetWorldSpace = Vector3.new(0, CFG.EyeHigh, 0), AlwaysOnTop = true, LightInfluence = 0, Parent = player:WaitForChild("PlayerGui") })
		eyeText = UI.text("Small", "", { Size = UDim2.fromScale(1, 1), TextXAlignment = CENTRE, TextColor3 = Col.Ink, Parent = eye })
		UI.halo(eyeText)
	end
	local weapon, armour = char:GetAttribute("WeaponWear"), char:GetAttribute("ArmourWear")
	eye.Adornee, eye.Enabled = char:FindFirstChild("HumanoidRootPart"), true
	eyeText.Text = (weapon and ("Weapon %d%% worn, "):format(weapon) or "") .. (weapon and "armour" or "Armour") .. (" %d%% worn"):format(armour or 0)
end
local function watch()
	looking += 1
	local this = looking
	if not player:GetAttribute("CardSmithsEye") then
		if eye then eye.Enabled = false end
		return
	end
	task.spawn(function() -- only while the card is in your deck
		while looking == this do
			look()
			task.wait(G.Cards.Eye.every)
		end
	end)
end
player:GetAttributeChangedSignal("CardSmithsEye"):Connect(watch)
watch()
]=] })
table.insert(NEW, { path = 'ServerScriptService.AbilityService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: using abilities in a fight: charge, sign, hit, answer. The server decides everything; AbilityClient sends keys and draws. What each ability does: AbilityDeeds.
-- Dependencies: ProgressionService (what a player has equipped), SkillService (XP, heals, shields), SpellService (mana), AbilityDeck, ProgressionConfig, CardEffects, AbilityDeeds, CardDeeds; CombatServer lends its hands through bind.
-- Public API: bind(fx), over(cards) -> the hooks CombatServer calls, start(), hold(f, slot, aim), release(f, aim), drop(f, why), setBack(f), casting(f), step(), use(f, id, aim, full); helpers for AbilityDeeds: see "What a deed may do".

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local C = require(Progression:WaitForChild("ProgressionConfig")) :: any
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local Deck = require(Progression:WaitForChild("AbilityDeck")) :: any
local PROG = require(ServerScriptService:WaitForChild("ProgressionService")) :: any
local S = require(ServerScriptService:WaitForChild("SkillService")) :: any
local SPELL = require(ServerScriptService:WaitForChild("SpellService")) :: any
local LIMBS = require(ServerScriptService:WaitForChild("LimbService")) :: any
local CARDS = require(ServerScriptService:WaitForChild("CardEffects")) :: any
local K = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillConfig")) :: any

type Fighter = any -- CombatServer's own state table of a fighter
type Cast = any
type Dict = { [any]: any }

local N = C.Abilities.Cast -- every number of casting lies in ProgressionConfig

local A = {}
local FX: any = nil
local DEEDS: any = nil
local CDEEDS: any = nil -- the cards you use yourself (CardDeeds)
local remote: RemoteEvent? = nil

local casts: { [Fighter]: Cast } = {}
local mods: { [Fighter]: { [string]: Dict } } = {} -- what lies on a fighter for a while
local fought: { [Fighter]: { [Fighter]: number } } = setmetatable({}, { __mode = "k" }) :: any
local ready: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any -- per player (or fighter): ability -> when it is ready
local soon: { Dict } = {} -- things to do later: { at, fn }
local zones: { Dict } = {}
local arts: { [Fighter]: Dict } = setmetatable({}, { __mode = "k" }) :: any -- what the cards of magic count: signs, the last spells
local taken: { [Fighter]: { Dict } } = setmetatable({}, { __mode = "k" }) :: any -- damage of the last seconds, for abilities that count it

local function flat(v: Vector3): Vector3 return Vector3.new(v.X, 0, v.Z) end
local function alive(f: Fighter?): boolean return f ~= nil and f.char.Parent ~= nil and f.state ~= "dead" and f.state ~= "downed" end
local function key(f: Fighter): any return f.player or f end
A.flat, A.alive = flat, alive
local P = N.Cards
local function art(f: Fighter): Dict
	local s = arts[f]
	if not s then
		s = { signs = 0, row = {}, full = 0 }
		arts[f] = s
	end
	return s
end
function A.card(f: Fighter, id: string): boolean return CARDS.has(f, id) end
local card = A.card
local function setSigns(f: Fighter, n: number)
	art(f).signs = n
	f.char:SetAttribute("Signs", n > 0 and n or nil)
end
local function raining(): boolean
	local now = ReplicatedStorage:GetAttribute("W_To")
	return now == "Rain" or now == "Storm"
end

---------------------------------------------------------------------------
-- Telling the clients
---------------------------------------------------------------------------
local function show(at: Vector3, kind: string, data: Dict)
	if not remote then return end
	for _, p in ipairs(Players:GetPlayers()) do
		local root = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if root and (root.Position - at).Magnitude <= N.ShowRange then remote:FireClient(p, kind, data) end
	end
end
local function tell(f: Fighter, kind: string, data: Dict?)
	if remote and f.player then remote:FireClient(f.player, kind, data) end
end
A.show, A.tell = show, tell

---------------------------------------------------------------------------
-- What lies on a fighter for a while (mods). Fields: see `over`
---------------------------------------------------------------------------
function A.gentle(_f: Fighter, _g: Fighter): boolean return false end -- friends of one group, whose blows count for less (GroupCards puts the real ones here)
function A.mates(_f: Fighter, _g: Fighter): boolean return false end
function A.mod(f: Fighter, name: string, seconds: number, fields: Dict?): Dict
	local list = mods[f]
	if not list then
		list = {}
		mods[f] = list
	end
	local m: Dict = fields or {}
	m.name, m.till = name, FX.now() + seconds
	if m.bad and (m.by and A.gentle(m.by, f) or A.spared(f)) then -- between friends nothing bad stays
		m.till = 0
		return m
	end
	if m.bad and m.speed and m.by and CARDS.stateOf(f).calm == m.by then m.speed = nil end -- Say It Aloud: the one you named can't slow you
	if m.bad and m.speed and CARDS.has(f, "HoldFast") then m.speed = 1 - (1 - m.speed) * 0.75 end
	list[name] = m
	if m.attr then f.char:SetAttribute(m.attr, m.value == nil and true or m.value) end
	if m.speed then FX.speed(f) end
	return m
end
function A.has(f: Fighter, name: string): Dict?
	local m = mods[f] and mods[f][name]
	return m and m.till > FX.now() and m or nil
end
function A.unmod(f: Fighter, name: string, early: boolean?)
	local m = mods[f] and mods[f][name]
	if not m then return end
	mods[f][name] = nil
	if m.attr then
		-- another one may still ask for the same thing
		local still = nil
		for _, o in pairs(mods[f]) do if o.attr == m.attr and o.till > FX.now() then still = o end end
		f.char:SetAttribute(m.attr, still and (still.value == nil and true or still.value) or nil)
	end
	if m.speed then FX.speed(f) end
	if m.ends then m.ends(early == true) end
end
function A.modsOf(f: Fighter): { [string]: Dict } return mods[f] or {} end
-- the product of one field over everything that lies on f
local function product(f: Fighter, field: string): number
	local v, t = 1, FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then v *= m[field] end
	end
	return v
end
local function any(f: Fighter, field: string): Dict?
	local t = FX.now()
	for _, m in pairs(mods[f] or {}) do
		if m[field] and m.till > t then return m end
	end
	return nil
end
A.any = any

---------------------------------------------------------------------------
-- What a deed may do
---------------------------------------------------------------------------
function A.now(): number return FX.now() end
-- who acts right now: what they do to a friend of their group holds nobody, pushes nobody and throws nobody, while blows between them count for less
local acting: Fighter? = nil
local function as(f: Fighter?, fn: (...any) -> (), ...: any)
	local was = acting
	acting = f
	fn(...)
	acting = was
end
local function spared(g: Fighter): boolean return acting ~= nil and A.gentle(acting, g) end
A.spared = spared
function A.later(seconds: number, fn: () -> ())
	local who = acting
	table.insert(soon, { at = FX.now() + seconds, fn = who and function() as(who, fn) end or fn })
end
function A.of(char: any): Fighter? return FX.of(char) end

local eyes = RaycastParams.new()
eyes.FilterType = Enum.RaycastFilterType.Exclude
eyes.RespectCanCollide = true
-- walls count, bodies do not
local function wall(from: Vector3, to: Vector3): RaycastResult?
	local skip = {}
	FX.each(function(g) table.insert(skip, g.char) end)
	eyes.FilterDescendantsInstances = skip
	return workspace:Raycast(from, to - from, eyes)
end
A.wall = wall
local function sees(f: Fighter, g: Fighter): boolean
	return wall(f.root.Position + Vector3.new(0, 1.5, 0), g.root.Position + Vector3.new(0, 1, 0)) == nil
end

-- friend: a player who has not traded blows with you lately
function A.friendly(f: Fighter, g: Fighter): boolean
	if f == g then return true end
	if A.mates(f, g) then return true end
	if not (g.player or g.friend) then return false end
	local t, a, b = FX.now(), fought[f], fought[g]
	return t - (a and a[g] or -math.huge) > N.FriendAfter and t - (b and b[f] or -math.huge) > N.FriendAfter
end
function A.gap(f: Fighter, g: Fighter): number return math.max(0, (g.root.Position - f.root.Position).Magnitude - (g.hitRadius or N.Body)) end

local function hiddenFrom(f: Fighter, g: Fighter): boolean
	local m = any(g, "veil")
	return m ~= nil and (g.root.Position - f.root.Position).Magnitude > m.veil
end

-- the one in front within range, nearest to where f looks
function A.aimed(f: Fighter, dir: Vector3, range: number, dot: number?, want: string?): Fighter?
	local best, score = nil, -math.huge
	FX.each(function(g: Fighter)
		if g == f then return end
		local friend = want == "friend" or want == "fallen"
		if want == "fallen" and not A.mates(f, g) or friend and not A.friendly(f, g) or not friend and (not FX.foe(f, g) or A.gentle(f, g)) then return end
		if (want == "fallen") ~= (g.state == "downed") or hiddenFrom(f, g) then return end
		local off = g.root.Position - f.root.Position
		local d = A.gap(f, g)
		if d > range then return end
		local face = flat(off).Magnitude < 0.5 and 1 or flat(off).Unit:Dot(dir)
		if face < (dot or N.Aim) then return end
		local s = face * 40 - d
		if s > score and sees(f, g) then best, score = g, s end
	end)
	return best
end
-- everyone f may harm around a point; reach counts from their skin
function A.near(f: Fighter, at: Vector3, radius: number, tall: number?): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if not (alive(g) and FX.foe(f, g)) then return end
		local off = g.root.Position - at
		if flat(off).Magnitude <= radius + (g.hitRadius or N.Body) and math.abs(off.Y) <= (tall or N.Tall) + (g.hitHalf or 0) then table.insert(out, g) end
	end)
	return out
end
function A.friends(f: Fighter, radius: number): { Fighter }
	local out = {}
	FX.each(function(g: Fighter)
		if alive(g) and A.friendly(f, g) and (g.root.Position - f.root.Position).Magnitude <= radius then table.insert(out, g) end
	end)
	return out
end
-- the ground where f aims, at most range away
function A.ground(f: Fighter, dir: Vector3, range: number): Vector3
	local from = f.root.Position
	local hit = wall(from, from + dir * range)
	local at = hit and hit.Position - dir * 2 or from + dir * range
	local floor = wall(at + Vector3.new(0, 4, 0), at - Vector3.new(0, 40, 0))
	return floor and floor.Position or Vector3.new(at.X, from.Y - 3, at.Z)
end

function A.heal(c: Cast?, g: Fighter, amount: number)
	if not alive(g) or amount <= 0 then return end
	local f = c and c.f or g
	S.heal(f.player, g.char, amount * (c and c.power or 1))
end
function A.gain(f: Fighter, what: string, amount: number): number
	if what == "mana" then
		local had = f.char:GetAttribute("Mana") or 0
		local new = math.clamp(had + amount, 0, f.char:GetAttribute("MaxMana") or had)
		f.char:SetAttribute("Mana", new)
		return new - had
	end
	local had = f.resolve
	f.resolve = math.clamp(had + amount, 0, f.char:GetAttribute("MaxResolve") or 100)
	return f.resolve - had
end
function A.burn(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Burning", damage, seconds) end
function A.bleed(c: Cast, g: Fighter, damage: number, seconds: number) CARDS.burn(g, c.f, "Bleeding", damage, seconds) end
function A.slow(c: Cast, g: Fighter, share: number, seconds: number)
	if any(g, "sturdy") or A.gentle(c.f, g) then return end
	A.mod(g, "Slow", seconds, { speed = 1 - share, bad = true, by = c.f })
end
local function held(g: Fighter): boolean return spared(g) or any(g, "sturdy") ~= nil or any(g, "anchor") ~= nil end
function A.push(g: Fighter, dir: Vector3, studs: number, frames: number?)
	if held(g) or flat(dir).Magnitude < 0.01 then return end
	FX.push(g, flat(dir).Unit, studs * CARDS.pushMul(g), frames or 14)
end
function A.pull(c: Cast, g: Fighter, studs: number)
	local off = flat(c.f.root.Position - g.root.Position)
	A.push(g, off, math.min(studs, math.max(0, off.Magnitude - 3)))
	if c.def.group == "Sea" and card(c.f, "OffYourFeet") then A.mod(g, "OffFeet", P.OffYourFeet, { bad = true, by = c.f, noDodge = true, attr = "NoJump" }) end
end
function A.stop(g: Fighter, seconds: number, dir: Vector3?)
	if alive(g) and not any(g, "sturdy") and not spared(g) then FX.stun(g, seconds, "stagger", dir or Vector3.zero) end
end
function A.knock(g: Fighter, dir: Vector3, studs: number?)
	if not alive(g) or any(g, "sturdy") or any(g, "steady") or spared(g) then return end
	if g.noKnockdown then return FX.stun(g, 0.55, "stagger", dir) end
	if CARDS.onlyPushed(g, dir) then return end
	FX.knockdown(g, dir, held(g) and 0 or studs or 3)
end
-- throws a fighter through the air: a player's own body moves on their machine, everyone else is slid
function A.toss(g: Fighter, dir: Vector3, studs: number, up: number?)
	if held(g) then return end
	if g.player then tell(g, "Move", { dir = dir, dist = studs, time = 0.45, up = up or 6, thrown = true }) else A.push(g, dir, studs, 26) end
end
-- moves the caster. opts: up, through (bodies), time, slip (seconds nothing can hit them)
function A.dash(f: Fighter, dir: Vector3, studs: number, opts: Dict?)
	local o = opts or {}
	local time = o.time or math.clamp(studs / 60, 0.15, 0.6)
	if o.slip then
		f.iStart, f.iEnd = FX.now(), FX.now() + o.slip
	end
	if f.player then
		tell(f, "Move", { dir = dir, dist = studs, time = time, up = o.up })
	else
		FX.push(f, flat(dir).Unit, studs, math.floor(time * 60))
	end
end
-- vanish here, stand there. Stops before a wall
function A.blink(f: Fighter, dir: Vector3, studs: number): (Vector3, Vector3)
	local from = f.root.Position
	local hit = wall(from, from + dir * (studs + 2))
	local go = hit and math.max(0, (hit.Position - from).Magnitude - 2) or studs
	local to = from + dir * go
	f.root.CFrame = f.root.CFrame.Rotation + to
	show(from, "Blink", { char = f.char, from = from, to = to })
	return from, to
end
-- a place that keeps doing something. z: at (or on = fighter), radius, till, every, each(g), friends(g), ends()
function A.zone(c: Cast, z: Dict): Dict
	z.c, z.born, z.next = c, FX.now(), FX.now() + (z.wait or 0)
	z.till = z.born + z.time
	if #zones >= N.MostZones then table.remove(zones, 1) end
	table.insert(zones, z)
	show(z.at or z.on.root.Position, "Zone", { id = c.id, at = z.at, on = z.on and z.on.char, radius = z.radius, time = z.time, width = z.width, dir = z.dir, answer = z.answer })
	return z
end
function A.shield(c: Cast, g: Fighter, points: number, seconds: number)
	if c.id == "Aegis" and card(c.f, "GlassShield") then art(g).glass = { by = c.f, till = FX.now() + seconds - 0.05 } end
	S.setShield(g.char, points * c.power, seconds, c.f.player)
end
function A.unshield(g: Fighter) if g.char:GetAttribute("Shield") then S.setShield(g.char, 0, 0, nil) g.char:SetAttribute("Shield", nil) end end
-- the caster's next blows with a weapon. o: count, damage, only ("heavy"), fn(by, g, swing)
function A.next(c: Cast, seconds: number, o: Dict) o.nextBlow = true o.good = true A.mod(c.f, c.id, seconds, o) end
function A.cleanse(g: Fighter): { Dict }
	local out = {}
	for name, m in pairs(mods[g] or {}) do
		if m.bad then
			table.insert(out, m)
			A.unmod(g, name, true)
		end
	end
	return out
end
function A.recent(f: Fighter, seconds: number, by: Fighter?): number
	local sum, t = 0, FX.now()
	for _, d in ipairs(taken[f] or {}) do
		if t - d.at <= seconds and (by == nil or d.by == by) then sum += d.amount end
	end
	return sum
end
function A.readyAt(f: Fighter): { [string]: number }
	local list = ready[key(f)]
	if not list then
		list = {}
		ready[key(f)] = list
	end
	return list
end
function A.setReady(f: Fighter, id: string, at: number)
	A.readyAt(f)[id] = at
	if f.player then f.player:SetAttribute("CD_" .. id, workspace:GetServerTimeNow() + math.max(0, at - FX.now())) end
end

function A.floor(at: Vector3): Vector3
	local hit = wall(at + Vector3.new(0, 1, 0), at - Vector3.new(0, 40, 0))
	return hit and hit.Position or at - Vector3.new(0, 3, 0)
end
-- puts the caster somewhere near, looking at a point; never through a wall
function A.place(f: Fighter, at: Vector3, look: Vector3)
	local from = f.root.Position
	local hit = wall(from, at)
	if hit then at = hit.Position - (at - from).Unit * 2 end
	local face = flat(look - at)
	f.root.CFrame = if face.Magnitude > 0.1 then CFrame.lookAt(at, at + face) else f.root.CFrame.Rotation + at
	show(from, "Blink", { char = f.char, from = from, to = at })
end
-- stands open for `seconds`: a melee blow that comes is slipped, and fn(by) answers it
function A.wait(c: Cast, seconds: number, fn: (Fighter) -> (), test: ((Fighter) -> boolean)?) A.mod(c.f, c.id, seconds, { good = true, catch = fn, test = test, cast = c }) end
function A.height(f: Fighter): number
	local at = f.root.Position
	local floor = wall(at, at - Vector3.new(0, 60, 0))
	return floor and (at - floor.Position).Magnitude - 3 or 60
end
-- lets someone go who is held
function A.free(g: Fighter) if g.state == "stunned" then FX.idle(g) end end
function A.douse(g: Fighter) CARDS.cure(g, "Burning") end
function A.stanch(g: Fighter) CARDS.cure(g, "Bleeding") end
function A.eatZones(at: Vector3, radius: number, group: string): number
	local n = 0
	for _, z in ipairs(zones) do
		if z.at and z.c.def.group == group and not z.gone and flat(z.at - at).Magnitude <= radius then
			z.gone = true
			n += 1
		end
	end
	return n
end
function A.wounded(g: Fighter): boolean return LIMBS.isHurt(g.char) end
function A.mendLimbs(f: Fighter, g: Fighter, amount: number) LIMBS.treat(g.char, amount) show(g.root.Position, "Mended", { char = f.char, target = g.char }) end
function A.classOf(f: Fighter): string? return K.Mastery.Class[f.weapon] end
function A.slotOf(f: Fighter, slot: number): string?
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	return if id ~= "" then id else nil -- an empty place is nothing, for every ability that looks at its neighbour
end
function A.isSpell(id: string): boolean return Deck.ById[id].magic end
function A.kindOf(id: string): string return Deck.ById[id].kind end
function A.costOf(id: string): number return Deck.ById[id].cost end
function A.answerOf(id: string): string return Deck.ById[id].answer end
function A.windupOf(id: string): number return Deck.ById[id].windup end

-- does the way from one to the other go through a standing wall of water?
local function crosses(from: Vector3, to: Vector3, z: Dict): boolean
	local at, side = z.at, Vector3.new(-z.dir.Z, 0, z.dir.X)
	local a, b = flat(from - at):Dot(z.dir), flat(to - at):Dot(z.dir)
	if a * b > 0 or a == b then return false end
	local p = from + (to - from) * (a / (a - b))
	return math.abs(flat(p - at):Dot(side)) <= z.width / 2
end

---------------------------------------------------------------------------
-- One hit of an ability, through CombatServer: dodge, parry and block count as they do for a weapon
---------------------------------------------------------------------------
-- o: damage, poise, answer, frames (parry window), react, push, hold, on(g), back (thrown back already)
function A.blow(c: Cast, g: Fighter, o: Dict)
	local f, def = o.from or c.f, c.def
	local answer = o.answer or def.answer
	if o.grab and A.has(g, "Thrown") then return end -- nobody is grabbed again so soon
	local thrown = answer == "R" or c.deed.thrown
	local other = casts[g]
	if thrown and def.magic and not o.back and other and other.stage == "sign" and other.def.magic and other.def.group == def.group and (card(f, "FireWithFire") or card(g, "FireWithFire")) then
		-- two spells of one school meet: both are gone
		show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
		if card(f, "FireWithFire") then A.gain(f, "mana", c.paid or 0) end
		if card(g, "FireWithFire") then A.gain(g, "mana", other.paid or 0) end
		c.parried = true
		A.drop(g, "hit")
		return
	end
	local body = thrown and any(g, "wall") -- Living Shield: what is thrown hits the one held in front
	if body and body.wall ~= f and alive(body.wall) and not o.back then return A.blow(c, body.wall, o) end
	if def.group == "Storm" then
		for _, z in ipairs(zones) do
			if z.pin and z.c.f ~= f and flat(z.at - g.root.Position).Magnitude <= z.radius then
				z.stored = true
				show(z.at, "Spark", { at = z.at, id = z.c.id })
				return
			end
		end
	end
	if thrown then
		for _, z in ipairs(zones) do
			if z.stops and crosses(f.root.Position, g.root.Position, z) then return show(z.at, "Spark", { at = z.at, id = z.c.id }) end
		end
		local mirror = any(g, "sender")
		if not mirror then FX.each(function(x) if not mirror and x ~= f and (x.root.Position - g.root.Position).Magnitude <= 8 then local m = any(x, "sender") mirror = m and m.breaks and m end end) end
		if mirror then
			show(g.root.Position, "Parried", { char = f.char, by = g.char, id = c.id })
			if not mirror.breaks and not o.back then A.blow(c, f, { from = g, damage = o.damage, poise = o.poise, answer = "R", back = true, on = o.on }) end
			return
		end
	end
	local a: Dict
	a = {
		kind = "spell", slot = "Ability", move = { id = "Ability" .. c.id }, charge = 0, dmgMul = 1, hits = {}, ability = c.id, magic = def.magic,
		atk = { Damage = o.damage * c.power, Poise = o.poise or 0, Tag = def.magic and { MAG = 100 } or nil, Fire = def.group == "Fire", Spell = def.magic and c.id or nil, Ability = c.id },
		frames = o.frames or N.ParryFrames,
		unblockable = answer == "G" or answer == "D" or c.deed.overGuard and N.Shields[g.weapon] or nil, dodgeOnly = answer == "D" or nil,
	}
	a.parried = function(target: Fighter): boolean
		c.parried = true
		show(target.root.Position, "Parried", { char = f.char, by = target.char, id = c.id })
		if o.parried then o.parried(target) end
		if c.deed.onParried then c.deed.onParried(c, target) end
		local far = (target.root.Position - f.root.Position).Magnitude
		if far <= N.Near then
			-- the caster is held for as long as the parrier needs to reach them
			a.longer = math.clamp((far - 4) / N.ReachSpeed, 0, N.LongerMost)
			return false
		end
		if thrown and not o.back and alive(f) then
			-- from afar a thrown one flies back at half its strength; parried once more it is gone
			show(target.root.Position, "Sign", { char = target.char, target = f.char, id = c.id, answer = "R", time = N.BackAfter, shape = "bolt", back = true })
			A.later(N.BackAfter, function()
				if alive(f) and alive(target) then A.blow(c, f, { from = target, damage = o.damage / 2, poise = (o.poise or 0) / 2, answer = "R", back = true, on = o.on and function(x) o.on(x) end }) end
			end)
		end
		return true
	end
	a.react = function(target: Fighter, dir: Vector3): string
		if o.grab then
			A.mod(target, "Thrown", N.GrabAgain)
			if CARDS.tearFree(target, f) then return "armor" end
		end
		local pull = def.group == "Sea" and def.magic and o.push and card(f, "Undertow")
		if o.react == "none" then return "armor" end
		if o.hold then
			A.stop(target, o.hold, dir)
			return "stagger"
		end
		if o.react == "down" then
			A.knock(target, pull and -dir or dir, pull and P.Undertow or o.push)
			return "knockdown"
		end
		local heavy = o.react == "stagger" or (o.poise or 0) >= N.StaggerPoise and o.react ~= "flinch"
		FX.stun(target, heavy and 0.55 or 0.3, heavy and "stagger" or "flinch", dir)
		if pull then A.pull(c, target, P.Undertow) elseif o.push then A.push(target, dir, o.push) end
		return heavy and "stagger" or "flinch"
	end
	a.done = function(target: Fighter, what: string)
		if what == "dodged" and def.magic then CDEEDS.slipped(target, c.id) end
		if def.magic then CARDS.answered(target, o.from or f, c.id, def.group, what) end
		if what == "hit" then
			c.landed = (c.landed or 0) + 1
			if c.landed == 1 and def.magic and not o.back then A.struck(c) end
		end
		if what == "hit" and o.on and target.state ~= "dead" then as(f, o.on, target) end
		if o.done then as(f, o.done, target, what) end
	end
	FX.hit(f, g, a)
	return a
end

---------------------------------------------------------------------------
-- Casting
---------------------------------------------------------------------------
function A.casting(f: Fighter): Cast? return casts[f] end

local function finish(c: Cast)
	if casts[c.f] ~= c then return end
	casts[c.f] = nil
	c.f.char:SetAttribute("CastMoveMul", nil)
	c.f.char:SetAttribute("Ability", nil)
	if c.f.state == "casting" then FX.idle(c.f) end
end
function A.drop(f: Fighter, why: string): boolean
	local c = casts[f]
	if not c or c.stage == "act" and why ~= "hit" then return false end
	if why == "guard" then
		if c.stage ~= "charge" and c.stage ~= "wait" then return false end
		A.gain(f, "stamina", -N.DropCost)
	end
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return true
end
-- a light hit does not ruin a spell, it only sets the charge back
function A.setBack(f: Fighter): boolean
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic) then return false end
	c.t0 = math.min(FX.now(), c.t0 + N.SetBack)
	show(f.root.Position, "Charge", { char = f.char, id = c.face or c.id, held = FX.now() - c.t0 }) -- face: what False Seal lets them see
	return true
end

local ARMED = { ["Light weapons"] = "Light", ["Medium weapons"] = "Medium", ["Heavy weapons"] = "Heavy", Brawler = "Fists", Wrestler = "Fists" }
local function armedFor(f: Fighter, def: Dict): string?
	local need = ARMED[def.group]
	if not need or f.anyWeapon then return nil end
	if need == "Fists" then return f.weapon ~= "Fists" and "You need empty hands." or nil end
	return (f.weapon == "Fists" or K.Mastery.Class[f.weapon] ~= need) and ("You need a %s weapon."):format(need:lower()) or nil
end
-- Pay in Red: health in place of mana
local function red(c: Cast): boolean
	return c.def.group == "Blood" and c.def.magic and c.f.hum.Health < c.f.hum.MaxHealth * P.PayInRed.below and c.f.hum.Health > P.PayInRed.health and card(c.f, "PayInRed")
end
local function price(c: Cast): number
	local mul = c.def.magic and (c.f.char:GetAttribute("SkillSpellCost") or 1) or 1
	if c.def.magic then
		if red(c) then return 0 end
		if card(c.f, "OneSong") then mul *= 1 - P.OneSong.cost end
		if (c.def.group == "Sea" or c.def.group == "Storm") and raining() and card(c.f, "BorrowTheRain") then mul *= 1 - P.BorrowTheRain end
		if c.full and (art(c.f).quickTill or 0) > FX.now() and card(c.f, "UnfinishedSign") then mul *= 1 - P.UnfinishedSign.less end
	end
	return c.def.cost * mul * (c.perfect and 1 - N.PerfectSaves or 1) * (c.cheap or 1)
end
local function canPay(c: Cast): boolean
	if c.def.magic then
		local missing = price(c) - (c.f.char:GetAttribute("Mana") or 0)
		return c.f.char:GetAttribute("MaxMana") == nil or missing <= 0 or card(c.f, "Overdraw") and c.f.hum.Health > missing / P.Overdraw
	end
	return c.f.resolve >= price(c)
end
local function pay(c: Cast)
	local f, cost = c.f, price(c)
	c.paid = cost
	if not c.def.magic then return A.gain(f, "stamina", -cost) end
	if red(c) then f.hum.Health -= P.PayInRed.health end
	local missing = cost - (f.char:GetAttribute("Mana") or cost)
	if missing > 0 and f.char:GetAttribute("MaxMana") then f.hum.Health = math.max(1, f.hum.Health - missing / P.Overdraw) end
	return A.gain(f, "mana", -cost)
end
local function refund(c: Cast) A.gain(c.f, c.def.magic and "mana" or "stamina", c.paid or price(c)) end
local function cooldown(c: Cast): number
	return c.def.cooldown * (c.def.magic and card(c.f, "OneSong") and 1 - P.OneSong.cooldown or 1) + (c.more or 0)
end
function A.voice(_c: Cast) end -- In One Voice (GroupCards)
-- the cards of magic, as a spell is paid for: how much stronger it is. mana: the share left before paying
local function spoken(c: Cast, mana: number): number
	local f, s, t, power = c.f, art(c.f), FX.now(), 1
	if s.last == c.id and card(f, "SecondSignature") then power *= 1 + P.SecondSignature end
	s.last = c.id
	if card(f, "BurningLow") then power *= mana < 0.5 and 1 + P.BurningLow.more or 1 - P.BurningLow.less end
	if c.full and s.signs > 0 then
		if card(f, "RingOfSigns") then power *= 1 + P.RingOfSigns.each * s.signs end
		setSigns(f, 0)
	end
	s.quickTill = not c.full and t + P.UnfinishedSign.within or nil
	if card(f, "TrainOfThought") then
		if table.find(s.row, c.id) then s.row = {} end
		table.insert(s.row, c.id)
		if #s.row == 3 then
			s.row = {}
			A.gain(f, "mana", P.TrainOfThought)
		end
	end
	if c.def.group == "Storm" and card(f, "LightningInTheHeel") then s.heelTill, s.heel = t + P.LightningInTheHeel.within, {} end
	if c.def.group == "Fire" and f.char:GetAttribute("Bleeding") and f.hum.Health > P.BurnItShut and card(f, "BurnItShut") then
		A.stanch(f)
		f.hum.Health -= P.BurnItShut
	end
	return power
end
-- the first hit of a spell
function A.struck(c: Cast)
	local f = c.f
	if card(f, "RingOfSigns") then setSigns(f, math.min(P.RingOfSigns.most, art(f).signs + 1)) end
	if card(f, "ShorterBreath") then
		for id, at in pairs(A.readyAt(f)) do
			if id ~= c.id and at > FX.now() and Deck.ById[id].magic then
				A.setReady(f, id, at - P.ShorterBreath)
				tell(f, "Cooldown", { id = id, time = math.max(0, at - P.ShorterBreath - FX.now()) })
			end
		end
	end
end
-- nil when it may start, else the reason
local function refused(f: Fighter, id: string, def: Dict): string?
	if not alive(f) then return "" end
	if casts[f] then return "" end
	if not DEEDS.ById[id] then return "Using this ability comes later." end
	if f.char:GetAttribute("Swim") or f.char:GetAttribute("Skinning") or f.hum.Sit then return "Not here." end
	if A.readyAt(f)[id] and A.readyAt(f)[id] > FX.now() then return "" end
	if def.magic and any(f, "silent") then return "Your magic doesn't answer." end
	if def.magic and card(f, "OneSong") then
		local n = 0
		for slot = 1, #C.Abilities.Slots do
			local x = A.slotOf(f, slot)
			if x and x ~= "" and Deck.ById[x].magic then n += 1 end
		end
		if n > 1 then return "One Song: you can carry only one spell." end
	end
	return armedFor(f, def)
end

local function aimOf(f: Fighter, aim: any): Vector3
	if typeof(aim) == "Vector3" and aim == aim and aim.Magnitude > 0.5 and aim.Magnitude < 2 then return aim.Unit end
	return f.root.CFrame.LookVector
end
local function level(f: Fighter, def: Dict): number
	local b = f.player and PROG.data(f.player)
	return b and (R.abilityLevel(def, b.stats)) or 1
end

-- the ability found nothing to work on: the price comes back
function A.refund(c: Cast, words: string)
	FX.say(c.f, words)
	refund(c)
	A.setReady(c.f, c.id, FX.now())
	tell(c.f, "Cooldown", { id = c.id, time = 0 })
end

local function run(c: Cast)
	local f, deed = c.f, c.deed
	c.stage = "act"
	as(f, function()
		if deed.act then deed.act(c) end
		if deed.s then A.strike(c) end
		if deed.after then deed.after(c) end
	end)
	local stay = deed.stay or (deed.s and N.Stay or 0)
	if deed.grab and not c.landed then stay = math.max(stay, N.MissedGrab) end -- a missed grab leaves you open
	stay += ((deed.n or 1) - 1) * (deed.gap or 0)
	c.stage, c.till = "stay", FX.now() + stay
	if stay <= 0 then finish(c) end
	return f
end

-- how to answer it, where and when
function A.sign(c: Cast, time: number)
	local f, def, deed = c.f, c.def, c.deed
	show(f.root.Position, "Sign", {
		char = f.char, target = deed.s == "bolt" and c.target and c.target.char or nil, id = c.id, answer = def.answer, time = time, shape = deed.s or "around",
		r = deed.w or deed.r, long = deed.r, arc = deed.dot, dir = c.dir, at = deed.s == "spot" and c.at or nil, n = deed.n, gap = deed.gap, full = c.full or nil,
	})
end
-- pays, starts the cooldown and shows the sign
local function go(c: Cast)
	local f, def = c.f, c.def
	c.full = def.magic and def.charged ~= "" and c.charge >= N.Full
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		A.drop(f, "cost")
		return
	end
	if c.full and c.deed.full then
		local merged = table.clone(c.deed)
		for k, v in pairs(c.deed.full) do merged[k] = v end
		c.deed = merged
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	if f.player then
		if def.magic then
			SPELL.state(f.player).lastCast = FX.now()
			S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
		end
		tell(f, "Cooldown", { id = c.id, time = wait })
	end
	c.power = (1 + N.PerLevel * (level(f, def) - 1)) * (c.power or 1)
	if def.magic and def.damage == 0 then c.power *= f.char:GetAttribute("SkillSpellEffect") or 1 end
	c.dir = flat(c.aim).Magnitude > 0.05 and flat(c.aim).Unit or f.root.CFrame.LookVector
	f.last = c.id -- what Mirror Lesson copies
	f.lastAt = FX.now()
	local deed = c.deed
	if deed.s or deed.pick then
		c.target = A.aimed(f, c.dir, deed.r or 8, deed.dot)
	end
	if deed.needs and not c.target then
		-- nobody there: nothing is spent
		refund(c)
		A.setReady(f, c.id, FX.now())
		FX.say(f, "Nobody there.")
		A.drop(f, "cost")
		return
	end
	if def.magic then
		c.power *= spoken(c, mana)
		A.voice(c)
	end
	if def.windup <= 0 or deed.now then return run(c) end
	c.stage, c.till = "sign", FX.now() + def.windup
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, deed.s == "spot" and deed.r or 1)
	f.char:SetAttribute("CastMoveMul", def.magic and N.SignWalk or N.BlowWalk)
	FX.speed(f)
	if not def.magic then FX.motion(f, deed.body or (def.poise >= 18 and "Heavy" or "Light"), def.windup) end
	if deed.lunge then
		local far = c.target and math.max(0, A.gap(f, c.target) - 2) or deed.lunge
		A.dash(f, c.target and flat(c.target.root.Position - f.root.Position) or c.dir, math.min(far, deed.lunge), { time = def.windup, up = deed.leap })
	end
	if deed.start then as(f, deed.start, c) end
	A.sign(c, def.windup)
end

-- the ones an ability of this shape meets now
function A.met(c: Cast): { Fighter }
	local f, d = c.f, c.deed
	local out = {}
	if d.s == "bolt" then
		local g = c.target
		if g and alive(g) and A.gap(f, g) <= d.r * N.Follow and sees(f, g) then out[1] = g end
	elseif d.s == "around" then
		out = A.near(f, f.root.Position, d.r)
	elseif d.s == "spot" then
		out = A.near(f, c.at, d.w)
	else
		local look = c.def.magic and c.dir or f.root.CFrame.LookVector
		for _, g in ipairs(A.near(f, f.root.Position, d.r)) do
			local off = flat(g.root.Position - f.root.Position)
			local along = off:Dot(look)
			local ok
			if d.s == "line" then
				ok = along > -1 and (off - look * along).Magnitude <= d.w / 2 + (g.hitRadius or N.Body)
			else
				ok = off.Magnitude < 2 or off.Unit:Dot(look) >= (d.dot or 0.5)
			end
			if ok and sees(f, g) then table.insert(out, g) end
		end
		if d.one and #out > 1 then
			table.sort(out, function(x, y) return A.gap(f, x) < A.gap(f, y) end)
			out = { out[1] }
		end
	end
	if d.low then
		for i = #out, 1, -1 do if FX.airborne(out[i]) or any(out[i], "overLow") then table.remove(out, i) end end
	end
	if d.only then
		for i = #out, 1, -1 do if not d.only(c, out[i]) then table.remove(out, i) end end
	end
	return out
end
function A.strike(c: Cast)
	local d, def, f = c.deed, c.def, c.f
	local n = d.n or 1
	local total = (type(d.damage) == "function" and d.damage(c) or d.damage or def.damage) * (c.share or 1)
	local function once(i: number)
		if c.over or i > 1 and (c.parried and not d.all or not alive(f) or f.state ~= "casting" and not d.free) then return end
		if d.each then d.each(c, i) end
		d = c.deed
		for _, g in ipairs(A.met(c)) do
			A.blow(c, g, {
				damage = total / n, poise = def.poise / n, frames = i > 1 and N.ParryFramesNext or nil, grab = d.grab,
				react = i < n and "flinch" or d.react, push = i == n and d.push or nil, hold = i == n and d.hold or nil,
				on = d.hit and function(x) d.hit(c, x, i) end,
			})
		end
	end
	once(1)
	for i = 2, n do A.later((i - 1) * (d.gap or 0.2), function() once(i) end) end
	show(f.root.Position, "Land", { char = f.char, id = c.id, shape = d.s, r = d.w or d.r, long = d.r, arc = d.dot, dir = c.dir, at = d.s == "spot" and c.at or nil,
		target = d.s == "bolt" and c.target and c.target.char or nil, n = n, gap = d.gap })
end

---------------------------------------------------------------------------
-- A spell that is not cast but carried: by a blow, a thrown weapon, the air, a friend's blade (cards)
---------------------------------------------------------------------------
-- only those that strike a body by themselves can be carried
function A.lands(id: string): boolean
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	return def ~= nil and deed ~= nil and def.magic == true and deed.s ~= nil and deed.act == nil and deed.each == nil and type(deed.damage) ~= "function" and (def.damage or 0) > 0
end
local function carry(c: Cast): Dict?
	local f, def = c.f, c.def
	if not canPay(c) then
		FX.say(f, "Not enough mana.")
		return nil
	end
	local mana = (f.char:GetAttribute("Mana") or 0) / math.max(1, f.char:GetAttribute("MaxMana") or 1)
	pay(c)
	local wait = cooldown(c)
	A.setReady(f, c.id, FX.now() + wait)
	tell(f, "Cooldown", { id = c.id, time = wait })
	if f.player then
		SPELL.state(f.player).lastCast = FX.now()
		S.addXP(f.player, "Magic", def.cost * K.SpellXP.CastShare, "cast")
	end
	A.voice(c)
	return { f = f, id = c.id, full = c.full, power = (1 + N.PerLevel * (level(f, def) - 1)) * spoken(c, mana) }
end
-- takes the spell f is charging out of their hand, paid for
function A.unload(f: Fighter): Dict?
	local c = casts[f]
	if not (c and c.stage == "charge" and c.def.magic and FX.now() - c.t0 >= N.Least) then return nil end
	if not A.lands(c.id) then
		FX.say(f, "This spell can't be carried.")
		return nil
	end
	c.charge = FX.now() - c.t0
	c.full = c.def.charged ~= "" and c.charge >= N.Full
	local load = carry(c)
	c.over = true
	show(f.root.Position, "Drop", { char = f.char, id = c.id })
	finish(c)
	return load
end
-- Falling Star: a spell key while a heavy blow is raised
local function onBlow(f: Fighter, id: string, def: Dict): boolean
	local a = f.atk
	if not (a and a.charging and a.slot == "Heavy" and not a.star and def.magic and A.classOf(f) == "Heavy" and card(f, "FallingStar") and A.lands(id)) then return false end
	a.star = carry({ f = f, id = id, def = def, deed = DEEDS.ById[id], charge = 0 })
	if a.star then show(f.root.Position, "Spark", { target = f.char, id = id }) end
	return true
end
-- it goes off at a place; everyone it reaches may still parry, block or dodge it
function A.land(load: Dict, at: Vector3, target: Fighter?, least: number)
	local deed = table.clone(DEEDS.ById[load.id])
	if load.full and deed.full then for k, v in pairs(deed.full) do deed[k] = v end end
	deed.w = math.max(least, deed.s == "spot" and deed.w or deed.s == "around" and deed.r or 0)
	deed.s, deed.free = "spot", true
	local f = load.f
	local c: Cast = { f = f, id = load.id, def = Deck.ById[load.id], deed = deed, t0 = FX.now(), aim = f.root.CFrame.LookVector, dir = f.root.CFrame.LookVector, charge = 0, full = load.full, power = load.power, stage = "act", loose = true, at = at, target = target }
	A.strike(c)
end
-- a spell that costs nothing now, with its sign: wind(f, seconds, fn) keeps the body busy meanwhile
function A.speak(f: Fighter, id: string, aim: Vector3, full: boolean, wind: (Fighter, number, () -> ()) -> ())
	local def, deed = Deck.ById[id], DEEDS.ById[id]
	local c: Cast = { f = f, id = id, def = def, deed = deed, dir = aim, full = full, charge = 0 }
	if full and deed.full then
		c.deed = table.clone(deed)
		for k, v in pairs(deed.full) do c.deed[k] = v end
	end
	c.target = A.aimed(f, aim, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, aim, c.deed.s == "spot" and c.deed.r or 1)
	local time = math.max(def.windup, N.Least)
	A.sign(c, time)
	wind(f, time, function() A.use(f, id, aim, full) end)
end

-- the key goes down
function A.hold(f: Fighter, slot: number, aim: any): (boolean, string?)
	local b = f.player and PROG.data(f.player)
	local id = b and b.slots[slot] or f.slots and f.slots[slot]
	if not id or id == "" then return false, "" end
	local open = casts[f]
	if open and open.id == id and open.deed.again and open.stage == "stay" then open.deed.again(open, aimOf(f, aim)) return true, nil end
	local m = mods[f] and mods[f][id]
	if m and m.again and m.till > FX.now() then -- the second press of an ability that has one
		m.again(aimOf(f, aim))
		return true, nil
	end
	if open and CDEEDS.swapSeal(f, open, id) then return true, nil end -- False Seal
	return A.begin(f, id, aim, true)
end
function A.begin(f: Fighter, id: string, aim: any, holding: boolean): (boolean, string?)
	local def = Deck.ById[id]
	if not def then return false, "" end
	local deed = DEEDS.ById[id]
	if deed and deed.evenHeld and f.state == "stunned" and (A.has(f, "Thrown") or A.has(f, "Chained")) then A.free(f) end
	local why = refused(f, id, def)
	if why then
		if why ~= "" then FX.say(f, why) end
		return false, why
	end
	if onBlow(f, id, def) then return true, nil end
	local t = FX.now()
	if f.state ~= "idle" and not (f.atk or f.state == "dash" or f.state == "recovery") then return false, "" end
	local c: Cast = { f = f, id = id, def = def, deed = DEEDS.ById[id], t0 = t, asked = t, held = holding and def.magic, aim = aimOf(f, aim), stage = "wait", charge = 0 }
	if not canPay(c) then
		FX.say(f, def.magic and "Not enough mana." or "Not enough stamina.")
		return false, "cost"
	end
	if deed.whileSwinging and f.state ~= "idle" then -- a step inside a chain: the swing goes on
		if f.state == "dash" then return false, "" end
		c.power, c.dir = 1, f.root.CFrame.LookVector
		A.gain(f, "stamina", -price(c))
		A.setReady(f, id, t + def.cooldown)
		tell(f, "Cooldown", { id = id, time = def.cooldown })
		deed.act(c)
		return true, nil
	end
	casts[f] = c
	if def.magic then
		show(f.root.Position, "Charge", { char = f.char, id = id, held = 0 })
		CARDS.begins(f, id)
	end
	A.tick(c)
	return true, nil
end
function A.release(f: Fighter, aim: any)
	local c = casts[f]
	if not c or not c.held then return end
	c.held = false
	c.aim = aimOf(f, aim)
	c.letGo = FX.now()
	A.tick(c)
end
-- for tests, creatures and abilities that set off another one: no charging, no price
function A.use(f: Fighter, id: string, aim: any, full: boolean?, share: number?): Cast?
	local def = Deck.ById[id]
	local deed = def and DEEDS.ById[id]
	if not deed then return nil end
	local c: Cast = { f = f, id = id, def = def, deed = deed, t0 = FX.now(), aim = aimOf(f, aim), dir = aimOf(f, aim), charge = 0, full = full, power = share or 1, stage = "act", loose = true }
	c.dir = flat(c.dir).Magnitude > 0.05 and flat(c.dir).Unit or f.root.CFrame.LookVector
	if full and deed.full then
		local merged = table.clone(deed)
		for k, v in pairs(deed.full) do merged[k] = v end
		c.deed = merged
	end
	c.target = A.aimed(f, c.dir, c.deed.r or 8, c.deed.dot)
	c.at = c.target and c.target.root.Position or A.ground(f, c.dir, c.deed.r or 1)
	if c.deed.needs and not c.target then return nil end
	as(f, function()
		if c.deed.act then c.deed.act(c) end
		if c.deed.s then A.strike(c) end
	end)
	return c
end

function A.tick(c: Cast)
	local f, t = c.f, FX.now()
	if casts[f] ~= c then return end
	if c.stage == "wait" then
		if not alive(f) or f.state == "stunned" or f.state == "knockdown" or t - c.asked > (c.def.magic and N.WaitSpell or N.WaitBlow) then return A.drop(f, "late") end
		if f.state ~= "idle" or f.blocking then return end
		c.stage = "charge"
		FX.state(f, "casting")
		f.char:SetAttribute("Ability", c.id)
		f.char:SetAttribute("CastMoveMul", c.def.magic and card(f, "WalkingWord") and 1 or N.ChargeWalk)
		FX.speed(f)
	end
	if f.state ~= "casting" then
		c.over = true
		show(f.root.Position, "Drop", { char = f.char, id = c.id })
		return finish(c)
	end
	if c.stage == "charge" then
		if not c.def.magic then return go(c) end
		c.charge = (c.letGo or t) - c.t0
		if c.held and c.charge < N.Full + N.HoldFor then return end
		if t - c.t0 < N.Least then return end
		c.charge = math.max(c.charge, N.Least)
		c.perfect = c.letGo ~= nil and math.abs(c.letGo - c.t0 - N.Full) <= N.Perfect
		if c.perfect then c.charge = math.max(c.charge, N.Full) end
		c.held = false
		go(c)
	elseif c.stage == "sign" and t >= c.till then
		run(c)
	elseif c.stage == "stay" and t >= c.till then
		finish(c)
	end
end

local zoneAt, brimAt = 0, 0
function A.step()
	local t = FX.now()
	acting = nil -- an error inside a deed may have left somebody here
	for i = #soon, 1, -1 do
		if t >= soon[i].at then
			local fn = table.remove(soon, i).fn
			local ok, err = pcall(fn)
			if not ok then warn("[Abilities] " .. tostring(err)) end
		end
	end
	for f, c in pairs(casts) do
		if f.char.Parent then
			local ok, err = pcall(A.tick, c)
			if not ok then
				warn("[Abilities] " .. tostring(err))
				finish(c)
			end
		else
			casts[f] = nil
		end
	end
	for f, s in pairs(arts) do
		if s.heelTill and f.dash and s.heelTill > t then
			for _, g in ipairs(A.near(f, f.root.Position, P.LightningInTheHeel.studs)) do
				if s.heel[g] ~= f.dash then
					s.heel[g] = f.dash
					FX.hurt(g, P.LightningInTheHeel.damage, f, { Ability = "StaticStep" })
				end
			end
		end
	end
	if t < zoneAt then return end
	zoneAt = t + N.Slowly
	if t >= brimAt then
		brimAt = t + 1
		FX.each(function(f: Fighter)
			if not (alive(f) and (f.player or f.cards)) or not card(f, "RunningOver") then return end
			local s, has = art(f), f.char:GetAttribute("Shield") or 0
			if has > (s.brim or 0) or (f.char:GetAttribute("Mana") or 0) < (f.char:GetAttribute("MaxMana") or math.huge) then
				s.brim = has <= (s.brim or 0) and has or nil
				if s.brim and s.brim > 0 then S.setShield(f.char, s.brim, 2.5, nil) end -- what was built stays, but grows no more
				return
			end
			s.brim = math.min(P.RunningOver, has + 1)
			S.setShield(f.char, s.brim, 2.5, nil)
		end)
	end
	for f, list in pairs(mods) do
		if not f.char.Parent then
			mods[f] = nil
		else
			for name, m in pairs(list) do
				if f.state == "dead" or f.state == "downed" and not m.stays then
					A.unmod(f, name, true)
				else
					if m.every and t >= (m.nextAt or 0) then
						m.nextAt = t + m.every
						m.fn(f)
					end
					if t >= m.till and list[name] == m then A.unmod(f, name, false) end
				end
			end
			if next(list) == nil then mods[f] = nil end
		end
	end
	for i = #zones, 1, -1 do
		local z = zones[i]
		local at = z.on and z.on.root.Position or z.at
		if t >= z.till or z.gone or z.on and not alive(z.on) then
			table.remove(zones, i)
			if z.ends and not z.gone then z.ends(z) end
		elseif t >= z.next then
			z.next = t + (z.every or 0.2)
			if z.each then
				for _, g in ipairs(z.width and A.near(z.c.f, at, z.radius) or A.near(z.c.f, at, z.radius)) do
					if z.gone then break end
					if not z.width or math.abs(flat(g.root.Position - at):Dot(Vector3.new(-z.dir.Z, 0, z.dir.X))) <= z.width / 2 + N.Body then as(z.c.f, z.each, g, z) end
				end
			end
			if z.friends then
				FX.each(function(g) if alive(g) and A.friendly(z.c.f, g) and flat(g.root.Position - at).Magnitude <= z.radius then z.friends(g, z) end end)
			end
		end
	end
end

---------------------------------------------------------------------------
-- What CombatServer asks: the cards answer first, then what lies on the fighters
---------------------------------------------------------------------------
-- Fields of a mod: speed, take, takeBlow (weapon blows), deal, regen, dodgeCost (all factors); noDodge, noSprint, noGuard, silent, anchor (no pushes),
-- sturdy (nothing holds them), steady (no stagger or fall from a blow), kindsOnly, stubborn (health stops at 1); nextBlow (with count, damage, only, fn);
-- onHurt(f, by, amount), onParry(f, by, a), onDodge(f, by, into), onBlock(f, by), veil (studs), store (damage waits), every + fn, ends(early), bad / good.
function A.over(cards: any): any
	local out = setmetatable({}, { __index = cards })
	function out.speed(f: Fighter, v: number): number return cards.speed(f, v) * product(f, "speed") end
	function out.damage(f: Fighter, amount: number, by: Fighter?, atk: any, a: any, blocking: boolean?): number
		amount = cards.damage(f, amount, by, atk, a, blocking)
		local weapon = a ~= nil and a.kind ~= "spell" and a.kind ~= "shock"
		if by then
			local t = FX.now()
			for _, m in pairs(mods[by] or {}) do
				if m.till > t then
					if m.deal and (not m.only or m.only ~= f) then amount *= m.deal end
					if weapon and not blocking and m.nextBlow and (m.only ~= "heavy" or a.kind == "heavy") then amount += type(m.damage) == "function" and m.damage(by, f) or m.damage or 0 end
				end
			end
		end
		for _, m in pairs(mods[f] or {}) do
			if m.till > FX.now() then
				if m.take and (not m.from or m.from == by) then amount *= m.take end
				if weapon and m.takeBlow then amount *= m.takeBlow end
				if m.duel and m.duel ~= by then amount *= m.takeOther end
				if m.halve and alive(m.halve) then
					local mate = m.halve
					local half = amount * 0.5 * 0.9
					amount = half
					A.later(0, function() if alive(mate) then FX.hurt(mate, half, by, { Ill = "Shared" }) end end)
				end
			end
		end
		if a and a.magic and f.player then
			local b = PROG.data(f.player)
			if b and b.abilities[1] and Deck.ById[b.abilities[1]].group == "Godless" then amount *= N.GodlessTakes end
		end
		local store = any(f, "store")
		if store then
			store.sum = (store.sum or 0) + amount
			store.who = by
			return 0
		end
		return amount
	end
	-- a blow that someone was waiting for
	function out.caught(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "catch")
		if not m or a.kind == "spell" or m.test and not m.test(by) then return false end
		A.unmod(f, m.name, true)
		m.cast.landed = 1
		m.catch(by)
		if casts[f] == m.cast then finish(m.cast) end
		return true
	end
	function out.wideGuard(f: Fighter): boolean return any(f, "wideGuard") ~= nil end
	function out.poise(f: Fighter, amount: number, by: Fighter, a: any, blocking: boolean?): number return cards.poise(f, amount, by, a, blocking) * product(f, "shaken") end
	function out.setBack(f: Fighter): boolean return A.setBack(f) end
	function out.drop(f: Fighter): boolean return A.drop(f, "guard") end
	function out.damaged(f: Fighter, by: Fighter?, before: number, after: number)
		cards.damaged(f, by, before, after)
		local glass = arts[f] and arts[f].glass
		if glass and not f.char:GetAttribute("Shield") then
			arts[f].glass = nil
			if FX.now() < glass.till then
				for _, g in ipairs(A.near(glass.by, f.root.Position, P.GlassShield.studs)) do if g ~= f then FX.hurt(g, P.GlassShield.damage, glass.by, { Ability = "Aegis" }) end end
				show(f.root.Position, "Spark", { at = f.root.Position, id = "Aegis" })
			end
		end
		local lost = before - after
		if lost <= 0 then return end
		local t = FX.now()
		if by and by ~= f then
			fought[f] = fought[f] or setmetatable({}, { __mode = "k" }) :: any
			fought[f][by] = t
		end
		local list = taken[f] or {}
		taken[f] = list
		table.insert(list, { at = t, amount = lost, by = by })
		while list[1] and t - list[1].at > N.Remember do table.remove(list, 1) end
		for _, m in pairs(mods[f] or {}) do if m.onHurt and m.till > t then m.onHurt(f, by, lost) end end
		if by then for _, m in pairs(mods[by] or {}) do if m.onDeal and m.till > t then m.onDeal(by, f, lost) end end end
	end
	function out.hit(f: Fighter, by: Fighter, a: any, broke: any)
		if a.kind ~= "spell" and a.kind ~= "shock" then
			local c = casts[f]
			if c and c.def.magic and not c.more and A.classOf(by) == "Light" and card(by, "CutTheWord") then c.more = P.CutTheWord end
			for name, m in pairs(mods[by] or {}) do
				if m.nextBlow and m.till > FX.now() and (m.only ~= "heavy" or a.kind == "heavy") then
					m.count = (m.count or 1) - 1
					if m.fn then m.fn(by, f, a) end
					if m.count <= 0 then A.unmod(by, name, true) end
				end
			end
		end
		cards.hit(f, by, a, broke)
	end
	function out.swing(f: Fighter, a: any)
		cards.swing(f, a)
		for name, m in pairs(mods[f] or {}) do if m.onSwing then m.onSwing(f, a) end end
	end
	function out.parried(f: Fighter, by: Fighter, a: any)
		cards.parried(f, by, a)
		for _, m in pairs(mods[f] or {}) do if m.onParry and m.till > FX.now() then m.onParry(f, by, a) end end
	end
	function out.dodged(f: Fighter, by: Fighter, into: number)
		cards.dodged(f, by, into)
		for _, m in pairs(mods[f] or {}) do if m.onDodge and m.till > FX.now() then m.onDodge(f, by, into) end end
	end
	function out.blocked(f: Fighter, by: Fighter)
		cards.blocked(f, by)
		for _, m in pairs(mods[f] or {}) do if m.onBlock and m.till > FX.now() then m.onBlock(f, by) end end
	end
	function out.canDodge(f: Fighter): boolean return not any(f, "noDodge") and cards.canDodge(f) end
	function out.canSprint(f: Fighter): boolean return not any(f, "noSprint") and cards.canSprint(f) end
	function out.dodgeCost(f: Fighter, cost: number, pay: boolean?): number
		cost = cards.dodgeCost(f, cost, pay) * product(f, "dodgeCost")
		local free = any(f, "freeDodge")
		if free then
			if pay then A.unmod(f, free.name, true) end
			return 0
		end
		return cost
	end
	function out.noGuard(f: Fighter): boolean return any(f, "noGuard") ~= nil or cards.noGuard(f) end
	function out.pushMul(f: Fighter): number return held(f) and 0 or cards.pushMul(f) end
	function out.onlyPushed(f: Fighter, dir: Vector3): boolean return any(f, "sturdy") ~= nil or any(f, "steady") ~= nil or cards.onlyPushed(f, dir) end
	function out.regen(f: Fighter): number return cards.regen(f) * product(f, "regen") end
	function out.stunFor(f: Fighter, seconds: number, reaction: string?): number
		-- what a parry or a broken guard earns is never taken away
		if reaction ~= "parried" and reaction ~= "guardbreak" and any(f, "sturdy") then return 0 end
		seconds = cards.stunFor(f, seconds, reaction)
		if seconds > 0 and reaction ~= "flinch" and arts[f] and arts[f].signs > 0 then setSigns(f, 0) end
		return seconds
	end
	function out.armored(f: Fighter, by: Fighter, a: any): boolean
		local m = any(f, "steady")
		if m and (not m.kinds or m.kinds[a.kind]) then
			if m.once then A.unmod(f, m.name, true) end
			return true
		end
		return cards.armored(f, by, a)
	end
	function out.deadly(f: Fighter, by: Fighter?): boolean
		if any(f, "stubborn") then
			f.hum.Health = 1
			return true
		end
		return cards.deadly(f, by)
	end
	CDEEDS = require(ServerScriptService:WaitForChild("CardDeeds"))(A)
	A.CardDeeds = CDEEDS
	local hooks = require(ServerScriptService:WaitForChild("GroupCards"))(A, CDEEDS).over(CDEEDS.over(out))
	return (require(ServerScriptService:WaitForChild("GearCards")) :: any)(A, CDEEDS).over(hooks)
end

---------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------
function A.bind(fx: any)
	FX = fx
	A.FX = fx
	S.medicine = CARDS.medicine -- Late Medicine: healing waits
	-- what a card does to the ground
	function CARDS.shake(at: Vector3, studs: number, seconds: number)
		show(at, "Quake", { at = at, r = studs, id = "Down" })
		if seconds > 0 then show(at, "Zone", { id = "Down", at = at, radius = studs, time = seconds }) end
	end
	DEEDS = require(ServerScriptService:WaitForChild("AbilityDeeds"))(A)
	A.Deeds = DEEDS
end

local budget: { [Player]: Dict } = {}
local function allow(p: Player): boolean
	local t = os.clock()
	local b = budget[p] or { left = N.Requests, at = t }
	budget[p] = b
	b.left = math.min(N.Requests, b.left + (t - b.at) * N.RequestsPerSecond)
	b.at = t
	if b.left < 1 then return false end
	b.left -= 1
	return true
end
function A.start()
	if remote then return end
	local r = ReplicatedStorage:FindFirstChild("AbilityRemote") or Instance.new("RemoteEvent")
	r.Name = "AbilityRemote"
	r.Parent = ReplicatedStorage
	remote = r :: RemoteEvent
	;(r :: RemoteEvent).OnServerEvent:Connect(function(player: Player, what: unknown, slot: unknown, aim: unknown)
		if not allow(player) then return end
		local f = player.Character and FX.of(player.Character)
		if not f then return end
		if what == "hold" and type(slot) == "number" and C.Abilities.Slots[slot] then
			A.hold(f, slot, aim)
		elseif what == "release" then
			A.release(f, aim)
		elseif what == "card" and type(slot) == "string" then
			CDEEDS.use(f, slot, aim)
		end
	end)
	Players.PlayerRemoving:Connect(function(p) budget[p] = nil end)
	RunService.Heartbeat:Connect(A.step)
end

return A
]=] })
table.insert(NEW, { path = 'ServerScriptService.ProgressionService', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: Combat Rating, stats, cards, abilities and job perks of the players on this server: joins the pure rules (ProgressionBuild) to profiles, characters and clients.
-- Dependencies: ReplicatedStorage.Progression (rules), Skills.SkillData (the job curve), CraftService (gold; asked for when needed). SkillService and GameServer call in here.
-- Public API: load, packAccount, init, onPlay, onLost, data, stat, level, award, use, fight, keep, publish, apply, effects, awake, damage, setPush, request, handles, jobChanged, admin.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Players = game:GetService("Players")

local Progression = ReplicatedStorage:WaitForChild("Progression")
local R = require(Progression:WaitForChild("ProgressionRules")) :: any
local B = require(Progression:WaitForChild("ProgressionBuild")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local C = R.C

type Player_ = Player
type Dict = { [string]: any }

local P = { R = R, B = B }
local api: any = {} -- { current(player), account(player), sync(player), notify(player, text) }
local push: (Player, ...any) -> () = function() end
local random = Random.new()
local function craft(): any return require(ServerScriptService:WaitForChild("CraftService")) end -- asked for late: it needs this module too
local function rng(): number return random:NextNumber() end
local fights: { [Player]: number } = {} -- until when a player counts as fighting an enemy of the world

---------------------------------------------------------------------------
-- Saving (GameServer calls these; the profile is session-locked and saved there)
---------------------------------------------------------------------------
-- after GameServer has read the slots: the player's account, and a build for every character
function P.load(profile: Dict, raw: any)
	local account, moved = B.migrate(raw, D.levelForXp)
	profile.account = account
	for slot, c in pairs(profile.slots) do
		if type(c) == "table" then
			local saved = raw and raw.slots and raw.slots[slot]
			c.build = moved[slot] or B.clean(saved and saved.build)
		end
	end
end
function P.packAccount(profile: Dict): any return profile.account end

function P.init(a: Dict) api = a end
function P.setPush(fn: (Player, ...any) -> ()) push = fn end

---------------------------------------------------------------------------
-- Reading
---------------------------------------------------------------------------
-- the build, account and character of the slot being played, or nil
function P.data(player: Player): (any, any, any)
	local c = api.current and api.current(player)
	local account = c and api.account(player)
	if not (c and account) then return nil, nil, nil end
	if not c.build then
		c.build = B.new()
	end
	return c.build, account, c
end

local function jobLevels(account: any): { [string]: number }
	local out = {}
	for id, xp in pairs(account.xp) do out[id] = D.levelForXp(id, xp) end
	return out
end
P.jobLevels = jobLevels

function P.stat(player: Player, name: string): number
	local b = P.data(player)
	local id = R.stat(name)
	return b and id and b.stats[id] or 0
end
-- what older scripts call a skill level: never below 1
function P.level(player: Player, name: string): number return math.max(1, P.stat(player, name)) end
function P.rating(player: Player): number
	local b = P.data(player)
	return b and R.ratingForXP(b.xp) or 1
end

local function bonuses(b: any, account: any): { [string]: number }
	return #b.perks > 0 and R.bonuses(B.who(b, jobLevels(account))) or {}
end
-- cached per build: a blow asks for these several times a second. Cleared by publish.
local cache: { [any]: Dict } = setmetatable({}, { __mode = "k" }) :: any
local function worked(b: any, account: any): Dict
	local hit = cache[b]
	if not hit then
		local bonus = bonuses(b, account)
		hit = { bonus = bonus, effects = R.effects(b.stats, bonus), awake = R.awake(B.who(b, jobLevels(account))) }
		cache[b] = hit
	end
	return hit
end
function P.effects(player: Player): any
	local b, account = P.data(player)
	return b and worked(b, account).effects or nil
end
-- does this player have the card, and is it awake?
function P.awake(player: Player, id: string): boolean
	local b, account = P.data(player)
	return b ~= nil and #b.perks > 0 and worked(b, account).awake[id] == true
end
-- for the carry limit, which GameServer works out from the character
function P.carry(c: any): (number, number)
	local hit = c and c.build and cache[c.build]
	if not hit then return c and c.build and R.effects(c.build.stats, {}).Carry or 1, 0 end
	return hit.effects.Carry, hit.effects.CarryFlat
end
-- job perks (JobPerkService): chosen for good, shared by all characters
function P.jobPerk(player: Player, name: string): boolean
	local b, account = P.data(player)
	return b ~= nil and B.hasJobPerk(account, name)
end
function P.daily(player: Player, name: string, spend: boolean?): boolean
	local b, account = P.data(player)
	return b ~= nil and B.daily(account, name, os.time(), spend)
end
-- how many of a kind of animal this character has skinned (Know Your Prey counts to ten)
function P.prey(player: Player, kind: string): number
	local b = P.data(player)
	return b and b.prey[kind] or 0
end
function P.skinned(player: Player, kind: string)
	local b = P.data(player)
	if b then b.prey[kind] = math.min(C.Perks.PreyMost, (b.prey[kind] or 0) + 1) end
end
-- what a card keeps for this character: "oldFriend" (a weapon's name), "theft" (used). With a value: write it
local KEEPS = { oldFriend = true, theft = true }
function P.keep(player: Player, name: string, value: any): any
	local b = P.data(player)
	if not b or not KEEPS[name] then return nil end
	if value ~= nil then b[name] = value end
	return b[name]
end
function P.damage(player: Player, class: string, magic: number?, pvp: boolean?): number
	local b, account = P.data(player)
	return b and R.damage(b.stats, worked(b, account).bonus, class, magic, pvp) or 1
end
-- percent more XP in a job from cards
function P.jobBonus(player: Player, job: string): number
	local b, account = P.data(player)
	return b and 1 + (worked(b, account).bonus["XP " .. job] or 0) / 100 or 1
end

---------------------------------------------------------------------------
-- Publishing: player attributes (levels) and character attributes (what combat, magic and movement read)
---------------------------------------------------------------------------
function P.apply(player: Player)
	local e, char = P.effects(player), player.Character
	if not (e and char) then return end
	local function set(name: string, v: number)
		v = math.floor(v * 10000 + 0.5) / 10000
		if char:GetAttribute(name) ~= v then char:SetAttribute(name, v) end
	end
	set("SkillRunMul", e.Run)
	set("SkillResolveMul", e.StaminaReturn)
	set("SkillPoiseMul", 1 / (1 + e.Poise / 100))
	set("SkillSpellCost", 1)
	set("SkillSpellEffect", e.SpellEffect)
	set("SkillStunMul", 1 - e.Resist)
	set("SkillManaReturn", e.ManaReturn)
	set("SkillHealMul", e.Healing)
	set("MaxResolve", e.Stamina)
	set("SkillManaSooner", P.awake(player, "ClearMind") and C.Perks.ManaSooner or 0)
	set("WoundCloseMul", P.awake(player, "WalkItOff") and C.Perks.WalkItOff or 1)
	set("CarryGrace", P.awake(player, "TravellersPack") and C.Perks.TravellersPack or 1)
	set("LungsMul", P.awake(player, "DeepLungs") and C.Perks.DeepLungs or 1)
	set("PlatePoise", P.awake(player, "IronMantle") and C.Perks.IronMantle or 0)
	set("BarePoise", P.awake(player, "BareChest") and C.Perks.BareChest or 0)
	char:SetAttribute("SoftFeet", P.awake(player, "SoftFeet") or nil)
	set("ColdMul", P.awake(player, "Weathered") and C.Perks.Weathered or 1)
	local full = char:GetAttribute("MaxMana")
	if full ~= e.Mana then
		local mana = char:GetAttribute("Mana")
		char:SetAttribute("MaxMana", e.Mana)
		if type(mana) == "number" and type(full) == "number" and full > 0 then char:SetAttribute("Mana", math.floor(mana / full * e.Mana + 0.5)) end
	end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if hum and hum.Health > 0 and hum.MaxHealth ~= e.Health then
		local share = hum.Health / math.max(1, hum.MaxHealth)
		hum.MaxHealth = e.Health
		hum.Health = math.max(1, share * e.Health)
	end
end

function P.publish(player: Player)
	local b, account, c = P.data(player)
	if not b then return end
	cache[b] = nil
	local function set(name: string, v: any) if player:GetAttribute(name) ~= v then player:SetAttribute(name, v) end end
	for id in pairs(C.Perks.Keyed) do set("Card" .. id, P.awake(player, id) or nil) end -- the cards you use yourself (CardKeyClient)
	set("CombatRating", R.ratingForXP(b.xp))
	for _, id in ipairs(C.Stats.Order) do set(id .. "Level", math.max(1, b.stats[id])) end
	for old, id in pairs(C.Stats.Alias) do set(old .. "Level", math.max(1, b.stats[id])) end
	for i = 1, #C.Abilities.Slots do set("Slot" .. i, b.slots[i] and b.slots[i] ~= "" and b.slots[i] or nil) end -- AbilityClient draws them
	c.attributes = c.attributes or {}
	c.attributes.Vigor = b.stats.Vigor -- carry weight and breath under water read it there
	-- the crafting book lets one bandage or bag be made without materials
	for _, id in ipairs(C.Perks.OnClient) do set("Card" .. id, P.awake(player, id) or nil) end -- cards that move the player's own body
	for name, a in pairs(C.Jobs.OnClient) do set(a[1], P.jobPerk(player, name) and C.Jobs.Sailing[a[2]] or nil) end
	set("NeverEmpty", P.daily(player, "Never Empty") or nil)
	P.apply(player)
end

-- everything the screens draw. Small: ids and numbers, the texts are on the client.
function P.state(player: Player): Dict?
	local b, account = P.data(player)
	if not b then return nil end
	local cr = R.ratingForXP(b.xp)
	return {
		rating = cr, xp = b.xp, from = R.xpForRating(cr), to = R.xpForRating(math.min(cr + 1, C.Rating.Max)),
		free = b.free, stats = b.stats, locks = b.locks, perks = b.perks, hand = b.hand and b.hand.cards or nil, owed = B.owed(b),
		frozen = b.frozen, marked = b.marked, burned = b.burned, burnsLeft = B.burnsLeft(b), picksLeft = B.picksLeft(b),
		abilities = b.abilities, abilityHand = b.abilityHand and b.abilityHand.cards or nil, slots = b.slots,
		jobXP = account.xp, jobPerks = account.perks, echoes = account.echoes,
		respec = B.refundPrice(cr),
	}
end
local function send(player: Player, news: Dict?) push(player, "Progress", P.state(player), news) end

-- hands that are owed are dealt at once and saved, so nobody can leave to be dealt better ones
local function deal(b: any, account: any)
	local jobs = jobLevels(account)
	B.passed(b, jobs)
	B.deal(b, jobs, rng)
	B.dealAbilities(b, jobs, rng)
end

-- a slot starts. The jobs of the account take the place of the old per-character ones, in the tables
-- SkillService (c.skills.xp) and CraftService (c.craft.xp) already work with.
function P.onPlay(player: Player, c: any)
	local b, account = P.data(player)
	if not b then return end
	c.skills = c.skills or { weapons = {} }
	craft().data(player).xp = account.xp
	c.skills.xp = account.xp
	if next(b.passed) == nil then B.passed(b, jobLevels(account), true) end
	deal(b, account)
	P.publish(player)
	send(player)
end

-- the ring has shattered: the character is gone, the jobs stay, a far-travelled one leaves an Echo
function P.onLost(player: Player, c: any)
	local account = api.account(player)
	if account and c.build and B.lose(account, c.build, tostring(c.created or c.name)) then
		api.notify(player, "An Echo stays behind. Your next life learns to fight faster.")
	end
end

---------------------------------------------------------------------------
-- Growing
---------------------------------------------------------------------------
-- trading blows with an enemy of the world: for a while, stamina and mana spent count toward stats
function P.fight(player: Player) fights[player] = os.clock() + C.Use.InFight end
function P.inFight(player: Player): boolean return (fights[player] or 0) > os.clock() end

function P.use(player: Player, name: string, weight: number)
	local b = P.data(player)
	local id = R.stat(name)
	if b and id then B.use(b, id, weight) end
end

-- combat XP. The stats behind it are told apart by P.use, before this.
function P.award(player: Player, amount: number): number
	local b, account = P.data(player)
	if not b or not (amount > 0) then return 0 end
	if P.awake(player, "LightPurse") then amount *= (player:GetAttribute("Gold") or 0) < C.Perks.LightPurse.under and C.Perks.LightPurse.more or C.Perks.LightPurse.less end
	local before: any = table.clone(b.stats)
	local gained = B.gain(b, amount, account)
	if gained > 0 then
		deal(b, account)
		P.publish(player)
		if api.sync then api.sync(player) end -- the carry limit
		local marks = {}
		for _, id in ipairs(C.Stats.Order) do
			for _, at in ipairs(C.Stats.Marks) do
				if before[id] < at and b.stats[id] >= at then table.insert(marks, { id, at }) end
			end
		end
		send(player, { level = R.ratingForXP(b.xp), marks = marks })
	end
	return amount
end

-- a job rose (SkillService, CraftService): its cards may join the deck
function P.jobChanged(player: Player)
	local b, account = P.data(player)
	if not b then return end
	deal(b, account)
	P.publish(player)
	send(player)
end

---------------------------------------------------------------------------
-- What a player may ask for. Everything is checked here; the client only shows.
---------------------------------------------------------------------------
local function idle(player: Player): boolean
	local state = player.Character and player.Character:GetAttribute("CombatState")
	return (state == nil or state == "idle") and not P.inFight(player)
end
local BUSY = "Not while fighting."

local function atShrine(player: Player): boolean
	local shrines = CollectionService:GetTagged(C.Respec.ShrineTag)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if #shrines == 0 then return true end
	if not root then return false end
	for _, s in ipairs(shrines :: { any }) do
		if s:IsA("BasePart") and (s.Position - root.Position).Magnitude <= C.Respec.Range then return true end
	end
	return false
end

local actions: { [string]: (Player, any, any, any, any) -> ...any } = {}
function actions.place(_, b, _, wanted) return B.allocate(b, wanted) end
function actions.lock(_, b, _, how)
	if type(how) ~= "table" then return false end
	return B.lock(b, how[1], how[2])
end
function actions.keep(_, b, _, id) return B.keep(b, id) end
function actions.freeze(_, b, _, id) return B.freeze(b, id) end
function actions.burn(_, b, _, id) return B.burn(b, id) end
function actions.mark(_, b, _, id) return B.mark(b, id) end
function actions.pick(_, b, account, id) return B.pick(b, id, jobLevels(account)) end
function actions.keepAbility(_, b, _, id) return B.keepAbility(b, id) end
function actions.equip(player, b, _, how)
	if type(how) ~= "table" then return false end
	if not idle(player) then
		-- Turn the Page: one spell for another, once in a fight
		local function spell(id: any): boolean return type(id) == "string" and R.Abilities.ById[id] ~= nil and R.Abilities.ById[id].magic == true end
		local slot, id = how[1], how[2]
		if not (type(slot) == "number" and spell(b.slots[slot]) and spell(id) and table.find(b.abilities, id) and not table.find(b.slots, id)) then return false, BUSY end
		local cards = require(ServerScriptService:WaitForChild("CardEffects")) :: any
		local turning = cards.turnPage(player, function()
			if P.data(player) ~= b or not B.equip(b, slot, id) then return end
			P.publish(player)
			send(player)
		end)
		return false, turning and "The page turns." or BUSY
	end
	return B.equip(b, how[1], how[2])
end
function actions.jobPerk(_, _, account, how)
	if type(how) ~= "table" then return false end
	return B.chooseJobPerk(account, jobLevels(account), how[1], how[2], how[3])
end
function actions.respec(player, b, _, id)
	if not idle(player) then return false, BUSY end
	if not atShrine(player) then return false, "Stand at a shrine." end
	if type(id) ~= "string" or (b.stats[id] or 0) <= 0 then return false end
	local price = B.refundPrice(R.ratingForXP(b.xp))
	if not craft().spendGold(player, price) then return false, ("It costs %d gold."):format(price) end
	B.refund(b, id)
	return true
end

function P.handles(action: any): boolean return action == "progress" or action == "group" or action == "gear" or (type(action) == "string" and actions[action] ~= nil) end

-- returns ok, message, state
local function groups(): any return require(ServerScriptService:WaitForChild("GroupService")) end -- asked for late: it needs the combat modules
local function gear(): any return require(ServerScriptService:WaitForChild("GearService")) end
function P.request(player: Player, action: string, a: any): (boolean, string?, Dict?)
	if action == "group" then return groups().request(player, a) end
	if action == "gear" then return gear().request(player, a) end
	local b, account = P.data(player)
	if not b then return false, nil, nil end
	if action == "progress" then return true, nil, P.state(player) end
	local ok, msg = actions[action](player, b, account, a)
	if ok then
		deal(b, account)
		P.publish(player)
		if api.sync and (action == "place" or action == "respec" or action == "keep" or action == "pick" or action == "jobPerk") then api.sync(player) end
	end
	return ok, msg, P.state(player)
end

---------------------------------------------------------------------------
-- Admin (F2) and tests: every card, ability, stat and job perk can be set by hand
---------------------------------------------------------------------------
local function toggle(list: { string }, id: string)
	local at = table.find(list, id)
	if at then table.remove(list, at) else table.insert(list, id) end
end
function P.admin(player: Player, op: string, a: any): (boolean, string)
	local b, account, c = P.data(player)
	if not b then return false, "Play a character first." end
	a = type(a) == "table" and a or {}
	if op == "group" then return groups().admin(player, a.how) end
	if op == "gear" then return gear().admin(player, a.how) end
	local n = tonumber(a.level)
	local whole = n and n == n and math.floor(n) or nil
	local msg
	if op == "rating" and whole then
		-- a real character of that rating: its points are there to place
		local cr = math.clamp(whole, 1, C.Rating.Max)
		b.xp = R.xpForRating(cr)
		b.free = math.max(0, R.pointsAt(cr) - R.spent(b.stats))
		msg = ("Combat Rating %d, %d points to place."):format(cr, b.free)
	elseif op == "stat" and whole and b.stats[a.id] then
		b.stats[a.id] = math.clamp(whole, 0, C.Stats.Devoted)
		msg = ("%s is %d."):format(a.id, b.stats[a.id])
	elseif op == "points" and whole then
		b.free = math.clamp(whole, 0, 1000)
		msg = ("%d points to place."):format(b.free)
	elseif op == "xp" and whole then
		P.award(player, math.clamp(whole, 1, 1e7))
		msg = ("%d combat XP."):format(whole)
	elseif op == "perk" and R.Perks.ById[a.id] then
		toggle(b.perks, a.id)
		msg = R.Perks.ById[a.id].name .. (table.find(b.perks, a.id) and " is yours." or " is gone.")
	elseif op == "ability" and R.Abilities.ById[a.id] then
		toggle(b.abilities, a.id)
		for i, id in ipairs(b.slots) do if id == a.id then b.slots[i] = "" end end
		msg = R.Abilities.ById[a.id].name .. (table.find(b.abilities, a.id) and " is learned." or " is forgotten.")
	elseif op == "hand" then -- one more hand than the rating gives
		b.hand = nil
		b.hands = R.handsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of cards is waiting."
	elseif op == "abilityHand" then
		b.abilityHand = nil
		b.abilityHands = R.abilityHandsDue(R.ratingForXP(b.xp)) - 1
		msg = "A hand of abilities is waiting."
	elseif op == "refill" then
		b.burned, b.picks = {}, 0
		msg = "Burns and picks are back."
	elseif op == "jobPerks" then
		account.perks, account.daily = {}, {}
		msg = "Job perks can be chosen again."
	elseif op == "echoes" and whole then
		account.echoes = math.clamp(whole, 0, C.Rating.Echo.Most)
		msg = ("%d Echoes."):format(account.echoes)
	elseif op == "all" then
		for _, id in ipairs(C.Stats.Order) do b.stats[id] = a.max == true and C.Stats.Cap or 0 end
		b.xp = R.xpForRating(a.max == true and C.Rating.Max or 1)
		b.free = a.max == true and 0 or C.Rating.StartPoints
		msg = a.max == true and "Every stat is 100." or "Every stat is 0."
	elseif op == "reset" then
		c.build = B.new()
		msg = "A new fighter. Jobs are kept."
	else
		return false, "That can't be set."
	end
	b, account = P.data(player)
	deal(b, account)
	P.publish(player)
	if api.sync then api.sync(player) end
	send(player)
	return true, msg
end

Players.PlayerRemoving:Connect(function(p: Player) fights[p] = nil end)

return P
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionConfig', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: every number of Combat Rating, stats, cards, abilities, jobs and respec. Change balance here, nowhere else.
-- Dependencies: none.
-- Public API: a plain table (see the sections below).

local C = {}

---------------------------------------------------------------------------
-- SAVES
-- The main game and older copies save in "ElysiumProfiles_v1" and cannot read a version 2 save. This file never opens that
-- store. The day the system goes into the main game: set Store to "ElysiumProfiles_v1" THERE. Every save is then converted
-- when it is loaded, and the old one is kept once under the player's key + "_v1".
---------------------------------------------------------------------------
C.Save = { Store = "ElysiumProfiles_Playtest_v2" }

---------------------------------------------------------------------------
-- STATS
---------------------------------------------------------------------------
C.Stats = {
	Order = { "Light", "Medium", "Heavy", "Ranged", "Strength", "Dexterity", "Endurance", "Vigor", "Attunement", "Intelligence", "Willpower" },
	Groups = {
		{ name = "Weapons", stats = { "Light", "Medium", "Heavy", "Ranged" } },
		{ name = "Body", stats = { "Strength", "Dexterity", "Endurance", "Vigor" } },
		{ name = "Mind", stats = { "Attunement", "Intelligence", "Willpower" } },
	},
	-- names other scripts used before this system: they keep working
	Alias = { Magic = "Attunement" },
	Text = {
		Light = "Light weapons deal more damage.",
		Medium = "Medium weapons deal more damage.",
		Heavy = "Heavy weapons deal more damage.",
		Ranged = "Bows deal more damage.",
		Strength = "Heavy and medium weapons hit harder, and you carry more.",
		Dexterity = "Light and medium weapons hit harder, and you run a little faster.",
		Endurance = "More stamina, and you hold your ground.",
		Vigor = "More health, and you carry a little more.",
		Attunement = "Your spells are stronger.",
		Intelligence = "More mana, and it returns faster.",
		Willpower = "It does not say.",
	},
	Soft = 75, -- points above this cost 2 each
	Cap = 100, -- one stat, and only one, may go past this (devotion); points above it cost 3
	Devoted = 150,
	DevotionLimit = 50, -- once devoted, cards asking for more than this in another stat fall asleep
	Marks = { 25, 50, 75, 100, 125 }, -- passing one puts its new cards in the next hand
	-- per point: percent, or units for Health / Stamina / Mana (the bases are 100)
	Per = {
		Class = 0.3, Main = 0.3, Half = 0.15, -- weapon class, its stat, and the two halves of a medium weapon
		FistStrength = 0.36, FistDexterity = 0.24,
		Spell = 0.9, SpellMetal = 0.6, SpellEffect = 0.45, -- spell damage; the magic share of a silver blade; heals and shields
		Health = 0.4, Stamina = 0.5, Mana = 1, ManaReturn = 0.5,
		Carry = 0.25, Run = 0.04, Resist = 0.3,
	},
	Base = { Health = 100, Stamina = 100, Mana = 100 },
	PvPDamage = 0.5, -- damage from stats and cards counts this much against players
	-- who fights with what: weapon class -> the stats that carry its second half
	Support = { Light = { Dexterity = 0.3 }, Medium = { Strength = 0.15, Dexterity = 0.15 }, Heavy = { Strength = 0.3 }, Ranged = { Dexterity = 0.3 } },
}

---------------------------------------------------------------------------
-- COMBAT RATING
-- Time to a rating (design): hours = Linear * (CR - 1) + Square * (CR - 1)^2, so 4.4 h to 50 and 25 h to 150.
-- XP a rating needs = those hours x what a fighter of that rating earns in an hour (XPPerHour, a model:
-- 12 damage per second for 40 % of the hour at 0.4 XP per damage, on creatures worth more as they get harder).
---------------------------------------------------------------------------
C.Rating = {
	Max = 150,
	Hours = { Linear = 0.0517, Square = 0.000783 },
	XPPerHour = { Base = 7000, PerLevel = 200, Max = 19000 },
	StartPoints = 15,
	FreePoints = 1, UsePoints = 2, -- a level gives one point to place and two to what you fought with
	HeldMost = 2, -- waits when everything you used is locked
	CreatureScale = 2 / 3, -- creature levels run to about 100, Combat Rating to 150
	Echo = { From = 75, Bonus = 0.25, Most = 4 }, -- a lost character of this rating speeds up the next ones
}

-- What a deed is worth to the stat behind it. It only decides where the two points go, never how fast you level.
C.Use = {
	Class = 1, Heavy = 0.6, Light = 0.5, -- per XP of a hit: the weapon class, then Strength (heavy blows) or Dexterity (light ones)
	Spell = 1, Taken = 0.4, Stamina = 0.14, Mana = 0.2, -- per XP of a spell; per health lost, stamina and mana spent
	Dodge = 3, GuardBreak = 6, LastQuarter = 0.4, -- a dodge, a guard broken, per health of a foe beaten while under a quarter health
	InFight = 12, -- seconds after trading blows with an enemy of the world that count as a fight
}

---------------------------------------------------------------------------
-- PERK CARDS
---------------------------------------------------------------------------
C.Perks = {
	-- a hand every 5 ratings to 50, then every 10
	Every = 5, Until = 50, Then = 10,
	Hand = 3, FourthAt = 30, FifthAt = 75, -- Willpower
	Weight = { Common = 10, Rare = 7, Legendary = 2 },
	Legendaries = 2,
	FreezeFrom = 20,
	BurnFrom = 40, Burns = 3, MoreBurns = 3, -- the second three come with the fifth card
	Pick = { 75, 150 }, -- at these ratings one hand may be answered with any card you qualify for
	MarkWithin = 3, -- a marked card comes within this many hands once you qualify
	JobMarks = { 25, 50, 75, 93 },
	-- small stat bonuses: how much of each one point buys, and the most points of one kind
	Point = { Health = 1, Stamina = 2, Mana = 4, Poise = 2, Carry = 2, Light = 1, Medium = 1, Heavy = 1, Ranged = 1, Spell = 1, Resist = 2, Healing = 2, StaminaReturn = 2, ManaReturn = 2 },
	PointsMost = 15,
	-- cards whose main effect works in a fight already (their small bonus always does)
	ManaSooner = 0.3, -- Clear Mind, seconds
	WalkItOff = 0.5, TravellersPack = 1.1, DeepLungs = 1.5, IronMantle = 1, BareChest = 15, -- wounds close in half the time, load before you slow down, breath, poise for each piece of plate and without a chestpiece
	Weathered = 0.5, PreyMost = 10,
	Sight = { fill = 0.86, tag = 60, most = 12, step = 0.35, steps = 48, stepSize = 0.7, tone = "rbxasset://sounds/electronicpingshort.wav", volume = 0.18, speed = 0.5 }, -- what CardClient draws: outlines, names, footprints; the tone of Canary
	OnClient = { "KeepTheSpeed", "SecondHandhold", "TwiceInTheAir", "CloakOnTheWind", "LookTwice", "FalseSeal", "SwimInIron", "SmithsEye" }, -- published as Card<id>: the player's own movement asks for them
	Move = { keep = 3, reach = 2, dashes = 1, cloak = 3 }, -- seconds a speed is kept, studs a ledge may be missed by, dashes more, seconds a cloak carries
	LightPurse = { under = 100, more = 1.1, less = 0.95 }, -- combat XP by the gold carried
	-- cards you use yourself, with the card key (CardKeyClient, CardDeeds). wait: seconds until the next time
	Key = "Tab", Pad = "ButtonY", PadNext = "DPadRight", -- by place on the keyboard; on a pad together with the left trigger
	Keyed = {
		ComeBackHere = { wait = 0 }, PocketFullOfKnives = { wait = 0.5 }, ShieldThrow = { wait = 12 }, LivingShield = { wait = 25 }, HookAndBlade = { wait = 20 }, RopeAndRider = { wait = 20 },
		LeaveItHanging = { wait = 0 }, BorrowedSpell = { wait = 40 }, TwoHandsOneSeal = { wait = 0 }, SayItAloud = { wait = 120 }, CleanSlate = { wait = 30 }, OldFriend = { wait = 0 },
		SmokeFlower = { wait = 40 }, FireWater = { wait = 30 }, GoodSnare = { wait = 0 }, TheLongHunt = { wait = 180 }, TheCloakStays = { wait = 45 }, TheKindestTheft = { wait = 0 },
		TheCalm = { wait = 90 }, RingOfRoots = { wait = 60 }, HarvestHome = { wait = 180 }, MoonOnAHook = { wait = 60 }, Counterweight = { wait = 45 },
		SafetyLine = { wait = 120 },
		BattleCry = { wait = 45 }, PointThemOut = { wait = 60 }, UpYouGo = { wait = 8 }, Patchwork = { wait = 30 },
	} :: { [string]: { wait: number } },
	Working = {
		QuickHands = true, QuickerStill = true, ComeBackHere = true, PocketFullOfKnives = true, PommelStrike = true, PastTheLimit = true, DragTheIron = true, LeaveItHanging = true,
		BeltGrab = true, SendThemBack = true, LivingShield = true, HookAndBlade = true, SoftFeet = true, FalseSeal = true, CleanSlate = true, TurnThePage = true, BiteTheTongue = true,
		SayItAloud = true, LookTwice = true, UnderTheGuard = true, TheKnifeSaysIt = true, FallingStar = true, FullLoad = true, RopeAndRider = true, BorrowedSpell = true,
		ShieldThrow = true, LanceArm = true, TurnWithIt = true, OldFriend = true, LateMedicine = true, SmokeFlower = true, FireWater = true, GoodSnare = true,
		TheLongHunt = true, TheCloakStays = true, TheKindestTheft = true, TwoHandsOneSeal = true, TheCalm = true, RingOfRoots = true, HarvestHome = true, MoonOnAHook = true, Counterweight = true,
		NeverAlone = true, BadCompany = true, LastOneUp = true, LoneWolf = true, BattleCry = true, PointThemOut = true, TradingPlaces = true, BehindYou = true, SharedBurden = true, InOneVoice = true, UpYouGo = true,
		CutToFit = true, TwiceFolded = true, FreshFromTheFire = true, RingingSteel = true, SmithsEye = true, LooseRivet = true, BackToTheFire = true, Patchwork = true, HiddenPocket = true, HammerAndAnvil = true, -- GearService, GearCards
		SafetyLine = true, FirstAboard = true, SingThemOn = true, UsedToTheDeep = true, SwimInIron = true, WhereItSank = true,
		ToughStart = true, Finisher = true, Grudge = true, LastCrack = true, KnuckleTap = true, Hamstring = true, DrawnIsStruck = true, BleedingEdge = true,
		CloseQuarters = true, OffBalance = true, SevenSmallWounds = true, HeldBack = true, NowhereToRun = true, WideBerth = true, ChangeOfMind = true, SteelRhythm = true,
		TheBind = true, SameAgain = true, OldAcquaintance = true, Riposte = true, AnswerInKind = true, ChangeOfStance = true, LeanOnIt = true, TreeFeller = true,
		Momentum = true, Shieldbreaker = true, SplitTheShield = true, Grip = true, HeavyHitter = true, CrushingWeight = true, ShoulderFirst = true, Untouched = true,
		FreeStep = true, Rooted = true, ThreeStepsBack = true, SecondWind = true, ThirdWind = true, QuickRecovery = true, EmptyLungs = true, NotYet = true,
		MovingWall = true, BloodUp = true, PaidBack = true, SecondBreath = true, Clotting = true, LongGoodbye = true, ClearMind = true, HoldFast = true,
		Unmoved = true, StillUnmoved = true, Again = true, OnlyPushed = true, Spellblade = true, WeightOfTheSwing = true, Duellist = true, WardensStance = true,
		DancingGuard = true, BaitTaken = true, GlassEdge = true, LightPurse = true, NoGuard = true, AllIn = true, SlowToAnger = true, ColdShoulder = true,
		BackOnYourFeet = true, KipUp = true, WrongBeat = true, LastWord = true, WaitForIt = true, NeverRushed = true, ThreeGoodCuts = true, BellRinger = true,
		SlowBlood = true, WhatTheTideOwes = true, HeartOfTheMountain = true, ItSaidNo = true, FractureLine = true, TearFree = true, IronMantle = true, BareChest = true,
		SteadyLight = true, CleanLight = true, Kindling = true, Undertow = true, OffYourFeet = true, SpreadingFire = true, StruckTwice = true, FireWithFire = true,
		BorrowTheRain = true, GlassShield = true, UnfinishedSign = true, SecondSignature = true, RingOfSigns = true, RunningOver = true, TrainOfThought = true, WalkingWord = true,
		PayInRed = true, Overdraw = true, OneSong = true, BurningLow = true, ShorterBreath = true, CutTheWord = true, LightningInTheHeel = true, BurnItShut = true,
		WalkItOff = true, TravellersPack = true, DeepLungs = true,
		FieldDressing = true, SteadyHands = true, BeneathYou = true, ThickSkin = true, ScarTissue = true, StubbornBones = true, Weathered = true, LoudHeart = true,
		StareItDown = true, FieldButcher = true, KnowYourPrey = true, WarmShapes = true, OffTheWall = true, EmptySaddle = true, KeepTheSpeed = true, SecondHandhold = true,
		TwiceInTheAir = true, CloakOnTheWind = true, TheMeasure = true, QuickSwap = true, LetItFall = true, Aftershock = true, RedIron = true, StoneSense = true,
		StrikeTheSeam = true, Canary = true, BattleReader = true, LongGame = true, MarginNotes = true, ToldYouSo = true, RedThread = true, FollowTheRed = true,
	} :: { [string]: boolean },
}

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
C.Abilities = {
	First = 2, Every = 12, Last = 144, -- draws at Combat Rating 2, then 12, 24 ... 144
	Hand = 3, FirstAsks = 5, -- the first hand ignores requirements up to this
	SecondSchool = 60, -- Attunement
	LevelEvery = 20, Levels = 5,
	Schools = { Fire = true, Storm = true, Sea = true, Holy = true, Blood = true, Nature = true, Death = true, Force = true, Ash = true },
	Open = { Mend = true }, -- taught to every school
	Slots = { "CU", "CU", "CU", "M", "S", "CUMS" },
	SlotNames = { "Combat", "Combat", "Combat", "Movement", "Support", "Any" },
	KindNames = { C = "Combat", M = "Movement", S = "Support", U = "Special" },
	Castable = {} :: { [string]: boolean }, -- abilities that can already be used (filled below)
	Cast = { -- seconds and studs unless it says otherwise
		Least = 0.3, Full = 0.9, HoldFor = 2, Perfect = 0.12, PerfectSaves = 0.25, -- a spell: earliest release, fully charged, how long it can be kept, releasing on the ring
		SetBack = 0.3, DropCost = 10, -- a light hit; the stamina it costs to give up a charge
		ChargeWalk = 0.7, SignWalk = 0.5, BlowWalk = 0.4, -- shares of walk speed
		WaitSpell = 1.2, WaitBlow = 0.35, -- how long a key pressed during a swing or a dodge is kept
		ParryFrames = 10, ParryFramesNext = 8, -- agreed with the combat thread: 0.17 s, and 0.13 s for the later blows of one ability
		Near = 12, ReachSpeed = 20, LongerMost = 0.5, BackAfter = 0.6, -- a parried caster this near is held until the parrier can reach them; from further away a thrown spell flies back
		Stay = 0.25, MissedGrab = 0.8, GrabAgain = 8, StaggerPoise = 22,
		Aim = 0.7, Body = 1.5, Tall = 8, Follow = 1.25, -- how straight you must look (dot), a body's radius, height of what hits around a point, how far past its range a thrown thing still arrives (factor)
		FriendAfter = 30, Remember = 12, PerLevel = 0.08, GodlessTakes = 0.8,
		Shields = { Gladius = true, Hoplite = true, VikingAxe = true }, -- weapons whose guard is a shield
		Cards = { -- what perk cards do to spells
			OffYourFeet = 0.5, Undertow = 6, UnfinishedSign = { within = 4, less = 0.3 }, SecondSignature = 0.15, BorrowTheRain = 0.15, RingOfSigns = { most = 5, each = 0.04 },
			GlassShield = { damage = 10, studs = 8 }, RunningOver = 10, TrainOfThought = 20, PayInRed = { below = 0.4, health = 5 }, Overdraw = 2, -- mana for one health
			OneSong = { cost = 0.4, cooldown = 0.3 }, BurningLow = { more = 0.15, less = 0.05 }, ShorterBreath = 1, CutTheWord = 3,
			LightningInTheHeel = { within = 3, damage = 8, studs = 3 }, BurnItShut = 5,
		},
		ShowRange = 160, MostZones = 40, Slowly = 0.1, Requests = 12, RequestsPerSecond = 8,
	},
	Keys = { "Z", "V", "G", "LeftAlt", "X", "U" }, -- by place on the keyboard (C slides, Y throws the hook). X stays Mend while the support slot is empty
	Pads = { "ButtonX", "ButtonB", "ButtonR1", "ButtonA", "ButtonR3", "ButtonL1" }, -- together with the left trigger; R3 alone
	PadNames = { "LT X", "LT B", "LT RB", "LT A", "R3", "LT LB" },
}

---------------------------------------------------------------------------
-- JOBS (shared by all characters of a player)
---------------------------------------------------------------------------
C.Jobs = {
	Live = { Mining = true, Smithing = true, Hunting = true, Crafting = true, Alchemy = true, Sailing = true }, -- the jobs that give XP today; only their cards are in the deck
	Max = 100,
	Echoes = 4,
	-- the job perks that do something today (JobPerkService); the screens say "Comes later" on every other one
	Working = {
		["Good Basket"] = true, ["Follow the Vein"] = true, ["First Light"] = true,
		["Warm Hammer"] = true, ["Full Furnace"] = true, ["Coal Saver"] = true, ["Steady Grade"] = true,
		["Nothing Wasted"] = true, ["Light Bundle"] = true,
		["Many Hands"] = true, ["Never Empty"] = true,
		["Tool Maker"] = true, ["Signature"] = true, ["Nothing Lost"] = true, ["Straight Seam"] = true, ["Made to Measure"] = true, -- GearService
		["Gentle Fingers"] = true, ["Regrowth"] = true, ["Garden of One"] = true,
		["Trim Sails"] = true, ["Good Pay"] = true, ["Slow Breath"] = true, ["Sharp Glass"] = true, ["Lift Bag"] = true, ["Pearl Hand"] = true, ["Wreck Rights"] = true,
	},
	OnClient = { ["Sharp Glass"] = { "SharpGlass", "SharpGlass" }, ["Good Pay"] = { "GoodPay", "GoodPay" } }, -- published as a player attribute with a number of Sailing below: the player's own screen asks
	Sailing = { -- SailingJob. XP is meant to reach level 100 in about 80 hours
		Ships = { 1, 15, 35, 55, 75 }, Depths = { 1, 20, 45, 70 }, -- the levels from which a ship of that tier, or water that deep, teaches its full worth
		Voyage = { 0.12, 0.25, 0.55, 1.05, 2.4 }, -- XP for each stud between two piers, by the ship's tier
		VoyageFrom = 1500, Rough = 0.5, Serve = 30, -- studs; deep water and night add up to this share; seconds aboard before a hand has a part
		Sunk = { 400, 1500, 5000, 10000, 18000 }, Beast = { 1500, 4000, 9000, 16000, 25000 }, -- a ship sunk, a leviathan slain
		Again = 0.75, Least = 0.2, Rest = 7200, -- the same class pays this share less each time, never under Least, until Rest seconds without one
		Finds = { 120, 450, 1200, 2600 }, Page = 300, -- one find, by depth; a new harbour or a new sea
		TrimSails = 1.1, GoodPay = 0.8, SlowBreath = 1.15, SharpGlass = 1.25,
		LiftBag = { weight = 6, full = 0.9 }, -- finds this heavy go up by themselves, and everything that floats once the pack is this full
		PearlHand = { chance = 1 / 8, shells = { clam = "SeaPearl", dark_clam = "BlackPearl" } },
		SingThemOn = 0.6, FirstAboard = { time = 6, less = 0.1, every = 20 }, Rope = 60, UsedToTheDeep = 1.3, WhereItSank = 300,
		Look = 5, LookEvery = 5, -- seconds between two looks for wrecks (a swimmer), beats between two (a ship)
		Wrecks = { iron = true, oak = true, copper = true, cask = true, bell = true, chest = true }, -- a site with one of these is a wreck
		MarkFor = 1200, MarkNear = 60, -- seconds the mark of Wreck Rights stays, studs at which it goes
	},
	Day = 86400, -- seconds in "once a day"; a day starts at midnight UTC
	Perks = {
		OreWeight = 0.85, GameWeight = 0.75, -- Good Basket; Light Bundle
		CritOre = 1, -- Double Strike: ore for each critical hit
		FurnaceTime = 0.7, Coal = 0.25, -- Full Furnace; Coal Saver: chance to get each piece of coal back
		BandagesAtOnce = 5, FreeKinds = { Bandages = true, Bags = true }, -- Many Hands; Never Empty: recipe categories
		PickTwice = 0.2, PickAgain = 2, Regrow = 0.7, -- Gentle Fingers: chance, seconds until it stands again; Regrowth
		SeamReach = 7, SeenVeins = 6, -- Strike the Seam (studs), Stone Sense (outlines at once)
		VeinShown = 90, VeinNear = 14, -- Follow the Vein: seconds the mark stays, studs at which it goes
	},
}

---------------------------------------------------------------------------
-- RESPEC
---------------------------------------------------------------------------
C.Respec = {
	Points = 10, -- given back at a time
	GoldBase = 20, GoldPerRating = 4,
	-- parts tagged with this are the shrines; while the world has none, it works anywhere out of a fight
	ShrineTag = "RespecShrine", Range = 14,
}

-- the same list as AbilityDeeds (tests compare them)
for id in string.gmatch([[
	EmberBolt TongueOfFire BurntPath HotEdge ItFollowsYou Backdraft SwallowFire Kiln NothingLeftToBurn HangingBolt StaticStep ThirdStrike GroundingPin Fork Clap
	EyeOfTheStorm LateVerdict BurstMain Breaker RideTheSwell SaltInTheWound DeepWater SeaWall Squeeze ThreeFathoms TheSeaStandsUp Mend FirstLink StandHere Hoist
	BoundTogether Smite VowOfPeace FourChains PulledApart RedLash CallItBack OpenVein Scab Leash RedMist SharedWound RedRain EveryDrop PetalCut Briar OnTheWind Pollen
	WaitingBud TurnOfTheSeason RingOfPetals ThousandSmallCuts TheWholeMeadow BlackSplinter ComeApart DeadGround NotQuiteHere Rust BorrowedTime Unravel OldWound TheLastBound
	Shove Aegis GatherStones LongStep Heavier Lift StonesThrow ReturnToSender Down MountainOnYourBack GreyTouch CloakOfAsh WhyGoOn Dull WeightOfYears LongSorrow Colourless
	Viper HeelCut CutTheBreath ReverseGrip RoundTheSide EmptySleeve ThroughAndOut RainOfPoints OneThinLine LongThrust WheelCut BeatAside PassingStep HighGuard Moulinet
	HiltAndEdge ChooseYourEnding EveningCut FellingBlow LowSweep NotMoving DragAndRun SplitTheGround GraveDigger GuardCrusher HammerFall WorldSplitter BodyBlow BullRush
	OneTwoBreak RollWithIt Headbutt Haymaker LiverShot ClinchAndKnee IronJaw FlyingKnee HundredFists LightsOut HipThrow AnklePick CatchTheWrist Suplex ChokeHold
	WallMeetsFace SwingRound FromTheTop Piledriver ThrowTheWorld LongChain ZeroDistance CutTheSpell LeaveItIn KickOffTheAir WhereItWillBe ReelIn JustStrength EveryStepCounts
	EverythingIHave Stomp NearestThing WarShout BreakLoose Overpower ShakeTheEarth SideStep CartwheelKick WallSpring SpinningHeel Flicker PlantYourFeet ShoulderCheck Outlast
	RollingStone Shell Unstoppable Grit ReturnTheFavour WalkThroughIt SecondHeart TooStubborn NameTheWeakness SnareSeal CalledShot MirrorLesson StartOver SteelGaze
	SteadyBreath Refuse GetUp HeavyPresence NotYours BladeAndWord ThrownSign FallingMountain Duel BattleMedic CounterTackle FeatherAndStone SmokeAndTeeth
]], "%a+") do C.Abilities.Castable[id] = true end

-- Paper Cuts asks the limbs for a better chance: only where the limb rules that know it are in the place
do
	local ok, limb = pcall(function(): any return (require :: any)((game:GetService("ReplicatedStorage") :: any).LimbData) end)
	if ok and type(limb) == "table" and limb.woundChance then C.Perks.Working.PaperCuts = true end
end

-- groups of players. Two choices of the game's owner: how many, and how much a blow between friends does
C.Groups = {
	Most = 8,
	Share = { two = 0.25, full = 1 }, -- of damage, poise and wounds: this much in a group of two, in even steps up to a group of Most
	Invite = { time = 30, every = 2, again = 20 }, -- seconds an invitation stands, between two invitations, before the same player can be asked again
	Near = 100, -- studs: players this close stand first in the list
}

return C
]=] })
table.insert(NEW, { path = 'ReplicatedStorage.Progression.ProgressionAdmin', class = 'ModuleScript', source = [=[
--!strict
-- Purpose: the "Fighter" tab of the F2 admin menu: Combat Rating, stats, points, hands, every perk card, every ability, jobs' choices and Echoes.
-- Dependencies: ProgressionRules (decks and stats), the menu's own building blocks (handed in by AdminClient). The server checks and does everything (ProgressionService.admin).
-- Public API: build(parts).

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C

local SHOWN = 24 -- list rows on screen at once

local M = {}

-- parts: { player, list (scrolling frame), row, textBox, label, call, heading }
function M.build(parts: any)
	local player, list, row, textBox = parts.player, parts.list, parts.row, parts.textBox
	local order = 0
	local function nextO(): number order += 1 return order end
	local function ask(op: string, a: any?) return parts.call("Stats", "fighter", { op = op, a = a or {} }) end

	local function number(name: string, note: string, least: number, most: number, read: () -> number, attr: string?, op: string, id: string?)
		local function set(n: number) ask(op, { id = id, level = math.clamp(n, least, most) }) end
		local buttons = {}
		for _, step in ipairs({ -10, -1, 1, 10 }) do
			table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(read() + step) end })
		end
		local r = row(list, name, nil, note, buttons, nextO())
		local box = textBox(r, tostring(least), 60, tostring(read()))
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -228, 0.5, 0)
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n and math.floor(n) ~= read() then set(math.floor(n)) end
			box.Text = tostring(read())
		end)
		if attr then
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(read()) end end)
		end
	end

	row(list, "Everything at once", nil, "RATING AND ALL STATS", {
		{ text = "New fighter", width = 110, onClick = function() ask("reset") end },
		{ text = "All to 100", width = 100, variant = "primary", onClick = function() ask("all", { max = true }) end },
	}, nextO())
	number("Combat Rating", "1 TO " .. C.Rating.Max .. ". ITS POINTS ARE THERE TO PLACE", 1, C.Rating.Max, function() return player:GetAttribute("CombatRating") or 1 end, "CombatRating", "rating")
	local gifts = {}
	for _, n in ipairs({ 100, 1000, 10000 }) do table.insert(gifts, { text = "+" .. n, width = 70, onClick = function() ask("xp", { level = n }) end }) end
	row(list, "Combat XP", nil, "AS IF WON IN A FIGHT", gifts, nextO())
	local points = {}
	for _, n in ipairs({ 0, 10, 50, 200 }) do table.insert(points, { text = tostring(n), width = 48, onClick = function() ask("points", { level = n }) end }) end
	row(list, "Points to place", nil, "SETS HOW MANY ARE WAITING", points, nextO())

	parts.heading("Stats", nextO())
	for _, id in ipairs(C.Stats.Order) do
		number(id, "0 TO " .. C.Stats.Devoted .. ", ANY MIX", 0, C.Stats.Devoted, function()
			local v = player:GetAttribute(id .. "Level") or 1
			return v <= 1 and 0 or v
		end, id .. "Level", "stat", id)
	end

	parts.heading("Cards, abilities, jobs", nextO())
	row(list, "Deal a hand", nil, "FROM WHAT YOUR STATS AND JOBS ALLOW", {
		{ text = "Abilities", width = 90, onClick = function() ask("abilityHand") end },
		{ text = "Perk cards", width = 100, variant = "primary", onClick = function() ask("hand") end },
	}, nextO())
	row(list, "Burns and picks", nil, "BURNED CARDS COME BACK TOO", { { text = "Refill", width = 80, onClick = function() ask("refill") end } }, nextO())
	row(list, "Job perks", nil, "CHOOSE THEM AGAIN", { { text = "Clear", width = 80, onClick = function() ask("jobPerks") end } }, nextO())
	local echoes = {}
	for n = 0, C.Rating.Echo.Most do table.insert(echoes, { text = tostring(n), width = 40, onClick = function() ask("echoes", { level = n }) end }) end
	row(list, "Group", nil, "THE NEAREST DUMMY OR CREATURE JOINS YOU, UP TO " .. C.Groups.Most, {
		{ text = "Joins", width = 70, onClick = function() ask("group", { how = "dummy" }) end },
		{ text = "Leave", width = 70, onClick = function() ask("group", { how = "leave" }) end },
	}, nextO())
	row(list, "Gear", nil, "THE WEAPON IN YOUR HAND BEARS YOUR MARK; WEAR FOR ALL YOU CARRY AND WEAR", {
		{ text = "My mark", width = 84, onClick = function() ask("gear", { how = "mark" }) end },
		{ text = "Worn 80%", width = 90, onClick = function() ask("gear", { how = "wear" }) end },
		{ text = "Whole", width = 70, onClick = function() ask("gear", { how = "mend" }) end },
	}, nextO())
	row(list, "Echoes", nil, "LOST LIVES THAT SPEED UP THIS ONE", echoes, nextO())

	-- every card and ability, found by name
	local finder = row(list, "Find a card or ability", nil, "NAME, GROUP OR RARITY. GIVE AND TAKE", {}, nextO())
	local box = textBox(finder, "Type a name", 240, "")
	box.AnchorPoint = Vector2.new(1, 0.5)
	box.Position = UDim2.new(1, -8, 0.5, 0)
	local all: { any } = {}
	for _, c in ipairs(R.Perks.List) do table.insert(all, { op = "perk", id = c.id, name = c.name, note = ("CARD · %s · %s"):format(c.group, c.rarity) }) end
	for _, a in ipairs(R.Abilities.List) do table.insert(all, { op = "ability", id = a.id, name = a.name, note = ("ABILITY · %s"):format(a.group) }) end
	for _, e in ipairs(all) do e.find = (e.name .. " " .. e.note):lower() end
	local shown: { GuiObject } = {}
	local first = order
	local function search()
		for _, r in ipairs(shown) do r:Destroy() end
		table.clear(shown)
		local want = box.Text:lower()
		for _, e in ipairs(all) do
			if #shown >= SHOWN then break end
			if want == "" or e.find:find(want, 1, true) then
				table.insert(shown, row(list, e.name, nil, e.note:upper(), { { text = "Give / take", width = 100, onClick = function() ask(e.op, { id = e.id }) end } }, first + 1 + #shown))
			end
		end
	end
	box:GetPropertyChangedSignal("Text"):Connect(search)
	search()
end

return M
]=] })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
local function packList(list)
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
local function packList(list)
]=] }, { [=[
out[i] = s and { id = s.id, count = s.count, dur = s.dur } or 0 end -- [ElysiumCraft] tool wear]=], [=[
out[i] = s and PIECE.copy(s) or 0 end -- [ElysiumCraft] tool wear [ElysiumGear]]=] }, { [=[
and { id = s.id, count = s.count, dur = tonumber(s.dur) } or false -- [ElysiumCraft]]=], [=[
and PIECE.copy(s) or false -- [ElysiumCraft] [ElysiumGear]]=] }, { [=[
local function carry(c, player)
]=], [=[
local GEAR = require(game:GetService("ServerScriptService"):WaitForChild("GearService")) -- [ElysiumGear]
local function carry(c, player)
	local lighter = GEAR.lighter(player) -- [ElysiumGear]
]=] }, { [=[
* share(s.id, def) -- [ElysiumJobPerks]
]=], [=[
* share(s.id, def) * lighter(s, def) -- [ElysiumJobPerks] [ElysiumGear]
]=] }, { [=[
	load += EQUIP.load(c) -- [ElysiumEquip] worn gear
]=], [=[
	load += EQUIP.load(c, GEAR.wornLighter(player, c)) -- [ElysiumEquip] worn gear [ElysiumGear]
]=] }, { [=[
	local load, capacity = carry(c)
]=], [=[
	GEAR.publish(player) -- [ElysiumGear]
	local load, capacity = carry(c, player)
]=] }, { [=[
		if s and not s.dur and math.random() < ITEMS.DeathLoss.Chance then]=], [=[
		if s and not s.dur and not GEAR.pocketed(player, c, s) and math.random() < ITEMS.DeathLoss.Chance then]=] }, { [=[
			table.insert(lost, { id = s.id, count = s.count })
]=], [=[
			table.insert(lost, PIECE.copy(s)) -- [ElysiumGear]
]=] }, { [=[
EQUIP.init({ current = current, sync = sync, notify = notify })
]=], [=[
EQUIP.init({ current = current, sync = sync, notify = notify })
GEAR.init({ current = current, sync = sync, notify = notify, refresh = EQUIP.refresh }) -- [ElysiumGear]
]=] }, { [=[
			if left > 0 and s and s.id == id then
]=], [=[
			if left > 0 and s and s.id == id and not PIECE.named(s) then -- [ElysiumGear] a piece with its own name is never used up
]=] }, { [=[
			if s and s.id == id then total += s.count end
]=], [=[
			if s and s.id == id and not PIECE.named(s) then total += s.count end -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.LootService', hunks = { { [=[
local LootService = {}
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) :: any -- [ElysiumGear]
local LootService = {}
]=] }, { [=[
type Slot = { id: string, count: number, dur: number? }]=], [=[
type Slot = { id: string, count: number, dur: number?, mk: any?, wear: number? } -- [ElysiumGear]]=] }, { [=[
list[i] = { id = s.id, count = s.count, dur = s.dur } end
]=], [=[
list[i] = PIECE.copy(s) end -- [ElysiumGear]
]=] }, { [=[
inv.bag[i] = { id = s.id, count = n, dur = s.dur }
]=], [=[
inv.bag[i] = { id = s.id, count = n, dur = s.dur, mk = s.mk, wear = s.wear } -- [ElysiumGear]
]=] }, { [=[
table.insert(clean, { id = s.id, count = math.floor(s.count), dur = s.dur })
]=], [=[
table.insert(clean, { id = s.id, count = math.floor(s.count), dur = s.dur, mk = s.mk, wear = s.wear }) -- [ElysiumGear]
]=] }, { [=[
	local entry: Slot = { id = s.id, count = n, dur = s.dur }
]=], [=[
	local entry: Slot = { id = s.id, count = n, dur = s.dur, mk = s.mk, wear = s.wear } -- [ElysiumGear]
]=] }, { [=[
			list[index] = { id = entry.id, count = n, dur = entry.dur }
]=], [=[
			list[index] = { id = entry.id, count = n, dur = entry.dur, mk = entry.mk, wear = entry.wear } -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.EquipmentService', hunks = { { [=[
function S.load(c)
]=], [=[
function S.load(c, lighter) -- [ElysiumGear] lighter: what some worn pieces weigh less on their owner
]=] }, { [=[
	return EQ.weight(c.equipment) * CFG.WornWeightFactor
]=], [=[
	return (EQ.weight(c.equipment) - (lighter or 0)) * CFG.WornWeightFactor
]=] }, { [=[
local function changed(player)
	applyToCharacter(player)
	api.sync(player) -- inventory (pack and carry weight)
	S.sync(player)
end
]=], [=[
local function changed(player)
	applyToCharacter(player)
	api.sync(player) -- inventory (pack and carry weight)
	S.sync(player)
end
function S.refresh(player) -- [ElysiumGear] a worn piece changed, not its look: nothing is dressed anew
	local c, char = api.current(player), player.Character
	if not c then return end
	ensure(c)
	if char then for k, v in pairs(totals(c)) do char:SetAttribute("Gear" .. k, v) end end
	api.sync(player)
	S.sync(player)
end
]=] }, { [=[
	c.equipment[target] = { id = s.id }
	list[i] = old and { id = old.id, count = 1 } or false
]=], [=[
	c.equipment[target] = { id = s.id, mk = s.mk, wear = s.wear } -- [ElysiumGear]
	list[i] = old and { id = old.id, count = 1, mk = old.mk, wear = old.wear } or false
]=] }, { [=[
				list[i] = { id = e.id, count = 1 }
]=], [=[
				list[i] = { id = e.id, count = 1, mk = e.mk, wear = e.wear } -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.EquipmentData', hunks = { { [=[
function E.totals(equipment)
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
function E.totals(equipment)
]=] }, { [=[
		if def and def.stats then
			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + v end
]=], [=[
		if def and def.stats then
			local left = PIECE.strength(worn and worn.wear) -- [ElysiumGear] worn gear gives less
			for k, v in pairs(def.stats) do t[k] = (t[k] or 0) + (v > 0 and v * left or v) end
]=] }, { [=[
and { id = e.id, dur = e.dur } or 0 -- [Wardrobe] dur: underarmour wear]=], [=[
and PIECE.copy(e) or 0 -- [Wardrobe] dur: underarmour wear [ElysiumGear]]=] }, { [=[
and { id = e.id, dur = type(e.dur) == "number" and e.dur or nil } or false -- [Wardrobe]]=], [=[
and PIECE.copy(e) or false -- [Wardrobe] [ElysiumGear]]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.Wardrobe', hunks = { { [=[
type Piece = { id: string, dur: number }
]=], [=[
type Piece = { id: string, dur: number, mk: any? }
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) :: any -- [ElysiumGear]
]=] }, { [=[
table.insert(out, { id = p.id, dur = p.dur }) end
]=], [=[
table.insert(out, { id = p.id, dur = p.dur, mk = PIECE.clean(p.mk) }) end -- [ElysiumGear]
]=] }, { [=[
function Wardrobe.pack(c: Char): { { id: string, dur: number } }
]=], [=[
function Wardrobe.pack(c: Char): { Piece }
]=] }, { [=[
	local out = {}
	for _, p in ipairs(ensure(c))]=], [=[
	local out: { Piece } = {}
	for _, p in ipairs(ensure(c))]=] }, { [=[
				table.insert(list, { id = p.id, dur = clampDur(p.dur) })
]=], [=[
				table.insert(list, { id = p.id, dur = clampDur(p.dur), mk = PIECE.clean(p.mk) }) -- [ElysiumGear]
]=] }, { [=[
math.max(0, before - damage * CFG.WearPerDamage)
]=], [=[
math.max(0, before - damage * CFG.WearPerDamage / PIECE.lasts(worn)) -- [ElysiumGear]
]=] }, { [=[
	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur }
]=], [=[
	c.equipment[CFG.Slot] = { id = piece.id, dur = piece.dur, mk = piece.mk } -- [ElysiumGear]
]=] }, { [=[
list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability } else]=], [=[
list[index] = { id = worn.id, dur = worn.dur or CFG.MaxDurability, mk = worn.mk } else]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.CraftService', hunks = { { [=[
local function lists(c) return { c.inv.bar, c.inv.bag } end
]=], [=[
local function lists(c) return { c.inv.bar, c.inv.bag } end
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
]=] }, { [=[
			if s and s.id == id then n += s.count end
]=], [=[
			if s and s.id == id and not PIECE.named(s) then n += s.count end -- [ElysiumGear] a piece with its own name is no material
]=] }, { [=[
			if s and s.id == id then
				local take = math.min(left, s.count)
]=], [=[
			if s and s.id == id and not PIECE.named(s) then -- [ElysiumGear]
				local take = math.min(left, s.count)
]=] }, { [=[
math.max(0, (slotTable.dur or max) - amount)
]=], [=[
math.max(0, (slotTable.dur or max) - amount / PIECE.lasts(slotTable)) -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.MarketService', hunks = { { [=[
local function tradeCount(player, id)
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
local function tradeCount(player, id)
]=] }, { [=[
if s and s.id == id and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end
]=], [=[
if s and s.id == id and PIECE.sellable(s) and (not s.dur or not (def and D.pickaxeOf(def))) then n += s.count end -- [ElysiumGear]
]=] }, { [=[
			if s and s.id == id and not s.dur then
]=], [=[
			if s and s.id == id and not s.dur and PIECE.sellable(s) then -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.SmithingService', hunks = { { [=[
function M.repairQuote(player)
]=], [=[
local GEAR = require(game:GetService("ServerScriptService"):WaitForChild("GearService")) -- [ElysiumGear]
function M.repairQuote(player)
]=] }, { [=[
	return total, list
end

function M.repair(]=], [=[
	total += GEAR.quote(player, list) -- [ElysiumGear] weapons and armour
	return total, list
end

function M.repair(]=] }, { [=[
	for _, e in ipairs(list) do e.slot.dur = nil end
	S.sync(player)
]=], [=[
	for _, e in ipairs(list) do if e.slot.wear then e.slot.wear = nil else e.slot.dur = nil end end -- [ElysiumGear]
	GEAR.mended(player)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.CraftFramework', hunks = { { [=[
	local boxed = RS.giveOrBox(player, c, run.kind, outId, rec.outputQty)
]=], [=[
	local boxed = GEAR.made(player, c, run.kind, rec, outId, rec.outputQty, function() return RS.giveOrBox(player, c, run.kind, outId, rec.outputQty) end) -- [ElysiumGear]
]=] }, { [=[
local active = {} -- [player] = run
]=], [=[
local GEAR = require(game:GetService("ServerScriptService"):WaitForChild("GearService")) -- [ElysiumGear]
local active = {} -- [player] = run
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ServerScriptService.BulkService', hunks = { { [=[
		local boxed = RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty)
]=], [=[
		local boxed = GEAR.made(player, q.c, q.station, rec, outId, rec.outputQty, function() return RS.giveOrBox(player, q.c, q.station, outId, rec.outputQty) end) -- [ElysiumGear]
]=] }, { [=[
local queues = {} -- [player] = queue
]=], [=[
local GEAR = require(game:GetService("ServerScriptService"):WaitForChild("GearService")) -- [ElysiumGear]
local queues = {} -- [player] = queue
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.InventoryClient', hunks = { { [=[
local function tooltipFor(s, container, anchor)
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
local function tooltipFor(s, container, anchor)
]=] }, { [=[
	if def.stack > 1 then
		table.insert(stats, { "Carried"]=], [=[
	for _, r in ipairs(PIECE.rows(def, s)) do table.insert(stats, r) end -- [ElysiumGear]
	if def.stack > 1 then
		table.insert(stats, { "Carried"]=] }, { [=[
	UI.showTooltip({
		title = def.name,
]=], [=[
	UI.showTooltip({
		title = PIECE.title(def, s), -- [ElysiumGear]
]=] }, { [=[
	if id == lastHeldId then return end
	lastHeldId = id
]=], [=[
	local shown = id and id .. "/" .. PIECE.title(def, s) or nil -- [ElysiumGear]
	if shown == lastHeldId then return end
	lastHeldId = shown
]=] }, { [=[
	heldTitle.Text = def.name
]=], [=[
	heldTitle.Text = PIECE.title(def, s) -- [ElysiumGear]
]=] }, { [=[
heldName.Text = string.upper(def.name)
]=], [=[
heldName.Text = string.upper(PIECE.title(def, s)) -- [ElysiumGear]
]=] }, { [=[
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 4,]=], [=[
local lookButton = UI.button("Look closer", nil, { LayoutOrder = 4, Size = UDim2.fromOffset(132, 32), Parent = actions }, "ghost") -- [ElysiumGear]
UI.selectable(lookButton)
local cancelButton = UI.button("Cancel", nil, { LayoutOrder = 5,]=] }, { [=[
		pickedLabel.Text = def and string.upper(def.name) or ""
]=], [=[
		pickedLabel.Text = def and string.upper(PIECE.title(def, s)) or "" -- [ElysiumGear]
]=] }, { [=[
		actions.Visible = true
]=], [=[
		actions.Visible = true
		foot.Visible = false -- [ElysiumGear] the buttons need its place
]=] }, { [=[
		actions.Visible = false
]=], [=[
		actions.Visible = false
		foot.Visible = true -- [ElysiumGear]
]=] }, { [=[
local droppedAt = 0 -- [ElysiumLoot]]=], [=[
lookButton.Activated:Connect(function() -- [ElysiumGear]
	local e = picked
	if not (e and slotData(e) and _G.GearUI) then return end
	setOpen(false)
	_G.GearUI.open(e.container, e.index)
end)

local droppedAt = 0 -- [ElysiumLoot]]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.EquipmentClient', hunks = { { [=[
	table.insert(stats, { "Weight", ("%g"):format(def.weight or 0) })
]=], [=[
	table.insert(stats, { "Weight", ("%g"):format(def.weight or 0) })
	local own = equipped and slotId and shownEquipment()[slotId] or nil -- [ElysiumGear]
	for _, r in ipairs(own and PIECE.rows(def, own) or {}) do table.insert(stats, r) end
]=] }, { [=[
local function tooltipFor(def, anchor, slotId, equipped)
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
local function tooltipFor(def, anchor, slotId, equipped)
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.LootClient', hunks = { { [=[
local function render()
	clearRows()
]=], [=[
local PIECE = require(game:GetService("ReplicatedStorage"):WaitForChild("Progression"):WaitForChild("GearConfig")) -- [ElysiumGear]
local function render()
	clearRows()
]=] }, { [=[
		frame.ItemName.Text = def and def.name or s.id
]=], [=[
		frame.ItemName.Text = def and PIECE.title(def, s) or s.id -- [ElysiumGear]
]=] } }, either = {  } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.MenuMouse', hunks = { { [=[
	"ElysiumGroup",]=], [=[
	"ElysiumGear", "ElysiumGroup",]=] } }, either = {  } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
		{ text = "Your group: ask people in, leave",]=], [=[
		{ text = "One piece of gear: mend it, name it, melt it", kb = { "Inventory, pick it, Look closer" }, pad = { "Inventory, pick it, Look closer" } }, -- [ElysiumGear]
		{ text = "Your group: ask people in, leave",]=] } }, either = {  } })
local WAS = {  }

-- What a hunk adds beside its anchor. Other threads write between the two, so a piece is known by itself and not by its neighbour.
local MARK = "this set has no mark"
local function own(a, r)
	local piece = r
	if #r > #a and r:sub(1, #a) == a then piece = r:sub(#a + 1) elseif #r > #a and r:sub(-#a) == a then piece = r:sub(1, #r - #a) end
	return string.find(piece, MARK, 1, true) and piece or r
end
-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for _, w in ipairs(WAS) do -- an earlier install of this set: its old lines first
		local at = w[1] == p.path and not string.find(src, w[3], 1, true) and string.find(src, w[2], 1, true)
		if at then
			src = src:sub(1, at - 1) .. w[3] .. src:sub(at + #w[2])
			applied += 1
		end
	end
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		local piece = own(a, r)
		local there = string.find(src, piece, 1, true)
		while there do -- earlier installs wrote the same piece again when another thread's lines had come between: one stays
			local again = string.find(src, piece, there + #piece, true)
			if not again then break end
			src = src:sub(1, again - 1) .. src:sub(again + #piece)
			applied += 1
		end
		if not there then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	for i, alts in ipairs(p.either) do
		local there, fits = false, nil
		for _, h in ipairs(alts) do
			if string.find(src, h[2], 1, true) then there = true end
			if string.find(src, h[1], 1, true) then fits = fits or h end
		end
		if not there then
			assert(fits, ("choice %d not found in %s"):format(i, p.path))
			local at = string.find(src, fits[1], 1, true)
			src = src:sub(1, at - 1) .. fits[2] .. src:sub(at + #fits[1])
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("GearInstallBackup") or Instance.new("Folder")
backup.Name = "GearInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("GearInstallReport") or Instance.new("StringValue")
rv.Name = "GearInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[GearInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

