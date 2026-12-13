-- Elysium: Ringbearers — The Trade Ledger and the merchant (client)
-- Put this LocalScript in StarterPlayerScripts, named "MarketClient".
--
-- Opens at a market hall's counter (Trade) or its merchant table (Sell).
-- Search items, see the guide price, best buy / sell, a 30-day price chart and
-- recent trades, place buy or sell orders, and manage your open orders and
-- their collection boxes. Everything is decided on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local root = UI.screen("CraftMarket", 13)
local inv = { bag = {}, bar = {} }
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then inv = data end
end)

local function call(action, ...)
	local res = table.pack(pcall(function(...) return craftRemote:InvokeServer(action, ...) end, ...))
	if not res[1] then return false, "No answer." end
	return table.unpack(res, 2, res.n)
end

local function notice(text, color)
	local t = UI.text("Subheading", text, {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 120), Size = UDim2.fromOffset(700, 30),
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color or UI.Color.Ink, Parent = root,
	})
	UI.tween(t, 2.5, { TextTransparency = 1, Position = UDim2.new(0.5, 0, 0, 96) }, Enum.EasingStyle.Quad)
	Debris:AddItem(t, 2.6)
end

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function fmt(n)
	n = math.floor(n or 0)
	local s = tostring(n)
	local out = s:reverse():gsub("(%d%d%d)", "%1,"):reverse()
	return (out:gsub("^,", ""))
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local win = UI.panel({ Name = "Market", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(1000, 620), Visible = false, Parent = root })
UI.padding(win, 18, 22)
local title = UI.text("Title", C.Market.Name, { Size = UDim2.new(1, -140, 0, 44), Parent = win })
local goldText = UI.text("Number", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0.5, 0, 0, 18), TextColor3 = UI.Color.Accent, Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local tabRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = win })
UI.list(tabRow, 6, Enum.FillDirection.Horizontal)
local body = UI.new("Frame", { Position = UDim2.fromOffset(0, 110), Size = UDim2.new(1, 0, 1, -110), BackgroundTransparency = 1, Parent = win })

local mode = "market" -- market | merchant
local function close()
	win.Visible = false
	UI.setOverlay("CraftMarket", false)
end
closeBtn.Activated:Connect(close)

local function refreshGold()
	goldText.Text = ("%s GOLD"):format(fmt(player:GetAttribute("Gold") or 0))
end
player:GetAttributeChangedSignal("Gold"):Connect(refreshGold)

local function scroller(parent, pos, size)
	local s = UI.new("ScrollingFrame", {
		Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4,
		ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = parent,
	})
	UI.list(s, 4)
	return s
end

local function rowButton(parent, cols, onClick, h)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, Size = UDim2.new(1, -6, 0, h or 32), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.25,
		BorderSizePixel = 0, Text = "", Parent = parent,
	})
	UI.corner(b)
	UI.stroke(b, UI.Color.Line)
	UI.selectable(b)
	local x = 0
	for _, c in ipairs(cols) do
		UI.text(c[3] or "Small", c[1], {
			Position = UDim2.new(x, 8, 0, 0), Size = UDim2.new(c[2], -8, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = c[4] or UI.Color.Ink, TextXAlignment = c[5] or Enum.TextXAlignment.Left, Parent = b,
		})
		x += c[2]
	end
	if onClick then b.Activated:Connect(onClick) end
	return b
end

local function input(parent, placeholder, pos, size)
	local box = UI.new("TextBox", {
		Position = pos, Size = size, BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, ClearTextOnFocus = false,
		FontFace = UI.Font.Body, TextSize = 15, TextColor3 = UI.Color.Ink, PlaceholderText = placeholder, PlaceholderColor3 = UI.Color.Muted,
		Text = "", TextXAlignment = Enum.TextXAlignment.Left, Parent = parent,
	})
	UI.corner(box)
	UI.stroke(box, UI.Color.Line)
	UI.padding(box, 0, 8)
	return box
end

---------------------------------------------------------------------------
-- Price chart (30 days): bars for volume, a line of dots for price
---------------------------------------------------------------------------
local function chart(parent, hist, guide)
	local f = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 120), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.3, BorderSizePixel = 0, Parent = parent })
	UI.corner(f)
	local maxP, maxV = guide or 1, 1
	for _, h in ipairs(hist) do
		maxP = math.max(maxP, h.p)
		maxV = math.max(maxV, h.v)
	end
	maxP *= 1.15
	local n = #hist
	-- guide line
	local gy = 1 - (guide or 0) / maxP
	UI.new("Frame", { Position = UDim2.new(0, 0, gy, 0), Size = UDim2.new(1, 0, 0, 1), BackgroundColor3 = UI.Color.Accent, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
	for i, h in ipairs(hist) do
		local x = (i - 0.5) / n
		if h.v > 0 then
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(x, 0, 1, 0), Size = UDim2.new(0.6 / n, 0, 0.3 * h.v / maxV, 0),
				BackgroundColor3 = UI.Color.Accent2, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = f })
			UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(x, 0, 1 - h.p / maxP, 0), Size = UDim2.fromOffset(5, 5), Rotation = 45,
				BackgroundColor3 = UI.Color.AccentHi, BorderSizePixel = 0, Parent = f })
		end
	end
	UI.text("Caption", "30 days · dots: average price · bars: volume · line: guide", { Position = UDim2.fromOffset(6, 2), Size = UDim2.new(1, -12, 0, 14), Parent = f })
	return f
