-- Elysium: the ship's book says when Hearthholm's bay opens, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-10. The undo of 3-10 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back
-- Built by roblox/ships/rework/build_bar.py: do not edit.
local MODE = "install"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipBarBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {

}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.HarbourBerths", {
		{ [=[
-- desk: where the ship's book opens (x, y, z). at: its marker in ElysiumMap.Locations, when it has one. town: the place above it that has no water of its own: the book opens there too.
-- post: the map has nothing there yet, so a mooring post with a lamp stands at the desk. least: the desk lies on a height, and only somebody above this is there. most: no longer ship fits.
export type Place = { id: string, name: string, desk: { number }, at: string?, town: { any }?, post: boolean?, least: number?, most: number?, S: { Berth }, M: { Berth }, G: { Berth }, reach: number? }

local HarbourBerths = {}

HarbourBerths.Places = {
	{ id = "hearthholm", name = "Hearthholm wharf", desk = { -6657, 4, 5244 }, at = "hearthholm.wharf",
]=], [=[
-- desk: where the ship's book opens (x, y, z). at: its marker in ElysiumMap.Locations, when it has one. town: the place above it that has no water of its own: the book opens there too.
-- post: the map has nothing there yet, so a mooring post with a lamp stands at the desk. least: the desk lies on a height, and only somebody above this is there. most: no longer ship fits. bar: the highest spot of the sand that lies across the way to sea at low tide (x, z); dug away, it says nothing any more.
export type Place = { id: string, name: string, desk: { number }, at: string?, town: { any }?, post: boolean?, least: number?, most: number?, bar: { number }?, S: { Berth }, M: { Berth }, G: { Berth }, reach: number? }

local HarbourBerths = {}

HarbourBerths.Places = {
	{ id = "hearthholm", name = "Hearthholm wharf", desk = { -6657, 4, 5244 }, at = "hearthholm.wharf", bar = { -7850, 6344 },
]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyData", {
		{ [=[
	RowFrom = 170, -- studs: a ship that lies further out than this is reached by her own boat, out and home
]=], [=[
	RowFrom = 170, -- studs: a ship that lies further out than this is reached by her own boat, out and home
	BarClear = 1, BarStep = 20, BarLook = 3600, -- a sand bar before a harbour: studs of water she needs under her there; how finely and how far ahead the tide is looked at, in seconds
]=] },
	} },
	{ "ServerScriptService.CompanyService", {
		{ [=[

function do_.launch(player, c, _, place)
]=], [=[

-- " The sand across the bay lies dry ...": how long until she can leave a harbour with a bar. Asked of the sea itself, so it falls silent where a channel is dug.
local function barred(pier: any, hullId: string): string
	local bar = pier.bar
	if not bar then
		return ""
	end
	local sea, now, need = ShipWaters.of(pier.desk[2]), workspace:GetServerTimeNow(), ShipConfig.hull(hullId).draft + R.BarClear
	for wait_ = 0, R.BarLook, R.BarStep do
		if sea.depth(bar[1], bar[2], now + wait_) >= need then
			return if wait_ == 0 then "" else (" A sand bar closes this bay until the water rises: about %d min."):format(math.ceil(wait_ / 60))
		end
	end
	return " A sand bar closes this bay to a ship of her draught."
end

function do_.launch(player, c, _, place)
]=] },
		{ [=[
	end
	return true, before .. where .. (if rowed then ", in the deep water. Your hands row you out to her." else ". Climb her side.") .. (if pier.closed and before == "" then " These walls have no way out to the sea: for a voyage, launch at another harbour." else "")
]=], [=[
	end
	return true, before .. where .. (if rowed then ", in the deep water. Your hands row you out to her." else ". Climb her side.") .. (if pier.closed and before == "" then " These walls have no way out to the sea: for a voyage, launch at another harbour." else "") .. (if before == "" then barred(pier, c.ship) else "")
]=] },
	} },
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
local function sum(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local wrong, todo, there, steps = {}, 0, 0, {}
local ships, store = find("ReplicatedStorage.Ships"), game:GetService("ServerStorage")
local keep = store:FindFirstChild(KEEP)
if not ships then
	error("[ShipBar] no ReplicatedStorage.Ships: the ships are not in this file", 0)
end
for _, w in WHOLE do
	local name, long, check, text = w[1], w[2], w[3], w[4]
	local m = ships:FindFirstChild(name)
	local old = keep and keep:FindFirstChild(name)
	if MODE == "undo" then
		if long == 0 then
			if m then
				todo += 1
				table.insert(steps, function()
					m:Destroy()
				end)
			end
		elseif m and old then
			todo += 1
			table.insert(steps, function()
				m.Source = old.Source
			end)
		else
			table.insert(wrong, name .. ": no kept text to go back to")
		end
	elseif m and m.Source == text then
		there += 1
	elseif long == 0 then
		if m then
			table.insert(wrong, name .. ": a module of that name is there already, with another text")
		else
			todo += 1
			table.insert(steps, function()
				local new = Instance.new("ModuleScript")
				new.Name, new.Source, new.Parent = name, text, ships
			end)
		end
	elseif not m then
		table.insert(wrong, name .. ": not there")
	elseif #m.Source ~= long or sum(m.Source) ~= check then
		table.insert(wrong, ("%s: has changed since this was made (%d characters, expected %d)"):format(name, #m.Source, long))
	else
		todo += 1
		table.insert(steps, function()
			local box = store:FindFirstChild(KEEP) or Instance.new("Folder")
			box.Name, box.Parent = KEEP, store
			local copy = box:FindFirstChild(name) or Instance.new("ModuleScript")
			copy.Name, copy.Source, copy.Parent = name, m.Source, box
			m.Source = text
		end)
	end
end
local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, entry[1] .. ": not there")
		continue
	end
	local src, list = m.Source, entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		if #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1 then
			there += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			todo += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if src ~= m.Source then
		table.insert(steps, function()
			m.Source = src
		end)
	end
end
for _, w in wrong do
	warn("[ShipBar] " .. w)
end
print(("[ShipBar] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipBar] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipBar] done: " .. MODE)
end
