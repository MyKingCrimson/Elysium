--!strict
-- Purpose: the draw: three to five cards stand in the middle of the screen and one is kept. The server dealt them; this shows them and sends the choice.
-- Dependencies: ProgressionKit, ProgressionArt, ProgressionRules.
-- Public API: Draw.build(ctx, kind, onClose) -> { update(), first }. kind: "perk" or "ability". ctx as in ProgressionPages.

local Kit = require(script.Parent:WaitForChild("ProgressionKit")) :: any
local Art = require(script.Parent:WaitForChild("ProgressionArt")) :: any
local R = require(script.Parent:WaitForChild("ProgressionRules")) :: any
local UI, C = Kit.UI, R.C
local Col = UI.Color
local new, text, prose = UI.new, Kit.text, Kit.prose
local Centre = Enum.TextXAlignment.Center

local EDGE = 3 -- room for the border of the lifted card
local DEAL = 0.06 -- between one card arriving and the next

local Draw = {}

local function fact(L: any, name: string, value: string, order: number, parent: any)
	Kit.pair(L, name, value, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, L.phone and 18 or 28), Parent = parent })
end

function Draw.build(ctx: any, kind: string, onClose: () -> ()): any
	local L = ctx.L
	local perk = kind == "perk"
	local K = L.card
	local LIFT = K.lift -- how far the chosen card stands above the others
	local draw: any = {}
	local chosen: string? = nil
	local burning, dealt = false, ""
	local width = workspace.CurrentCamera.ViewportSize.X / select(2, Kit.layout())

	-- header
	local head = UI.panel({ Name = "Head", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, L.phone and 0 or 34), Size = UDim2.fromOffset(L.phone and 420 or 520, L.phone and 42 or 104), Parent = ctx.stage }, { plate = true })
	UI.topRule(head, Col.Gold)
	local rating = text(L, "Key", "", { Position = UDim2.fromOffset(0, L.phone and 4 or 14), Size = UDim2.new(1, 0, 0, L.phone and 12 or 18), TextXAlignment = Centre, Parent = head })
	text(L, "ThingName", perk and "Choose one card" or "Choose one ability", { Position = UDim2.fromOffset(0, L.phone and 15 or 34), Size = UDim2.new(1, 0, 0, L.phone and 24 or 42), TextXAlignment = Centre, Parent = head })
	if not L.phone then UI.divider({ Position = UDim2.new(0, 60, 1, -20), Size = UDim2.new(1, -120, 0, 9), Parent = head }, { wedge = true, gold = true }) end
	Kit.arrive(head, 0, -8)
	local later = Kit.button(L, "Later", onClose, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, L.phone and -8 or -L.margin, 0, L.phone and 1 or L.margin), Size = UDim2.fromOffset(L.phone and 76 or 110, 44), Parent = ctx.stage })
	Kit.ground(later)

	-- the cards: a row in the middle, wider than the screen only on a phone (then it scrolls)
	local row = new("ScrollingFrame", {
		Name = "Cards", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0, Selectable = false,
		ScrollingDirection = Enum.ScrollingDirection.X, CanvasSize = UDim2.new(),
		Position = UDim2.fromOffset(0, K.top - LIFT - EDGE), Size = UDim2.new(1, 0, 0, K.height + LIFT + 2 * EDGE), Parent = ctx.stage,
	})
	local foot = UI.panel({ Name = "Footer", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, L.phone and 0 or -34), Size = UDim2.fromOffset(L.phone and 520 or 680, L.phone and 62 or 108), Parent = ctx.stage }, { plate = true })

	local cards: { [string]: any } = {}
	local function list(): { string } return (perk and ctx.state().hand or ctx.state().abilityHand) or {} end

	local function fillPerk(c: any, column: any)
		Kit.rarity(L, c.rarity, { LayoutOrder = 2, Parent = column })
		prose(L, "Reading", c.effect, { LayoutOrder = 3, Parent = column })
		prose(L, "Reading", c.bonusText, { LayoutOrder = 4, TextColor3 = Col.Verdigris, Parent = column })
		if not C.Perks.Working[c.id] then prose(L, "Soft", "For now only the green line works.", { LayoutOrder = 5, Parent = column }) end
	end
	local function fillAbility(a: any, column: any)
		text(L, "Key", a.group .. ", " .. C.Abilities.KindNames[a.kind], { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 16), Parent = column })
		prose(L, "Reading", a.effect, { LayoutOrder = 3, Parent = column })
		if a.damage > 0 then fact(L, "Damage", tostring(a.damage), 4, column) end
		if a.cost > 0 then fact(L, a.magic and "Mana" or "Stamina", tostring(a.cost), 5, column) end
		if a.cooldown > 0 then fact(L, "Cooldown", a.cooldown .. " s", 6, column) end
		if not C.Abilities.Castable[a.id] then prose(L, "Soft", "Using it in a fight comes later.", { LayoutOrder = 7, Parent = column }) end
	end

	local function deal(ids: { string })
		Kit.clear(row)
		table.clear(cards)
		local n = #ids
		local w = L.phone and (n > 3 and K.peek or K.width) or math.min(K.width, (width - 2 * L.margin - (n - 1) * K.gap) / n)
		local total = n * w + (n - 1) * K.gap
		row.CanvasSize = UDim2.fromOffset(total > width and total + 16 or 0, 0)
		local left = total > width and 8 or (width - total) / 2
		local things = {}
		for i, id in ipairs(ids) do things[i] = perk and R.Perks.ById[id] or R.Abilities.ById[id] end
		local pictures = Art.hand(things)
		for i, id in ipairs(ids) do
			local c = things[i]
			local at = UDim2.fromOffset(left + (i - 1) * (w + K.gap), LIFT + EDGE)
			local card, paint = Kit.press({ Name = id, Position = at, Size = UDim2.fromOffset(w, K.height), Parent = row }, function()
				chosen, burning = id, false
				draw.update()
			end)
			card.BackgroundColor3 = Col.Surface
			Kit.picture(pictures[i], { Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 0, K.picture), Parent = card })
			local column = Kit.scroll({ Name = "Text", Position = UDim2.fromOffset(K.pad, K.picture + (L.phone and 6 or 16)), Size = UDim2.new(1, -2 * K.pad, 1, -K.picture - (L.phone and 10 or 26)), Active = false, Parent = card }, L.phone and 4 or 10)
			prose(L, "CardName", c.name, { LayoutOrder = 1, Parent = column })
			if perk then fillPerk(c, column) else fillAbility(c, column) end
			local flag = Kit.flag(L, "Frozen", Col.InkFaint, card)
			cards[id] = { card = card, paint = paint, at = at, flag = flag }
			-- dealt one after another
			if not UI.Settings.ReducedMotion then
				card.Visible = false
				task.delay((i - 1) * DEAL, function()
					if not card.Parent then return end
					card.Visible = true
					card.Position = at + UDim2.fromOffset(0, 8)
					UI.tween(card, UI.Motion.Panel, { Position = id == chosen and at - UDim2.fromOffset(0, LIFT) or at })
				end)
			end
		end
	end

	local function showFoot(ids: { string })
		Kit.clear(foot)
		local s = ctx.state()
		local h, y = 44, L.phone and 16 or 48
		local name = chosen and (perk and R.Perks.ById[chosen] or R.Abilities.ById[chosen]).name or ""
		local tip = perk and "The others go back into your deck." or "The others can come again."
		if perk and s.frozen == chosen then tip = name .. " is frozen. It waits for your next hand." end
		if burning then tip = "You will never see " .. name .. " again." end
		text(L, "Soft", tip, { Position = UDim2.fromOffset(0, L.phone and 1 or 14), Size = UDim2.new(1, 0, 0, L.phone and 16 or 24), TextXAlignment = Centre, TextColor3 = burning and Col.Alarm or Col.InkSoft, Parent = foot })
		local keepWidth, side = L.phone and 200 or 260, L.phone and 130 or 170
		Kit.button(L, perk and "Keep this card" or "Learn this ability", function()
			if chosen then ctx.ask(perk and "keep" or "keepAbility", chosen) end
		end, { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, y), Size = UDim2.fromOffset(keepWidth, h), Parent = foot }, "primary")
		if not perk then return end
		if s.rating >= C.Perks.FreezeFrom then
			Kit.button(L, s.frozen == chosen and "Thaw" or "Freeze", function() if chosen then ctx.ask("freeze", chosen) end end,
				{ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -keepWidth / 2 - 12, 0, y), Size = UDim2.fromOffset(side, h), Parent = foot })
		end
		if s.rating >= C.Perks.BurnFrom and s.burnsLeft > 0 and #ids > 1 then
			local b = Kit.button(L, burning and "Burn for good?" or ("Burn (%d left)"):format(s.burnsLeft), function()
				if burning and chosen then
					burning = false
					ctx.ask("burn", chosen)
				else
					burning = true
					draw.update()
				end
			end, { Position = UDim2.new(0.5, keepWidth / 2 + 12, 0, y), Size = UDim2.fromOffset(side, h), Parent = foot })
			if burning then b.UIStroke.Color = Col.Alarm end
		end
	end

	function draw.update()
		local ids = list()
		if #ids == 0 then onClose() return end
		if not (chosen and table.find(ids, chosen)) then chosen, burning = ids[math.ceil(#ids / 2)], false end
		rating.Text = UI.styleText("Key", "Combat Rating " .. ctx.state().rating)
		local key = table.concat(ids, " ")
		if key ~= dealt then dealt = key deal(ids) end
		for id, c in pairs(cards) do
			local on = id == chosen
			c.paint(on)
			c.card.BackgroundColor3 = Col.Surface
			c.flag.Visible = perk and ctx.state().frozen == id
			UI.tween(c.card, UI.Motion.State, { Position = on and c.at - UDim2.fromOffset(0, LIFT) or c.at })
		end
		showFoot(ids)
		draw.first = chosen and cards[chosen].card
	end
	return draw
end

return Draw
