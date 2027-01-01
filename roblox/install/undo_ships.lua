-- Elysium: takes Ships out again. Run in Edit mode from the command bar.
local NEW, PATCHES = {}, {}
table.insert(NEW, 'ReplicatedStorage.Ships')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipConfig')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipSim')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipGunnery')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipDamage')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipWhirl')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipWorld')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipCaptain')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipDeck')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipPredict')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipCamera')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipFire')
table.insert(NEW, 'ReplicatedStorage.Ships.ThrownSheet')
table.insert(NEW, 'ReplicatedStorage.Ships.WashWindow')
table.insert(NEW, 'ReplicatedStorage.Ships.DeckWash')
table.insert(NEW, 'ReplicatedStorage.Ships.BowWave')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipWash')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipSkirt')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipSpray')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipLine')
table.insert(NEW, 'ReplicatedStorage.Ships.SailorData')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipFigures')
table.insert(NEW, 'ReplicatedStorage.Ships.SailorPose')
table.insert(NEW, 'ReplicatedStorage.Ships.CrewWatch')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipCrew')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipHands')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipView')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipClient')
table.insert(NEW, 'ReplicatedStorage.Ships.Muster')
table.insert(NEW, 'ReplicatedStorage.Ships.CompanyData')
table.insert(NEW, 'ReplicatedStorage.Ships.Company')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipItems')
table.insert(NEW, 'ReplicatedStorage.Ships.ShipStation')
table.insert(NEW, 'ReplicatedStorage.Ships.MusterClient')
table.insert(NEW, 'ReplicatedStorage.Ships.CompanyClient')
table.insert(NEW, 'ServerScriptService.ShipService')
table.insert(NEW, 'ServerScriptService.MusterService')
table.insert(NEW, 'ServerScriptService.CompanyService')
table.insert(NEW, 'ServerScriptService.ShipSailors')
table.insert(NEW, 'ServerScriptService.ShipServer')
table.insert(NEW, 'StarterPlayer.StarterPlayerScripts.ShipBoot')
table.insert(PATCHES, { path = 'ServerScriptService.NpcService', hunks = { { [=[
function N.start()
	reg = Quests.registry()
]=], [=[
-- [ElysiumShips] A dressed body for whoever shows people of their own (ShipSailors). Yields; nil on failure.
-- own = { drawn = as in NpcOutfits.drawn, gear = as in NpcOutfits.gear }. Not before ready().
function N.ready(): boolean
	return reg ~= nil
end

function N.figure(id: string, race: string, look: any, outfit: string, own: any): Model?
	reg.drawn[id], reg.gear[id] = own.drawn, own.gear
	return buildRig(id, race, look, outfit)
end

function N.start()
	reg = Quests.registry()
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.CharacterLayers', hunks = { { [=[
function L.apply(char, key, joint, cf)
	local s = states[char]
	if not s then return cf end
]=], [=[
function L.apply(char, key, joint, cf)
	local s = states[char]
	if not s then return cf end
	-- [ElysiumShips] somebody working at a post of a ship (ShipHands): work = { turn = {[key] = rotation against the parent part}, shift, weight }
	local work = s.work
	if work and not s.puppet and work.turn[key] then
		local a0 = joint:IsA("Motor6D") and joint.C0 or joint.Attachment0 and joint.Attachment0.CFrame or CFrame.identity
		local held = a0.Rotation:Inverse() * work.turn[key] * a0.Rotation
		if key == "R" then held = ANIM.offset(joint, work.shift) * held end
		return cf:Lerp(held, work.weight)
	end
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
local lastCall = {}
local function invoke(]=], [=[
-- [ElysiumShips] ships from ShipConfig: spawn yours or a foe, wound her, mend her, clear the sea
handlers.Ship = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("ShipAdmin")
	if not hook then return { ok = false, msg = "Ships are not installed." } end
	if type(op) ~= "string" or op == "catalog" then return { ok = false, msg = "Unknown ship tool." } end
	return hook:Invoke(op, player, args)
end
-- [ElysiumShips] the ship's company: own a hull, sign an officer on, fill the hold, set the dread
handlers.Company = function(player, op, args)
	local hook = ServerStorage:FindFirstChild("CompanyAdmin")
	if not hook then return { ok = false, msg = "Ships' companies are not installed." } end
	if type(op) ~= "string" or op == "catalog" then return { ok = false, msg = "Unknown crew tool." } end
	return hook:Invoke(op, player, args)
end

local lastCall = {}
local function invoke(]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
]=], [=[
{ { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
	-- [ElysiumShips] every hull in ShipConfig is listed here by itself
	local okShips, shipConfig = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("Ships", 20):WaitForChild("ShipConfig", 20)) end)
	if okShips and type(shipConfig) == "table" then
		for i, id in ipairs(shipConfig.HullOrder) do
			row(tl, "Ship: " .. shipConfig.Hulls[id].name, nil, "SAIL PUTS YOU ABOARD AT THE WHEEL; MINE AND FOE LIE IN THE DEEP WATER YOU FACE", {
				{ text = "Sail", variant = "primary", width = 80, onClick = function() call("Ship", "sail", { id = id }) end },
				{ text = "Mine", width = 80, onClick = function() call("Ship", "spawn", { id = id }) end },
				{ text = "Foe", width = 80, onClick = function() call("Ship", "spawn", { id = id, foe = true }) end },
			}, 40 + i)
		end
		row(tl, "Ship under my feet", nil, "TAKE A QUARTER OF HER HULL, BREAK HER MAST, MAKE HER WHOLE, OR LAY HER IN THE GREAT WHIRLPOOL", {
			{ text = "Hit", width = 80, onClick = function() call("Ship", "hit") end },
			{ text = "Mast", width = 80, onClick = function() call("Ship", "mast") end },
			{ text = "Mend", width = 80, onClick = function() call("Ship", "mend") end },
			{ text = "Whirlpool", width = 100, onClick = function() call("Ship", "whirl") end },
			{ text = "Clear all", width = 100, onClick = function() call("Ship", "clear") end },
		}, 41 + #shipConfig.HullOrder)
	end
	-- [ElysiumShips] the ship's company, a tab of its own: every hull, officer and part in CompanyData is listed by itself
	local okCrew, company = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("Ships", 20):WaitForChild("CompanyData", 20)) end)
	if okShips and okCrew and type(company) == "table" then
		local ct = addTab("Ship", 10)
		local cl = scroller(ct, { Size = UDim2.fromScale(1, 1) })
		local o = 0
		local function nextO() o += 1 return o end
		local function tool(text, op, args, width, variant) return { text = text, width = width or 80, variant = variant, onClick = function() call("Company", op, args) end } end
		row(cl, "Ship's book", nil, "OPEN IT WHEREVER YOU STAND; PUT YOUR SHIP TO SEA OFF THE NEAREST PIER", { { text = "Open", width = 80, onClick = function()
			require(game:GetService("ReplicatedStorage").Ships.CompanyClient).open("ship")
		end }, tool("To sea", "launch", nil, 80, "primary") }, nextO())
		for _, id in ipairs(shipConfig.HullOrder) do
			row(cl, "Own: " .. shipConfig.Hulls[id].name, nil, "YOURS, WHOLE, WITH A FULL CREW", { tool("Take", "ship", { id = id }, 80, "primary") }, nextO())
		end
		row(cl, "Crew and hold", nil, "FILL HANDS AND HOLD; EVERY UPGRADE ON OR OFF; FIVE MORE PAGES IN THE LOG", {
			tool("Fill", "fill"), tool("Upgrade", "level"), tool("Log", "log"),
		}, nextO())
		row(cl, "Dread", nil, "HOW AFRAID THE CREW IS, 0 TO 100", { tool("-25", "dread", { by = -25 }, 64), tool("+25", "dread", { by = 25 }, 64) }, nextO())
		for _, id in ipairs(company.OfficerOrder) do
			local officer = company.Officers[id]
			row(cl, "Officer: " .. officer.name, nil, string.upper(company.Posts[officer.post].name), {
				tool("Sign on", "officer", { id = id }, 90, "primary"), tool("Chapter", "chapter", { id = id }, 90),
			}, nextO())
		end
		local okPosts, muster = pcall(function() return require(game:GetService("ReplicatedStorage"):WaitForChild("Ships", 20):WaitForChild("Muster", 20)) end)
		for _, id in ipairs(okPosts and muster.Order or {}) do
			row(cl, "Post: " .. muster.Posts[id].name, nil, "PUTS YOU THERE ON THE SHIP UNDER YOUR FEET, SIGNED ON; THEN PRESS E", { tool("Stand", "post", { id = id }, 80, "primary") }, nextO())
		end
		row(cl, "Crew of players", nil, "NO HIRED HANDS AT ALL; OVER THE SIDE; SHARE OUT A PRIZE AS IF TAKEN", {
			tool("No hands", "nohands", nil, 100), tool("Overboard", "over", nil, 100), tool("Prize", "prize"),
		}, nextO())
		row(cl, "Reset my ships", C.Danger, "SHIPS, CREW, OFFICERS AND LOG OF THIS CHARACTER", { tool("Reset", "reset") }, nextO())
	end
	-- [ElysiumShips] end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ItemData', hunks = { { [=[

-- What a new Ringbearer starts with.]=], [=[

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- What a new Ringbearer starts with.]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.GameServer', hunks = { { [=[
				lore = (type(c.lore) == "table" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw, pm = c.lore.pm } or c.lore, -- [ElysiumLore]
]=], [=[
				lore = (type(c.lore) == "table" and c.lore.nf ~= nil) and { v = c.lore.v, q = c.lore.q, f = c.lore.f, r = c.lore.r, sw = c.lore.sw, pm = c.lore.pm } or c.lore, -- [ElysiumLore]
				ship = c.ship, -- [ElysiumShips] ships, crew, hold, officers and the log (CompanyService)
]=] }, { [=[
				lore = type(c.lore) == "table" and c.lore or nil, -- [ElysiumLore] quests, flags, standing (QuestService)
]=], [=[
				lore = type(c.lore) == "table" and c.lore or nil, -- [ElysiumLore] quests, flags, standing (QuestService)
				ship = type(c.ship) == "table" and c.ship or nil, -- [ElysiumShips] checked by CompanyService on first use
]=] }, { [=[
require(game:GetService("ServerScriptService"):WaitForChild("StyleService")).init({ current = current, notify = notify })
]=], [=[
require(game:GetService("ServerScriptService"):WaitForChild("StyleService")).init({ current = current, notify = notify })
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.ControlsData', hunks = { { [=[
	{
		name = "World",]=], [=[
	{ -- [ElysiumShips]
		name = "At the wheel",
		{ text = "More sail, less sail", kb = { K.W, K.S }, pad = { K.DPadUp, K.DPadDown } },
		{ text = "Turn the wheel", kb = { K.A, K.D }, pad = { "Left stick" } },
		{ text = "Look: the side you look at is the side that fires", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Aim closer; fire", kb = { "RMB", "LMB" }, pad = { K.ButtonL2, K.ButtonR2 } },
		{ text = "Fire oil bolts", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Brace the crew against bolts and waves", kb = { K.F }, pad = { K.ButtonL1 } },
		{ text = "Throw the lines at a crippled ship", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Leave the wheel", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "The ship's book: crew, hold, parts, log", kb = { K.C }, pad = { K.ButtonY } },
		{ text = "Hands to repairs, or back", kb = { K.T }, pad = { K.DPadLeft } },
		{ text = "Light the lantern, or put it out", kb = { K.L }, pad = { K.DPadRight } },
	},
	{ -- [ElysiumShips]
		name = "At a post on a ship",
		{ text = "Take the post you stand at, or ask to sign on", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "The work: loose, haul, strike, throw, call it out", kb = { "LMB" }, pad = { K.ButtonR2 } },
		{ text = "Oil bolts at the bows; cut the harpoon's line", kb = { K.R }, pad = { K.ButtonR1 } },
		{ text = "Look along the bows", kb = { "Mouse" }, pad = { "Right stick" } },
		{ text = "Leave the post", kb = { K.X }, pad = { K.ButtonB } },
		{ text = "Captain: take somebody on, or not", kb = { K.Y, K.N }, pad = { "In the ship's book" } },
	},
	{
		name = "World",]=] } } })

local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- 1. every place first; one that has changed stops the whole undo
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s, "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	for i = #p.hunks, 1, -1 do
		local was, put = p.hunks[i][1], p.hunks[i][2]
		local at = string.find(src, put, 1, true)
		if at then
			src = src:sub(1, at - 1) .. was .. src:sub(at + #put)
		else
			assert(string.find(src, was, 1, true), ("line %d has changed in %s, nothing was taken out"):format(i, p.path))
		end
	end
	table.insert(planned, { script = s, source = src })
end
for _, p in ipairs(planned) do p.script.Source = p.source end
-- 2. the scripts of its own
local gone = 0
for i = #NEW, 1, -1 do
	local s = find(NEW[i])
	if s then s:Destroy() gone += 1 end
end
print("[ShipsUndo] done: " .. #planned .. " scripts put back, " .. gone .. " taken out")

