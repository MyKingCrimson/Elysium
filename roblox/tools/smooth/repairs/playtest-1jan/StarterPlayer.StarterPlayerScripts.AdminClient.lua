-- Elysium: Ringbearers — admin menu (client)
-- Put this LocalScript in StarterPlayer.StarterPlayerScripts, named "AdminClient".
--
-- F2 opens the menu for admins (AdminServer sets the IsAdmin attribute; the
-- server checks every request again). Tabs: Items, Horses, NPCs, Tools.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local remote = ReplicatedStorage:WaitForChild("AdminRemote")
local C = UI.Color

local TOGGLE = Enum.KeyCode.F2
local BUILD = {
	Slice = 0.003, -- seconds of a frame the first build may take; the rest waits for the next frame
	Spare = 120, -- pixels of list (at scale 1) kept ready above and below what is seen
	Gap = 4, -- between two rows
}

-- wait to learn whether we are an admin; non-admins never build the menu
local t0 = os.clock()
while player:GetAttribute("IsAdmin") == nil and os.clock() - t0 < 15 do task.wait(0.2) end
if player:GetAttribute("IsAdmin") ~= true then return end

-- The first build is spread over frames: every row asks here, and only the building thread ever waits.
local builder: thread? = nil
local sliceAt = 0
local function breathe()
	if coroutine.running() ~= builder or os.clock() - sliceAt < BUILD.Slice then return end
	task.wait()
	sliceAt = os.clock()
end

---------------------------------------------------------------------------
-- Small builders
---------------------------------------------------------------------------
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end

local function label(text, size, color, font, parent, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Text = text,
		TextSize = size,
		TextColor3 = color or C.Ink,
		FontFace = font or UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		RichText = true,
		Size = UDim2.new(1, 0, 0, size + 6),
	}, parent)
	for k, v in pairs(props or {}) do l[k] = v end
	return l
end

local function btn(text, onClick, parent, props, variant)
	local b = UI.button(text, onClick, props, variant)
	b.Parent = parent
	return b
end

-- a small toggle chip used for picking rarity / breed / weapon
local function chip(text, parent, onClick)
	breathe()
	local b = new("TextButton", {
		AutoButtonColor = false,
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.2,
		BorderSizePixel = 0,
		Text = string.upper(text),
		TextSize = 13,
		FontFace = UI.Font.LabelBold,
		TextColor3 = C.Muted,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, 26),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, b)
	new("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, b)
	local s = new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
	b.Activated:Connect(onClick)
	local function set(on)
		-- the current choice: wine-wash ground, wine-soft border, ink text
		b.BackgroundColor3 = C.Wine
		b.BackgroundTransparency = on and UI.Alpha.Wash or 1
		b.TextColor3 = on and C.WineOnSurface or C.InkSoft
		s.Color = on and C.WineSoft or C.Rule
	end
	return b, set
end

-- a row of chips where one is picked; returns a getter
local function chipRow(parent, title, options, default, order)
	local holder = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order or 0 }, parent)
	label(title, 12, C.Muted, UI.Font.LabelBold, holder, { Text = string.upper(title) })
	local row = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, holder)
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	new("UIPadding", { PaddingBottom = UDim.new(0, 4) }, holder)
	local value = default
	local setters = {}
	for i, opt in ipairs(options) do
		local b, set = chip(opt.name, row, function()
			value = opt.id
			for id, s in pairs(setters) do s(id == value) end
		end)
		b.LayoutOrder = i
		setters[opt.id] = set
	end
	for id, s in pairs(setters) do s(id == value) end
	return function() return value end
end

local function textBox(parent, placeholder, width, default)
	local box = new("TextBox", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.1,
		BorderSizePixel = 0,
		ClearTextOnFocus = false,
		PlaceholderText = placeholder,
		PlaceholderColor3 = C.Muted,
		Text = default or "",
		TextColor3 = C.Ink,
		TextSize = 15,
		FontFace = UI.Font.Label,
		TextXAlignment = Enum.TextXAlignment.Left,
		Size = UDim2.fromOffset(width, 30),
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, box)
	new("UIStroke", { Color = C.Line, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, box)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, box)
	return box
end

local function scroller(parent, props)
	local s = new("ScrollingFrame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 4,
		ScrollBarImageColor3 = C.LineHi,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
	}, parent)
	for k, v in pairs(props or {}) do s[k] = v end
	new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, s)
	new("UIPadding", { PaddingRight = UDim.new(0, 8) }, s)
	return s
end

-- a list row: title (coloured), caption, and buttons on the right
local function row(parent, title, color, caption, buttons, order)
	breathe()
	local r = new("Frame", {
		BackgroundColor3 = C.Panel2,
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 40),
		LayoutOrder = order or 0,
	}, parent)
	new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
	label(title, 17, color or C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 2), Size = UDim2.new(1, -24, 0, 22), TextTruncate = Enum.TextTruncate.AtEnd })
	if caption then
		label(caption, 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 21), Size = UDim2.new(1, -24, 0, 16), TextTruncate = Enum.TextTruncate.AtEnd })
	end
	local x = -8
	for i = #buttons, 1, -1 do
		local spec = buttons[i]
		local w = spec.width or 84
		local b = UI.button(spec.text, spec.onClick, {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, x, 0.5, 0),
			Size = UDim2.fromOffset(w, 28),
		}, spec.variant)
		b.Parent = r
		x -= w + 6
	end
	return r
end

-- a long list where only the rows in sight exist.
-- add(height, key, make, under?): make(parent) -> GuiObject; key is what the search looks in (nil: always shown); under = the heading it stands below
-- heading(make) -> heading: shown while anything below it is; search(text) also draws the list for the first time
local function longList(parent, props)
	local s = scroller(parent, props)
	s:FindFirstChildOfClass("UIListLayout"):Destroy()
	local inner = new("Frame", { Name = "Rows", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0) }, s)
	local all, view, live = {}, {}, {}
	local height = 0
	local function draw()
		local scale = height > 0 and inner.AbsoluteSize.Y / height or 0
		if scale <= 0 then return end
		local top = (s.AbsolutePosition.Y - inner.AbsolutePosition.Y) / scale - BUILD.Spare
		local bottom = top + s.AbsoluteSize.Y / scale + 2 * BUILD.Spare
		for e, made in pairs(live) do
			if e.y + e.height < top or e.y > bottom then
				live[e] = nil
				made:Destroy()
			end
		end
		local lo, hi = 1, #view + 1 -- the first row that reaches below the top edge
		while lo < hi do
			local mid = (lo + hi) // 2
			if view[mid].y + view[mid].height < top then lo = mid + 1 else hi = mid end
		end
		for i = lo, #view do
			local e = view[i]
			if e.y > bottom then break end
			if not live[e] then
				local made = e.make(inner)
				made.Position = UDim2.fromOffset(0, e.y)
				live[e] = made
			end
		end
	end
	inner:GetPropertyChangedSignal("AbsolutePosition"):Connect(draw)
	inner:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	s:GetPropertyChangedSignal("AbsoluteSize"):Connect(draw)
	local list = {}
	function list.add(h, key, make, under)
		table.insert(all, { height = h, key = key, make = make, under = under, y = 0 })
	end
	function list.heading(make)
		local e = { height = 26, make = make, isHeading = true, any = false, y = 0 }
		table.insert(all, e)
		return e
	end
	function list.search(text)
		local q = string.lower(text)
		local function fits(e) return e.key == nil or q == "" or string.find(e.key, q, 1, true) ~= nil end
		for _, e in ipairs(all) do e.any = false end
		for _, e in ipairs(all) do
			if e.under and fits(e) then e.under.any = true end
		end
		for _, made in pairs(live) do made:Destroy() end
		table.clear(live)
		table.clear(view)
		local y = 0
		for _, e in ipairs(all) do
			local shown = e.any
			if not e.isHeading then shown = fits(e) end
			if shown then
				e.y = y
				y += e.height + BUILD.Gap
				table.insert(view, e)
			end
		end
		height = y
		s.CanvasPosition = Vector2.zero
		inner.Size = UDim2.new(1, 0, 0, height)
		task.defer(draw)
	end
	return list
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local root, gui = UI.screen("AdminMenu", 40)
gui.Enabled = false

