--!strict
-- Purpose: the four pages of the character window: stats, abilities, perk cards, jobs. Each draws the server's last state and asks for changes.
-- Dependencies: ProgressionKit (blocks and grid), ProgressionRules (previews with the server's own arithmetic), SkillData (job curve, weapon levels).
-- Public API: pages[name](ctx) -> { update(), first }. ctx: { stage, L, player, state(), ask(action, value), jobLevel(id), jobPart(id), openDraw(kind), knife() }.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Kit = require(script.Parent:WaitForChild("ProgressionKit")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local D = require(ReplicatedStorage:WaitForChild("Skills"):WaitForChild("SkillData")) :: any
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData")) :: any
local UI, C, K = Kit.UI, R.C, D.K
local Col = UI.Color
local new, text, prose = UI.new, Kit.text, Kit.prose
local X, Y = Enum.AutomaticSize.X, Enum.AutomaticSize.Y
local Right, Centre = Enum.TextXAlignment.Right, Enum.TextXAlignment.Center

local DECK_SHOWN = 60 -- cards listed in the deck, nearest first
local HOLD = { Wait = 0.4, Every = 0.07 } -- a held + keeps adding

local Pages: { [string]: (any) -> any } = {}

---------------------------------------------------------------------------
-- The two sides
---------------------------------------------------------------------------
-- left: header (small line, title, number), a scrolling list, a footer. On a phone the header gives its place to the list.
local function leftSide(ctx: any, small: string, title: string, footer: boolean): any
	local L = ctx.L
	local p = UI.panel({ Name = "Left", Position = UDim2.fromOffset(L.margin, L.top), Size = UDim2.new(0, L.left, 1, -L.top - L.margin), Parent = ctx.stage }, { frieze = not L.phone })
	local top = 0
	local side: any = { frame = p }
	if not L.phone then
		text(L, "Key", small, { Position = UDim2.fromOffset(L.pad, 32), Size = UDim2.new(1, -2 * L.pad, 0, 18), Parent = p })
		text(L, "PageTitle", title, { Position = UDim2.fromOffset(L.pad, 50), Size = UDim2.new(1, -2 * L.pad, 0, 34), Parent = p })
		side.number = text(L, "PageNumber", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 34), Size = UDim2.fromOffset(150, 52), TextXAlignment = Right, Parent = p })
		top = 98
	end
	local foot = footer and L.footer or 0
	side.top = top
	side.list = Kit.scroll({ Name = "List", Position = UDim2.fromOffset(0, top), Size = UDim2.new(1, 0, 1, -top - foot), Parent = p })
	if footer then
		side.foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, foot), Parent = p })
		Kit.rule({ Parent = side.foot })
	end
	Kit.arrive(p, -8)
	return side
end

-- right: what is chosen. body scrolls, picture first; foot is as high as asked
local function rightSide(ctx: any): any
	local L = ctx.L
	local p = UI.panel({ Name = "Right", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.margin, 0, L.top), Size = UDim2.new(0, L.right, 1, -L.top - L.margin), Parent = ctx.stage })
	Kit.arrive(p, 8)
	local side: any = { frame = p }
	-- draws the chosen thing anew: returns the column to fill and the footer (nil when footHeight is 0)
	function side.open(picture: string, footHeight: number): (any, any)
		Kit.clear(p)
		local body = Kit.scroll({ Name = "Detail", Size = UDim2.new(1, 0, 1, -footHeight), Parent = p }, 0)
		Kit.picture(picture, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, L.picture), Parent = body })
		Kit.rule({ LayoutOrder = 2, Parent = body })
		local column = new("Frame", { Name = "Column", LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = body })
		UI.padding(column, L.phone and 10 or 18, L.pad)
		UI.list(column, L.phone and 6 or 10)
		local foot: any
		if footHeight > 0 then
			foot = new("Frame", { Name = "Footer", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, footHeight), Parent = p })
			Kit.rule({ Parent = foot })
		end
		return column, foot
	end
	return side
end

local function counter(): () -> number
	local n = 0
	return function(): number n += 1 return n end
end

-- the name line of a detail: a large name, and a number when it has one
local function nameLine(L: any, name: string, value: string?, order: number, parent: any, color: any?): any
	local row = new("Frame", { Name = "Name", LayoutOrder = order, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = parent })
	prose(L, "ThingName", name, { Size = UDim2.new(value and 0.74 or 1, 0, 0, 0), Parent = row })
	if value then
		text(L, "ThingNumber", value, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.3, 0, 0, L.phone and 28 or 40), TextXAlignment = Right, TextColor3 = color or Col.Ink, Parent = row })
	end
	return row
end

-- the footer's sentence on the left and a button on the right
local function footLine(L: any, foot: any, words: string, button: string?, onClick: (() -> ())?, variant: string?, color: any?)
	local w = button and (L.phone and 84 or 116) or 0
	prose(L, "Soft", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.pad, 0.5, 0), Size = UDim2.new(1, -2 * L.pad - w - 8, 0, 0), TextColor3 = color or Col.InkSoft, Parent = foot })
	if button and onClick then
		Kit.button(L, button, onClick, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -L.pad, 0.5, 0), Size = UDim2.fromOffset(w, 44), Parent = foot }, variant)
	end
end

-- a plate under the character that says a hand is waiting
local function waitingPlate(ctx: any, words: string, kind: string, bottom: number): any
	local L = ctx.L
	local p = UI.panel({ Name = "Waiting", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, -bottom), Size = UDim2.fromOffset(L.phone and L.centre - 8 or 480, L.phone and 60 or 76), Visible = false, Parent = ctx.stage }, { plate = true })
	UI.stroke(p, Col.WineSoft)
	prose(L, "Reading", words, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, L.phone and 10 or 22, 0.5, 0), Size = UDim2.new(1, L.phone and -96 or -150, 0, 0), Parent = p })
	Kit.button(L, "Draw", function() ctx.openDraw(kind) end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -16, 0.5, 0), Size = UDim2.fromOffset(L.phone and 72 or 90, 46), Parent = p }, "primary")
	return p
