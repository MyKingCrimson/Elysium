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

-- Camp Hammer: everything worn further than this, by a fire
function M.campMend(player: Player, to: number): boolean
	local c = api.current and api.current(player)
	if not c or busy(player) then return false end
	local n = 0
	for _, list in ipairs({ c.equipment or {}, c.inv.bar, c.inv.bag }) do
		for _, s in pairs(list) do
			if type(s) == "table" and G.wears(DEF[s.id]) and (s.wear or 0) > to then
				s.wear = to
				n += 1
			end
		end
	end
	if n == 0 then return false end
	api.refresh(player)
	api.notify(player, n == 1 and "One piece mended." or ("%d pieces mended."):format(n))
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