end

---------------------------------------------------------------------------
-- Market tab: search + detail + order form
---------------------------------------------------------------------------
local showMarket, showOrders, showMerchant
local selected = nil

local function showDetail(panel, id)
	clear(panel)
	local ok, d = call("MarketDetail", id)
	if not ok or type(d) ~= "table" then
		UI.text("Body", "Could not read that ledger.", { Parent = panel })
		return
	end
	local def = D.get(id)
	local rarity = def and UI.Rarity[def.rarity]
	UI.text("Heading", d.name, { Size = UDim2.new(1, 0, 0, 30), TextColor3 = rarity and rarity.color or UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = panel })
	UI.text("Small", ("Guide %s · best buy %s · best sell %s"):format(fmt(d.guide), d.bestBuy and fmt(d.bestBuy) or "—", d.bestSell and fmt(d.bestSell) or "—"),
		{ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 18), Parent = panel })
	UI.text("Caption", ("Waiting to buy %d · to sell %d · you have %d · buy limit %d of %d / %dh · merchant pays %d"):format(d.depthBuy or 0, d.depthSell or 0, d.have, d.limitLeft, d.limit, C.Market.BuyLimitHours, d.npc),
		{ Position = UDim2.fromOffset(0, 52), Size = UDim2.new(1, 0, 0, 14), TextWrapped = true, Parent = panel })
	local ch = chart(panel, d.history, d.guide)
	ch.Position = UDim2.fromOffset(0, 74)
	-- order form
	local y = 204
	local side = "buy"
	local sideBtns = {}
	local function paintSide()
		for s, b in pairs(sideBtns) do
			b.BackgroundColor3 = s == side and UI.Color.Accent or UI.Color.Panel2
			b.Label.TextColor3 = s == side and UI.Color.Black or UI.Color.Ink
		end
	end
	sideBtns.buy = UI.button("Buy", function() side = "buy" paintSide() end, { Position = UDim2.fromOffset(0, y), Size = UDim2.fromOffset(90, 32), Parent = panel })
	sideBtns.sell = UI.button("Sell", function() side = "sell" paintSide() end, { Position = UDim2.fromOffset(96, y), Size = UDim2.fromOffset(90, 32), Parent = panel })
	paintSide()
	local qty = input(panel, "Quantity", UDim2.fromOffset(196, y), UDim2.fromOffset(110, 32))
	qty.Text = "1"
	local price = input(panel, "Price each", UDim2.fromOffset(312, y), UDim2.fromOffset(120, 32))
	price.Text = tostring(d.guide)
	local total = UI.text("Caption", "", { Position = UDim2.fromOffset(0, y + 38), Size = UDim2.new(1, 0, 0, 14), Parent = panel })
	local function updTotal()
		local q, p = tonumber(qty.Text) or 0, tonumber(price.Text) or 0
		local t = q * p
		total.Text = side == "sell" and ("Total %s · after %d%% tax %s · price %d to %d"):format(fmt(t), C.Market.Tax * 100, fmt(math.floor(t * (1 - C.Market.Tax))), d.min, d.max)
			or ("Total %s (held until filled) · price %d to %d"):format(fmt(t), d.min, d.max)
	end
	qty:GetPropertyChangedSignal("Text"):Connect(updTotal)
	price:GetPropertyChangedSignal("Text"):Connect(updTotal)
	for _, b in pairs(sideBtns) do b.Activated:Connect(updTotal) end
	updTotal()
	local placing = false
	UI.button("Place order", function()
		if placing then return end
		placing = true
		local okP, r = call("MarketPlace", id, side, tonumber(qty.Text), tonumber(price.Text))
		placing = false
		if okP then
			notice(r and r.filled and r.filled > 0 and ("Order placed: %d filled at once. Collect it under My orders."):format(r.filled) or "Order placed.", UI.Color.Accent)
			showDetail(panel, id)
		else
			notice(r or "Order refused.", UI.Color.Danger)
		end
	end, { Position = UDim2.fromOffset(440, y), Size = UDim2.fromOffset(150, 32), Parent = panel }, "primary")
	-- recent trades
	local ly = y + 60
	UI.text("Label", "Recent trades", { Position = UDim2.fromOffset(0, ly), Size = UDim2.new(1, 0, 0, 16), Parent = panel })
	for i, tr in ipairs(d.log or {}) do
		UI.text("Small", ("%s  x%d at %s"):format(os.date("!%d %b %H:%M", tr.t), tr.q, fmt(tr.p)), { Position = UDim2.fromOffset(0, ly + 4 + i * 18), Size = UDim2.new(1, 0, 0, 16), TextColor3 = UI.Color.Muted, Parent = panel })
	end
