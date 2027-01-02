-- Elysium: the code of the ship parts and the small works for the PLAYTEST file. Edit mode, command bar. Safe to run twice.
-- After install_ship_crews.lua and 1_setup_ship_parts.lua. MODE "check" changes nothing; "install" writes; "undo" puts every line back.
-- Built by roblox/ships/fits/build_install.py. Small patches only: lines of other installers stay. Either every piece fits or nothing is written.
local MODE = "check"

-- { script, { { old, new } ... } }
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.Company", {
		{ [=[
-- Public: Company.clean(saved), .stats(c), .crew(c), .band(c), .quote(c, what, args, harbour) -> cost?, why, .apply(c, what, args, harbour), .tick(c, place, dt), .struck(c, share), .spend(c, weapon),
--   .dock(c, harbour), .see(c, place), .petition(c, now), .mendCost(c, share, sails, mast), .chapter(c, id, place), .sunk(c), .learn(fittings, items), .part(id), .load(c), .upgradeCost(c, key).
]=], [=[
-- Public: Company.clean(saved), .stats(c), .crew(c), .band(c), .quote(c, what, args, harbour) -> cost?, why, .apply(c, what, args, harbour), .tick(c, place, dt), .struck(c, share), .spend(c, weapon),
--   .dock(c, harbour), .see(c, place), .petition(c, now), .mendCost(c, share, sails, mast), .chapter(c, id, place), .sunk(c), .learn(fittings, items), .part(id), .load(c), .upgradeCost(c, key), .deed(c, work, by) -> step?, .earned(c, work), .workCost(c, work).
]=] },
		{ [=[
export type Cost = { gold: number, items: { [string]: number } }
export type Hulk = { lv: { [string]: number }, fit: { [string]: string }, hp: number, sl: number, down: boolean, gift: Stats }
]=], [=[
export type Cost = { gold: number, items: { [string]: number } }
export type Hulk = { lv: { [string]: number }, fit: { [string]: string }, hp: number, sl: number, down: boolean, gift: Stats, work: { [string]: number } }
]=] },
		{ [=[
	eat: number, burn: number, hurt: number, prayed: number, soft: number, steady: boolean, away: number,
]=], [=[
	eat: number, burn: number, hurt: number, prayed: number, soft: number, steady: boolean, away: number,
	deeds: { [string]: number }, -- what the captain has done at sea, for the small works; kept from ship to ship
]=] },
		{ [=[
		v = VERSION, ship = nil, ships = {}, hands = 0, offs = {}, gone = {}, past = {}, hold = { stores = 0, oil = 0, timber = 0, canvas = 0 },
		dread = 0, lamp = false, lost = 0, sound = 0, seen = {}, eat = 0, burn = 0, hurt = 0, prayed = 0, soft = 1, steady = true, away = 0,
]=], [=[
		v = VERSION, ship = nil, ships = {}, hands = 0, offs = {}, gone = {}, past = {}, hold = { stores = 0, oil = 0, timber = 0, canvas = 0 },
		dread = 0, lamp = false, lost = 0, sound = 0, seen = {}, eat = 0, burn = 0, hurt = 0, prayed = 0, soft = 1, steady = true, away = 0, deeds = {},
]=] },
		{ [=[
		if ShipConfig.Hulls[id] and type(s) == "table" then
			local h: Hulk = { lv = {}, fit = {}, hp = num(s.hp, 0, 1, 1), sl = num(s.sl, 0, 1, 1), down = s.down == true, gift = {} }
]=], [=[
		if ShipConfig.Hulls[id] and type(s) == "table" then
			local h: Hulk = { lv = {}, fit = {}, hp = num(s.hp, 0, 1, 1), sl = num(s.sl, 0, 1, 1), down = s.down == true, gift = {}, work = {} }
]=] },
		{ [=[
					h.gift[stat] = clamp(by, 0.5, 1.5)
				end
			end
]=], [=[
					h.gift[stat] = clamp(by, 0.5, 1.5)
				end
			end
			for work in Data.Works do
				local step = floor(num(type(s.work) == "table" and s.work[work], 0, 3, 0))
				h.work[work] = step > 0 and step or nil
			end
]=] },
		{ [=[
			c.seen[name] = true
		end
	end
]=], [=[
			c.seen[name] = true
		end
	end
	for work, w in Data.Works do
		local n = num(type(raw.deeds) == "table" and raw.deeds[work], 0, w.need[3], 0)
		c.deeds[work] = n > 0 and n or nil
	end
]=] },
		{ [=[
		end
	end
	return out
]=], [=[
		end
	end
	for _, work in h and Data.WorkOrder or {} do
		if (h :: Hulk).work[work] then
			table.insert(out, "Work_" .. work .. (h :: Hulk).work[work])
		end
	end
	return out
]=] },
		{ [=[
		fold(out, h.gift)
]=], [=[
		fold(out, h.gift)
		for work, step in h.work do
			local w = Data.Works[work]
			out[w.stat] = (out[w.stat] or 1) * (1 + w.per * step)
		end
]=] },
		{ [=[

function Company.yardRepair(c: C, harbour: string): number
]=], [=[

function Company.earned(c: C, work: string): number
	local step = 0
	for i, need in Data.Works[work].need do
		step = (c.deeds[work] or 0) >= need and i or step
	end
	return step
end

-- One more deed of a kind. Returns the step it earned just now, or nil.
function Company.deed(c: C, work: string, by: number): number?
	local w, was = Data.Works[work], Company.earned(c, work)
	c.deeds[work] = min((c.deeds[work] or 0) + by, w.need[3])
	local now = Company.earned(c, work)
	return now > was and now or nil
end

-- The next step of a small work: its price, and why it cannot be had yet.
function Company.workCost(c: C, work: string): (Cost?, string?)
	local h, w = Company.hulk(c), Data.Works[work]
	if not h or not w then
		return nil, "You have no ship."
	end
	local step = (h.work[work] or 0) + 1
	if step > 3 then
		return nil, "Done, and done well."
	end
	local tier = ShipConfig.hull(c.ship :: string).tier
	return cost(R.WorkGold * tier * step, { [w.takes] = R.WorkParts * step }), step > Company.earned(c, work) and "Not earned yet." or nil
end

function Company.yardRepair(c: C, harbour: string): number
]=] },
		{ [=[
		end
		c.ships[a.id] = { lv = lv, fit = {}, hp = 1, sl = 1, down = false, gift = {} }
]=], [=[
		end
		c.ships[a.id] = { lv = lv, fit = {}, hp = 1, sl = 1, down = false, gift = {}, work = {} }
]=] },
		{ [=[
-- a.id: an item the player carries. The old part goes back into the pack (the service does that from what quote returned).
]=], [=[
-- a.id: an item the player carries. The old part goes back into the pack (the service does that from what quote returned).
Deals.work = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		local price, why = Company.workCost(c, type(a.id) == "string" and a.id or "")
		if why or not price then
			return nil, why
		elseif not harbourOf(at) then
			return nil, "Earned. Any yard can do it."
		elseif h and h.down then
			return nil, "She lies on the bottom."
		end
		return price, nil
	end,
	apply = function(c: C, a: any): string?
		local h = Company.hulk(c) :: Hulk
		h.work[a.id] = (h.work[a.id] or 0) + 1
		return Data.Works[a.id].name .. ": done."
	end,
}

]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyClient", {
		{ [=[
	Width = 780, Height = 800, Left = 424, -- the book, and its left page
	TABS = { { "Ship", "ship" }, { "Posts", "posts" }, { "Crew", "crew" }, { "Hold", "hold" }, { "Yard", "yard" }, { "Log", "log" } },
	-- where the eight slots sit above and below the drawing of the ship, in pixels of the left page
]=], [=[
	Width = 780, Height = 800, Left = 424, -- the book, and its left page
	TABS = { { "Ship", "ship" }, { "Posts", "posts" }, { "Crew", "crew" }, { "Hold", "hold" }, { "Yard", "yard" }, { "Works", "works" }, { "Log", "log" } },
	-- where the slots sit above and below the drawing of the ship, in pixels of the left page
]=] },
		{ [=[
	SLOTS = ({
		figurehead = { 0, 0 }, lantern = { 123, 0 }, sails = { 245, 0 }, bows = { 368, 0 }, ram = { 0, 376 }, plating = { 123, 376 }, keel = { 245, 376 }, rudder = { 368, 376 },
]=], [=[
	SLOTS = ({
		figurehead = { 0, 0 }, lantern = { 92, 0 }, deck = { 184, 0 }, sails = { 276, 0 }, bows = { 368, 0 }, ram = { 0, 376 }, plating = { 123, 376 }, keel = { 245, 376 }, rudder = { 368, 376 },
]=] },
		{ [=[
	} :: any) :: { [string]: { number } },
	SlotNames = { ram = "Ram", keel = "Keel", figurehead = "Figurehead", sails = "Sails", plating = "Plating", lantern = "Lantern", bows = "Bows", rudder = "Rudder" },
]=], [=[
	} :: any) :: { [string]: { number } },
	SlotNames = { ram = "Ram", keel = "Keel", figurehead = "Figurehead", sails = "Sails", plating = "Plating", lantern = "Lantern", bows = "Bows", rudder = "Rudder", deck = "On deck" },
]=] },
		{ [=[
		{ "Hull", "hullHealth" }, { "Speed", "speed" }, { "Turning", "turn" }, { "Gathers way", "accel" }, { "Bolt damage", "damage" }, { "Loading", "reload", true },
		{ "Ramming", "ram" }, { "Hurt by waves", "waveDamage", true }, { "Leaks", "flood", true }, { "Heard from afar", "noise", true }, { "Dread grows", "dread", true },
]=], [=[
		{ "Hull", "hullHealth" }, { "Speed", "speed" }, { "Turning", "turn" }, { "Gathers way", "accel" }, { "Bolt damage", "damage" }, { "Loading", "reload", true },
		{ "Ramming", "ram" }, { "Hurt by waves", "waveDamage", true }, { "Leaks", "flood", true }, { "Burns on", "burn", true }, { "Reach of her lines", "board" }, { "Heard from afar", "noise", true }, { "Dread grows", "dread", true },
]=] },
		{ [=[
		local have, need = view.have[id] or view.parts[id] or 0, cost.items[id]
		part(("%s %d / %d"):format(itemName(id), have, need), have >= need)
]=], [=[
		local have, need = view.have[id] or view.parts[id] or 0, cost.items[id]
		part(("%s: needs %d, you have %d"):format(itemName(id), need, have), have >= need)
]=] },
		{ [=[
		local id = hulk().fit[slotId]
		for _, tail in id and fits and { "", "Dark", "Light" } or {} do
]=], [=[
		local id = hulk().fit[slotId]
		for _, tail in id and fits and { "", "Dark", "Light", "Glow" } or {} do
]=] },
		{ [=[
				mesh:Clone().Parent = shown
]=], [=[
				mesh:Clone().Parent = shown
			end
		end
	end
	for id, step in fits and hulk().work or {} do
		for n = 1, step do
			for _, tail in { "", "Light" } do
				local mesh = (fits :: Instance):FindFirstChild("Fit_Work_" .. id .. n .. tail)
				if mesh then
					mesh:Clone().Parent = shown
				end
]=] },
		{ [=[

local function yardPage(body: any)
]=], [=[

-- Ten small works: what has been done for each, how far the next step is, and what a yard asks for it once it is earned.
local function worksPage(body: any)
	local c, h = view.c, hulk()
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 6)
	if not h then
		wrap("Lede", "You own no ship yet.", list, 1)
		return
	end
	wrap("Small", "Small things, earned by what you do at sea. The deeds are yours and stay with you; each ship is fitted for a small price, at any yard.", list, 1)
	for i, id in Data.WorkOrder do
		local w, step, earned, done = Data.Works[id], h.work[id] or 0, Company.earned(c, id), math.floor(c.deeds[id] or 0)
		local ready, next = earned > step, math.min(3, step + 1)
		local goal = w.need[next]
		local row = UI.panel({ Name = "Work_" .. id, Size = U(1, -8, 0, 100), LayoutOrder = 10 + i, Parent = list }, { raised = true })
		UI.text("CardTitle", w.name, { Position = off(14, 8), Size = off(170, 22), Parent = row })
		local pips = UI.pips(3, C.Rule, row, 10)
		pips.Position = off(190, 14)
		for n = 1, earned do -- white when fitted, grey when earned and still to be paid for
			local pip = pips:FindFirstChild("Pip" .. n)
			if pip then
				pip[pip:IsA("ImageLabel") and "ImageColor3" or "BackgroundColor3"] = n <= step and C.Ink or C.InkFaint
			end
		end
		local function gives(n: number): string
			return n > 0 and percent(1 + w.per * n) or "nothing yet"
		end
		UI.text("Flag", step == 3 and ("%s  %s"):format(w.does, gives(3)) or ("%s  %s now, %s after"):format(w.does, gives(step), gives(next)), { Position = off(250, 8), Size = off(330, 22), TextColor3 = C.InkSoft, Parent = row })
		-- a step that waits for the yard is told first; the next one counts only when this one is on her
		local words = step == 3 and ("All three: %s."):format(w.looks[3]) or ready and ("Step %d is ready: %s."):format(next, w.looks[next]) or ("Step %d: %s."):format(next, w.looks[next])
		UI.text("Small", words, { Position = off(14, 32), Size = off(556, 18), TextColor3 = ready and C.Ink or C.InkSoft, Parent = row })
		local back = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Size = off(556, 6), Position = off(14, 56), Parent = row })
		UI.new("Frame", { Name = "Fill", BackgroundColor3 = (ready or step == 3) and C.Ink or C.InkSoft, BorderSizePixel = 0, Size = UDim2.fromScale((ready or step == 3) and 1 or math.clamp(done / goal, 0, 1), 1), Parent = back })
		local price, why = Company.workCost(c, id)
		local below = step == 3 and ("%s: %d"):format(w.deed, done) or ready and price and (costLines(price)) or ("%s: needs %d, you have %d"):format(w.deed, goal, done)
		UI.text("Small", below, { Name = "Needs", Position = off(14, 70), Size = off(556, 20), Parent = row })
		if step == 3 then
			UI.text("Small", "Done", { Position = U(1, -144, 0, 39), Size = off(130, 22), TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		elseif not view.crew then
			local b = deal(row, why and "Not yet" or view.place.harbour and ("Fit step %d"):format(next) or "At a yard", "work", { id = id }, { Position = U(1, -144, 0, 26), Size = off(130, 48) }, not why and "primary" or nil)
			b.Active = b.Active and not view.out
		end
	end
end

local function yardPage(body: any)
]=] },
		{ [=[

local PAGES: { [string]: (any) -> () } = { ship = shipPage, posts = postsPage, crew = crewPage, hold = holdPage, yard = yardPage, log = logPage }
]=], [=[

local PAGES: { [string]: (any) -> () } = { ship = shipPage, posts = postsPage, crew = crewPage, hold = holdPage, yard = yardPage, works = worksPage, log = logPage }
]=] },
		{ [=[
	end
	local tabs = frame(page, off(0, 84), U(1, 0, 0, 32))
]=], [=[
	end
	local tabs = frame(page, off(0, 82), U(1, 0, 0, 42))
]=] },
		{ [=[
		local b, set = UI.tabButton(t[1], tabs)
		b.LayoutOrder, b.Size = i, off(108, 32)
]=], [=[
		local b, set = UI.tabButton(t[1], tabs)
		b.LayoutOrder, b.Size = i, off(98, 42)
]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyData", {
		{ [=[
	UpgradeGold = 45, UpgradeParts = 2, -- times tier and level
]=], [=[
	UpgradeGold = 45, UpgradeParts = 2, -- times tier and level
	WorkGold = 15, WorkParts = 2, -- small works: times tier and step
	WorkHits = 25, -- bolts into one and the same ship that still count as a deed
	WorkTell = 5, -- seconds between two fresh pages for a captain whose deeds are counting up
]=] },
		{ [=[

-- Parts for the eight slots any yard can fit. The great parts cut from leviathans (LeviathanItems.Fittings) join them at Siren's End.
Data.PartOrder = { "IronBeak", "DeepKeel", "PaintedEyes", "DrakeSkull", "WaxedSails", "StormCanvas", "IronStrakes", "HidePlating", "RedLantern", "SeamLantern", "AshBowArms", "ShodRudder", "BogOakKeel", "CopperSheath", "WreckBell" }
]=], [=[

-- Small works: earned by what a captain has done at sea, then paid for ship by ship at any yard. Every step is seen on her (meshes Fit_Work_<id><step>).
-- need: the count for each step; stat: what it changes, by `per` a step; takes: what the yard wants, times tier and step (Rules.WorkGold, WorkParts).
Data.WorkOrder = { "Caulking", "StemBands", "BoltRacks", "TakenBoards", "RunningGear", "DeckLamps", "LashedBarrels", "Grapnels", "StormLines", "SandBuckets" }
Data.Works = {
	Caulking = { name = "Caulking", deed = "Repairs made at sea", need = { 15, 50, 140 }, stat = "flood", per = -0.05, does = "Water through leaks", takes = "ShipTimber", looks = { "a few new planks", "larger planks all over", "one long strake with the tally cut in" }, desc = "Fresh oak let into old planks, and tar in every seam." },
	StemBands = { name = "Stem Bands", deed = "Ships rammed", need = { 3, 10, 30 }, stat = "ram", per = 0.05, does = "Ramming", takes = "Bar_Iron", looks = { "one iron band", "three iron bands", "an iron stem and a ram, notched" }, desc = "Iron bent hot around the stem, one band for each lesson." },
	BoltRacks = { name = "Bolt Racks", deed = "Bolts that struck home", need = { 40, 180, 600 }, stat = "reload", per = -0.02, does = "Loading time", takes = "ShipTimber", looks = { "one rack on deck", "three racks on deck", "heavy bolts along the rail, tagged in clay" }, desc = "Spare bolts within reach of the bows." },
	TakenBoards = { name = "Taken Boards", deed = "Ships sunk or taken", need = { 2, 8, 25 }, stat = "dread", per = -0.04, does = "Growing dread", takes = "ShipTimber", looks = { "two boards a side", "six boards a side", "the name board of the greatest" }, desc = "A plank from each ship you have beaten, nailed up by the stern." },
	RunningGear = { name = "Running Gear", deed = "Minutes under full sail", need = { 15, 60, 180 }, stat = "accel", per = 0.03, does = "Gathers way", takes = "SailCanvas", looks = { "new coils on deck", "coils fore and aft", "great blocks and wind ribbons aloft" }, desc = "Good blocks, new rope, and every coil where a hand expects it." },
	DeckLamps = { name = "Deck Lamps", deed = "Minutes at sea after dark", need = { 10, 40, 120 }, stat = "lamp", per = -0.06, does = "Lantern oil used", takes = "Bar_Iron", looks = { "two lamps aft", "four more along the rail", "two great lamps at the bow" }, desc = "Small lamps at the rail, so the great one need not burn so high." },
	LashedBarrels = { name = "Lashed Barrels", deed = "Voyages finished", need = { 3, 10, 30 }, stat = "stores", per = -0.05, does = "Stores used", takes = "ShipTimber", looks = { "two barrels", "a crate and a stack", "clay seals from Siren's End" }, desc = "Water and salt meat, roped down where the sea cannot have them." },
	Grapnels = { name = "Grapnels", deed = "Ships boarded", need = { 2, 6, 18 }, stat = "board", per = 0.07, does = "Boarding reach", takes = "Bar_Iron", looks = { "one hook a side", "two more a side", "the great boarding hook" }, desc = "Hooks on long lines, hung ready along the rail." },
	StormLines = { name = "Storm Lines", deed = "Great waves outlived", need = { 10, 40, 120 }, stat = "waveDamage", per = -0.04, does = "Harm from waves", takes = "SailCanvas", looks = { "lines amidships", "lines fore and aft", "storm ribbons and a carved wave" }, desc = "Lines stretched along the deck. Whoever holds one stays aboard." },
	SandBuckets = { name = "Sand Buckets", deed = "Fires outlived", need = { 3, 10, 25 }, stat = "burn", per = -0.07, does = "Fires last", takes = "Bar_Iron", looks = { "one stand of buckets", "three stands", "a row outside, over charred boards" }, desc = "Sand for oil, water for everything else." },
} :: { [string]: { name: string, deed: string, need: { number }, stat: string, per: number, does: string, takes: string, desc: string } }

-- Parts for the slots any yard can fit. The great parts cut from leviathans (LeviathanItems.Fittings) join them at Siren's End.
Data.PartOrder = { "IronBeak", "DeepKeel", "PaintedEyes", "DrakeSkull", "WaxedSails", "StormCanvas", "IronStrakes", "HidePlating", "RedLantern", "SeamLantern", "AshBowArms", "ShodRudder", "BogOakKeel", "CopperSheath", "WreckBell", "BoardingBridge", "WaveBoard", "OilKettle", "ThornRail", "WetHides" }
]=] },
		{ [=[
		cost = { gold = 260, items = { ShipsBell = 1, WhaleSinew = 2 } }, desc = "Rung for one crew already. Yours would rather hear it than the quiet." },
]=], [=[
		cost = { gold = 260, items = { ShipsBell = 1, WhaleSinew = 2 } }, desc = "Rung for one crew already. Yours would rather hear it than the quiet." },
	-- gear that changes how she fights, and that everyone else sees coming
	BoardingBridge = { name = "Boarding Bridges", slot = "deck", stats = { board = 1.7, accel = 0.95 }, note = "Her lines reach 70% further, gathers way 5% slower", yard = "ashenfell", color = "#8A6A48", icon = "charm", rarity = "rare",
		cost = { gold = 190, items = { ShipTimber = 10, Bar_Iron = 4 } }, desc = "Two gangways with iron claws, stood on end at the rail. They come down once, and then it is one deck." },
	WaveBoard = { name = "Wave-board", slot = "deck", stats = { waveDamage = 0.8, speed = 0.98 }, note = "Waves hurt the hull 20% less, half as much water on deck, speed -2%", yard = "stormwall", color = "#7A6450", icon = "charm", rarity = "uncommon",
		cost = { gold = 130, items = { ShipTimber = 8, Bar_Copper = 2 } }, desc = "A plough of planks on the foredeck. What comes over the bow is shown the door on both sides." },
	OilKettle = { name = "Oil Kettle", slot = "deck", stats = { oil = 0.5, burn = 1.3 }, note = "Oil volleys use half the oil, she burns 30% longer", yard = "sirens_end", color = "#A8693F", icon = "flask", rarity = "rare",
		cost = { gold = 230, items = { Bar_Copper = 5, Bar_Iron = 3, WhaleOil = 4 } }, desc = "Whale oil kept on the boil over a dark red fire. Thin oil goes further. The hands do not lean on it twice." },
	ThornRail = { name = "Thorn Rail", slot = "plating", stats = { boarded = 0.5, turn = 0.97 }, note = "Others must come twice as near to throw their lines, turns 3% worse", yard = "ashenfell", color = "#6B5236", icon = "charm", rarity = "uncommon",
		cost = { gold = 140, items = { ShipTimber = 6, Bar_Iron = 6 } }, desc = "Stakes as long as a man, shod with iron, leaning out over the water. It says no before anyone asks." },
	WetHides = { name = "Wet Hides", slot = "plating", stats = { burn = 0.5, speed = 0.98 }, note = "Fires on board go out in half the time, speed -2%", yard = "dalbry", color = "#5E4636", icon = "roll", rarity = "uncommon",
		cost = { gold = 85, items = { SailCanvas = 4, WhaleSinew = 2 } }, desc = "Raw hides hung over the rail and soaked every watch. They smell of it. Fire does not care for them." },
]=] },
	} },
	{ "ReplicatedStorage.Ships.DeckWash", {
		{ [=[
		white = zeros(many), much = zeros(many), rim = table.create(many, 99), age = zeros(many), u = zeros(many), v = zeros(many),
		rows = rows, cols = cols, at = z, floor = y, half = half, rail = rail, deep = zeros(rows), way = zeros(rows), foam = zeros(rows), flux = zeros(rows + 1), run = 0, time = 0, full = 0, s = nil :: any,
]=], [=[
		white = zeros(many), much = zeros(many), rim = table.create(many, 99), age = zeros(many), u = zeros(many), v = zeros(many),
		rows = rows, cols = cols, at = z, floor = y, half = half, rail = rail, deep = zeros(rows), way = zeros(rows), foam = zeros(rows), flux = zeros(rows + 1), run = 0, time = 0, full = 0, shed = 1, s = nil :: any,
]=] },
		{ [=[
		if over > 0 then
			local fill = min(over + self.rail * 0.6, most)
]=], [=[
		if over > 0 then
			local fill = min(over + self.rail * 0.6, most) * self.shed -- a wave-board throws half of it back
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipClient", {
		{ [=[
	view:fit(d.fit or {})
]=], [=[
	view:fit(d.fit or {})
	ships[d.id].shed = table.find(d.fit or {}, "WaveBoard") and 0.5 or 1 -- how much of the sea over her bow stays on deck (DeckWash)
]=] },
		{ [=[
		ship.view:fit(ids)
]=], [=[
		ship.view:fit(ids)
		ship.shed = table.find(ids, "WaveBoard") and 0.5 or 1
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipConfig", {
		{ [=[
-- Fittings: one part per slot, each { slot, stats = { [stat] = multiplier } }. Leviathan salvage and boons use the same stats.
ShipConfig.Slots = { "ram", "keel", "figurehead", "sails", "plating", "lantern", "bows", "rudder" }
ShipConfig.Stats = { "speed", "accel", "turn", "hullHealth", "sailHealth", "damage", "reload", "ram", "brace", "waveDamage", "flood", "noise", "oil", "slopePull" }
]=], [=[
-- Fittings: one part per slot, each { slot, stats = { [stat] = multiplier } }. Leviathan salvage and boons use the same stats.
ShipConfig.Slots = { "ram", "keel", "figurehead", "sails", "plating", "lantern", "bows", "rudder", "deck" }
ShipConfig.Stats = { "speed", "accel", "turn", "hullHealth", "sailHealth", "damage", "reload", "ram", "brace", "waveDamage", "flood", "noise", "oil", "slopePull", "board", "boarded", "burn" } -- board: how far her lines reach to another ship; boarded: how near others must come to throw theirs at her; burn: how long she burns
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipDamage", {
		{ [=[
	tear(d, (hit.sail or 0) * (1 - cut))
	d.burning = max(d.burning, hit.burn or 0)
]=], [=[
	tear(d, (hit.sail or 0) * (1 - cut))
	d.burning = max(d.burning, (hit.burn or 0) * (d.stats.burn or 1))
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipView", {
		{ [=[
	LampRange = 60,
]=], [=[
	LampRange = 60,
	DeepRange = 110, DeepBright = 1.5, -- a lantern fitted at the prow, in full darkness: studs, and times the brightness
	BowLamp = 0.6, BowIn = 0.5, BowRange = 36, BowBright = 0.75, BowFrom = 0.12, -- the small one the crew hangs out under the ash: size against the great one, studs it moves in on a side, studs of light, share of the brightness, from which darkness on
	DarkStep = 0.06, -- the smallest change of darkness that is acted on
]=] },
		{ [=[
	DigSpray = 0.35, -- how deep the bow must be under (0 to 1) before it throws spray
]=], [=[
	DigSpray = 0.35, -- how deep the bow must be under (0 to 1) before it throws spray
	FarWorks = { Caulking = true, StemBands = true, TakenBoards = true, DeckLamps = true }, -- these tell a much-travelled ship from a new one at fighting distance, and so does every third step: drawn as far as she is
	Near = 220, NearBack = 200, -- studs beyond which the small works on her deck are not drawn, and at which they are again; on quality 0 never
]=] },
		{ [=[
local quality = 2
]=], [=[
local quality = 2
local ash: any = nil -- the roof of ash over the Sunless Sea, where the game has it
local dark = 0 -- how much of the light it takes at this screen, 0 to 1
]=] },
		{ [=[
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
		spars = spars, loose = loose, mast = nil :: any, bare = #parts, glass = {}, lit = false, dyed = {}, cloth = cloth, hiding = hiding, cleared = false, planked = 0, holed = 0, turning = turning, stays = stays, nets = nets, swing = { angle = 0, speed = 0, at = 0 }, distant = nil :: any, isFar = false,
]=], [=[
		id = id, hull = hullId, model = model, parts = parts, rel = rel, frames = table.create(#parts), sails = sails, sprayAt = 0, dips = {} :: { Vector3 },
		spars = spars, loose = loose, mast = nil :: any, bare = #parts, glass = {}, small = {}, gear = nil :: any, isNear = true, bow = nil :: any, deep = false, darkAt = 0, lit = false, dyed = {}, cloth = cloth, hiding = hiding, cleared = false, planked = 0, holed = 0, turning = turning, stays = stays, nets = nets, swing = { angle = 0, speed = 0, at = 0 }, distant = nil :: any, isFar = false,
]=] },
		{ [=[
	table.clear(self.glass)
]=], [=[
	table.clear(self.glass)
	table.clear(self.small)
	local was = self.gear and table.find(self.stays, self.gear)
	if was then
		table.remove(self.stays, was)
	end
	self.gear = nil
	self.bow, self.darkAt = nil, -1
	self.isNear = true
]=] },
		{ [=[
	local color, at = "Alarm", "stern"
]=], [=[
	local color, at = "Alarm", "stern"
	self.deep = false
]=] },
		{ [=[
	local wear = ShipConfig.Cloths[self.hull] or ShipConfig.Cloth
]=], [=[
	local wear = ShipConfig.Cloths[self.hull] or ShipConfig.Cloth
	local whole = {} -- a small work is told by its last step; the steps before it are on her too
]=] },
		{ [=[
	for _, id in ids do
		for _, tail in { "", "Dark", "Light", "Edge" } do
]=], [=[
	for _, id in ids do
		local work, step = id:match("^(Work_%a+)(%d)$")
		for n = 1, tonumber(step) or 0 do
			table.insert(whole, work .. n)
		end
		if not work then
			table.insert(whole, id)
		end
	end
	for _, id in whole do
		for _, tail in { "", "Dark", "Light", "Edge", "Glow" } do -- Light goes out with her lantern, Glow does not
]=] },
		{ [=[
				table.insert(self.rel, p.CFrame)
]=], [=[
				table.insert(self.rel, p.CFrame)
				if id:sub(1, 5) == "Work_" then
					p.CastShadow = false
					local work, step = id:match("^Work_(%a+)(%d)$")
					if step ~= "3" and not CFG.FarWorks[work] then
						table.insert(self.small, p)
					elseif id == "Work_RunningGear3" then -- it hangs from her mast and goes with it
						self.gear = p
						p.Transparency = self.mast and 1 or 0
						table.insert(self.stays, p)
					end
				end
]=] },
		{ [=[
			if look.light then
				color, at = look.light, "prow"
]=], [=[
			if look.light then
				color, at, self.deep = look.light, "prow", true
]=] },
		{ [=[
		self.lamp = light
		if hull.Name == "Lamp" then
			table.insert(self.glass, hull)
]=], [=[
		self.lamp = light
	end
	for i = 1, self.bare do -- the lantern's own glass and the cabin windows, amber rather than yellow
		local p = self.parts[i]
		if p.Name == "Lamp" or p.Name == "Glow" then
			if p:IsA("MeshPart") then
				p.TextureID = ""
			end
			p.Color = Color3.fromHex(ShipConfig.LampCast)
			table.insert(self.glass, p)
]=] },
		{ [=[

function ShipView.lantern(self: any, lit: boolean)
]=], [=[


-- Under the ash the crew hangs a small lantern over the bow, so that a captain sees where she goes. A lantern fitted there does it better and takes its place.
local function bowLamp(self: any, out: boolean)
	if out and not self.bow then
		local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
		local source = meshes and meshes:FindFirstChild(self.hull .. "Fits")
		local iron = source and source:FindFirstChild("Fit_SeamLantern") :: BasePart?
		if not iron then
			return
		end
		local out_ = if math.abs(iron.Position.X) > 1 then math.sign(iron.Position.X) * (iron.Size.X / 2 + CFG.BowIn) else 0 -- on some hulls it hangs at the side: made smaller, it has to stay at the timber
		local foot, k = iron.Position - Vector3.new(out_, iron.Size.Y / 2, 0), CFG.BowLamp
		local spot, bow = ShipConfig.Lamps[self.hull].prow, { parts = {}, light = nil :: any }
		for _, tail in { "", "Light" } do
			local mesh = (source :: Instance):FindFirstChild("Fit_SeamLantern" .. tail) :: BasePart?
			if mesh then
				local p = mesh:Clone()
				p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
				p.Size, p.CFrame = mesh.Size * k, mesh.CFrame.Rotation + foot + (mesh.Position - foot) * k
				if tail == "Light" then
					if p:IsA("MeshPart") then
						p.TextureID = ""
					end
					p.Color, p.Material = Color3.fromHex(ShipConfig.LampCast), Enum.Material.Neon
				end
				table.insert(bow.parts, p)
				table.insert(self.parts, p)
				table.insert(self.rel, p.CFrame)
				p.Parent = self.model
			end
		end
		local holder = Instance.new("Attachment")
		holder.Name = "Lantern"
		holder.Position = bow.parts[1].CFrame:PointToObjectSpace(foot + (Vector3.new(spot.x, spot.y, spot.z) - foot) * k)
		local light = Instance.new("PointLight")
		light.Shadows, light.Range, light.Color = false, CFG.BowRange, Color3.fromHex(ShipConfig.LampCast)
		light.Parent, holder.Parent = holder, bow.parts[1]
		bow.light, self.bow = light, bow
	end
	if self.bow then
		for _, p in self.bow.parts do
			p.Transparency = out and 0 or 1
		end
		self.bow.light.Enabled = out and quality > 0
		self.bow.light.Brightness = CFG.Lamp[quality] * CFG.BowBright * dark
	end
end

function ShipView.lantern(self: any, lit: boolean)
]=] },
		{ [=[
	self.lit = lit
]=], [=[
	self.lit = lit
	self.darkAt = dark
]=] },
		{ [=[
		self.lamp.Enabled = lit and quality > 0
		self.lamp.Brightness = CFG.Lamp[quality]
]=], [=[
		self.lamp.Enabled = lit and quality > 0
		self.lamp.Brightness = CFG.Lamp[quality] * (self.deep and 1 + (CFG.DeepBright - 1) * dark or 1)
		self.lamp.Range = CFG.LampRange + (self.deep and (CFG.DeepRange - CFG.LampRange) * dark or 0)
]=] },
		{ [=[
	end
	for _, p in self.glass do
]=], [=[
	end
	bowLamp(self, lit and dark > CFG.BowFrom and not self.deep)
	for _, p in self.glass do
]=] },
		{ [=[

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
]=], [=[

-- Coils, racks and first hooks: too small to see from another ship's far side, so they cost nothing there.
local function smallWorks(self: any, distance: number)
	local near = quality > 0 and distance < (self.isNear and CFG.Near or CFG.NearBack)
	if near ~= self.isNear then
		self.isNear = near
		for _, p in self.small do
			p.Transparency = near and 0 or 1
		end
	end
end

-- Every part of a ship moves in one BulkMoveTo call; sails also change size.
]=] },
		{ [=[
		return cf
]=], [=[
		return cf
	end
	smallWorks(self, distance or 0)
	if math.abs(dark - self.darkAt) > CFG.DarkStep or (dark == 0) ~= (self.darkAt == 0) then
		ShipView.lantern(self, self.lit)
]=] },
		{ [=[
function ShipView.frame(now: number)
]=], [=[
function ShipView.frame(now: number)
	if not ash then
		local module = ReplicatedStorage:FindFirstChild("AshRoof")
		ash = module and require(module) :: any
	end
	dark = ash and math.clamp(ash.light or 0, 0, 1) or 0
]=] },
	} },
	{ "ReplicatedStorage.Ships.ShipWorld", {
		{ [=[
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	if abs(px) - (ha.beam + hb.beam) * 0.5 > Combat.BoardRange or abs(pz) > (ha.length + hb.length) * 0.35 then
]=], [=[
	local ha, hb = ShipConfig.hull(a.hull), ShipConfig.hull(b.hull)
	if abs(px) - (ha.beam + hb.beam) * 0.5 > Combat.BoardRange * (a.stats.board or 1) * (b.stats.boarded or 1) or abs(pz) > (ha.length + hb.length) * 0.35 then
]=] },
	} },
	{ "ServerScriptService.CompanyService", {
		{ [=[
local budget: { [Player]: { left: number, at: number } } = {}
]=], [=[
local budget: { [Player]: { left: number, at: number } } = {}
local met: { [Player]: { [string]: number } } = {} -- how often a deed against one and the same foe has counted this session
local fresh: { [Player]: number } = {} -- deeds counted since the captain's book was last sent
]=] },
		{ [=[

-- Tied up: what she is worth now is what she will be worth next time, and the crew is paid.
]=], [=[

-- A deed for the small works. The same foe counts once (bolts a few times more), so that two friends cannot earn anything off each other all evening.
local function deed(player: Player, c: any, work: string, by: number, foe: any?)
	if foe then
		local list = met[player] or {}
		met[player] = list
		local key = work .. ":" .. (foe.owner and "p" .. foe.owner.UserId or foe.id)
		if (list[key] or 0) >= (work == "BoltRacks" and R.WorkHits or 1) then
			return
		end
		list[key] = (list[key] or 0) + 1
	end
	local step = Company.deed(c, work, by)
	if by == 1 then
		fresh[player] = fresh[player] or os.clock()
	end
	if step then
		say(player, Data.Works[work].name, "Earned by what you did out here. Any yard can fit it.")
		fresh[player] = 0
	end
end

-- Tied up: what she is worth now is what she will be worth next time, and the crew is paid.
]=] },
		{ [=[
	c.sound += 1 -- a voyage worth a page
]=], [=[
	c.sound += 1 -- a voyage worth a page
	deed(player, c, "LashedBarrels", 1)
]=] },
		{ [=[

local function mendBeat(player: Player, c: any, ship: any, dt: number)
]=], [=[

-- what simply passes: minutes under full sail, minutes in the dark, fires gone out
local function deedBeat(player: Player, c: any, ship: any, place: any, dt: number)
	if place.harbour == nil and ship.input.sail >= ShipConfig.MostSail and math.abs(ship.state.u) > R.MoorSpeed then
		deed(player, c, "RunningGear", dt / 60)
	end
	if place.harbour == nil and place.night then
		deed(player, c, "DeckLamps", dt / 60)
	end
	local burns = ship.damage.burning > 0
	if ship.ablaze and not burns then
		deed(player, c, "SandBuckets", 1)
	end
	ship.ablaze = burns
	if fresh[player] and os.clock() - fresh[player] > R.WorkTell then
		fresh[player] = nil
		Service.push(player)
	end
end

local function mendBeat(player: Player, c: any, ship: any, dt: number)
]=] },
		{ [=[
	ShipService.world():patch(ship.id, job.hull, job.sails, job.mast)
]=], [=[
	ShipService.world():patch(ship.id, job.hull, job.sails, job.mast)
	deed(player, c, "Caulking", 1)
]=] },
		{ [=[
-- These change what a ship at sea is made of: only with her tied up.
local ASHORE = { pickShip = true, raise = true, repair = true, upgrade = true, fit = true, unfit = true }
]=], [=[
-- These change what a ship at sea is made of: only with her tied up.
local ASHORE = { pickShip = true, raise = true, repair = true, upgrade = true, fit = true, unfit = true, work = true }
]=] },
		{ [=[
			mendBeat(player, c, ship, dt)
]=], [=[
			mendBeat(player, c, ship, dt)
			deedBeat(player, c, ship, place, dt)
]=] },
		{ [=[
		return best
]=], [=[
		return best
	end
	function h.deed(ship, work, by, foe)
		local player = ship and captains[ship.id]
		local c = player and Service.state(player)
		if c then
			deed(player, c, work, by, foe)
		end
]=] },
		{ [=[
end
function admin.dread(player, c, args)
]=], [=[
end
function admin.works(_, c)
	local h = Company.hulk(c)
	local step = ((h.work.Caulking or 0) + 1) % 4
	for id, w in Data.Works do
		h.work[id], c.deeds[id] = step > 0 and step or nil, step > 0 and w.need[step] or nil
	end
	return step > 0 and ("Every small work at step %d."):format(step) or "Every small work is gone."
end
function admin.deeds(_, c)
	for id, w in Data.Works do
		local next_ = w.need[math.min(3, Company.earned(c, id) + 1)]
		c.deeds[id] = next_
	end
	return "The next step of every small work is earned. Pay for it at a yard."
end
function admin.dread(player, c, args)
]=] },
		{ [=[
		end
		afloat[player], mending[player], budget[player], cleaned[player], whisperAt[player] = nil, nil, nil, nil, nil
]=], [=[
		end
		afloat[player], mending[player], budget[player], cleaned[player], whisperAt[player], met[player], fresh[player] = nil, nil, nil, nil, nil, nil, nil
]=] },
	} },
	{ "ServerScriptService.ShipService", {
		{ [=[
ShipService.Sunk = sunk.Event -- (shipId, hullId, x, z, byShipId?)
-- CompanyService puts its functions in here: struck(ship, share), sunk(ship), removed(ship, why), claimed(ship, prey, choice). Empty: ships without a company.
]=], [=[
ShipService.Sunk = sunk.Event -- (shipId, hullId, x, z, byShipId?)
-- CompanyService puts its functions in here: struck(ship, share), sunk(ship), removed(ship, why), claimed(ship, prey, choice), deed(ship, work, by, foe?). Empty: ships without a company.
]=] },
		{ [=[
	lastHitBy[ship.id] = from
]=], [=[
	lastHitBy[ship.id] = from
	company("deed", ShipService.get(from), "BoltRacks", 1, ship)
]=] },
		{ [=[
	tell(a, "rammed", a.id, b.id, math.round(closing))
]=], [=[
	tell(a, "rammed", a.id, b.id, math.round(closing))
	company("deed", a, "StemBands", 1, b)
]=] },
		{ [=[
	tell(ship, "wave", ship.id, math.round(taken))
]=], [=[
	tell(ship, "wave", ship.id, math.round(taken))
	company("deed", ship, "StormLines", 1)
]=] },
		{ [=[
	tell(ship, "sinking", ship.id, ship.damage.sinkingAt)
]=], [=[
	tell(ship, "sinking", ship.id, ship.damage.sinkingAt)
	company("deed", ShipService.get(by or lastHitBy[ship.id]), "TakenBoards", 1, ship)
]=] },
		{ [=[
	company("claimed", a, b, choice)
]=], [=[
	company("claimed", a, b, choice)
	company("deed", a, "Grapnels", 1, b)
]=] },
	} },
	{ "StarterPlayer.StarterPlayerScripts.AdminClient", {
		{ [=[
		}, nextO())
		row(cl, "Dread", nil, "HOW AFRAID THE CREW IS, 0 TO 100", { tool("-25", "dread", { by = -25 }, 64), tool("+25", "dread", { by = 25 }, 64) }, nextO())
]=], [=[
		}, nextO())
		row(cl, "Small works", nil, "ALL TEN, ONE STEP FURTHER EACH TIME, THEN NONE; OR ONLY THE DEEDS FOR THE NEXT STEP", { tool("Step", "works", nil, 80, "primary"), tool("Deeds", "deeds") }, nextO())
		row(cl, "Dread", nil, "HOW AFRAID THE CREW IS, 0 TO 100", { tool("-25", "dread", { by = -25 }, 64), tool("+25", "dread", { by = 25 }, 64) }, nextO())
]=] },
	} },
}
-- { folder, name, source } of scripts that are not in the file yet
local NEW: { { string } } = {
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end

local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
local wrong, writes, fresh, stands = {}, {}, 0, 0
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, "no script " .. entry[1])
		continue
	end
	local src = m.Source
	local list = entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		-- what was added holds the old lines too: the longer text tells whether a piece is in
		local there = #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1
		if there then
			stands += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			fresh += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if #src >= 200000 then
		table.insert(wrong, entry[1] .. " would grow past 200,000 characters")
	end
	if src ~= m.Source then
		table.insert(writes, { m, src })
	end
end
local made = {}
for _, n in NEW do
	local folder = find(n[1])
	local now = folder and folder:FindFirstChild(n[2])
	if not folder then
		table.insert(wrong, "no folder " .. n[1])
	elseif MODE == "undo" then
		if now then
			table.insert(made, function()
				now:Destroy()
			end)
		end
	elseif not now or now.Source ~= n[3] then
		table.insert(made, function()
			local m = now or Instance.new("ModuleScript")
			m.Name, m.Source, m.Parent = n[2], n[3], folder
		end)
	end
end
if #wrong > 0 then
	for _, w in wrong do
		warn("[ShipPartsInstall] " .. w)
	end
	error(("[ShipPartsInstall] %d pieces do not fit, nothing was changed"):format(#wrong), 0)
end
print(("[ShipPartsInstall] %s: %d pieces to write in %d scripts, %d stand already, %d scripts to add or take out"):format(MODE, fresh, #writes, stands, #made))
if MODE ~= "check" then
	for _, w in writes do
		w[1].Source = w[2]
	end
	for _, make in made do
		make()
	end
	print("[ShipPartsInstall] done")
end