local window = UI.panel({
	Name = "Window",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(900, 620),
	Parent = root,
})
-- frees the mouse while the menu is open, even in first person
new("TextButton", { Name = "Modal", Modal = true, BackgroundTransparency = 1, Text = "", Size = UDim2.fromOffset(0, 0) }, window)

UI.text("Title", "Admin", { Parent = window, Position = UDim2.fromOffset(24, 14), Size = UDim2.new(1, -48, 0, 46) })
label("F2 to close  ·  spawns appear in front of you", 13, C.Muted, UI.Font.Label, window, {
	Position = UDim2.fromOffset(26, 58), Size = UDim2.new(1, -52, 0, 18),
})
local closeBtn = btn("Close", function() end, window, {
	AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -20, 0, 20), Size = UDim2.fromOffset(90, 32),
})

local tabBar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 86), Size = UDim2.new(1, -48, 0, 72) }, window) -- [ElysiumTravel] two rows of tabs
new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Wraps = true, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, tabBar)

local body = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(24, 168), Size = UDim2.new(1, -48, 1, -218) }, window)

local status = label("", 14, C.InkSoft, UI.Font.Label, window, {
	AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 26, 1, -14), Size = UDim2.new(1, -52, 0, 20),
	TextTruncate = Enum.TextTruncate.AtEnd,
})

local statusToken = 0
local function say(msg, good)
	statusToken += 1
	local token = statusToken
	status.Text = msg or ""
	status.TextColor3 = good == false and C.Alarm or C.InkSoft
	task.delay(6, function() if statusToken == token then status.Text = "" end end)
end

local function call(action, a, b)
	local ok, res = pcall(function() return remote:InvokeServer(action, a, b) end)
	if not ok then say("Request failed: " .. tostring(res), false) return nil end
	if type(res) == "table" and res.msg then say(res.msg, res.ok) end
	return res
end

local pages, tabSetters = {}, {}
local wanted = "Items" -- the tab to show; one that is still being built appears as soon as it is there
local function showTab(name)
	wanted = name
	for n, p in pairs(pages) do p.Visible = n == name end
	for n, set in pairs(tabSetters) do set(n == name) end