end

showMarket = function()
	clear(body)
	local search = input(body, "Search items (ore, bar, sword, ruby ...)", UDim2.fromOffset(0, 0), UDim2.new(0.42, -8, 0, 34))
	local list = scroller(body, UDim2.fromOffset(0, 42), UDim2.new(0.42, -8, 1, -42))
	local panel = UI.new("Frame", { Position = UDim2.new(0.42, 8, 0, 0), Size = UDim2.new(0.58, -8, 1, 0), BackgroundTransparency = 1, Parent = body })
	local function run(q)
		clear(list)
		local ok, res = call("MarketSearch", q)
		if not ok or type(res) ~= "table" then
			UI.text("Small", tostring(res or "No answer."), { Parent = list })
			return
		end
		rowButton(list, { { "ITEM", 0.55, "Caption" }, { "GUIDE", 0.15, "Caption" }, { "BUY", 0.15, "Caption" }, { "SELL", 0.15, "Caption" } }, nil, 20)
		for _, e in ipairs(res) do
			local r = UI.Rarity[e.rarity]
			rowButton(list, { { e.name, 0.55, "Small", r and r.color or UI.Color.Ink }, { fmt(e.guide), 0.15 }, { e.bb > 0 and fmt(e.bb) or "—", 0.15 }, { e.bs > 0 and fmt(e.bs) or "—", 0.15 } },
				function()
					selected = e.id
					showDetail(panel, e.id)
				end)
		end
	end
	search.FocusLost:Connect(function() run(search.Text) end)
	run("")
	if selected then showDetail(panel, selected) end
end