end

---------------------------------------------------------------------------
-- CHARACTER
---------------------------------------------------------------------------
local VITALS = { { "Health", "Health", "Health" }, { "Stamina", "Stamina", "Stamina" }, { "Mana", "Mana", "Mana" } }

-- the weapons of a class this character has used: "Katana 24"
local function weaponsOf(player: Player, class: string): { { any } }
	local out = {}
	for weapon, of in pairs(K.Mastery.Class) do
		local xp = of == class and player:GetAttribute("WeaponXP_" .. weapon)
		if type(xp) == "number" then
			table.insert(out, { WEAPONS[weapon] and WEAPONS[weapon].Name or weapon, D.levelForXp("Weapon", xp) })
		end
	end
	table.sort(out, function(a, b) return a[2] > b[2] or (a[2] == b[2] and a[1] < b[1]) end)
	return out
end

function Pages.Character(ctx: any): any
	local L, player = ctx.L, ctx.player
	local add: { [string]: number } = {} -- points placed here, not confirmed yet
	local chosen, takeBack = "Vigor", false
	local page: any = {}
	local left = leftSide(ctx, player:GetAttribute("CharacterName") or player.Name, "Combat Rating", true)
	local right = rightSide(ctx)
	UI.list(left.list, 0)

	local ratingLine, setRating
	if L.phone then
		local r = new("Frame", { LayoutOrder = 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 40), Parent = left.list })
		text(L, "StatName", "Combat Rating", { Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.7, 0, 0, 32), Parent = r })
		ratingLine = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -L.pad, 0, 0), Size = UDim2.fromOffset(70, 32), TextXAlignment = Right, Parent = r })
		local _, set = Kit.track(3, { Position = UDim2.fromOffset(L.pad, 34), Size = UDim2.new(1, -2 * L.pad, 0, 3), Parent = r })
		setRating = set
	else
		ratingLine = left.number
		local _, set = Kit.track(4, { Position = UDim2.fromOffset(L.pad, 94), Size = UDim2.new(1, -2 * L.pad, 0, 4), Parent = left.frame })
		setRating = set
		left.list.Position, left.list.Size = UDim2.fromOffset(0, 104), UDim2.new(1, 0, 1, -104 - L.footer)
	end

	local function wanted(id: string): number return (ctx.state().stats[id] or 0) + (add[id] or 0) end
	local function planned(): { [string]: number }
		local out = {}
		for _, id in ipairs(C.Stats.Order) do out[id] = wanted(id) end
		return out
	end
	local function pointsLeft(): number
		local s = ctx.state()
		return s.free - (R.spent(planned()) - R.spent(s.stats))
	end
	local function canAdd(id: string): boolean
		local v = wanted(id)
		return v < R.capOf(planned(), id) and pointsLeft() >= R.stepCost(v + 1)
	end

	-- rows
	local rows: { [string]: any } = {}
	local order = counter()
	local function plus(id: string): boolean
		if not canAdd(id) then return false end
		add[id] = (add[id] or 0) + 1
		if chosen ~= id then chosen, takeBack = id, false end
		page.update()
		return true
	end
	for _, g in ipairs(C.Stats.Groups) do
		local title = text(L, "Key", g.name, { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, L.phone and 28 or 38), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
		UI.padding(title, 0, L.pad)
		for _, id in ipairs(g.stats) do
			local holder = new("Frame", { Name = "Row", LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.row), Parent = left.list })
			local row, paint = Kit.press({ Name = id, Position = UDim2.fromOffset(L.phone and 4 or 14, 0), Size = UDim2.new(1, L.phone and -8 or -28, 1, 0), Parent = holder }, function()
				chosen, takeBack = id, false
				page.update()
			end, true)
			local nameWidth = L.phone and 108 or 134
			text(L, "StatName", id, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0, nameWidth, 1, 0), Parent = row })
			local barEnd = L.phone and 96 or 104
			local bar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new(0, nameWidth + 12, 0.5, -8), Size = UDim2.new(1, -nameWidth - 12 - barEnd, 0, 16), Parent = row })
			local _, set = Kit.track(4, { Position = UDim2.fromOffset(0, 10), Parent = bar })
			local marks = {}
			for i, at in ipairs({ 25, 50, 75 }) do
				marks[i] = { at = at, mark = text(L, "Mark", "\u{25BC}", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(at / 100, 0, 0, -2), Size = UDim2.fromOffset(12, 10), TextXAlignment = Centre, Parent = bar }) }
			end
			local value = text(L, "StatValue", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -52, 0, 0), Size = UDim2.new(0, 44, 1, 0), TextXAlignment = Right, Parent = row })
			local lock = text(L, "Key", "Locked", { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -4, 0.5, 0), Size = UDim2.fromOffset(46, 16), TextXAlignment = Right, TextSize = 9, Visible = false, Parent = row })
			local button = Kit.button(L, "+", function() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -2, 0.5, 0), Size = UDim2.fromOffset(44, 44), Parent = row })
			button.Label.TextSize = 20
			-- a tap adds one; holding keeps adding
			local held = 0
			button.InputBegan:Connect(function(input: any)
				local t = input.UserInputType
				if not (t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch or input.KeyCode == Enum.KeyCode.ButtonA) then return end
				held += 1
				local mine = held
				if not plus(id) then return end
				task.delay(HOLD.Wait, function()
					while held == mine and button.Parent and plus(id) do task.wait(HOLD.Every) end
				end)
			end)
			button.InputEnded:Connect(function() held += 1 end)
			button.MouseLeave:Connect(function() held += 1 end)
			rows[id] = { paint = paint, set = set, marks = marks, value = value, button = button, lock = lock, press = row }
		end
	end

	-- footer: points
	local pointsRow = new("Frame", { Name = "Points", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.pad, 0), Size = UDim2.new(0.5, 0, 1, 0), Parent = left.foot })
	UI.list(pointsRow, 10, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	local points = text(L, "Points", "", { LayoutOrder = 1, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local pointsText = text(L, "Soft", "", { LayoutOrder = 2, Size = UDim2.new(0, 0, 1, 0), AutomaticSize = X, Parent = pointsRow })
	local undo = Kit.button(L, "Undo", function() table.clear(add) page.update() end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -96 or -132, 0.5, 0), Size = UDim2.fromOffset(L.phone and 60 or 74, 44), Parent = left.foot })
	local confirm = Kit.button(L, "Confirm", function()
		local want = table.clone(add)
		table.clear(add)
		ctx.ask("place", want)
	end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, L.phone and -8 or -L.pad, 0.5, 0), Size = UDim2.fromOffset(L.phone and 82 or 100, 44), Parent = left.foot }, "primary")

	-- health, stamina and mana under the character
	local vitals: { [string]: any } = {}
	do
		local h = L.phone and 84 or 82
		local plate = UI.panel({ Name = "Vitals", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -8 or -L.margin), Size = UDim2.fromOffset(L.phone and L.centre - 8 or L.centre, h), Parent = ctx.stage }, { plate = true })
		for i, v in ipairs(VITALS) do
			local cell: any
			if L.phone then
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 6 + (i - 1) * 25), Size = UDim2.new(1, -20, 0, 22), Parent = plate })
			else
				cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.new((i - 1) / 3, 14, 0, 12), Size = UDim2.new(1 / 3, -28, 1, -24), Parent = plate })
			end
			text(L, "Key", v[1], { Size = UDim2.new(0, 90, 0, 24), Parent = cell })
			local value = text(L, "Figure", "", { AnchorPoint = L.phone and Vector2.zero or Vector2.new(1, 0), Position = L.phone and UDim2.fromOffset(74, 0) or UDim2.fromScale(1, 0), Size = UDim2.new(0, L.phone and 46 or 120, 0, 24), TextXAlignment = Right, Parent = cell })
			local _, set = Kit.track(L.phone and 6 or 9, { Position = L.phone and UDim2.fromOffset(128, 9) or UDim2.fromOffset(0, 40), Size = L.phone and UDim2.new(1, -128, 0, 6) or UDim2.new(1, 0, 0, 9), Parent = cell }, Col[v[3]])
			vitals[v[2]] = { value = value, set = set }
		end
	end

	local function showVitals()
		local s = ctx.state()
		local who = ctx.who()
		local bonus = R.bonuses(who)
		local now, after = R.effects(s.stats, bonus), R.effects(planned(), bonus)
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local have = {
			Health = hum and hum.Health / math.max(1, hum.MaxHealth) or 1,
			Stamina = char and (char:GetAttribute("Resolve") or 0) / math.max(1, char:GetAttribute("MaxResolve") or 1) or 1,
			Mana = char and (char:GetAttribute("Mana") or 0) / math.max(1, char:GetAttribute("MaxMana") or 1) or 1,
		} :: { [string]: number }
		for key, v in pairs(vitals) do
			v.value.Text = tostring(after[key])
			v.value.TextColor3 = after[key] > now[key] and Col.Verdigris or Col.Ink
			v.set(have[key])
		end
	end

	local function showDetail()
		local s = ctx.state()
		local before, value = s.stats[chosen], wanted(chosen)
		local column, foot = right.open(Art.stat(chosen), L.footer)
		local at = counter()
		nameLine(L, chosen, tostring(value), at(), column, value > before and Col.Verdigris or nil)
		prose(L, "Reading", C.Stats.Text[chosen], { LayoutOrder = at(), Parent = column })
		local old = R.lines(chosen, before)
		for i, line in ipairs(R.lines(chosen, value)) do
			Kit.pair(L, line[1], line[2], { LayoutOrder = at(), Parent = column }, old[i][2] ~= line[2] and Col.Verdigris or nil)
			Kit.rule({ LayoutOrder = at(), Parent = column })
		end
		if chosen ~= "Willpower" then
			local nextRow, opened
			for _, row in ipairs(R.opens(chosen)) do
				if row.at > value then nextRow = row break end
				if row.at > before then opened = row end
			end
			local function count(row: any): string
				local parts: { string } = {}
				if row.cards > 0 then table.insert(parts, Kit.count(row.cards, "card", "cards")) end
				if row.abilities > 0 then table.insert(parts, Kit.count(row.abilities, "ability", "abilities")) end
				return table.concat(parts, " and ")
			end
			if opened then
				prose(L, "Reading", "Opens " .. count(opened) .. ".", { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
			end
			if nextRow then
				text(L, "Key", "Next", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
				local head = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 22 or 28), Parent = column })
				text(L, "StatName", chosen .. " " .. nextRow.at, { Size = UDim2.new(0.7, 0, 1, 0), Parent = head })
				text(L, "Soft", (nextRow.at - value) .. " to go", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0), TextXAlignment = Right, Parent = head })
				local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
				set(value / nextRow.at, true)
				prose(L, "Reading", count(nextRow), { LayoutOrder = at(), Parent = column })
				local more = nextRow.cards + nextRow.abilities > 3
				prose(L, "Soft", table.concat(nextRow.names, ", ", 1, math.min(3, #nextRow.names)) .. (more and " and more" or ""), { LayoutOrder = at(), Parent = column })
			end
		end
		-- what a point costs up here
		if value >= C.Stats.Cap then
			local devoted = R.devoted(planned())
			local words = (devoted == nil or devoted == chosen) and "Past 100 this is your one devotion. Each point costs 3." or devoted .. " is your devotion. This stops at 100."
			prose(L, "Soft", words, { LayoutOrder = at(), Parent = column })
		elseif value >= C.Stats.Soft then
			prose(L, "Soft", "From here each point costs 2.", { LayoutOrder = at(), Parent = column })
		end
		-- weapons of this class
		local used = C.Stats.Support[chosen] and weaponsOf(player, chosen) or {}
		if #used > 0 then
			text(L, "Key", "Your weapons", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			for _, w in ipairs(used) do Kit.pair(L, w[1], tostring(w[2]), { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 26), Parent = column }) end
		end
		-- respec, in two taps
		if before > 0 and next(add) == nil then
			local b = Kit.button(L, takeBack and ("Pay %d gold"):format(s.respec) or ("Take back %d points"):format(C.Respec.Points), function()
				if takeBack then
					takeBack = false
					ctx.ask("respec", chosen)
				else
					takeBack = true
					page.update()
				end
			end, { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 44), Parent = column })
			if takeBack then b.UIStroke.Color = Col.Alarm end
			if takeBack then prose(L, "Soft", "The points come back to place again.", { LayoutOrder = at(), Parent = column }) end
		end
		local locked = s.locks[chosen] == true
		footLine(L, foot, locked and "Locked. It stays as it is." or "Grows as you fight.", locked and "Unlock" or "Lock", function() ctx.ask("lock", { chosen, not locked }) end)
	end

	function page.update()
		local s = ctx.state()
		local n = pointsLeft()
		if n < 0 then table.clear(add) n = pointsLeft() end
		ratingLine.Text = tostring(s.rating)
		setRating(s.to > s.from and (s.xp - s.from) / (s.to - s.from) or 1)
		for id, r in pairs(rows) do
			local v, more = wanted(id), (add[id] or 0) > 0
			r.paint(id == chosen)
			r.set(v / 100)
			r.value.Text = tostring(v)
			r.value.TextColor3 = more and Col.Verdigris or Col.Ink
			for _, m in ipairs(r.marks) do m.mark.TextColor3 = v >= m.at and Col.Ink or Col.Fog end
			local open = n > 0
			r.button.Visible = open
			r.button.Active = canAdd(id)
			r.button.UIStroke.Color = r.button.Active and Col.WineSoft or Col.Rule
			r.lock.Visible = s.locks[id] == true and not open
		end
		local placing = next(add) ~= nil
		points.Text = tostring(n)
		points.Visible = n > 0
		pointsText.Text = n > 0 and (L.phone and placing and "" or n == 1 and "point to place" or "points to place") or placing and "" or "All points placed"
		undo.Visible, confirm.Visible = placing, placing
		showVitals()
		showDetail()
	end
	page.vitals = showVitals
	page.first = rows.Light.press
	return page
end

---------------------------------------------------------------------------
-- ABILITIES
---------------------------------------------------------------------------
local ANSWER = {
	P = "Enemies can parry or block it.", R = "Enemies can parry it, or send it back from afar.", G = "It breaks a block. Enemies must parry or dodge.",
	D = "Enemies can only dodge it.", N = "Enemies see no sign.",
} :: { [string]: string }

function Pages.Abilities(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Learned", "Abilities", false)
	local right = rightSide(ctx)
	UI.list(left.list, 0)
	UI.padding(left.list, 2, L.phone and 4 or 14)
	local chosen: string? = nil
	local moving = false
	local rowHeight = L.phone and 60 or 74

	local plate = waitingPlate(ctx, "A new ability is waiting", "ability", L.phone and 124 or L.margin + L.slot + 14)
	-- six slots under the character
	local slots: { any } = {}
	local across = #C.Abilities.Slots / L.slotRows
	local width = L.phone and L.centre - 8 or L.centre
	local bar = new("Frame", { Name = "Slots", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, (L.left - L.right) / 2, 1, L.phone and -6 or -L.margin), Size = UDim2.fromOffset(width, L.slot * L.slotRows + 4 * (L.slotRows - 1)), BackgroundTransparency = 1, Parent = ctx.stage })
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(L.phone and 4 or 8, 4), CellSize = UDim2.fromOffset((width - (across - 1) * (L.phone and 4 or 8)) / across, L.slot), SortOrder = Enum.SortOrder.LayoutOrder, Parent = bar })
	local function fits(i: number): boolean
		local a = chosen and R.Abilities.ById[chosen]
		return a ~= nil and R.fits(i, a.kind)
	end
	for i = 1, #C.Abilities.Slots do
		local b, _, stroke = Kit.press({ Name = "Slot" .. i, LayoutOrder = i, ClipsDescendants = true, Parent = bar }, function()
			local s = ctx.state()
			local here = s.slots[i]
			local placed = chosen and table.find(s.slots, chosen)
			if chosen and (moving or not placed) and fits(i) and here ~= chosen then
				moving = false
				ctx.ask("equip", { i, chosen })
			elseif here ~= "" then
				chosen, moving = here, false
				page.update()
			end
		end)
		slots[i] = { press = b, stroke = stroke }
	end

	local list: { [string]: any } = {}
	local shown = ""
	local function showList()
		local s = ctx.state()
		local key = table.concat(s.abilities, " ") .. "|" .. table.concat(s.slots, " ")
		if key ~= shown then
			shown = key
			Kit.clear(left.list)
			table.clear(list)
			local order = counter()
			if #s.abilities == 0 then
				local none = prose(L, "Soft", s.abilityHand and "None yet. Your first is waiting." or "None yet. The first comes at Combat Rating " .. C.Abilities.First .. ".", { LayoutOrder = order(), Parent = left.list })
				new("UIPadding", { PaddingLeft = UDim.new(0, L.phone and 4 or 10), Parent = none })
			end
			for _, id in ipairs(s.abilities) do
				local a = R.Abilities.ById[id]
				local row, paint = Kit.press({ Name = id, LayoutOrder = order(), Size = UDim2.new(1, 0, 0, rowHeight), Parent = left.list }, function()
					chosen, moving = id, false
					page.update()
				end, true)
				local pw, ph = L.phone and 60 or 80, L.phone and 46 or 60
				Kit.picture(Art.ability(a), { Position = UDim2.new(0, 6, 0.5, -ph / 2), Size = UDim2.fromOffset(pw, ph), Parent = row })
				text(L, "StatName", a.name, { Position = UDim2.new(0, pw + 18, 0.5, -24), Size = UDim2.new(1, -pw - 60, 0, 24), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				text(L, "Soft", a.group .. ", " .. string.lower(C.Abilities.KindNames[a.kind]), { Position = UDim2.new(0, pw + 18, 0.5, 0), Size = UDim2.new(1, -pw - 60, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
				local slot = table.find(s.slots, id)
				if slot then UI.keycap(Kit.abilityKey(slot), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row }) end
				list[id] = { paint = paint, press = row }
			end
			-- the first spells of the game, with keys of their own
			local title = text(L, "Key", "Known by everyone", { LayoutOrder = order(), Size = UDim2.new(1, 0, 0, 44), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = left.list })
			UI.padding(title, 4, 6)
			for _, id in ipairs(K.Spells.Order) do
				local sp = K.Spells[id]
				local row = new("Frame", { Name = id, LayoutOrder = order(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 48), Parent = left.list })
				text(L, "StatName", sp.name, { Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -50, 0, 22), Parent = row })
				text(L, "Soft", ("%d mana, %g s"):format(sp.cost, sp.cooldown), { Position = UDim2.fromOffset(6, 24), Size = UDim2.new(1, -50, 0, 20), Parent = row })
				UI.keycap(ctx.spellKey(sp), { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.5, 0), Size = UDim2.fromOffset(24, 24), Parent = row })
			end
		end
		for id, r in pairs(list) do r.paint(id == chosen) end
	end

	local function showSlots()
		local s = ctx.state()
		local placed = chosen and table.find(s.slots, chosen)
		local choosing = chosen ~= nil and (moving or not placed)
		for i, slot in ipairs(slots) do
			local id = s.slots[i]
			local b = slot.press
			Kit.clear(b)
			local a = R.Abilities.ById[id]
			local go = choosing and fits(i) and id ~= chosen
			if a then Kit.picture(Art.ability(a), { Size = UDim2.new(1, 0, 0, L.slotPicture), Parent = b }) end
			UI.keycap(Kit.abilityKey(i), { Position = UDim2.fromOffset(5, 5), ZIndex = 3, Parent = b })
			if not L.phone then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -6), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, TextSize = 10, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			elseif not a then
				text(L, "Key", C.Abilities.SlotNames[i], { AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, -3), Size = UDim2.new(1, 0, 0, 14), TextXAlignment = Centre, TextSize = 9, TextColor3 = go and Col.Verdigris or Col.InkSoft, Parent = b })
			end
			slot.stroke.Color = go and Col.Verdigris or (id ~= "" and id == chosen) and Col.Wine or Col.Fog
			slot.stroke.Thickness = (go or (id ~= "" and id == chosen)) and 2 or 1
		end
	end

	local function showDetail()
		local s = ctx.state()
		local a = chosen and R.Abilities.ById[chosen]
		if not a then
			local column = right.open("storm", 0)
			nameLine(L, "No ability yet", nil, 1, column)
			prose(L, "Reading", s.abilityHand and "Draw, and choose your first from three." or "At Combat Rating " .. C.Abilities.First .. " you choose your first from three.", { LayoutOrder = 2, Parent = column })
			return
		end
		local column, foot = right.open(Art.ability(a), L.footer)
		local at = counter()
		nameLine(L, a.name, nil, at(), column)
		local level, stat, from = R.abilityLevel(a, s.stats)
		local line = new("Frame", { LayoutOrder = at(), Visible = stat ~= nil or level > 1, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 20), Parent = column })
		local _, pips = UI.pips(C.Abilities.Levels, Col.Ink, line, 11)
		pips[1].Parent.Position = UDim2.fromOffset(0, 4)
		for i, p in ipairs(pips) do
			if i > level then if p:IsA("ImageLabel") then p.ImageColor3 = Col.Fog else p.BackgroundColor3 = Col.Fog end end
		end
		text(L, "Key", "Level " .. level, { Position = UDim2.fromOffset(76, 0), Size = UDim2.new(0, 80, 1, 0), Parent = line })
		text(L, "Soft", stat and (L.phone and "%s %d" or "Next at %s %d"):format(stat, from or 0) or "Highest level", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(1, -150, 1, 0), TextXAlignment = Right, TextTruncate = Enum.TextTruncate.AtEnd, Parent = line })
		prose(L, "Reading", a.effect, { LayoutOrder = at(), Parent = column })
		if a.charged ~= "" then
			text(L, "Key", "Hold to charge", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
			prose(L, "Reading", a.charged, { LayoutOrder = at(), Parent = column })
		end
		local facts = new("Frame", { LayoutOrder = at(), Visible = a.damage > 0 or a.cost > 0 or a.cooldown > 0, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, L.phone and 54 or 74), Parent = column })
		Kit.rule({ Parent = facts })
		Kit.rule({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = facts })
		for i, f in ipairs({ { a.damage > 0 and tostring(a.damage) or "None", "Damage" }, { a.cost > 0 and tostring(a.cost) or "None", a.magic and "Mana" or "Stamina" }, { a.cooldown > 0 and a.cooldown .. " s" or "None", "Cooldown" } }) do
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale((i - 1) / 3, 0), Size = UDim2.fromScale(1 / 3, 1), Parent = facts })
			text(L, "Fact", f[1], { Position = UDim2.fromOffset(0, L.phone and 6 or 10), Size = UDim2.new(1, 0, 0, L.phone and 24 or 32), TextXAlignment = Centre, Parent = cell })
			text(L, "Key", f[2], { Position = UDim2.fromOffset(0, L.phone and 30 or 44), Size = UDim2.new(1, 0, 0, 18), TextXAlignment = Centre, Parent = cell })
		end
		prose(L, "Soft", ANSWER[a.answer], { LayoutOrder = at(), Parent = column })
		if not C.Abilities.Castable[a.id] then
			prose(L, "Soft", "You can learn and place it. Using it in a fight comes later.", { LayoutOrder = at(), Parent = column })
		end
		local slot = table.find(s.slots, a.id)
		if slot and not moving then
			footLine(L, foot, "In slot " .. slot, "Move", function() moving = true page.update() end)
		elseif slot then
			footLine(L, foot, "Choose a lit slot", "Take out", function() moving = false ctx.ask("equip", { slot, "" }) end)
		else
			footLine(L, foot, "Choose a lit slot for " .. a.name)
		end
	end

	function page.update()
		local s = ctx.state()
		if not (chosen and table.find(s.abilities, chosen)) then chosen, moving = s.abilities[1], false end
		if left.number then left.number.Text = tostring(#s.abilities) end
		plate.Visible = s.abilityHand ~= nil
		showList()
		showSlots()
		showDetail()
		page.first = chosen and list[chosen] and list[chosen].press or slots[1].press
	end
	return page
end

---------------------------------------------------------------------------
-- PERKS
---------------------------------------------------------------------------
local BONUS = {
	{ "Health", "Health", "" }, { "Stamina", "Stamina", "" }, { "Mana", "Mana", "" }, { "Poise", "Poise", "" }, { "Carry", "Carry weight", "" },
	{ "Light", "Light weapon damage", "%" }, { "Medium", "Medium weapon damage", "%" }, { "Heavy", "Heavy weapon damage", "%" }, { "Ranged", "Bow damage", "%" },
	{ "Spell", "Spell damage", "%" }, { "Resist", "Resistance", "%" }, { "Healing", "Healing received", "%" }, { "StaminaReturn", "Stamina return", "%" }, { "ManaReturn", "Mana return", "%" },
}
local MOST = R.handsDue(C.Rating.Max)

function Pages.Perks(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local deck, chosen = false, nil :: string?
	local left = leftSide(ctx, "Your cards", "Perks", false)
	local right = rightSide(ctx)
	local plate = waitingPlate(ctx, "A new card is waiting", "perk", L.phone and 8 or L.margin)

	-- yours, or the deck
	local switch = new("Frame", { Name = "Switch", BackgroundTransparency = 1, Position = UDim2.fromOffset(L.phone and 8 or 20, left.top + (L.phone and 6 or 0)), Size = UDim2.new(1, L.phone and -16 or -40, 0, 44), Parent = left.frame })
	local setYours, setDeck
	for i, name in ipairs({ "Yours", "Deck" }) do
		local b, set = UI.tabButton(name, switch)
		b.Position, b.Size = UDim2.new((i - 1) / 2, i == 2 and 4 or 0, 0, 0), UDim2.new(0.5, -4, 1, 0)
		b.TextSize = L.phone and 11 or 12
		b.Activated:Connect(function()
			deck, chosen = i == 2, nil
			page.update(true)
		end)
		if i == 1 then setYours = set else setDeck = set end
	end
	local under = left.top + (L.phone and 56 or 54)
	left.list.Position, left.list.Size = UDim2.fromOffset(0, under), UDim2.new(1, 0, 1, -under)
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 2 or 4, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(1 / L.tiles, -math.ceil(gap * (L.tiles - 1) / L.tiles) - 1, 0, L.tileHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	local function nearest(): { any }
		local s, who = ctx.state(), ctx.who()
		local out: { any } = {}
		for _, c in ipairs(R.Perks.List) do
			if R.inDeck(c) and not table.find(s.perks, c.id) and not table.find(s.burned, c.id) then
				local ok, off = R.meets(who, c.asks)
				table.insert(out, { card = c, off = ok and -1 or off })
			end
		end
		table.sort(out, function(a, b) return a.off < b.off or (a.off == b.off and a.card.order < b.card.order) end)
		local cards = {}
		if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		for _, e in ipairs(out) do
			if #cards >= DECK_SHOWN then break end
			if e.card.id ~= s.marked then table.insert(cards, e.card) end
		end
		return cards
	end
	local cards: { any } = {}
	local shown = ""
	local function showTiles()
		local s, who = ctx.state(), ctx.who()
		cards = {}
		if deck then
			cards = nearest()
		else
			for i = #s.perks, 1, -1 do table.insert(cards, R.Perks.ById[s.perks[i]]) end -- the newest first
			if s.marked then table.insert(cards, R.Perks.ById[s.marked]) end
		end
		local ids = {}
		for i, c in ipairs(cards) do ids[i] = c.id .. (R.asleep(c, who) and "-" or "") end
		local key = tostring(deck) .. table.concat(ids, " ") .. tostring(s.marked)
		if key == shown then return end
		shown = key
		Kit.clear(left.list)
		table.clear(tiles)
		for i, c in ipairs(cards) do
			local tile, paint = Kit.press({ Name = c.id, LayoutOrder = i, Parent = left.list }, function() chosen = c.id page.update() end)
			local asleep = R.asleep(c, who)
			local pic = Kit.picture(Art.card(c), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.tilePicture), Parent = tile })
			if asleep and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
			prose(L, "TileName", c.name, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 1, -(L.tileHeight - L.tilePicture) / 2), Size = UDim2.new(1, -8, 0, 0), TextXAlignment = Centre, TextColor3 = asleep and Col.InkFaint or Col.Ink, Parent = tile })
			if c.id == s.marked then Kit.flag(L, "Marked", Col.Alarm, tile)
			elseif asleep and not deck then Kit.flag(L, "Asleep", Col.InkFaint, tile) end
			tiles[c.id] = { paint = paint, press = tile }
		end
	end

	local function totals(foot: any)
		local s = R.bonuses(ctx.who())
		text(L, "Key", "All cards together", { Position = UDim2.fromOffset(L.pad, 12), Size = UDim2.new(1, -2 * L.pad, 0, 20), Parent = foot })
		local list = Kit.scroll({ Position = UDim2.fromOffset(L.pad, 36), Size = UDim2.new(1, -2 * L.pad, 1, -42), Parent = foot }, 0)
		local n = 0
		for i, b in ipairs(BONUS) do
			if s[b[1]] then n += 1 Kit.pair(L, b[2], "+" .. s[b[1]] .. b[3], { LayoutOrder = i, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		for _, j in ipairs(R.Jobs.List) do
			local v = s["XP " .. j.id]
			if v then n += 1 Kit.pair(L, j.id .. " XP", "+" .. v .. "%", { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), Parent = list }, Col.Verdigris) end
		end
		if n == 0 then prose(L, "Soft", "Nothing yet.", { Parent = list }) end
	end

	local function showDetail()
		local s, who = ctx.state(), ctx.who()
		local c = chosen and R.Perks.ById[chosen]
		if not c then
			local column = right.open("spellblade", 0)
			nameLine(L, "No cards yet", nil, 1, column)
			prose(L, "Reading", s.hand and "Draw, and choose your first card from three." or "At Combat Rating " .. C.Perks.Every .. " you choose your first card from three.", { LayoutOrder = 2, Parent = column })
			prose(L, "Soft", "Look through the deck to see what your stats and jobs can bring you.", { LayoutOrder = 3, Parent = column })
			return
		end
		local mine = table.find(s.perks, c.id) ~= nil
		local ready = R.meets(who, c.asks)
		local canPick = not mine and s.picksLeft > 0 and s.hand ~= nil and ready
		local column, foot = right.open(Art.card(c), mine and (L.phone and 0 or 226) or (canPick and L.footer * 2 or L.footer))
		local at = counter()
		nameLine(L, c.name, nil, at(), column)
		Kit.rarity(L, c.rarity, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.effect, { LayoutOrder = at(), Parent = column })
		prose(L, "Reading", c.bonusText, { LayoutOrder = at(), TextColor3 = Col.Verdigris, Parent = column })
		if not C.Perks.Working[c.id] then
			prose(L, "Soft", "For now only the green line works.", { LayoutOrder = at(), Parent = column })
		end
		if mine and R.asleep(c, who) then
			prose(L, "Soft", R.closed(c, s.stats) and "Asleep: it does not go with your devotion." or "Asleep until you meet what it asks for.", { LayoutOrder = at(), TextColor3 = Col.Alarm, Parent = column })
		end
		text(L, "Key", "Asks for", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, L.phone and 22 or 34), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = column })
		for _, a in ipairs(c.asks :: { any }) do
			local ok, off = R.ask(who, a[1], a[2])
			Kit.pair(L, R.askText({ a }), ok and "Met" or a[2] == 0 and "" or string.find(a[1], "^after ") and "" or off .. " to go", { LayoutOrder = at(), Size = UDim2.new(1, 0, 0, 28), Parent = column }, ok and Col.Verdigris or Col.InkSoft)
		end
		if mine then
			if foot then totals(foot) end
			return
		end
		local marked = s.marked == c.id
		local markFoot = foot
		if canPick then
			local pickFoot = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			footLine(L, pickFoot, "Take it instead of the waiting hand.", "Take it", function() ctx.ask("pick", c.id) end, "primary")
			markFoot = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromScale(0, 0.5), Size = UDim2.new(1, 0, 0.5, 0), Parent = foot })
			Kit.rule({ Parent = markFoot })
		end
		footLine(L, markFoot, marked and (ready and "Marked. It comes within three hands." or "Marked. It comes once you meet it.") or "Mark it and it comes sooner.", marked and "Unmark" or "Mark", function() ctx.ask("mark", c.id) end)
	end

	function page.update(jump: boolean?)
		local s = ctx.state()
		setYours(not deck)
		setDeck(deck)
		if left.number then left.number.Text = ('%d<font size="16" color="#%s"> of %d</font>'):format(#s.perks, Col.InkSoft:ToHex(), MOST) end
		plate.Visible = s.hand ~= nil
		showTiles()
		if not (chosen and tiles[chosen]) then chosen = cards[1] and cards[1].id or nil end
		for id, t in pairs(tiles) do t.paint(id == chosen) end
		showDetail()
		if jump then left.list.CanvasPosition = Vector2.zero end
		page.first = chosen and tiles[chosen] and tiles[chosen].press or switch:FindFirstChildOfClass("TextButton")
	end
	return page
end

---------------------------------------------------------------------------
-- JOBS
---------------------------------------------------------------------------
-- the first level whose perk is still to be chosen, or nil
local function choiceOf(ctx: any, job: any): number?
	if not C.Jobs.Live[job.id] then return nil end
	local own = ctx.state().jobPerks[job.id] or {}
	for _, p in ipairs(job.perks) do
		if ctx.jobLevel(job.id) >= p[1] and not own[tostring(p[1])] then return p[1] end
	end
	return nil
end
function Pages.jobChoices(ctx: any): number
	local n = 0
	for _, j in ipairs(R.Jobs.List) do if choiceOf(ctx, j) then n += 1 end end
	return n
end

local LATER = "Does nothing yet. It comes later."
function Pages.Jobs(ctx: any): any
	local L = ctx.L
	local page: any = {}
	local left = leftSide(ctx, "Shared by all your characters", "Jobs", false)
	local right = rightSide(ctx)
	local chosen, sure = "Mining", nil :: string?
	local gap = L.phone and 6 or 9
	UI.padding(left.list, L.phone and 6 or 2, L.phone and 8 or 20)
	new("UIGridLayout", { CellPadding = UDim2.fromOffset(gap, gap), CellSize = UDim2.new(0.5, -math.ceil(gap / 2) - 1, 0, L.jobHeight), SortOrder = Enum.SortOrder.LayoutOrder, Parent = left.list })

	local tiles: { [string]: any } = {}
	for i, j in ipairs(R.Jobs.List) do
		local live = C.Jobs.Live[j.id] == true
		local tile, paint = Kit.press({ Name = j.id, LayoutOrder = live and i or 100 + i, Parent = left.list }, function() chosen, sure = j.id, nil page.update() end)
		local pic = Kit.picture(Art.job(j.id), { Position = UDim2.fromOffset(1, 1), Size = UDim2.new(1, -2, 0, L.jobPicture), Parent = tile })
		if not live and pic:IsA("ImageLabel") then pic.ImageTransparency = 0.55 end
		text(L, "TileTitle", j.id, { Position = UDim2.fromOffset(L.phone and 8 or 10, L.jobPicture), Size = UDim2.new(1, -50, 0, L.jobHeight - L.jobPicture - 3), TextColor3 = live and Col.Ink or Col.InkFaint, Parent = tile })
		local level = text(L, "Figure", "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, L.phone and -8 or -10, 0, L.jobPicture), Size = UDim2.fromOffset(40, L.jobHeight - L.jobPicture - 3), TextXAlignment = Right, Parent = tile })
		local track, set = Kit.track(3, { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Parent = tile })
		track.Visible = live
		local flag = Kit.flag(L, "Choose", Col.Alarm, tile)
		tiles[j.id] = { paint = paint, press = tile, level = level, set = set, flag = flag, live = live, job = j }
	end

	local function showDetail()
		local j = R.Jobs.ById[chosen]
		local live, level = C.Jobs.Live[j.id] == true, ctx.jobLevel(j.id)
		local own = ctx.state().jobPerks[j.id] or {}
		local column = right.open(Art.job(j.id), 0)
		local at = counter()
		nameLine(L, j.id, live and tostring(level) or nil, at(), column)
		if live then
			local _, set = Kit.track(4, { LayoutOrder = at(), Parent = column })
			set(ctx.jobPart(j.id), true)
		else
			prose(L, "Soft", "Not in the game yet.", { LayoutOrder = at(), Parent = column })
		end
		prose(L, "Reading", j.text, { LayoutOrder = at(), Parent = column })
		for _, o in ipairs(j.opens) do
			if o[1] > level then prose(L, "Soft", ("At %d: %s"):format(o[1], o[2]), { LayoutOrder = at(), Parent = column }) break end
		end
		if j.id == "Hunting" then
			local knife = ctx.knife()
			prose(L, "Soft", knife and ("Skinning knife: %s"):format(knife.mat) or "No skinning knife. Forge one at an anvil.", { LayoutOrder = at(), Parent = column })
		end
		for _, p in ipairs(j.perks) do
			local reached, pick = live and level >= p[1], own[tostring(p[1])]
			Kit.rule({ LayoutOrder = at(), Parent = column })
			local row = new("Frame", { LayoutOrder = at(), BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Y, Parent = column })
			text(L, "Figure", tostring(p[1]), { Size = UDim2.fromOffset(44, 24), TextColor3 = reached and Col.Ink or Col.InkFaint, Parent = row })
			local cell = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(44, 0), Size = UDim2.new(1, -44, 0, 0), AutomaticSize = Y, Parent = row })
			UI.list(cell, 6)
			if pick then
				prose(L, "TileTitle", p[1 + pick][1], { LayoutOrder = 1, Parent = cell })
				prose(L, "Soft", p[1 + pick][2], { LayoutOrder = 2, Parent = cell })
				if not C.Jobs.Working[p[1 + pick][1]] then prose(L, "Soft", LATER, { LayoutOrder = 3, TextColor3 = Col.InkFaint, Parent = cell }) end
			elseif reached then
				text(L, "Key", "Choose one, for good", { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22), TextColor3 = Col.Alarm, Parent = cell })
				for i = 1, 2 do
					local key = p[1] .. "/" .. i
					local b, _, stroke = Kit.press({ LayoutOrder = 1 + i, Size = UDim2.new(1, 0, 0, 44), AutomaticSize = Y, Parent = cell }, function()
						if sure == key then
							sure = nil
							ctx.ask("jobPerk", { j.id, p[1], i })
						else
							sure = key
							page.update()
						end
					end)
					stroke.Color = Col.Alarm
					UI.padding(b, 9, 12)
					UI.list(b, 2)
					prose(L, "TileTitle", p[1 + i][1], { LayoutOrder = 1, Parent = b })
					prose(L, "Soft", p[1 + i][2], { LayoutOrder = 2, Parent = b })
					if not C.Jobs.Working[p[1 + i][1]] then prose(L, "Soft", LATER, { LayoutOrder = 3, TextColor3 = Col.InkFaint, Parent = b }) end
					if sure == key then prose(L, "Key", "Tap again to choose it", { LayoutOrder = 4, TextColor3 = Col.Alarm, Parent = b }) end
				end
			else
				prose(L, "Soft", p[2][1] .. " or " .. p[3][1], { TextColor3 = Col.InkFaint, Parent = cell })
			end
		end
	end

	function page.update()
		for id, t in pairs(tiles) do
			t.paint(id == chosen)
			t.level.Text = t.live and tostring(ctx.jobLevel(id)) or ""
			t.set(t.live and ctx.jobPart(id) or 0)
			t.flag.Visible = choiceOf(ctx, t.job) ~= nil
		end
		showDetail()
		page.first = tiles[chosen].press
	end
	return page
end

return Pages