end
local function addTab(name, order)
	local page = new("Frame", { Name = name, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, body)
	pages[name] = page
	local b, set = chip(name, tabBar, function() showTab(name) end)
	b.LayoutOrder = order
	b.Size = UDim2.fromOffset(0, 32)
	b.TextSize = 15
	tabSetters[name] = set
	page.Visible = name == wanted
	set(name == wanted)
	return page
end

local function rarityColor(r)
	return UI.Rarity[r] and UI.Rarity[r].color or C.Ink
end

local function countBox(parent, x, y)
	label("COUNT", 12, C.Muted, UI.Font.LabelBold, parent, { Position = UDim2.fromOffset(x, y + 6), Size = UDim2.fromOffset(46, 18) })
	local box = textBox(parent, "1", 56, "1")
	box.Position = UDim2.fromOffset(x + 48, y)
	return function()
		return math.max(1, math.floor(tonumber(box.Text) or 1))
	end
end

---------------------------------------------------------------------------
-- Build the tabs from the server's catalog
---------------------------------------------------------------------------
local built = false
local function build(ready)
	local res = call("Catalog")
	if not (res and res.ok) then return false end
	sliceAt = os.clock()
	ready()
	local cat = res.catalog
	status.Text = ""

	-- Items ---------------------------------------------------------------
	local items = addTab("Items", 1)
	local search = textBox(items, "Search items…", 260)
	local itemCount = countBox(items, 276, 0)
	local hint = label(cat.hooks.give and "Click Give to put it in your pack." or "Inventory (GameServer) is not running: items cannot be given.",
		12, cat.hooks.give and C.Muted or C.Danger, UI.Font.Label, items, { Position = UDim2.fromOffset(400, 6), Size = UDim2.new(1, -400, 0, 18) })
	local list = longList(items, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 1, -42) })
	for i, it in ipairs(cat.items) do
		if it.hidden then continue end
		local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
		local caption = string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. (it.stack > 1 and ("  ·  stacks to " .. it.stack) or "") .. "  ·  " .. it.id)
		local buttons = { { text = "Give", onClick = function() call("GiveItem", it.id, itemCount()) end } }
		if it.stack > 1 then
			table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", it.id, it.stack) end })
		end
		list.add(40, string.lower(it.name .. " " .. it.id .. " " .. it.kind .. " " .. it.rarity), function(parent)
			return row(parent, it.name, rarityColor(it.rarity), caption, buttons, i)
		end)
	end
	list.search(search.Text)
	search:GetPropertyChangedSignal("Text"):Connect(function() list.search(search.Text) end)
	local _ = hint

	-- Horses --------------------------------------------------------------
	local horses = addTab("Horses", 5)
	local hscroll = scroller(horses, { Size = UDim2.fromScale(1, 1) })
	local top = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = 1 }, hscroll)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, top)
	local rarOpts = { { id = "random", name = "Random" } }
	for _, r in ipairs(cat.rarities) do table.insert(rarOpts, { id = r, name = UI.Rarity[r] and UI.Rarity[r].name or r }) end
	local getRarity = chipRow(top, "Rarity", rarOpts, "random")
	local breedOpts = { { id = "random", name = "Random" } }
	for _, b in ipairs(cat.breeds) do table.insert(breedOpts, { id = b.id, name = b.name }) end
	local getBreed = chipRow(top, "Breed", breedOpts, "random")
	local actions = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 3 }, top)
	local horseCount = countBox(actions, 0, 3)
	local function rolled()
		local o = {}
		if getRarity() ~= "random" then o.rarity = getRarity() end
		if getBreed() ~= "random" then o.breed = getBreed() end
		return o
	end
	btn("Spawn horse", function()
		local o = rolled()
		o.count = horseCount()
		call("SpawnHorse", o)
	end, actions, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(150, 34) }, "primary")
	btn("Add to my stable", function() call("GiveHorse", rolled()) end, actions,
		{ Position = UDim2.fromOffset(276, 0), Size = UDim2.fromOffset(170, 34) })
	if not cat.hooks.stable then
		label("Adding to the stable needs the stable's admin hook.", 12, C.Muted, UI.Font.Label, actions,
			{ Position = UDim2.fromOffset(456, 8), Size = UDim2.new(1, -456, 0, 18) })
	end
	label("ICONIC HORSES", 12, C.Muted, UI.Font.LabelBold, hscroll, { LayoutOrder = 2, Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
	for i, ic in ipairs(cat.iconics) do
		row(hscroll, ic.name, rarityColor("unique"), string.upper("Iconic  ·  " .. ic.breed), {
			{ text = "Spawn", onClick = function() call("SpawnHorse", { iconic = ic.id }) end },
			{ text = "Stable", width = 74, onClick = function() call("GiveHorse", { iconic = ic.id }) end },
		}, 10 + i)
	end

	-- Crafting: every craftable, built from the game data ---------------
	-- (forged tools, weapons and armour per type and metal, then ores, bars,
	-- gems, components and any other item with a craft table)
	if cat.crafting and (#cat.crafting.forged > 0 or #cat.crafting.items > 0) then
		local cr = cat.crafting
		local craftTab = addTab("Crafting", 2)
		local csearch = textBox(craftTab, "Search craftables…", 240)
		local craftCount = countBox(craftTab, 256, 0)
		local gradeOpts, gemOpts = {}, { { id = "none", name = "No gem" } }
		for _, g in ipairs(cr.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		for _, g in ipairs(cr.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		local opts = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 38), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, craftTab)
		new("UIListLayout", { Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder }, opts)
		local getGrade = chipRow(opts, "Grade (forged and crafted items)", gradeOpts, table.find(cr.grades, "Common") and "Common" or gradeOpts[1].id, 1)
		local getGem = chipRow(opts, "Gem (rings and amulets)", gemOpts, "none", 2)
		local clist = longList(craftTab, { Position = UDim2.fromOffset(0, 150), Size = UDim2.new(1, 0, 1, -150) })
		local function header(text)
			return clist.heading(function(parent)
				return label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, parent, { Size = UDim2.new(1, 0, 0, 26), TextYAlignment = Enum.TextYAlignment.Bottom })
			end)
		end
		local function plural(s) return (s:sub(-1) == "s" or s:sub(-1) == "x") and s or s .. "s" end
		if cr.recipes then
			-- crafting framework: the recipe book's knowledge, for testing
			clist.add(36, nil, function(parent)
				local rb = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36) }, parent)
				label("RECIPE BOOK", 12, C.Muted, UI.Font.LabelBold, rb, { Size = UDim2.fromOffset(120, 32) })
				btn("Learn every recipe", function() call("Recipes", "learn") end, rb, { Position = UDim2.fromOffset(126, 0), Size = UDim2.fromOffset(190, 32) }, "primary")
				btn("Forget all", function() call("Recipes", "forget") end, rb, { Position = UDim2.fromOffset(324, 0), Size = UDim2.fromOffset(120, 32) })
				return rb
			end)
		end
		for _, g in ipairs(cr.forged) do
			local crafted = g.skill == "Crafting"
			local h = header(crafted and (g.name .. "  ·  crafted (graded)") or (plural(g.name) .. "  ·  forged"))
			for _, r in ipairs(g.rows) do
				clist.add(40, string.lower(r.name .. " " .. r.base .. " " .. g.name .. " " .. g.kind), function(parent) return row(parent, r.name, rarityColor(r.rarity), string.upper((g.skill or "Smithing") .. " " .. r.lvl .. "  ·  " .. r.base .. (g.gems and "  ·  takes a gem" or "")), {
					{ text = "Give", onClick = function()
						local gem = getGem()
						local id = r.base .. ((g.gems and gem ~= "none") and ("_" .. gem) or "") .. "@" .. getGrade()
						call("GiveItem", id, craftCount())
					end },
				}) end, h)
			end
		end
		local CAT_NAMES = { ore = "Ores", bar = "Bars", gem = "Cut gems", component = "Components", gear = "Ready-made gear", scroll = "Recipe scrolls" }
		for _, c in ipairs(cr.items) do
			local h = header(CAT_NAMES[c.id] or (c.id:sub(1, 1):upper() .. c.id:sub(2)))
			for _, r in ipairs(c.rows) do
				local buttons = { { text = "Give", onClick = function() call("GiveItem", r.id, craftCount()) end } }
				if r.stack > 1 then
					table.insert(buttons, { text = "Stack", width = 70, onClick = function() call("GiveItem", r.id, r.stack) end })
				end
				clist.add(40, string.lower(r.name .. " " .. r.id .. " " .. c.id), function(parent)
					return row(parent, r.name, rarityColor(r.rarity), string.upper(r.id .. (r.stack > 1 and ("  ·  stacks to " .. r.stack) or "")), buttons)
				end, h)
			end
		end
		clist.search(csearch.Text)
		csearch:GetPropertyChangedSignal("Text"):Connect(function() clist.search(csearch.Text) end)
	end

	-- Hidden: any item by id, forged items, items marked hidden ------------
	local hiddenTab = addTab("Hidden", 3)
	local hs = scroller(hiddenTab, { Size = UDim2.fromScale(1, 1) })
	hs:FindFirstChildOfClass("UIListLayout").Padding = UDim.new(0, 8)
	local function section(text, order)
		label(string.upper(text), 12, C.Muted, UI.Font.LabelBold, hs, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), TextYAlignment = Enum.TextYAlignment.Bottom })
	end
	section("Any item by id", 1)
	local byId = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 2 }, hs)
	local idBox = textBox(byId, "Item id, e.g. Sword_Steel_Ruby@Masterwork", 360)
	local idCount = countBox(byId, 372, 0)
	btn("Give", function()
		local id = idBox.Text:gsub("^%s+", ""):gsub("%s+$", "")
		if id == "" then say("Type an item id.", false) return end
		call("GiveItem", id, idCount())
	end, byId, { Position = UDim2.fromOffset(490, 0), Size = UDim2.fromOffset(110, 32) }, "primary")

	if cat.forge then
		section("Forged items (never listed in the item table)", 3)
		local f = cat.forge
		local typeOpts, metalOpts, gemOpts, gradeOpts = {}, {}, { { id = "none", name = "No gem" } }, {}
		for _, t in ipairs(f.types) do table.insert(typeOpts, { id = t.id, name = t.name }) end
		for _, m in ipairs(f.metals) do table.insert(metalOpts, { id = m.id, name = m.name }) end
		for _, g in ipairs(f.gems) do table.insert(gemOpts, { id = g.id, name = g.name }) end
		for _, g in ipairs(f.grades) do table.insert(gradeOpts, { id = g, name = g }) end
		local getType = chipRow(hs, "Type", typeOpts, typeOpts[1] and typeOpts[1].id, 4)
		local getMetal = chipRow(hs, "Metal", metalOpts, metalOpts[1] and metalOpts[1].id, 5)
		local getGem = chipRow(hs, "Gem (rings, amulets and some weapons)", gemOpts, "none", 6)
		local getGrade = chipRow(hs, "Grade", gradeOpts, table.find(f.grades, "Common") and "Common" or gradeOpts[1].id, 7)
		local fbar = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 36), LayoutOrder = 8 }, hs)
		local forgeCount = countBox(fbar, 0, 2)
		btn("Forge and give", function()
			local g = getGem()
			call("GiveForged", { type = getType(), metal = getMetal(), gem = g ~= "none" and g or nil, grade = getGrade(), count = forgeCount() })
		end, fbar, { Position = UDim2.fromOffset(118, 0), Size = UDim2.fromOffset(170, 34) }, "primary")
	end

	section("Items marked hidden", 20)
	local anyHidden = false
	for i, it in ipairs(cat.items) do
		if it.hidden then
			anyHidden = true
			local rarity = UI.Rarity[it.rarity] and UI.Rarity[it.rarity].name or it.rarity
			row(hs, it.name, rarityColor(it.rarity), string.upper(rarity .. "  ·  " .. (it.caption or it.kind) .. "  ·  " .. it.id), {
				{ text = "Give", onClick = function() call("GiveItem", it.id, 1) end },
			}, 20 + i)
		end
	end
	if not anyHidden then
		label("None yet. Give an item hidden = true in ItemData (or EquipmentData) and it shows here instead of on the Items tab.",
			13, C.Muted, UI.Font.Label, hs, { LayoutOrder = 21, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end

	-- Currency -----------------------------------------------------------
	local cur = addTab("Currency", 4)
	local cl = new("Frame", { BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, cur)
	new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, cl)
	if #cat.currencies == 0 then
		label("No currencies are installed.", 14, C.Muted, UI.Font.Label, cl)
	end
	for i, c in ipairs(cat.currencies) do
		local r = new("Frame", { BackgroundColor3 = C.Panel2, BackgroundTransparency = 0.45, BorderSizePixel = 0, Size = UDim2.new(1, 0, 0, 92), LayoutOrder = i }, cl)
		new("UICorner", { CornerRadius = UDim.new(0, 3) }, r)
		label(c.name, 17, C.Ink, UI.Font.Display, r, { Position = UDim2.fromOffset(12, 6), Size = UDim2.new(0.5, 0, 0, 24) })
		label(string.upper(c.desc), 12, C.Muted, UI.Font.Label, r, { Position = UDim2.fromOffset(12, 30), Size = UDim2.new(0.6, 0, 0, 16) })
		local have = label("", 15, C.Ink, UI.Font.LabelBold, r, {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(220, 22), TextXAlignment = Enum.TextXAlignment.Right,
		})
		if c.attr then
			local function refresh() have.Text = "You have " .. tostring(player:GetAttribute(c.attr) or 0) end
			refresh()
			player:GetAttributeChangedSignal(c.attr):Connect(refresh)
		end
		local amount = textBox(r, "Amount", 120, "100")
		amount.Position = UDim2.fromOffset(12, 52)
		local function n() return math.max(0, math.floor(tonumber(amount.Text) or 0)) end
		local x = 142
		local function quick(text, fn, w, variant)
			btn(text, fn, r, { Position = UDim2.fromOffset(x, 52), Size = UDim2.fromOffset(w, 30) }, variant)
			x += w + 6
		end
		quick("Add", function() call("Currency", c.id, n()) end, 80, "primary")
		if not c.item then quick("Take", function() call("Currency", c.id, -n()) end, 80) end
		quick("+1,000", function() call("Currency", c.id, 1000) end, 84)
		quick("+10,000", function() call("Currency", c.id, 10000) end, 92)
	end

	-- Rewards: boss mounts and pets --------------------------------------
	local rewards = addTab("Rewards", 6)
	local rs = scroller(rewards, { Size = UDim2.fromScale(1, 1) })
	label("BOSS AND SPECIAL MOUNTS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 1, Size = UDim2.new(1, 0, 0, 22) })
	if #cat.bossMounts == 0 then
		label("None yet.", 13, C.Muted, UI.Font.Label, rs, { LayoutOrder = 2 })
	end
	for i, m in ipairs(cat.bossMounts) do
		row(rs, m.name, rarityColor("unique"), string.upper("Never rolled  ·  " .. m.breed .. (m.source and ("  ·  from " .. m.source) or "")), {
			{ text = "Spawn", onClick = function() call("SpawnHorse", { iconic = m.id }) end },
			{ text = "To stable", width = 96, onClick = function() call("GrantMount", m.id) end },
		}, 1 + i)
	end
	label("PETS", 12, C.Muted, UI.Font.LabelBold, rs, { LayoutOrder = 100, Size = UDim2.new(1, 0, 0, 30), TextYAlignment = Enum.TextYAlignment.Bottom })
	if #cat.pets == 0 then
		label("No pets in the game yet. When a PetData module and a GrantPet hook exist, pets appear here.", 13, C.Muted, UI.Font.Label, rs,
			{ LayoutOrder = 101, Size = UDim2.new(1, 0, 0, 20), TextWrapped = true })
	end
	for i, p in ipairs(cat.pets) do
		row(rs, p.name, rarityColor(p.rarity), string.upper("Pet" .. (p.source and ("  ·  from " .. p.source) or "")), {
			{ text = "Give", onClick = function() call("GrantPet", p.id) end },
		}, 101 + i)
	end

	-- NPCs ----------------------------------------------------------------
	local npcs = addTab("NPCs", 7)
	local ntop = new("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y }, npcs)
	local wOpts = { { id = "random", name = "Any" } }
	for _, w in ipairs(cat.weapons) do table.insert(wOpts, { id = w, name = w }) end
	local getWeapon = chipRow(ntop, "Weapon", wOpts, "random")
	local cbar = new("Frame", { BackgroundTransparency = 1, Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 34) }, npcs)
	local npcCount = countBox(cbar, 0, 2)
	if not cat.hooks.dummy then
		label("Combat has no SpawnDummy hook: only horses can be spawned here.", 12, C.Danger, UI.Font.Label, cbar,
			{ Position = UDim2.fromOffset(118, 8), Size = UDim2.new(1, -118, 0, 18) })
	end
	local nlist = scroller(npcs, { Position = UDim2.fromOffset(0, 104), Size = UDim2.new(1, 0, 1, -104) })
	for i, e in ipairs(cat.entities) do
		local r = row(nlist, e.name, e.id == "bandit" and C.Danger or C.Ink, string.upper(e.desc), {
			{ text = "Spawn", onClick = function()
				local w = getWeapon()
				call("SpawnEntity", { kind = e.id, weapon = w ~= "random" and w or nil, count = npcCount() })
			end },
		}, i)
		r.Size = UDim2.new(1, 0, 0, 44)
	end

	-- [ElysiumCreatures] every creature body in ReplicatedStorage.Creatures
	for i, c in ipairs(cat.creatures or {}) do
		row(nlist, c.name, nil, "CREATURE ON ITS HOST", {
			{ text = "Spawn", variant = "primary", onClick = function() call("SpawnCreature", c.id) end },
			{ text = "Hostile", width = 80, onClick = function() call("SpawnCreature", c.id, true) end },
		}, 200 + i).Size = UDim2.new(1, 0, 0, 44)
	end
	if cat.creatures and #cat.creatures > 0 then
		row(nlist, "Creature mood", nil, "THE CREATURES YOU SPAWNED", {
			{ text = "Still", width = 64, onClick = function() call("CreatureMood", "still") end },
			{ text = "Speak", width = 70, onClick = function() call("CreatureMood", "speaking") end },
			{ text = "Fight", width = 64, onClick = function() call("CreatureMood", "fighting") end },
			{ text = "Let go", width = 74, onClick = function() call("CreatureMood", "letting_go") end },
		}, 300).Size = UDim2.new(1, 0, 0, 44)
	end
	-- [ElysiumCreatures] end

	-- Tools ---------------------------------------------------------------
	local tools = addTab("Tools", 8)
	local tl = scroller(tools, { Size = UDim2.fromScale(1, 1) }) -- more tools than fit the window
	row(tl, "Heal", nil, "RESTORE YOUR HEALTH TO FULL", { { text = "Heal", variant = "primary", onClick = function() call("Heal") end } }, 1)
	row(tl, "Clear my spawns", nil, "REMOVE EVERYTHING YOU SPAWNED", { { text = "Clear", onClick = function() call("Clear", true) end } }, 2)
	row(tl, "Clear all spawns", nil, "REMOVE EVERYTHING ANY ADMIN SPAWNED", { { text = "Clear all", width = 100, onClick = function() call("Clear", false) end } }, 3)
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl, "Swing and hook course", nil, "THREE SWING BARS AND TWO HOOK RINGS AHEAD OF YOU", { { text = "Build", onClick = function() call("TraverseCourse") end } }, 32)
	-- [ElysiumLoot] a bag of random items on the ground, to test dropping and looting
	row(tl, "Loot bag", nil, "A BAG OF RANDOM ITEMS AHEAD OF YOU", { { text = "Spawn", onClick = function() call("LootBag") end } }, 33)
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
	-- [ElysiumSea] the tide, what the sea leaves behind, disturbances and the tidal beaches
	do
		local function seaRow(order, title, caption, op, picks)
			local buttons = {}
			for _, p in ipairs(picks) do
				table.insert(buttons, { text = p[2], width = p[3] or 80, onClick = function() call("Sea", op, p[1]) end })
			end
			row(tl, title, nil, caption, buttons, order)
		end
		seaRow(60, "Tide", "SETS THE HOUR, THE SEA FOLLOWS", "tide", { { "low", "Low" }, { "flood", "Rising" }, { "high", "High" }, { "ebb", "Falling" } })
		local seaConfig = game:GetService("ReplicatedStorage"):FindFirstChild("SeaConfig")
		local sea = seaConfig and require(seaConfig)
		if sea then
			local order = 61
			for _, kind in ipairs(sea.Finds.Kinds) do
				seaRow(order, "Sea find: " .. kind.name, "LIES ON THE GROUND AHEAD OF YOU", "find", { { kind.id, "Spawn" } })
				order += 1
			end
			for _, beach in ipairs(sea.Beaches) do
				seaRow(order, "Beach: " .. beach.name, "TAKES YOU THERE", "beach", { { beach.id, "Go" } })
				order += 1
			end
			seaRow(order, "Stir the sea", "500 STUDS AHEAD OF YOU, 40 SECONDS", "disturb", { { "swell", "Swell" }, { "hollow", "Whirl" }, { "hush", "Hush" } })
		end
	end
	-- [ElysiumAlchemy] flowers to pick around you, and the level to pick them (flower items: Items tab, Alchemy)
	row(tl, "Grow flowers", nil, "EVERY ALCHEMY FLOWER AROUND YOU (RARE BLOOMS SHOW AT THEIR LEVEL)", { { text = "Grow", onClick = function() call("Alchemy", "grow") end } }, 34)
	row(tl, "Alchemy level", nil, "SET YOUR ALCHEMY LEVEL", {
		{ text = "1", width = 44, onClick = function() call("Alchemy", "level", 1) end },
		{ text = "25", width = 44, onClick = function() call("Alchemy", "level", 25) end },
		{ text = "50", width = 44, onClick = function() call("Alchemy", "level", 50) end },
		{ text = "99", width = 44, onClick = function() call("Alchemy", "level", 99) end },
	}, 35)
	-- [ElysiumCombat] the attack animations of each weapon mastery grade (AnimConfig.Mastery)
	row(tl, "Weapon mastery look", nil, "SHOW YOUR ATTACKS AS A BEGINNER, ADEPT OR MASTER", {
		{ text = "Own", width = 64, onClick = function() call("WeaponLevel") end },
		{ text = "Beginner", width = 84, onClick = function() call("WeaponLevel", 1) end },
		{ text = "Adept", width = 74, onClick = function() call("WeaponLevel", 30) end },
		{ text = "Master", width = 74, onClick = function() call("WeaponLevel", 65) end },
	}, 4)
	-- [ElysiumMagic] every spell in SpellData is listed here by itself
	local okSpells, spellData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("SpellData")) end)
	if okSpells and type(spellData) == "table" then
		for i, id in ipairs(spellData.Order) do
			local spell = spellData.Spells[id]
			row(tl, "Spell: " .. spell.name, nil, spell.caption, { { text = "Cast", variant = "primary", onClick = function() call("CastSpell", id) end } }, 10 + i)
		end
		row(tl, "Break my limbs", nil, "FOR TESTING HEALING AND LIMB REGROWTH", { { text = "Break", onClick = function() call("BreakLimbs") end } }, 30)
		row(tl, "Injure me", nil, "EVERY BODY REGION: BRUISES, WOUNDS, BREAKS OR A MIX", {
			{ text = "Bruise", width = 80, onClick = function() call("Injure", "Bruise") end },
			{ text = "Wound", width = 80, onClick = function() call("Injure", "Wound") end },
			{ text = "Break", width = 80, onClick = function() call("Injure", "Break") end },
			{ text = "Mix", width = 70, onClick = function() call("Injure", "Mix") end },
		}, 31)
		-- [ElysiumWounds] one cause on every region, to check each wound look on skin, cloth and armour
		for i, cause in ipairs({ { "cut", "Cut" }, { "pierce", "Stab" }, { "blunt", "Blunt" }, { "claw", "Claw" }, { "bite", "Bite" } }) do
			local by = cause[1]
			row(tl, "Injure me: " .. string.lower(cause[2]), nil, "EVERY REGION, ONE CAUSE: " .. string.upper(cause[2]) .. " WOUNDS ON SKIN, CLOTH OR ARMOUR", {
				{ text = "Bruise", width = 80, onClick = function() call("Injure", "Bruise", by) end },
				{ text = "Wound", width = 80, onClick = function() call("Injure", "Wound", by) end },
				{ text = "Break", width = 80, onClick = function() call("Injure", "Break", by) end },
			}, 33 + i)
		end
	end -- [ElysiumMagic] end
	-- [ElysiumStrikes] every school in StrikeData.Schools.Order is listed here by itself
	local okStrikes, strikeData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("StrikeData")) end)
	if okStrikes and type(strikeData) == "table" and strikeData.Schools then
		local schools = { { id = "plain", name = "Plain" } }
		for _, id in ipairs(strikeData.Schools.Order) do table.insert(schools, { id = id, name = strikeData.Schools.Rows[id].Name }) end
		for i, who in ipairs({ { name = "Force my strike school", caption = "HOW YOUR SWORD STRIKES LOOK" }, { name = "Force NPC strike school", caption = "THE SAME FOR EVERY SPAWNED FIGHTER", id = "npcs" } }) do
			local buttons = {}
			for _, school in ipairs(schools) do
				table.insert(buttons, { text = school.name, width = 62, onClick = function() call("StrikeSchool", school.id, who.id) end })
			end
			row(tl, who.name, nil, who.caption, buttons, 37 + i)
		end
	end
	-- [ElysiumMining] every cave on this server is listed here by itself
	for i, cave in ipairs(cat.caves or {}) do
		row(tl, "Cave: " .. cave.name, nil, "GO STRAIGHT IN; THE LIFT BRINGS YOU BACK UP", { { text = "Enter", onClick = function() call("Cave", cave.id) end } }, 60 + i)
	end
	-- [ElysiumStrikes] every school in StrikeData.Schools.Order is listed here by itself
	local okStrikes, strikeData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("StrikeData")) end)
	if okStrikes and type(strikeData) == "table" and strikeData.Schools then
		local schools = { { id = "plain", name = "Plain" } }
		for _, id in ipairs(strikeData.Schools.Order) do table.insert(schools, { id = id, name = strikeData.Schools.Rows[id].Name }) end
		for i, who in ipairs({ { name = "Force my strike school", caption = "HOW YOUR SWORD STRIKES LOOK" }, { name = "Force NPC strike school", caption = "THE SAME FOR EVERY SPAWNED FIGHTER", id = "npcs" } }) do
			local buttons = {}
			for _, school in ipairs(schools) do
				table.insert(buttons, { text = school.name, width = 62, onClick = function() call("StrikeSchool", school.id, who.id) end })
			end
			row(tl, who.name, nil, who.caption, buttons, 37 + i)
		end
	end

	-- [ElysiumLore] Lore: quest stages, standing, oaths, quest fights (lore NPCs are in the NPCs tab)
	if cat.lore then
		local lt = addTab("Lore", 9)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		local o = 0
		local function nextO() o += 1 return o end
		row(ll, "Reset my story", C.Danger, "CLEAR QUESTS, FLAGS, STANDING AND OATHS OF THIS CHARACTER", {
			{ text = "Reset", onClick = function() call("Lore", "resetAll") end },
		}, nextO())
		row(ll, "Journal", nil, "OPEN THE JOURNAL (O)", { { text = "Open", onClick = function() if _G.LoreUI then _G.LoreUI.journal(true) end end } }, nextO())
		for _, q in ipairs(cat.lore.quests) do
			row(ll, "Quest: " .. q.title, nil, string.upper(q.region), {
				{ text = "Back", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "back" }) end },
				{ text = "Next", width = 64, variant = "primary", onClick = function() call("Lore", "stage", { quest = q.id, how = "next" }) end },
				{ text = "Done", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "done" }) end },
				{ text = "Reset", width = 64, onClick = function() call("Lore", "stage", { quest = q.id, how = "reset" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.foes) do
			row(ll, "Quest fight: " .. f.name, C.Danger, string.upper(f.quest), {
				{ text = "Spawn", onClick = function() call("Lore", "foe", { id = f.id }) end },
			}, nextO())
		end
		for _, fe in ipairs(cat.lore.feuds or {}) do -- [ElysiumLore] feuds (faction PvP missions)
			row(ll, "Feud: " .. fe.title, nil, string.upper(fe.faction) .. " · " .. fe.marks .. " MARKS (SWEAR FIRST)", {
				{ text = "Take", width = 56, onClick = function() call("Lore", "feud", { how = "take", id = fe.id }) end },
				{ text = "+Mark", width = 60, variant = "primary", onClick = function() call("Lore", "feud", { how = "mark" }) end },
				{ text = "Drop", width = 56, onClick = function() call("Lore", "feud", { how = "drop" }) end },
				{ text = "No wait", width = 72, onClick = function() call("Lore", "feud", { how = "cooldown" }) end },
			}, nextO())
		end
		for _, f in ipairs(cat.lore.factions) do
			row(ll, "Standing: " .. f.name, nil, string.upper(f.bloc), {
				{ text = "-500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = -500 }) end },
				{ text = "+500", width = 60, onClick = function() call("Lore", "rep", { faction = f.id, amount = 500 }) end },
				{ text = "Swear", width = 64, onClick = function() call("Lore", "swear", { faction = f.id }) end },
			}, nextO())
		end
	end -- [ElysiumLore] end
	-- [ElysiumMines] every refined mine with everything that moves in it
	if cat.mines and #cat.mines > 0 then
		local ml = scroller(addTab("Mines", 10), { Size = UDim2.fromScale(1, 1) })
		local o = 0
		for _, m in ipairs(cat.mines) do
			o += 1
			row(ml, m.name, nil, "GO TO ITS MOUTH, OR TO ITS LAST PLACE", {
				{ text = "Go", width = 64, variant = "primary", onClick = function() call("Mines", "go", { site = m.id }) end },
				{ text = "Deep", width = 70, onClick = function() call("Mines", "go", { site = m.id, deep = true }) end },
				{ text = "Forget", width = 74, onClick = function() call("Mines", "forget", { site = m.id }) end },
			}, o)
			for _, w in ipairs(m.works) do
				o += 1
				row(ml, m.name .. ": " .. w.name, nil, "OPEN OR CLOSE IT, WITHOUT LEVEL OR PICKAXE", {
					{ text = "Open", width = 70, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = true }) end },
					{ text = "Close", width = 74, onClick = function() call("Mines", "work", { site = m.id, id = w.id, open = false }) end },
				}, o)
			end
		end
	end -- [ElysiumMines] end
	do -- [ElysiumBelow] every island of ReplicatedStorage.Below is listed here by itself
		local set = game:GetService("ReplicatedStorage"):FindFirstChild("Below")
		local okBelow, below = pcall(function() return require(set) end)
		if okBelow and below then
			local bt = addTab("Below", 12)
			local bl = scroller(bt, { Size = UDim2.fromScale(1, 1) })
			row(bl, "Back above ground", nil, "WHERE YOU STOOD BEFORE", { { text = "Up", variant = "primary", onClick = function() call("Below", "up") end } }, 1)
			for i, extra in ipairs(below.Calls or {}) do
				row(bl, extra.title, nil, extra.text, { { text = extra.button, onClick = function() call("Below", extra.op) end } }, 100 + i)
			end
			for i, place in ipairs(below.Islands) do
				row(bl, place.title, nil, "ISLAND OF THE UNDERGROUND SEA", { { text = "Go", onClick = function() call("Below", "go", place.name) end } }, 1 + i)
			end
		end
	end -- [ElysiumBelow] end
	-- [ElysiumLeviathans] every leviathan in LeviathanData and every step of favour is listed here by itself
	local okSea, sea = pcall(function()
		local set = game:GetService("ReplicatedStorage"):FindFirstChild("Leviathans")
		return { data = require(set.LeviathanData), realms = require(set.LeviathanRealms), config = require(set.LeviathanConfig) }
	end)
	if okSea then
		local lt = addTab("Sea", 10)
		local ll = scroller(lt, { Size = UDim2.fromScale(1, 1) })
		for i, id in ipairs(sea.data.Order) do
			local k = sea.data.Kinds[id]
			row(ll, "Leviathan: " .. k.name, nil, string.upper(sea.realms.List[id].name) .. " · STAND ON A SHIP", {
				{ text = "Mark me", variant = "primary", width = 96, onClick = function() call("Leviathan", "call", { kind = id }) end },
				{ text = "Hunt", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "hunt" }) end },
				{ text = "Dead", width = 70, onClick = function() call("Leviathan", "call", { kind = id, stage = "carcass" }) end },
				{ text = "Boons", width = 76, onClick = function() call("Leviathan", "gifts", { kind = id }) end },
			}, i)
		end
		row(ll, "The hunt", nil, "NEXT STAGE, BREAK WHAT IS OPEN, OR SEND HER AWAY", {
			{ text = "Next", width = 70, onClick = function() call("Leviathan", "stage") end },
			{ text = "Break", width = 80, onClick = function() call("Leviathan", "break") end },
			{ text = "Clear", width = 80, onClick = function() call("Leviathan", "clear") end },
			{ text = "Boxes", width = 80, onClick = function() call("Leviathan", "boxes") end },
		}, 20)
		for i, t in ipairs(sea.config.Favour.Tiers) do
			row(ll, "Favour: " .. t.name, nil, "THE SEA GODDESS'S STANDING WITH THIS CHARACTER", {
				{ text = "Set", onClick = function() call("Leviathan", "favour", { tier = i }) end },
			}, 30 + i)
		end
		row(ll, "Her blessing", nil, "SHE SHOWS HERSELF ONLY FOR THIS. BEST UNDER WATER", {
			{ text = "Receive", width = 90, onClick = function() call("Leviathan", "bless") end },
		}, 39)
		row(ll, "All fifteen boons", nil, "EVERY LEAVE, TROPHY AND GIFT OF THE FIVE", {
			{ text = "Give", width = 80, onClick = function() call("Leviathan", "gifts") end },
			{ text = "Panel", width = 80, onClick = function() if _G.SeaFavourUI then _G.SeaFavourUI.toggle() end end },
		}, 40)
	end -- [ElysiumLeviathans] end
	-- [ElysiumDiving] every site of DiveSites and every kind of find is listed here by itself
	local okDive, dives = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Diving")) end)
	if okDive and dives then
		local dt = addTab("Diving", 11)
		local dl = scroller(dt, { Size = UDim2.fromScale(1, 1) })
		row(dl, "Diver's kit", nil, "LAMP, OIL, HOOK, SKINS, STONES, BLADDERS, GREASE, LUNGWORT", { { text = "Give", variant = "primary", onClick = function() call("Dive", "kit") end } }, 1)
		row(dl, "Breath", nil, "SET YOUR BREATH", { { text = "Full", width = 70, onClick = function() call("Dive", "breath", 1) end }, { text = "Low", width = 70, onClick = function() call("Dive", "breath", 0.2) end } }, 2)
		row(dl, "Cold", nil, "SET HOW COLD YOU ARE", { { text = "Warm", width = 70, onClick = function() call("Dive", "cold", 0) end }, { text = "Numb", width = 70, onClick = function() call("Dive", "cold", 0.8) end } }, 3)
		row(dl, "Finds", nil, "EVERY FIND BACK IN ITS PLACE", { { text = "Renew", onClick = function() call("Dive", "finds") end } }, 4)
		row(dl, "Moray", nil, "A BURROW AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "eel") end } }, 5)
		row(dl, "Glowing fish and jellyfish", nil, "A SCHOOL AND THREE JELLYFISH AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "life") end } }, 6)
		local beasts = {}
		for kind in pairs(dives.Config.Beasts.Kinds) do table.insert(beasts, { text = kind:sub(1, 1):upper() .. kind:sub(2), width = 70, onClick = function() call("Dive", "beast", kind) end }) end
		table.sort(beasts, function(a, b) return a.text < b.text end)
		row(dl, "Large sea animals", nil, "ONE GOES ROUND AHEAD OF YOU", beasts, 7)
		row(dl, "The leviathan of a held place", nil, "SHE HEARS YOU · GO TO A PLACE THAT IS HELD FIRST", { { text = "Listens", width = 80, onClick = function() call("Dive", "heed", 0.5) end }, { text = "Comes", width = 70, onClick = function() call("Dive", "heed", 1) end } }, 9)
		local films = { { text = "All, 5 min", width = 90, onClick = function() call("Dive", "film", "all") end } }
		row(dl, "Film the places under the sea", nil, "13 SECONDS EACH · FRAME RATES IN THE OUTPUT · BACKSPACE STOPS", films, 8)
		for i, place in ipairs(dives.Places.List) do
			row(dl, place.name, nil, ("PLACE %s · %d STUDS DOWN"):format(place.id, -place.y), {
				{ text = "Go", width = 56, onClick = function() call("Dive", "place", place.id) end },
				{ text = "Film", width = 64, onClick = function() call("Dive", "film", place.id) end },
			}, 100 + i)
		end
		local swimmers = {}
		for kind, moves in pairs(dives.Animals) do table.insert(swimmers, { kind, moves.called }) end
		table.sort(swimmers, function(a, b) return a[2] < b[2] end)
		for i, s in ipairs(swimmers) do
			row(dl, s[2], nil, "SEA ANIMAL · SWIMS AND STRIKES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "animal", s[1]) end } }, 130 + i)
		end
		for i, site in ipairs(dives.Sites.Sites) do
			local buttons = {
				{ text = "Above", width = 70, onClick = function() call("Dive", "site", site.id) end },
				{ text = "Floor", width = 70, onClick = function() call("Dive", "floor", site.id) end },
			}
			if site.guard then
				table.insert(buttons, { text = "Slain", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "slain" }) end })
				table.insert(buttons, { text = "Let go", width = 70, onClick = function() call("Dive", "guard", { kind = site.guard, how = "letgo" }) end })
				table.insert(buttons, { text = "Hold", width = 64, onClick = function() call("Dive", "guard", { kind = site.guard, how = "hold" }) end })
			end
			row(dl, site.name, nil, ("%d STUDS DOWN%s"):format(-site.floor, site.guard and (" · HELD BY " .. string.upper(site.guard)) or ""), buttons, 10 + i)
		end
		local kinds = {}
		for id in pairs(dives.Sites.Kinds) do table.insert(kinds, id) end
		table.sort(kinds)
		for i, id in ipairs(kinds) do
			row(dl, "Dive find: " .. dives.Sites.Kinds[id].name, nil, "LIES AHEAD OF YOU", { { text = "Spawn", onClick = function() call("Dive", "find", id) end } }, 40 + i)
		end
	end -- [ElysiumDiving] end
	-- [ElysiumHair] Hair: every style in HairData is listed here by itself
	local okHair, hairData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("HairData")) end)
	if okHair and type(hairData) == "table" then
		local ht = addTab("Hair", 10)
		local hl = scroller(ht, { Size = UDim2.fromScale(1, 1) })
		local dyeOpts = {}
		for i, dye in ipairs(hairData.Dyes) do table.insert(dyeOpts, { id = i, name = dye.name }) end
		local getDye = chipRow(hl, "Dye", dyeOpts, hairData.MATCH_BROWS, 1)
		row(hl, "Your avatar's own hair", nil, "SHOWS THE NEXT TIME YOU SPAWN", { { text = "Wear", onClick = function() call("Hair", "Own") end } }, 2)
		row(hl, "Bald", nil, "NO HAIR", { { text = "Wear", onClick = function() call("Hair", hairData.BALD) end } }, 3)
		for i, style in ipairs(hairData.Styles) do
			row(hl, style.name, nil, string.upper(style.group) .. "  ·  " .. style.id, {
				{ text = "Wear", variant = "primary", onClick = function() call("Hair", style.id, getDye()) end },
			}, 3 + i)
		end
	end -- [ElysiumHair] end
	-- [ElysiumFace] Beards and face items: everything in FaceItems is listed here by itself
	local okFace, faceData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("FaceItems")) end)
	if okFace and type(faceData) == "table" then
		local fl = scroller(addTab("Face", 11), { Size = UDim2.fromScale(1, 1) })
		local dyeOpts = {}
		for i, dye in ipairs(okHair and type(hairData) == "table" and hairData.Dyes or {}) do table.insert(dyeOpts, { id = i, name = dye.name }) end
		local getDye = chipRow(fl, "Beard dye", dyeOpts, faceData.CFG.MatchBrows, 1)
		row(fl, "No beard", nil, "SHAVED", { { text = "Wear", onClick = function() call("Face", "None") end } }, 2)
		for i, beard in ipairs(faceData.Beards) do
			row(fl, beard.name, nil, "BEARD  ·  " .. string.upper(beard.group) .. "  ·  " .. beard.id, {
				{ text = "Wear", variant = "primary", onClick = function() call("Face", beard.id, getDye()) end },
			}, 2 + i)
		end
		for i, wear in ipairs(faceData.Wears) do
			row(fl, wear.name, nil, (wear.free and "FACE ITEM  ·  FREE  ·  " or "FACE ITEM  ·  EARNED  ·  ") .. string.upper(wear.place), {
				{ text = "On / off", variant = "primary", onClick = function() call("Face", wear.id) end },
			}, 2 + #faceData.Beards + i)
		end
	end -- [ElysiumFace] end
	-- [ElysiumTravel] every place TravelService finds on the map is listed here by itself
	local travel = call("Travel", "list")
	if travel and travel.groups then
		local vl = scroller(addTab("Travel", 1), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		for _, group in ipairs(travel.groups) do
			order += 1
			label(string.upper(group.name), 13, C.WineOnSurface, UI.Font.LabelBold, vl, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 24) })
			for _, place in ipairs(group.places) do
				order += 1
				row(vl, place.name, nil, place.note, { { text = "Go", variant = "primary", onClick = function() call("Travel", "go", place.id) end } }, order)
			end
		end
	end -- [ElysiumTravel] end
	-- [ElysiumStats] every skill of SkillConfig and CraftConfig and every weapon of the mastery list is here by itself
	local okStats, skillData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Skills").SkillData) end)
	if okStats then
		local K = skillData.K
		local sl = scroller(addTab("Stats", 2), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		local function nextO() order += 1 return order end
		local function heading(text) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, sl, { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, 24) }) end
		row(sl, "Everything", nil, "RATING, STATS, WEAPONS AND JOBS AT ONCE", {
			{ text = "Back to start", width = 120, onClick = function() call("Stats", "all", { max = false }) end },
			{ text = "All to max", width = 104, variant = "primary", onClick = function() call("Stats", "all", { max = true }) end },
		}, nextO())
		heading("Mini games: brings you to a station with a recipe and what it takes")
		for _, m in ipairs({ { "forge", "Anvil", "SMITHING · HEAT, HAMMER, QUENCH" }, { "jewel", "Jeweller's bench", "SMITHING · FINE HAMMERING" }, { "rhythm", "Workbench", "CRAFTING · RHYTHM, HARDER AS YOUR LEVEL RISES" } }) do
			row(sl, m[2], nil, m[3], {
				{ text = "Easy", width = 70, onClick = function() call("Stats", "craft", { id = m[1] }) end },
				{ text = "Hard", width = 70, variant = "primary", onClick = function() call("Stats", "craft", { id = m[1], hard = true }) end },
			}, nextO())
		end
		local function levelRow(kind, id, name, attr, read)
			local function now() return read(player:GetAttribute(attr) or 0) end
			local box
			local function set(n) call("Stats", "set", { kind = kind, id = id, level = n }) end
			local buttons = {}
			for _, step in ipairs({ -10, -1, 1, 10 }) do
				table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(math.clamp(now() + step, 1, 100)) end })
			end
			local r = row(sl, name, nil, "LEVEL 1 TO 100, TYPE OR STEP", buttons, nextO())
			box = textBox(r, "1", 60, tostring(now()))
			box.AnchorPoint = Vector2.new(1, 0.5)
			box.Position = UDim2.new(1, -228, 0.5, 0)
			box.FocusLost:Connect(function()
				local n = tonumber(box.Text)
				if n and math.floor(n) ~= now() then set(n) end
				box.Text = tostring(now())
			end)
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(now()) end end)
		end
		local function same(v) return math.max(1, v) end
		heading("Jobs, shared by all your characters")
		for _, id in ipairs(K.Skills.Order) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
		-- crafts are jobs like the rest
		for _, id in ipairs(K.Skills.Others) do levelRow("craft", id, id, id .. "Level", same) end
		-- the weapon classes are stats now: tab Fighter
		heading("Single weapons")
		local weapons = {}
		for id in pairs(K.Mastery.Class) do table.insert(weapons, id) end
		table.sort(weapons)
		for _, id in ipairs(weapons) do levelRow("weapon", id, (id:gsub("(%l)(%u)", "%1 %2")), "WeaponXP_" .. id, function(xp) return skillData.levelForXp("Weapon", xp) end) end
	end -- [ElysiumStats] end
	-- [ElysiumProgression] rating, stats, hands and every card and ability of the decks, by themselves
	local progression = game:GetService("ReplicatedStorage"):FindFirstChild("Progression")
	if progression then
		local fl = scroller(addTab("Fighter", 2), { Size = UDim2.fromScale(1, 1) })
		require(progression:WaitForChild("ProgressionAdmin")).build({
			player = player, list = fl, row = row, textBox = textBox, call = call,
			heading = function(text, at) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, fl, { LayoutOrder = at, Size = UDim2.new(1, 0, 0, 24) }) end,
		})
	end
	return true
end

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local open, building = false, false
local function show()
	gui.Enabled = open
	UI.setOverlay("Admin", open)
end
-- the window appears as soon as the server's list is here; the tabs fill themselves over the next frames
local function setOpen(on)
	open = on
	if built then show() return end
	if building or not on then return end
	building = true
	task.spawn(function()
		builder = coroutine.running()
		local ok = build(function()
			built = true
			if open then show() end
		end)
		builder = nil
		building = false
		if not ok then open = false end
	end)
end
closeBtn.Activated:Connect(function() setOpen(false) end)

UserInputService.InputBegan:Connect(function(input, processed)
	if input.KeyCode == TOGGLE then
		setOpen(not open)
	elseif input.KeyCode == Enum.KeyCode.Escape and open and not processed then
		setOpen(false)
	end
end)

-- test hook for Studio: _G.AdminMenu.open(true) / .tab("Horses")
_G.AdminMenu = { open = setOpen, tab = showTab, call = call }
