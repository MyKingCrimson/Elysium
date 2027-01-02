-- Elysium: a boat to be had at every landing, for the PLAYTEST file. Edit mode, command bar. No uploads, no models, can be run again.
-- After 3-10 (and after 3-11, if that goes in). The undo of 3-10 and 3-11 needs this one's undo first.
--   MODE "check"    changes nothing, says what fits
--   MODE "install"  only if everything fits
--   MODE "undo"     puts every line back
-- Built by roblox/ships/rework/build_landings.py: do not edit.
local MODE = "install"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipLandingsBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {

}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
local PATCHES: { { any } } = {
	{ "ReplicatedStorage.Ships.Company", {
		{ [=[
export type Officer = { ch: number, path: string?, since: number }
export type Place = { deep: number, shore: number, night: boolean, harbour: string?, beast: boolean }
]=], [=[
export type Officer = { ch: number, path: string?, since: number }
export type Place = { deep: number, shore: number, night: boolean, harbour: string?, pier: string?, beast: boolean }
]=] },
		{ [=[

function Company.yardRepair(c: C, harbour: string): number
	local h = Company.hulk(c)
	if not h then
		return 0
	end
	local hull = ShipConfig.hull(c.ship :: string)
	return ceil(((1 - h.hp) * hull.hullHealth + (1 - h.sl) * hull.sailHealth * 0.5) * R.YardGold * Data.Harbours[harbour].repair)
]=], [=[

-- harbour nil: at a landing without a yard
function Company.yardRepair(c: C, harbour: string?): number
	local h = Company.hulk(c)
	if not h then
		return 0
	end
	local hull = ShipConfig.hull(c.ship :: string)
	return ceil(((1 - h.hp) * hull.hullHealth + (1 - h.sl) * hull.sailHealth * 0.5) * R.YardGold * (harbour and Data.Harbours[harbour] or Data.Landing).repair)
]=] },
		{ [=[
end

Deals.buyShip = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = harbourOf(at)
]=], [=[
end
-- a yard, or what a landing without one can do: a skiff, a laid-up ship, raising and repairs
local function yardOf(id: string?, place: Place?): any
	return harbourOf(id) or place and place.pier and Data.Landing or nil
end

Deals.buyShip = {
	quote = function(c: C, a: any, at: string?, place: Place?): (Cost?, string?)
		local h = yardOf(at, place)
]=] },
		{ [=[
Deals.pickShip = {
	quote = function(c: C, a: any, at: string?, _place: Place?): (Cost?, string?)
		if not harbourOf(at) or not c.ships[a.id] or c.ship == a.id then
]=], [=[
Deals.pickShip = {
	quote = function(c: C, a: any, at: string?, place: Place?): (Cost?, string?)
		if not yardOf(at, place) or not c.ships[a.id] or c.ship == a.id then
]=] },
		{ [=[
Deals.raise = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h or not h.down then
]=], [=[
Deals.raise = {
	quote = function(c: C, _a: any, at: string?, place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not yardOf(at, place) or not h or not h.down then
]=] },
		{ [=[
Deals.repair = {
	quote = function(c: C, _a: any, at: string?, _place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not harbourOf(at) or not h then
			return nil, "No yard here."
		elseif h.down then
			return nil, "She lies on the bottom. Raise her first."
		elseif h.hp >= 1 and h.sl >= 1 then
			return nil, "She is whole."
		end
		return cost(Company.yardRepair(c, at :: string)), nil
]=], [=[
Deals.repair = {
	quote = function(c: C, _a: any, at: string?, place: Place?): (Cost?, string?)
		local h = Company.hulk(c)
		if not yardOf(at, place) or not h then
			return nil, "No yard here."
		elseif h.down then
			return nil, "She lies on the bottom. Raise her first."
		elseif h.hp >= 1 and h.sl >= 1 then
			return nil, "She is whole."
		end
		return cost(Company.yardRepair(c, at)), nil
]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyData", {
		{ [=[
Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
]=], [=[
Data.HarbourOrder = { "hearthholm", "dalbry", "ashenfell", "stormwall", "sirens_end" }
-- A pier or landing without a yard, above or below: somebody there sells a skiff, fetches a laid-up ship, raises a sunk one and patches her, dearer than a yard. No improvements, no goods, no hands.
Data.Landing = { hulls = { "Skiff" }, repair = 1.4 }

]=] },
	} },
	{ "ReplicatedStorage.Ships.CompanyClient", {
		{ [=[
		wrap("Lede", "You own no ship yet.", list, 1)
		wrap("Prose", view.place.harbour and "The yard here will sell you one." or "Any harbour with a yard will sell you one.", list, 2)
		if view.place.harbour then
			UI.button("To the yard", function()
]=], [=[
		wrap("Lede", "You own no ship yet.", list, 1)
		wrap("Prose", view.place.harbour and "The yard here will sell you one." or view.place.pier and "They have a skiff to sell here. For anything larger, find a harbour with a yard." or "Any harbour with a yard will sell you one, and every landing has a skiff.", list, 2)
		if view.place.pier then
			UI.button(view.place.harbour and "To the yard" or "Look at the skiff", function()
]=] },
		{ [=[
	elseif view.out then
		local yours = UI.button("Tie her up", function()
			run("moor")
		end, { Size = off(150, 40), Parent = foot }, "primary")
]=], [=[
	elseif view.out then
		if view.place.away then
			UI.button("Call her here", function()
				run("launch")
			end, { Size = off(160, 40), Parent = foot }, "primary")
		end
		local yours = UI.button("Tie her up", function()
			run("moor")
		end, { Size = off(150, 40), Parent = foot }, if view.place.away then nil else "primary")
]=] },
		{ [=[
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 8)
	if not at then
]=], [=[
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 8)
	if not at and not view.place.pier then
]=] },
		{ [=[
	end
	if h then
		for i, key in ShipConfig.UpgradeOrder do
]=], [=[
	end
	if not at then
		wrap("Small", "No yard here, only people with rope and timber: they patch her, raise her and sell a skiff. Improvements wait for a harbour.", list, 3)
	end
	if h and at then
		for i, key in ShipConfig.UpgradeOrder do
]=] },
		{ [=[
	for i, id in ShipConfig.HullOrder do
		local own, sold = c.ships[id], table.find(Data.Harbours[at].hulls, id)
]=], [=[
	for i, id in ShipConfig.HullOrder do
		local own, sold = c.ships[id], table.find((at and Data.Harbours[at] or Data.Landing).hulls, id)
]=] },
	} },
	{ "ServerScriptService.CompanyService", {
		{ [=[
	end
	local have = {}
]=], [=[
	end
	-- nobody is on her and she lies at another harbour, on the other sea or far out: from a pier she can be called
	place.away = ship ~= nil and place.pier ~= nil and not ShipService.peopled(ship.id) and (pierAt(ship.state.x, ship.state.y, ship.state.z) or {}).id ~= place.pier
	local have = {}
]=] },
		{ [=[

local function spender(player: Player, c: any): (string) -> boolean
]=], [=[

local bringIn: (player: Player, c: any, ship: any) -> (boolean, string?) -- below, beside what it is made of

local function spender(player: Player, c: any): (string) -> boolean
]=] },
		{ [=[
		return false, near and wayTo(near, root.Position.X, root.Position.Z) or "No harbour near here."
	elseif shipOf(player) then
		return false, "She is at sea already."
	elseif h.down then
]=], [=[
		return false, near and wayTo(near, root.Position.X, root.Position.Z) or "No harbour near here."
	end
	-- still out somewhere, on this sea or the other: with nobody aboard the hands bring her in first
	local out = shipOf(player)
	if out then
		if pierAt(out.state.x, out.state.y, out.state.z) == pier then
			return false, "She is here already. " .. ShipService.lies(player, out) .. "."
		elseif ShipService.peopled(out.id) then
			return false, "She is at sea, and there are people aboard her."
		end
		local ok, why = bringIn(player, c, out)
		if not ok then
			return false, why
		end
	end
	if h.down then
]=] },
		{ [=[

function do_.moor(player, c, _, place)
	local ship = shipOf(player)
	if not ship then
		return false, "She is not at sea."
	elseif place.pier and not ShipService.peopled(ship.id) then
		-- the captain drowned or swam ashore, and she lies out there with nobody on her
		if ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
			return false, "She is under fire out there. Nobody can bring her in yet."
		end
		settle(player, c, ship)
		ShipService.remove(ship.id, "moored")
]=], [=[

-- The captain drowned or swam ashore, and she lies out there with nobody on her.
function bringIn(player: Player, c: any, ship: any): (boolean, string?)
	if ship.state.t - ship.damage.lastHit < ShipConfig.Combat.CombatHold then
		return false, "She is under fire out there. Nobody can bring her in yet."
	elseif ship.damage.sinkingAt or ship.gone then
		return false, "She is going down. Nobody can reach her."
	end
	settle(player, c, ship)
	ShipService.remove(ship.id, "moored")
	return true, nil
end

function do_.moor(player, c, _, place)
	local ship = shipOf(player)
	if not ship then
		return false, "She is not at sea."
	elseif place.pier and not ShipService.peopled(ship.id) then
		local ok, why = bringIn(player, c, ship)
		if not ok then
			return false, why
		end
]=] },
		{ [=[
			local rate, why = Company.dreadRate(c, place, stats)
			local function tick(to: Player)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, place.harbour, Company.quarters(c), place.pier, place.pierName)
			end
			tick(player)
			for _, p in MusterService.crew(ship) do
				if p ~= player then
					tick(p)
]=], [=[
			local rate, why = Company.dreadRate(c, place, stats)
			local function tick(to: Player, at: any)
				tell:FireClient(to, "Tick", c.dread, rate, why, c.hands, c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas, c.lamp, mending[player] ~= nil, at.harbour, Company.quarters(c), at.pier, at.pierName)
			end
			tick(player, if ShipService.riderAt(player) == ship.id then place else Service.place(player)) -- ashore, the book is about the pier under the captain's own feet
			for _, p in MusterService.crew(ship) do
				if p ~= player then
					tick(p, place)
]=] },
		{ [=[
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			say(player, "She is gone", "The hold and half the hands with her. Any harbour can raise the hull.", true)
]=], [=[
			afloat[player], captains[ship.id], mending[player] = nil, nil, nil
			say(player, "She is gone", "The hold and half the hands with her. Any harbour or landing can raise the hull.", true)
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
	error("[ShipLandings] no ReplicatedStorage.Ships: the ships are not in this file", 0)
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
	warn("[ShipLandings] " .. w)
end
print(("[ShipLandings] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipLandings] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipLandings] done: " .. MODE)
end