---------------------------------------------------------------------------
-- My orders
---------------------------------------------------------------------------
showOrders = function()
	clear(body)
	local list = scroller(body, UDim2.fromOffset(0, 44), UDim2.new(1, 0, 1, -44))
	UI.button("Collect all", function()
		local ok, r = call("MarketCollect", nil)
		if ok and type(r) == "table" then notice(("Collected %d items and %s gold."):format(r.items, fmt(r.gold)), UI.Color.Accent) end
		showOrders()
	end, { Size = UDim2.fromOffset(160, 34), Parent = body }, "primary")
	local ok, orders = call("MarketMine")
	if not ok or type(orders) ~= "table" then return end
	if #orders == 0 then UI.text("Body", "No open orders.", { Parent = list }) end
	for _, o in ipairs(orders) do
		local def = D.get(o.item)
		local status = o.pending and "waiting for the ledger" or (o.cancelled and "cancelled" or (o.filled >= o.qty and "complete" or ("%d / %d filled"):format(o.filled, o.qty)))
		local box = (o.collItems > 0 or o.collGold > 0) and ("box: %d items, %s gold"):format(o.collItems, fmt(o.collGold)) or ""
		local r = rowButton(list, {
			{ string.upper(o.side), 0.07, "Label", o.side == "buy" and UI.Color.Accent2 or UI.Color.Accent },
			{ def and def.name or o.item, 0.33 }, { ("x%d @ %s"):format(o.qty, fmt(o.price)), 0.14 }, { status, 0.18, "Small", UI.Color.Muted }, { box, 0.28, "Small", UI.Color.AccentHi },
		}, nil, 38)
		if not o.pending then
			UI.button("Collect", function()
				local okC, res = call("MarketCollect", o.id)
				if okC and type(res) == "table" then notice(("Collected %d items and %s gold."):format(res.items or 0, fmt(res.gold or 0)), UI.Color.Accent)
				elseif not okC then notice(res or "Could not collect.", UI.Color.Danger) end
				showOrders()
			end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -96, 0.5, 0), Size = UDim2.fromOffset(84, 28), Parent = r })
			if not o.cancelled and o.filled < o.qty then
				UI.button("Cancel", function()
					local okX, res = call("MarketCancel", o.id)
					if not okX then notice(res or "Could not cancel.", UI.Color.Danger) end
					showOrders()
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6, 0.5, 0), Size = UDim2.fromOffset(84, 28), Parent = r })
			end
		end
	end
end

---------------------------------------------------------------------------
-- Merchant (NPC floor)
---------------------------------------------------------------------------
showMerchant = function()
	clear(body)
	UI.text("Small", ("The merchant buys crafting goods at %d%% of the guide price and never sells. Better prices on the ledger."):format(C.Market.NpcBuyRatio * 100),
		{ Size = UDim2.new(1, 0, 0, 18), Parent = body })
	local list = scroller(body, UDim2.fromOffset(0, 28), UDim2.new(1, 0, 1, -28))
	local counts = {}
	for _, l in ipairs({ inv.bag or {}, inv.bar or {} }) do
		for _, s in ipairs(l) do
			if type(s) == "table" and not s.dur and D.category(s.id) and D.guideValue(s.id) > 0 then counts[s.id] = (counts[s.id] or 0) + s.count end
		end
	end
	local any = false
	for id, n in pairs(counts) do
		any = true
		local def = D.get(id)
		local r = rowButton(list, { { def.name, 0.45 }, { ("x%d"):format(n), 0.1 }, { "", 0.45 } }, nil, 38)
		local each = math.floor(D.guideValue(id) * C.Market.NpcBuyRatio)
		for i, q in ipairs({ 1, n }) do
			if i == 1 or n > 1 then
				UI.button(i == 1 and "Sell 1" or ("Sell all"), function()
					local ok, res = call("MerchantSell", id, q)
					if ok then notice(("Sold for %s gold."):format(fmt(res)), UI.Color.Accent) else notice(res or "The merchant refused.", UI.Color.Danger) end
					task.wait(0.3)
					showMerchant()
				end, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -6 - (2 - i) * 96, 0.5, 0), Size = UDim2.fromOffset(88, 28), Parent = r })
			end
		end
		UI.text("Caption", ("~%d each"):format(each), { Position = UDim2.new(0.55, 0, 0, 0), Size = UDim2.new(0.2, 0, 1, 0), Parent = r })
	end
	if not any then UI.text("Body", "You carry nothing the merchant wants.", { Position = UDim2.fromOffset(0, 30), Parent = body }) end
end

local function open(kind)
	mode = kind
	clear(tabRow)
	refreshGold()
	win.Visible = true
	UI.setOverlay("CraftMarket", true)
	if kind == "merchant" then
		title.Text = "Merchant"
		showMerchant()
	else
		title.Text = C.Market.Name
		UI.button("Market", function() showMarket() end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 1, Parent = tabRow })
		UI.button("My orders", function() showOrders() end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 2, Parent = tabRow })
		showMarket()
	end
end

local openedAt
craftEvent.OnClientEvent:Connect(function(kind, part)
	if kind == "OpenMarket" then openedAt = part open("market")
	elseif kind == "OpenMerchant" then openedAt = part open("merchant") end
end)

RunService.Heartbeat:Connect(function()
	if win.Visible and openedAt then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - openedAt.Position).Magnitude > 18 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if win.Visible and input.KeyCode == Enum.KeyCode.ButtonB then close() end
end)
