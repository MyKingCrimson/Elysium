--!strict
-- Purpose: the "Fighter" tab of the F2 admin menu: Combat Rating, stats, points, hands, every perk card, every ability, jobs' choices and Echoes.
-- Dependencies: ProgressionRules (decks and stats), the menu's own building blocks (handed in by AdminClient). The server checks and does everything (ProgressionService.admin).
-- Public API: build(parts).

local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local C = R.C
local B = require(script.Parent:WaitForChild("BodyConfig")) :: any
local UI = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumUI")) :: any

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
	row(list, "Body", nil, "LIE DOWN TO CRAWL WITH THE CARD CRAWL; STAND FIRM AGAINST FEAR WITH YOUR GUARD UP", {
		{ text = "Down", width = 64, onClick = function() ask("body", { how = "down" }) end },
		{ text = "Frighten", width = 84, onClick = function() ask("body", { how = "fear" }) end },
		{ text = "Dazzle", width = 72, onClick = function() ask("body", { how = "bright" }) end },
		{ text = "Darken", width = 76, onClick = function() ask("body", { how = "dark" }) end },
		{ text = "Fall 60", width = 74, onClick = function() ask("body", { how = "fall" }) end },
	}, nextO())
	row(list, "Fallen", nil, "THE NEAREST OF YOUR GROUP GOES DOWN", {
		{ text = "Friend down", width = 110, onClick = function() ask("fallen", {}) end },
	}, nextO())
	row(list, "Creature", nil, "HEALTH, WEAKNESS AND RESISTANCE OF THE NEAREST ONE", {
		{ text = "Read", width = 70, onClick = function() ask("beast", {}) end },
	}, nextO())
	row(list, "Camp", nil, "A FIRE IN FRONT OF YOU, WITHOUT COAL", {
		{ text = "Light", width = 70, onClick = function() ask("camp", {}) end },
	}, nextO())
	row(list, "Cooking", nil, "MEAT, BONES AND FLOWERS FOR THE POT", {
		{ text = "Give", width = 70, onClick = function() ask("cook", {}) end },
	}, nextO())
	row(list, "Echoes", nil, "LOST LIVES THAT SPEED UP THIS ONE", echoes, nextO())

	-- stamina, falls, crouching and fear, tried out while playing
	parts.heading("Pieces to switch off", nextO())
	for _, t in ipairs(B.Tune) do
		if not t.switch then continue end
		local id = t.id
		local function read(): string return B.value(id) == 1 and "ON" or "OFF" end
		local r = row(list, t.name, nil, t.note, {
			{ text = "On", width = 56, onClick = function() ask("tune", { id = id, level = 1 }) end },
			{ text = "Off", width = 56, onClick = function() ask("tune", { id = id, level = 0 }) end },
		}, nextO())
		local state = UI.text("Small", read(), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -136, 0.5, 0), Size = UDim2.fromOffset(40, 18), TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		B.Changed(id, function() state.Text = read() end)
	end
	parts.heading("Body numbers", nextO())
	for _, t in ipairs(B.Tune) do
		if t.switch then continue end
		local id = t.id
		local function set(n: number?) ask("tune", { id = id, level = n }) end
		local r = row(list, t.name, nil, t.note, {
			{ text = "-", width = 44, onClick = function() set(B.value(id) - t.step) end },
			{ text = "+", width = 44, onClick = function() set(B.value(id) + t.step) end },
			{ text = "As built", width = 84, onClick = function() set(nil) end },
		}, nextO())
		local function read(): string return ("%g"):format(B.value(id)) end
		local box = textBox(r, tostring(t.least), 60, read())
		box.AnchorPoint = Vector2.new(1, 0.5)
		box.Position = UDim2.new(1, -228, 0.5, 0)
		box.FocusLost:Connect(function()
			local n = tonumber(box.Text)
			if n and n ~= B.value(id) then set(n) end
			box.Text = read()
		end)
		B.Changed(id, function() if not box:IsFocused() then box.Text = read() end end)
	end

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
