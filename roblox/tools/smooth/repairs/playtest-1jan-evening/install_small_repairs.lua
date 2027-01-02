-- Elysium: small repairs from the read-through of the playtest file of Jan 1 2027, 19:45 (README.md beside this file).
-- Run in Edit mode, playtest file only. "check" changes nothing; "install" checks first and changes nothing if one text does not fit.
-- Safe to run twice. Goes in first, before diving, the sea and the crews. The sea's own repair (roughAt) is in the sea thread's new version.
local MODE = "check"
local PATCHES = { -- script, old text, new text, how often the old text may stand there, which one to change
	-- the boulder crabs asked for a fighter before CombatServer had made its hook: a warning and a second try at every start
	{ "ServerScriptService.CreatureService", [==[
	MINDS.start(World)
	local struck =]==], [==[
	ServerStorage:WaitForChild("CombatNPC") -- CombatServer makes it last; the minds ask for fighters at once
	MINDS.start(World)
	local struck =]==] },
	-- who leaves the game no longer stays in the table
	{ "ServerScriptService.AdminServer", [==[
local lastCall = {}
]==], [==[
local lastCall = setmetatable({}, { __mode = "k" })
]==] },
	-- crystals at a cave mouth went on and off for someone standing just at the edge
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [==[
far = 260, near = 110, lowLevel = 3 }]==], [==[
far = 260, near = 110, leave = 1.08, lowLevel = 3 } -- leave: what shows goes again a little further out than it came]==] },
	{ "StarterPlayer.StarterPlayerScripts.CaveLook", [==[
math.max(p.Size.X, p.Size.Z) / 2 < reach
]==], [==[
math.max(p.Size.X, p.Size.Z) / 2 < reach * (if p.LocalTransparencyModifier < 0.5 then CONFIG.leave else 1)
]==] },
	-- old installers left ship and diving lines in two or three times; same result as the crews' installer, which then finds its work done
	{ "ServerScriptService.GameServer", [=[
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=],
[=[
require(game:GetService("ServerScriptService"):WaitForChild("SeaFavourService")).init({ current = current, notify = notify }) -- [ElysiumLeviathans]
require(game:GetService("ServerScriptService"):WaitForChild("CompanyService")).init({ current = current, notify = notify }) -- [ElysiumShips]
-- [ElysiumDiving] swimming and diving: breath, cold, finds, diver's kit
local DIVE = require(game:GetService("ServerScriptService"):WaitForChild("DiveService"))
DIVE.init({ current = current, notify = notify, carry = carry }) -- [ElysiumDiving] end
]=] },
	{ "ReplicatedStorage.ItemData", [=[
 do Items[id] = def end
		end
	end
end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

]=],
[=[
 do Items[id] = def end
		end
	end
end

-- [ElysiumShips] ship materials and ship parts (ReplicatedStorage.Ships.ShipItems)
local ships = script.Parent:FindFirstChild("Ships")
local shipItems = ships and ships:FindFirstChild("ShipItems")
if shipItems then
	for id, def in require(shipItems).Items do
		Items[id] = def
	end
end
-- [ElysiumShips] end

-- [ElysiumDiving] what the seabed gives and what a diver wears (ReplicatedStorage.Diving.DiveItems)
do
	local set = script.Parent:WaitForChild("Diving", 5)
	local m = set and set:FindFirstChild("DiveItems")
	if m then
		local ok, D = pcall(require, m)
		if ok and type(D) == "table" then
			for id, def in pairs(D.Items) do Items[id] = def end
		end
	end
end -- [ElysiumDiving] end

]=] },
	{ "ReplicatedStorage.ControlsData", [=[
ll while riding)", kb = { K.X }, pad = { K.ButtonB } },
	},
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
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
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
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
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
]=],
[=[
ll while riding)", kb = { K.X }, pad = { K.ButtonB } },
	},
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
	{ -- [ElysiumDiving]
		name = "Swimming and diving",
		{ text = "Swim where you look", kb = { K.W, K.A, K.S, K.D }, pad = { "Left stick" } },
		{ text = "Up; out of the water at a ledge or a ship's side", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Down: a duck dive from the surface", kb = { K.C }, pad = { K.ButtonB } },
		{ text = "Strong strokes, which use breath", kb = { K.LeftControl }, pad = { K.ButtonL3 } },
		{ text = "Kick: one burst of speed", kb = { K.Q }, pad = { K.ButtonX } },
	}, -- [ElysiumDiving] end
]=] },
}
-- F2 showed the two rows of strike schools twice
local TWICE = { "StarterPlayer.StarterPlayerScripts.AdminClient", "\t-- [ElysiumStrikes] every school in StrikeData.Schools.Order is listed here by itself\n", "\n\tend\n" }

local ScriptEditorService = game:GetService("ScriptEditorService")
if game:GetService("RunService"):IsRunning() then error("[small repairs] stop the playtest first") end
local function scriptAt(path)
	local at = game
	for name in path:gmatch("[^%.]+") do
		at = at and (at == game and game:GetService(name) or at:FindFirstChild(name))
	end
	return at
end
local function spot(s, what, from) return s:find(what, from or 1, true) end

local sources, order, faults = {}, {}, {}
local function read(path)
	if not sources[path] then
		local s = scriptAt(path)
		if not s then table.insert(faults, "no script " .. path) return nil end
		sources[path] = { script = s, text = (s.Source:gsub("\r\n", "\n")), changed = 0 }
		table.insert(order, path)
	end
	return sources[path]
end
for i, p in ipairs(PATCHES) do
	local s = read(p[1])
	if s and not (spot(s.text, p[3]) and not (#p[3] < #p[2] and spot(s.text, p[2]))) then
		local a, b = spot(s.text, p[2])
		if not a or spot(s.text, p[2], b + 1) then
			table.insert(faults, ("%s: text %d does not stand there exactly once"):format(p[1], i))
		else
			s.text, s.changed = s.text:sub(1, a - 1) .. p[3] .. s.text:sub(b + 1), s.changed + 1
		end
	end
end
do
	local s = read(TWICE[1])
	local a, b = nil, nil
	if s then a, b = spot(s.text, TWICE[2]) end
	local c = a and spot(s.text, TWICE[2], b + 1)
	if c then
		local _, e1 = spot(s.text, TWICE[3], a)
		local _, e2 = spot(s.text, TWICE[3], c)
		if e1 and e2 and s.text:sub(a, e1) == s.text:sub(c, e2) then
			s.text, s.changed = s.text:sub(1, c - 1) .. s.text:sub(e2 + 1), s.changed + 1
		else
			table.insert(faults, "AdminClient: the two strike blocks differ; look by hand")
		end
	end
end
for _, f in ipairs(faults) do warn("[small repairs] " .. f) end
if #faults > 0 then print("[small repairs] nothing changed") return end
for _, path in ipairs(order) do
	local s = sources[path]
	if s.changed == 0 then
		print("[small repairs] already so: " .. path)
	elseif MODE == "install" then
		ScriptEditorService:UpdateSourceAsync(s.script, function() return s.text end)
		print(("[small repairs] %s: %d places"):format(path, s.changed))
	else
		print(("[small repairs] would change %s: %d places"):format(path, s.changed))
	end
end
