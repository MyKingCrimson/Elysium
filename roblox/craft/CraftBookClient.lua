-- Elysium: Ringbearers — the shared crafting interface: recipe book, single and bulk craft (client)
-- Put this LocalScript in StarterPlayerScripts, named "CraftBookClient".
--
-- Opens at any crafting station (workbench, furnace, anvil, jeweller's bench,
-- Great Furnace, Crimson Forge):
--   LEFT    recipe book: skill tabs, categories, search, filters (Craftable now /
--           Missing materials / All known); undiscovered recipes as "???" with a hint
--   CENTER  live 3D preview (drag or right stick to rotate) and the grade range
--           your level can reach, single craft and bulk odds
--   RIGHT   materials (have / need, red when missing), level, xp, quantity,
--           SINGLE CRAFT and BULK CRAFT
--   BOTTOM  the bulk queue: current item, remaining, cancel, resume
-- Also: "new recipe" toasts, the AFK warning, a small queue tracker while the
-- book is closed, NPC teacher dialogue, the end screen and the grade reveal.
-- Mouse, touch and gamepad. Renders only: the server decides everything.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local Recipes = require(Craft:WaitForChild("Recipes"))
local R = Recipes.R
local RM = require(Craft:WaitForChild("RhythmMap"))
local RhythmGame = require(Craft:WaitForChild("RhythmGame"))
local ItemPreview = require(Craft:WaitForChild("ItemPreview"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local G = C.Smithing.Grades
local root = UI.screen("CraftBook", 13)
if UI.Settings.ReduceFlashing == nil then UI.Settings.ReduceFlashing = R.ReduceFlashingDefault end

---------------------------------------------------------------------------
-- Inventory mirror and helpers
---------------------------------------------------------------------------
local inv = { bag = {}, bar = {} }
local onInventory -- set once the book is built
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then
		inv = data
		if onInventory then onInventory() end
	end
end)
local function have(id)
	local n = 0
	for _, list in ipairs({ inv.bag or {}, inv.bar or {} }) do
		for _, s in ipairs(list) do
			if type(s) == "table" and s.id == id then n += s.count end
		end
	end
	return n
end
local function level(skill) return D.levelForXp(player:GetAttribute(skill .. "XP") or 0) end
local function def(id) return ITEMS.Items[id] end
local function gradeColor(g) return g and G[g] and Color3.fromHex(G[g].color) or UI.Color.Ink end

local function sound(id, speed, vol)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = vol or 0.5
	s.Parent = SoundService
	s:Play()
	Debris:AddItem(s, 4)
end

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if not (c:IsA("UIListLayout") or c:IsA("UIPadding") or c:IsA("UIGridLayout")) then c:Destroy() end
	end
end

---------------------------------------------------------------------------
-- Toasts (recipe learned, AFK warning, results)
---------------------------------------------------------------------------
-- They go to the shared toast stack on the right edge (ElysiumUI.toast).
local function toast(title, body, color, seconds)
	UI.toast("Crafting", title, body, color == UI.Color.Danger and "warn" or nil, seconds)
end

---------------------------------------------------------------------------
-- State from the server
---------------------------------------------------------------------------
local book = { known = {}, new = {}, flags = {}, best = {} }
local boxes = {}
local queue = nil
local station = { part = nil, kind = nil }
local function fetch()
	local ok, st = craftRemote:InvokeServer("BookState")
	if ok and type(st) == "table" then
		book = st.book or book
		book.best = book.best or {}
		boxes = st.boxes or {}
		queue = st.queue
	end
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local W, H = 1500, 860
-- docked to the left edge like every other menu; the world stays visible beside it
local win = UI.panel({ Name = "RecipeBook", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(W, H), Visible = false, Parent = root })
UI.padding(win, 16, 20)
local title = UI.text("Title", "Workbench", { Size = UDim2.new(0, 520, 0, 44), Parent = win })
local sub = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(0, 520, 0, 16), Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local flashBtn = UI.button("", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -120, 0, 0), Size = UDim2.fromOffset(210, 34), Parent = win })
local tabs = UI.new("Frame", { Position = UDim2.fromOffset(540, 6), Size = UDim2.fromOffset(420, 34), BackgroundTransparency = 1, Parent = win })
UI.list(tabs, 6, Enum.FillDirection.Horizontal)

local TOP, BOTTOM = 74, 104
local left = UI.new("Frame", { Position = UDim2.fromOffset(0, TOP), Size = UDim2.new(0, 380, 1, -(TOP + BOTTOM)), BackgroundTransparency = 1, Parent = win })
local center = UI.new("Frame", { Position = UDim2.fromOffset(396, TOP), Size = UDim2.new(0, 560, 1, -(TOP + BOTTOM)), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.5, BorderSizePixel = 0, Parent = win })
UI.corner(center)
local right = UI.new("Frame", { Position = UDim2.fromOffset(972, TOP), Size = UDim2.new(1, -972, 1, -(TOP + BOTTOM)), BackgroundTransparency = 1, Parent = win })
local bottom = UI.panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(1, 0, 0, BOTTOM - 14), Parent = win }, { raised = true })

-- LEFT: search, filters, list
local search = UI.new("TextBox", {
	Size = UDim2.new(1, 0, 0, 34), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Text = "", PlaceholderText = "Search recipes…",
	PlaceholderColor3 = UI.Color.Muted, TextColor3 = UI.Color.Ink, FontFace = UI.Font.Body, TextSize = 15, ClearTextOnFocus = false,
	TextXAlignment = Enum.TextXAlignment.Left, Parent = left,
})
UI.corner(search)
UI.padding(search, 0, 10)
local filters = UI.new("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = left })
UI.list(filters, 4, Enum.FillDirection.Horizontal)
local listFrame = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 78), Size = UDim2.new(1, 0, 1, -78), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 5, ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
	Selectable = false, Parent = left,
})
UI.list(listFrame, 3)

-- CENTER: preview, name, stats, grade range
local preview = ItemPreview.viewport(center, { position = UDim2.fromOffset(0, 0), size = UDim2.new(1, 0, 0, 380) })
local itemName = UI.text("Heading", "", { Position = UDim2.fromOffset(18, 384), Size = UDim2.new(1, -36, 0, 34), TextWrapped = true, Parent = center })
local itemCaption = UI.text("Caption", "", { Position = UDim2.fromOffset(18, 418), Size = UDim2.new(1, -36, 0, 16), Parent = center })
local itemStats = UI.text("Small", "", { Position = UDim2.fromOffset(18, 440), Size = UDim2.new(1, -36, 0, 40), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = center })
UI.text("Caption", "Grade range at your level", { Position = UDim2.fromOffset(18, 488), Size = UDim2.new(1, -36, 0, 16), Parent = center })
local gradeSingle = UI.text("Small", "", { Position = UDim2.fromOffset(18, 508), Size = UDim2.new(1, -36, 0, 20), Parent = center })
local oddsBar = UI.new("Frame", { Position = UDim2.fromOffset(18, 536), Size = UDim2.new(1, -36, 0, 16), BackgroundColor3 = UI.Color.Black, BorderSizePixel = 0, ClipsDescendants = true, Parent = center })
UI.list(oddsBar, 0, Enum.FillDirection.Horizontal)
local oddsText = UI.text("Caption", "", { Position = UDim2.fromOffset(18, 556), Size = UDim2.new(1, -36, 0, 30), TextWrapped = true, Parent = center })
local rotateHint = UI.text("Caption", "Drag to rotate", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -12, 0, 8), Size = UDim2.fromOffset(200, 14), TextXAlignment = Enum.TextXAlignment.Right, Parent = center })

-- RIGHT: materials, info, quantity, buttons
local matsTitle = UI.text("Caption", "Materials", { Size = UDim2.new(1, 0, 0, 16), Parent = right })
local matsList = UI.new("Frame", { Position = UDim2.fromOffset(0, 20), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Parent = right })
UI.list(matsList, 4)
local info = UI.text("Small", "", { Position = UDim2.fromOffset(0, 230), Size = UDim2.new(1, 0, 0, 96), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = right })
local gemRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 330), Size = UDim2.new(1, 0, 0, 70), BackgroundTransparency = 1, Parent = right })
local qtyRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 410), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = right })
local qtyMinus = UI.button("–", nil, { Size = UDim2.fromOffset(44, 36), Parent = qtyRow })
local qtyBox = UI.new("TextBox", { Position = UDim2.fromOffset(50, 0), Size = UDim2.fromOffset(90, 36), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Text = "1",
	TextColor3 = UI.Color.Ink, FontFace = UI.Font.LabelBold, TextSize = 18, ClearTextOnFocus = true, Parent = qtyRow })
UI.corner(qtyBox)
local qtyPlus = UI.button("+", nil, { Position = UDim2.fromOffset(146, 0), Size = UDim2.fromOffset(44, 36), Parent = qtyRow })
local qtyMax = UI.button("Max", nil, { Position = UDim2.fromOffset(196, 0), Size = UDim2.fromOffset(80, 36), Parent = qtyRow })
local qtyNote = UI.text("Caption", "", { Position = UDim2.fromOffset(286, 10), Size = UDim2.new(1, -286, 0, 16), Parent = qtyRow })
local singleBtn = UI.button("Single craft", nil, { Position = UDim2.fromOffset(0, 470), Size = UDim2.new(0.5, -6, 0, 52), Parent = right }, "primary")
local bulkBtn = UI.button("Bulk craft", nil, { Position = UDim2.new(0.5, 6, 0, 470), Size = UDim2.new(0.5, -6, 0, 52), Parent = right }, "primary")
local actionNote = UI.text("Small", "", { Position = UDim2.fromOffset(0, 530), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = right })
local boxBtn = UI.button("Collection box", nil, { Position = UDim2.fromOffset(0, 580), Size = UDim2.new(1, 0, 0, 36), Visible = false, Parent = right })
-- practice: the same minigame at your difficulty, free (no materials, XP or item)
local practiceBtn = UI.button("Practice (free)", nil, { Position = UDim2.fromOffset(0, 626), Size = UDim2.new(1, 0, 0, 34), Visible = false, Parent = right })

-- BOTTOM: the bulk queue
local qTitle = UI.text("Subheading", "No bulk craft running", { Position = UDim2.fromOffset(16, 10), Size = UDim2.new(0.5, 0, 0, 26), Parent = bottom })
local qInfo = UI.text("Caption", "Pick a recipe, a quantity and press Bulk craft. It runs while you play.", { Position = UDim2.fromOffset(16, 40), Size = UDim2.new(0.6, 0, 0, 16), Parent = bottom })
local qBar = UI.bar(UI.Color.InkSoft, 10, { Position = UDim2.fromOffset(16, 64), Size = UDim2.new(0.6, 0, 0, 10), Parent = bottom })
local qCancel = UI.button("Cancel", nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0), Size = UDim2.fromOffset(130, 40), Parent = bottom })
local qResume = UI.button("Resume queue", nil, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -156, 0.5, 0), Size = UDim2.fromOffset(170, 40), Parent = bottom }, "primary")

-- the small tracker while the book is closed
local tracker = UI.panel({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -170), Size = UDim2.fromOffset(330, 74), Visible = false, Parent = root })
local tTitle = UI.text("Label", "", { Position = UDim2.fromOffset(12, 8), Size = UDim2.new(1, -24, 0, 18), TextColor3 = UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = tracker })
local tInfo = UI.text("Caption", "", { Position = UDim2.fromOffset(12, 28), Size = UDim2.new(1, -24, 0, 14), Parent = tracker })
local tBar = UI.bar(UI.Color.InkSoft, 6, { Position = UDim2.fromOffset(12, 52), Size = UDim2.new(1, -24, 0, 6), Parent = tracker })
local tResume = UI.button("Resume queue", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 6), Size = UDim2.fromOffset(130, 26), Visible = false, Parent = tracker }, "primary")
-- progress bars are set directly (the shared bar's chip and tweens are for health and lag behind here)
local function setBar(b, f)
	f = math.clamp(f, 0, 1)
	b.fill.Size = UDim2.fromScale(f, 1)
	local ghost = b.frame:FindFirstChild("Ghost")
	if ghost then ghost.Size = UDim2.fromScale(f, 1) end
	local chip = b.frame:FindFirstChild("Chip")
	if chip then chip.Size = UDim2.fromScale(f, 1) end
end

---------------------------------------------------------------------------
-- Book contents
---------------------------------------------------------------------------
local sel = { skill = "Crafting", recipe = nil, gem = nil, qty = 1, filter = "all", query = "" }
local FILTERS = { { "craftable", "Craftable now" }, { "missing", "Missing materials" }, { "all", "All known" } }
local filterBtns = {}

local function stationOk(rec) return station.kind ~= nil and table.find(rec.stations, station.kind) ~= nil end
local function maxCraftable(rec, gem)
	local n = math.huge
	for id, need in pairs(Recipes.inputs(rec, gem)) do n = math.min(n, math.floor(have(id) / need)) end
	return n == math.huge and 0 or n
end
local function statsText(d)
	if not d then return "" end
	local parts = {}
	local stats = d.stats or (d.craft and d.craft.item) or {}
	for _, k in ipairs({ "Damage", "Armor", "Poise", "Ward", "Health", "Resolve", "Speed", "Durability", "Magic" }) do
		if stats[k] then table.insert(parts, ("%s %s"):format(k == "Armor" and "Armour" or k, tostring(stats[k]))) end
	end
	if d.use and d.use.heal then table.insert(parts, "Heals " .. d.use.heal) end
	if d.capacity then table.insert(parts, "+" .. d.capacity .. " carry") end
	return table.concat(parts, " · ")
end

local showRecipe -- below

local function rowButton(text, rightText, color, onClick, badge, locked)
	local b = UI.new("TextButton", { AutoButtonColor = false, Size = UDim2.new(1, -8, 0, 38), BackgroundColor3 = UI.Color.Panel2,
		BackgroundTransparency = 0.35, BorderSizePixel = 0, Text = "", Selectable = true, Parent = listFrame })
	UI.corner(b)
	local s = UI.stroke(b, UI.Color.Line, 1, 0.3)
	UI.text("Body", text, { Position = UDim2.fromOffset(12, 0), Size = UDim2.new(1, -110, 1, 0), TextColor3 = color or UI.Color.Ink,
		TextTruncate = Enum.TextTruncate.AtEnd, FontFace = locked and UI.Font.BodyItalic or UI.Font.Body, Parent = b })
	UI.text("Caption", rightText or "", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 0), Size = UDim2.fromOffset(90, 38),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = b })
	if badge then
		local nb = UI.new("Frame", { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(1, -150, 0.5, 0), Size = UDim2.fromOffset(40, 18), BackgroundColor3 = UI.Color.Accent, BorderSizePixel = 0, Parent = b })
		UI.corner(nb, 9)
		UI.text("Caption", "New", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = UI.Color.Bg, Parent = nb })
	end
	b.MouseEnter:Connect(function() s.Color = UI.Color.LineHi end)
	b.MouseLeave:Connect(function() s.Color = UI.Color.Line end)
	b.SelectionGained:Connect(function() s.Color = UI.Color.Accent end)
	b.SelectionLost:Connect(function() s.Color = UI.Color.Line end)
	if onClick then b.Activated:Connect(onClick) end
	return b, s
end

local function header(text)
	UI.text("Caption", text, { Size = UDim2.new(1, 0, 0, 24), TextYAlignment = Enum.TextYAlignment.Bottom, Parent = listFrame })
end

local rowsByRecipe = {}
local function buildList()
	clear(listFrame)
	rowsByRecipe = {}
	local q = string.lower(sel.query)
	local order = sel.skill == "Crafting" and R.CraftingCategoryOrder or R.SmithingCategoryOrder
	local cats = {}
	for _, rec in ipairs(Recipes.forSkill(sel.skill)) do
		cats[rec.category] = cats[rec.category] or {}
		table.insert(cats[rec.category], rec)
	end
	local lvl = level(sel.skill)
	local firstRow
	for _, cat in ipairs(order) do
		local recs = cats[cat]
		if recs then
			local shown = {}
			for _, rec in ipairs(recs) do
				local known = book.known[rec.id] == true
				local name = Recipes.itemName(Recipes.previewId(rec))
				local match = q == "" or (known and string.find(string.lower(name), q, 1, true) ~= nil)
				local can = known and maxCraftable(rec) > 0
				local pass = match and ((sel.filter == "all") or (sel.filter == "craftable" and can and lvl >= rec.levelReq) or (sel.filter == "missing" and known and not can))
				if pass and (known or (sel.filter == "all" and q == "")) then table.insert(shown, { rec = rec, known = known, name = name, can = can }) end
			end
			if #shown > 0 then
				header(cat)
				for _, e in ipairs(shown) do
					local b
					if e.known then
						local color = (lvl < e.rec.levelReq) and UI.Color.Muted or (e.can and UI.Color.Ink or UI.Color.InkSoft)
						b = rowButton(e.name .. (e.rec.outputQty > 1 and (" ×" .. e.rec.outputQty) or ""), "lvl " .. e.rec.levelReq, color,
							function() showRecipe(e.rec) end, book.new[e.rec.id] == true)
					else
						-- undiscovered: a silhouette and a one-line hint of where it comes from
						b = rowButton("??? · " .. Recipes.hint(e.rec), "lvl " .. e.rec.levelReq, UI.Color.Muted, function() showRecipe(e.rec) end, false, true)
					end
					rowsByRecipe[e.rec.id] = b
					firstRow = firstRow or b
				end
			end
		end
	end
	if not firstRow then
		UI.text("Small", sel.filter == "craftable" and "Nothing you can make right now." or "No recipes match.", { Size = UDim2.new(1, 0, 0, 30), TextColor3 = UI.Color.Muted, Parent = listFrame })
	end
	return firstRow
end

local function setFilter(f)
	sel.filter = f
	for id, b in pairs(filterBtns) do b.Label.TextColor3 = id == f and UI.Color.Ink or UI.Color.InkSoft end
	buildList()
end
for i, f in ipairs(FILTERS) do
	local b = UI.button(f[2], function() setFilter(f[1]) end, { Size = UDim2.fromOffset(i == 3 and 104 or 132, 28), LayoutOrder = i, Parent = filters })
	filterBtns[f[1]] = b
end
search:GetPropertyChangedSignal("Text"):Connect(function()
	sel.query = search.Text
	buildList()
end)

local function setOdds(rec, gem)
	clear(oddsBar)
	if not rec.graded then
		gradeSingle.Text = "Not graded: every craft makes the same " .. Recipes.itemName(rec.outputItem):lower() .. "." .. (rec.bulkOnly and " Made in bulk, no minigame." or "")
		oddsText.Text = ""
		return
	end
	local lvl = level(rec.skill)
	local lo, hi = Recipes.gradeRange(rec, lvl, gem)
	if rec.bulkOnly then
		gradeSingle.Text = "Made in bulk, no minigame: each item rolls a grade from the odds below."
	else
		gradeSingle.Text = ("Single craft: <font color='#%s'>%s</font> to <font color='#%s'>%s</font>, by your minigame score"):format(
			gradeColor(lo):ToHex(), lo, gradeColor(hi):ToHex(), hi)
	end
	local odds = Recipes.bulkOdds(rec, lvl, gem)
	local parts = {}
	for i, g in ipairs(G.Order) do
		local p = odds[g] or 0
		if p > 0.0005 then
			UI.new("Frame", { Size = UDim2.fromScale(p, 1), BackgroundColor3 = gradeColor(g), BorderSizePixel = 0, LayoutOrder = i, Parent = oddsBar })
			table.insert(parts, ("%s %d%%"):format(g, math.floor(p * 100 + 0.5)))
		end
	end
	oddsText.Text = "Bulk: " .. table.concat(parts, " · ") .. (rec.bulkOnly and "" or " · Mythic only from single craft")
end

local qtyMaxN = 1
local function setQty(n)
	sel.qty = math.clamp(math.floor(tonumber(n) or 1), 1, math.max(1, math.min(qtyMaxN, R.Bulk.MaxQuantity)))
	qtyBox.Text = tostring(sel.qty)
end

showRecipe = function(rec)
	sel.recipe = rec
	if sel.gem and not Recipes.gemAllowed(rec, sel.gem) then sel.gem = nil end
	local known = book.known[rec.id] == true
	local gem = sel.gem
	local outId = Recipes.previewId(rec, gem)
	local d = def(outId)
	clear(matsList)
	clear(gemRow)
	actionNote.Text = ""
	if not known then
		preview:set(outId)
		preview:reveal(1)
		for _, e in ipairs(preview.parts) do e.part.Color = UI.Color.Surface end -- a silhouette: an unknown recipe stays unknown
		itemName.Text = "???"
		itemCaption.Text = string.upper(rec.skill .. " · level " .. rec.levelReq)
		itemStats.Text = Recipes.hint(rec) .. "."
		gradeSingle.Text, oddsText.Text = "", ""
		clear(oddsBar)
		info.Text = "You haven't learned this recipe yet."
		singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = false, false, false
		practiceBtn.Visible = false
		matsTitle.Visible = false
		return
	end
	matsTitle.Visible = true
	singleBtn.Visible, bulkBtn.Visible, qtyRow.Visible = not rec.bulkOnly, true, true
	practiceBtn.Visible = not rec.bulkOnly and rec.minigame == "rhythm"
	-- bulk-only recipes: one full-width Craft button (queue of the chosen quantity)
	if rec.bulkOnly then
		bulkBtn.Position, bulkBtn.Size = UDim2.fromOffset(0, 470), UDim2.new(1, 0, 0, 52)
		bulkBtn.Label.Text = "CRAFT"
	else
		bulkBtn.Position, bulkBtn.Size = UDim2.new(0.5, 6, 0, 470), UDim2.new(0.5, -6, 0, 52)
		bulkBtn.Label.Text = "BULK CRAFT"
	end
	if book.new[rec.id] then
		book.new[rec.id] = nil
		task.spawn(function() craftRemote:InvokeServer("BookSeen", rec.id) end)
	end
	preview:set(outId)
	preview:reveal(1)
	itemName.Text = (d and d.name or outId):gsub("^Common ", "") .. (rec.outputQty > 1 and (" ×" .. rec.outputQty) or "")
	local rar = d and UI.Rarity[d.rarity or "common"]
	itemName.TextColor3 = rar and rar.color or UI.Color.Ink
	itemCaption.Text = string.upper(("%s · %s%s"):format(rec.skill, rec.category, rec.locked and " · special station only" or ""))
	itemStats.Text = statsText(d)
	setOdds(rec, gem)
	-- materials
	local inputs = Recipes.inputs(rec, gem)
	local ids = {}
	for id in pairs(inputs) do table.insert(ids, id) end
	table.sort(ids)
	local missing = false
	for _, id in ipairs(ids) do
		local need, got = inputs[id], have(id)
		if got < need then missing = true end
		local row = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = matsList })
		local ic = UI.new("Frame", { Size = UDim2.fromOffset(28, 28), BackgroundTransparency = 1, Parent = row })
		local md = def(id)
		if md then UI.itemIcon(md, ic) end
		UI.text("Body", md and md.name or id, { Position = UDim2.fromOffset(36, 0), Size = UDim2.new(1, -140, 1, 0), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
		UI.text("Number", ("%d / %d"):format(got, need), { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(100, 30),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = got >= need and UI.Color.Ink or UI.Color.Alarm, Parent = row })
	end
	-- info
	local lvl = level(rec.skill)
	local req = Recipes.levelReq(rec, gem)
	local xp = Recipes.xp(rec, gem)
	local diff = Recipes.difficulty(rec, lvl, gem)
	local secs = Recipes.minigameSeconds(rec, lvl, gem)
	local mg = rec.minigame == "rhythm" and "rhythm minigame" or (rec.minigame == "smelt" and "heat and quench" or (rec.minigame == "jewel" and "setting taps" or "heat, hammer, quench"))
	local stKind = (station.kind and table.find(rec.stations, station.kind)) and station.kind or rec.station
	local st = C.Smithing.Stations[stKind]
	if rec.bulkOnly then
		info.Text = ("<font color='#%s'>Requires %s %d</font> (you: %d)\nXP %d per item\nMade in bulk (no minigame): %.1f s per item · at the %s"):format(
			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			rec.baseCraftTime, (st and st.name or stKind):lower())
	else
		info.Text = ("<font color='#%s'>Requires %s %d</font> (you: %d)\nXP %d single · %d bulk\nSingle craft: %s, %.0f s · difficulty %d/10\nBulk: %.1f s per item · made at the %s"):format(
			(lvl >= req and UI.Color.Ink or UI.Color.Alarm):ToHex(), rec.skill, req, lvl, math.floor(xp + 0.5), math.floor(xp * Recipes.bulkXPShare(rec) + 0.5),
			mg, secs, diff, rec.baseCraftTime, (st and st.name or stKind):lower())
		if rec.minigame == "rhythm" and book.best[rec.id] then
			info.Text ..= ("\nYour best: %d"):format(book.best[rec.id])
		end
	end
	-- gem sockets (rings and amulets)
	if rec.gems then
		UI.text("Caption", "Set a gem (optional; you must know how to cut it)", { Size = UDim2.new(1, 0, 0, 16), Parent = gemRow })
		local opts = { { "None", nil } }
		for _, g in ipairs({ "Amethyst", "Sapphire", "Emerald", "Ruby", "Diamond" }) do
			if book.known["Smithing:Gem_" .. g] then table.insert(opts, { g, g }) end
		end
		for i, o in ipairs(opts) do
			local b = UI.button(o[1], function() sel.gem = o[2] showRecipe(rec) end,
				{ Position = UDim2.fromOffset((i - 1) * 88, 22), Size = UDim2.fromOffset(84, 30), Parent = gemRow })
			if o[2] == gem then UI.stroke(b, UI.Color.Accent, 2) end
		end
	end
	-- quantity and buttons
	qtyMaxN = math.max(1, maxCraftable(rec, gem))
	setQty(sel.qty)
	qtyNote.Text = ("You can make %d"):format(maxCraftable(rec, gem))
	local why
	if not stationOk(rec) then
		why = rec.locked and ("Only at the %s."):format(st and st.name or rec.station) or ("Made at a %s."):format((st and st.name or stKind):lower())
	elseif lvl < req then why = ("You need %s %d."):format(rec.skill, req)
	elseif missing then why = "You're missing materials." end
	actionNote.Text = why or ""
	local can = why == nil
	for _, b in ipairs({ singleBtn, bulkBtn }) do
		b.Active = can
	end
	if queue and queue.state == "running" then bulkBtn.Label.TextColor3 = UI.Color.Muted end
	local row = rowsByRecipe[rec.id]
	for _, r in pairs(rowsByRecipe) do
		local s = r:FindFirstChildOfClass("UIStroke")
		if s then s.Color = UI.Color.Line s.Thickness = 1 end
	end
	if row then
		local s = row:FindFirstChildOfClass("UIStroke")
		if s then s.Color = UI.Color.Accent s.Thickness = 1.5 end
	end
end

local function refreshBox()
	local n = station.kind and boxes[station.kind] or 0
	boxBtn.Visible = (n or 0) > 0
	boxBtn.Label.Text = string.upper(("Collection box (%d)"):format(n or 0))
end

local function showSkill(skill)
	sel.skill = skill
	clear(tabs)
	for i, s in ipairs(R.Skills) do
		local b = UI.button(("%s %d"):format(s, level(s)), function() showSkill(s) end, { Size = UDim2.fromOffset(190, 32), LayoutOrder = i, Parent = tabs })
		b.Label.TextColor3 = s == skill and UI.Color.Ink or UI.Color.InkSoft
	end
	local first = buildList()
	local pick = sel.recipe and sel.recipe.skill == skill and sel.recipe or nil
	if not pick then
		for _, rec in ipairs(Recipes.forSkill(skill)) do
			if book.known[rec.id] and stationOk(rec) then pick = rec break end
		end
	end
	if not pick then -- nothing for this station: show a known recipe of this skill, never a stale one
		for _, rec in ipairs(Recipes.forSkill(skill)) do
			if book.known[rec.id] then pick = rec break end
		end
	end
	if pick then showRecipe(pick) end
	if UI.isGamepad() and first then GuiService.SelectedObject = first end
end

---------------------------------------------------------------------------
-- Bulk queue panel
---------------------------------------------------------------------------
local function queueLine(q)
	if not q then return "No bulk craft running", "" end
	local left = q.total - q.done
	local words = { running = "Crafting", paused = "Paused", stopped = "Stopped", done = "Finished" }
	local reason = ({ afk = "you were idle", materials = "out of materials", leave = "you left", cancel = "cancelled", level = "level too low" })[q.reason or ""]
	local t1 = ("%s: %s"):format(words[q.state] or q.state, q.item or "?")
	local g = {}
	for _, gname in ipairs(G.Order) do
		if q.grades and q.grades[gname] then table.insert(g, ("%d %s"):format(q.grades[gname], gname)) end
	end
	local t2 = ("%d of %d done · %d left%s%s"):format(q.done, q.total, left, reason and (" · " .. reason) or "", #g > 0 and (" · " .. table.concat(g, ", ")) or "")
	if (q.boxed or 0) > 0 then t2 ..= (" · %d in the collection box"):format(q.boxed) end
	return t1, t2
end

local curStart, curDur = 0, 1
local function refreshQueue()
	local t1, t2 = queueLine(queue)
	qTitle.Text, qInfo.Text = t1, t2
	tTitle.Text, tInfo.Text = t1, t2
	local running = queue and queue.state == "running"
	qCancel.Visible = queue ~= nil and queue.state ~= "done"
	qCancel.Label.Text = running and "CANCEL" or "CLEAR"
	qResume.Visible = queue ~= nil and queue.state == "paused"
	tResume.Visible = qResume.Visible
	tracker.Visible = not win.Visible and queue ~= nil and queue.state ~= "done"
	if queue and queue.cur then
		curStart, curDur = os.clock() - (queue.cur.elapsed or 0), math.max(0.1, queue.cur.dur or 1)
	elseif not running then
		setBar(qBar, queue and queue.state == "done" and 1 or 0)
		setBar(tBar, 0)
	end
	if queue and queue.state == "done" then
		task.delay(6, function()
			if queue and queue.state == "done" and not win.Visible then tracker.Visible = false end
		end)
	end
end
RunService.Heartbeat:Connect(function()
	if queue and queue.state == "running" and queue.cur then
		local f = math.clamp((os.clock() - curStart) / curDur, 0, 1)
		setBar(qBar, f)
		setBar(tBar, f)
	end
end)

qCancel.Activated:Connect(function()
	if queue and queue.state == "running" then
		local ok, left = craftRemote:InvokeServer("BulkCancel")
		if ok then toast("Bulk craft cancelled", ("The item in progress was refunded; %d not started."):format(math.max(0, (left or 1) - 1)), UI.Color.Ink) end
	else
		craftRemote:InvokeServer("BulkClear")
	end
	queue = nil
	refreshQueue()
end)
local function resume()
	local ok, res = craftRemote:InvokeServer("BulkResume")
	if ok then queue = res refreshQueue() else toast(res or "The queue cannot resume.", nil, UI.Color.Danger) end
end
qResume.Activated:Connect(resume)
tResume.Activated:Connect(resume)

---------------------------------------------------------------------------
-- Single craft: the minigame, the end screen and the grade reveal
---------------------------------------------------------------------------
local busy = false
local endScreen = UI.panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(620, 570), Visible = false, Parent = root })
local function reveal(res, rec)
	clear(endScreen)
	endScreen.Visible = true
	UI.setOverlay("CraftBookResult", true)
	local reduce = UI.Settings.ReduceFlashing
	local d = def(res.id)
	UI.text("Title", res.practice and "Practice" or (rec.minigame == "rhythm" and "Finished" or "Forged"), { Position = UDim2.fromOffset(24, 16), Size = UDim2.new(1, -48, 0, 44), Parent = endScreen })
	local lines = {}
	table.insert(lines, ("Score  %d"):format(res.score or 0))
	if res.accuracy then
		table.insert(lines, ("Accuracy  %.2f%%"):format(res.accuracy * 100))
		table.insert(lines, ("Max combo  %d / %d"):format(res.maxCombo or 0, res.notes or 0))
		if res.counts then
			table.insert(lines, ("Perfect %d · Great %d · Good %d · Miss %d"):format(res.counts.Perfect or 0, res.counts.Great or 0, res.counts.Good or 0, res.counts.Miss or 0))
		end
		-- a timing tip from the hits' average error
		if res.timing and (res.hits or 0) >= 3 then
			local ms = math.floor(math.abs(res.timing) * 1000 + 0.5)
			table.insert(lines, ms < 15 and "Timing: well centred on the beat"
				or ("Timing: about %d ms %s on average, so press a touch %s"):format(ms, res.timing < 0 and "early" or "late", res.timing < 0 and "later" or "sooner"))
		end
		if res.best and not res.practice then
			table.insert(lines, (res.score or 0) > (res.prevBest or 0) and (res.prevBest or 0) > 0 and ("New personal best (was %d)"):format(res.prevBest)
				or ("Your best  %d"):format(res.best))
		end
	elseif res.parts then
		local p = res.parts
		local t = {}
		if p.heat then table.insert(t, ("Heat %d%%"):format(p.heat * 100)) end
		if p.hammer then table.insert(t, ("Hammer %d%%"):format(p.hammer * 100)) end
		if p.quench then table.insert(t, ("Quench %d%%"):format(p.quench * 100)) end
		table.insert(lines, table.concat(t, " · "))
	end
	local stats = UI.text("Body", "", { Position = UDim2.fromOffset(24, 70), Size = UDim2.new(1, -48, 0, 110), TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = endScreen })
	-- count the lines in one by one
	task.spawn(function()
		for i = 1, #lines do
			stats.Text = table.concat(lines, "\n", 1, i)
			sound(R.Sounds.Hit, 1 + i * 0.1, 0.25)
			task.wait(0.25)
		end
	end)
	local pv = ItemPreview.viewport(endScreen, { position = UDim2.fromOffset(24, 186), size = UDim2.new(1, -48, 0, 200) })
	pv:set(res.id)
	local nameText = UI.text("CardTitle", "", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 452), Size = UDim2.fromOffset(560, 24),
		TextXAlignment = Enum.TextXAlignment.Center, Parent = endScreen })
	task.delay(0.25 * #lines + 0.4, function()
		local g = res.grade
		local idx = g and table.find(G.Order, g) or 2
		nameText.Text = res.practice and "Practice run: nothing was used or made" or (d and d.name or res.id) .. ((res.count or 1) > 1 and (" ×" .. res.count) or "") .. ((res.boxed or 0) > 0 and " (in the collection box)" or "")
		sound(R.Sounds.Reveal, 0.8 + idx * 0.12, 0.5)
		-- the grade reveal: the wedges count up one at a time, then the word
		-- appears. Mythic alone adds a single gilt sweep. Nothing bursts.
		if g then
			UI.grade(g, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, 410),
				Parent = endScreen,
			}, { reveal = not reduce, size = 22, textKind = "Judgement", centre = true })
		end
	end)
	local okBtn = UI.button("Continue", nil, { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -14), Size = UDim2.fromOffset(200, 38), Parent = endScreen }, "primary")
	local doneEv = Instance.new("BindableEvent")
	okBtn.Activated:Connect(function() doneEv:Fire() end)
	if UI.isGamepad() then task.delay(0.6, function() GuiService.SelectedObject = okBtn end) end
	task.delay(12, function() doneEv:Fire() end)
	doneEv.Event:Wait()
	pv:destroy()
	endScreen.Visible = false
	UI.setOverlay("CraftBookResult", false)
end

local openBook -- below
local function singleCraft()
	local rec, gem = sel.recipe, sel.gem
	if busy or not rec or not station.part then return end
	busy = true
	local part = station.part
	local ok, info = craftRemote:InvokeServer("CraftBegin", part, rec.id, gem)
	if not ok then
		actionNote.Text = info or "Can't craft that."
		busy = false
		return
	end
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local inputs, stats
	if info.minigame == "rhythm" then
		local map = RM.build(info.seed, Recipes.rhythmParams(info.difficulty))
		inputs, stats = RhythmGame.play({
			parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Crafting · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
			steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
		})
	else
		local fc = player:WaitForChild("PlayerScripts"):FindFirstChild("ForgeClient")
		local fr = fc and fc:FindFirstChild("ForgeRun")
		if fr then inputs = fr:Invoke(info, part) end
	end
	if not inputs then
		craftRemote:InvokeServer("CraftCancel")
		busy = false
		openBook(part, station.kind)
		return
	end
	local okF, res = craftRemote:InvokeServer("CraftFinish", inputs)
	if okF and type(res) == "table" then
		if stats then res.timing, res.hits = stats.meanErr, stats.hits end
		if res.best then book.best[rec.id] = res.best end
		reveal(res, rec)
	else
		toast(res or "The work was spoiled.", nil, UI.Color.Danger, 5)
	end
	busy = false
	if station.part == part then openBook(part, station.kind) end
end

local function bulkCraft()
	local rec, gem = sel.recipe, sel.gem
	if not rec or not station.part then return end
	local ok, res = craftRemote:InvokeServer("BulkStart", station.part, rec.id, gem, sel.qty)
	if ok then
		queue = res
		refreshQueue()
		toast("Bulk craft started", ("%d × %s. It keeps going while you play; it stops if you leave or go idle."):format(res.total, res.item or ""), UI.Color.Accent)
	else
		actionNote.Text = res or "Can't start that."
	end
end
-- a practice run: built and scored here only; the server is never asked, so it
-- can't give anything, and it costs nothing
local function practice()
	local rec, gem = sel.recipe, sel.gem
	if busy or not rec or rec.minigame ~= "rhythm" then return end
	busy = true
	local part = station.part
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	local diff = Recipes.difficulty(rec, level(rec.skill), gem)
	local map = RM.build(Random.new():NextInteger(1, 2 ^ 30), Recipes.rhythmParams(diff))
	local inputs, stats = RhythmGame.play({
		parent = root, map = map, itemId = Recipes.previewId(rec, gem), title = "Practice · " .. Recipes.itemName(Recipes.previewId(rec, gem)),
		steps = R.AssemblySteps[rec.category] or R.AssemblySteps.default, reduceFlashing = UI.Settings.ReduceFlashing,
	})
	local res = inputs and RM.score(map, (RM.clean(map, inputs)))
	if res then
		reveal({ practice = true, id = Recipes.previewId(rec, gem), score = math.floor(res.score + 0.5), accuracy = res.accuracy,
			maxCombo = res.maxCombo, notes = res.notes, counts = res.counts, timing = stats and stats.meanErr, hits = stats and stats.hits }, rec)
	end
	busy = false
	if part and station.part == part then openBook(part, station.kind) end
end
practiceBtn.Activated:Connect(function() task.spawn(practice) end)
singleBtn.Activated:Connect(function() task.spawn(singleCraft) end)
bulkBtn.Activated:Connect(bulkCraft)
qtyMinus.Activated:Connect(function() setQty(sel.qty - 1) end)
qtyPlus.Activated:Connect(function() setQty(sel.qty + 1) end)
qtyMax.Activated:Connect(function() setQty(qtyMaxN) end)
qtyBox.FocusLost:Connect(function() setQty(qtyBox.Text) end)
boxBtn.Activated:Connect(function()
	local ok, res = craftRemote:InvokeServer("BoxCollect", station.part)
	if ok then toast(("Collected %d item%s"):format(res, res == 1 and "" or "s"), nil, UI.Color.Accent2) else toast(res or "Nothing to collect.", nil, UI.Color.Danger) end
	fetch()
	refreshBox()
end)

local function refreshFlashBtn()
	flashBtn.Label.Text = UI.Settings.ReduceFlashing and "REDUCE FLASHING: ON" or "REDUCE FLASHING: OFF"
end
flashBtn.Activated:Connect(function()
	UI.setSetting("ReduceFlashing", not UI.Settings.ReduceFlashing)
	refreshFlashBtn()
end)

---------------------------------------------------------------------------
-- Open / close
---------------------------------------------------------------------------
local function close()
	win.Visible = false
	UI.setOverlay("CraftBook", false)
	station.part, station.kind = nil, nil
	refreshQueue()
end
closeBtn.Activated:Connect(close)

openBook = function(part, kind)
	station.part, station.kind = part, kind
	fetch()
	local st = C.Smithing.Stations[kind]
	title.Text = st and st.name or kind
	sub.Text = string.upper(("%s %d · %d gold"):format(R.StationSkill[kind] or "Crafting", level(R.StationSkill[kind] or "Crafting"), player:GetAttribute("Gold") or 0))
	win.Visible = true
	UI.setOverlay("CraftBook", true)
	refreshFlashBtn()
	setFilter(sel.filter)
	refreshBox()
	refreshQueue()
	rotateHint.Text = UI.isGamepad() and "Right stick to rotate" or "Drag to rotate"
	local skill = R.StationSkill[kind] or "Crafting"
	if sel.recipe and not table.find(sel.recipe.stations, kind) then sel.recipe = nil end
	showSkill(skill)
end

onInventory = function()
	if win.Visible and sel.recipe then showRecipe(sel.recipe) end
end

---------------------------------------------------------------------------
-- NPC teacher dialogue
---------------------------------------------------------------------------
local dialog = UI.panel({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(720, 210), Visible = false, Parent = root })
local function showDialogue(res)
	clear(dialog)
	dialog.Visible = true
	UI.text("Heading", res.name, { Position = UDim2.fromOffset(20, 12), Size = UDim2.new(1, -40, 0, 30), Parent = dialog })
	UI.text("Caption", res.title or "", { Position = UDim2.fromOffset(20, 42), Size = UDim2.new(1, -40, 0, 14), Parent = dialog })
	local body = table.concat(res.lines or {}, "\n")
	for _, m in ipairs(res.missing or {}) do
		local rec = Recipes.get(m.recipe)
		body ..= ("\n<font color='#9b8e76'>Later: %s (needs %s)</font>"):format(rec and Recipes.itemName(Recipes.previewId(rec)) or m.recipe, m.need)
	end
	UI.text("Body", body, { Position = UDim2.fromOffset(20, 62), Size = UDim2.new(1, -40, 0, 100), TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, Parent = dialog })
	local b = UI.button("Farewell", function() dialog.Visible = false end, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -16, 1, -12), Size = UDim2.fromOffset(140, 34), Parent = dialog })
	if UI.isGamepad() then GuiService.SelectedObject = b end
	task.delay(15, function() dialog.Visible = false end)
end

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "OpenStation" then
		if R.StationSkill[b] then openBook(a, b) end
	elseif kind == "RecipesLearned" then
		for _, rid in ipairs(a or {}) do book.known[rid] = true book.new[rid] = true end
		toast(#a == 1 and "New recipe learned" or ("%d new recipes learned"):format(#a), (c and (c .. ": ") or "") .. (b or ""), UI.Color.Accent, 5)
		sound(R.Unlock.ToastSound, 1.2, 0.6)
		if win.Visible then buildList() end
	elseif kind == "BulkState" then
		queue = a
		refreshQueue()
		if win.Visible and sel.recipe then showRecipe(sel.recipe) end
	elseif kind == "BulkItem" then
		local d = def(a)
		local t = UI.text("Label", "+ " .. (d and d.name or a), { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -24, 1, -250), Size = UDim2.fromOffset(330, 18),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = gradeColor(b), Parent = root })
		UI.tween(t, 1.6, { Position = UDim2.new(1, -24, 1, -290), TextTransparency = 1 })
		Debris:AddItem(t, 1.7)
		if win.Visible then task.spawn(function() fetch() refreshBox() end) end
	elseif kind == "AfkWarn" then
		toast("Bulk crafting stops soon", ("You are idle. Move or press anything within %d s to keep it going."):format(a or 120), UI.Color.Danger, 8)
		sound(R.Sounds.Warn, 0.7, 0.8)
	elseif kind == "AfkStopped" then
		toast("Bulk crafting stopped", "You were idle. Everything is saved. Press Resume queue when you are back.", UI.Color.Danger, 10)
		sound(R.Sounds.Warn, 0.5, 0.8)
	elseif kind == "Dialogue" then
		showDialogue(a)
	end
end)

-- walk away or press B / Escape: close
RunService.Heartbeat:Connect(function()
	if win.Visible and station.part then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - station.part.Position).Magnitude > 16 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input)
	if win.Visible and not busy and (input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape) then close() end
	-- gamepad: shoulder buttons switch skill tabs
	if win.Visible and (input.KeyCode == Enum.KeyCode.ButtonL1 or input.KeyCode == Enum.KeyCode.ButtonR1) then
		local i = table.find(R.Skills, sel.skill) or 1
		i = (i + (input.KeyCode == Enum.KeyCode.ButtonR1 and 1 or -1) - 1) % #R.Skills + 1
		showSkill(R.Skills[i])
	end
end)
-- gamepad: right stick rotates the preview
RunService.RenderStepped:Connect(function(dt)
	if not (win.Visible and UI.isGamepad()) then return end
	for _, st in ipairs(UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1)) do
		if st.KeyCode == Enum.KeyCode.Thumbstick2 and st.Position.Magnitude > 0.2 then
			preview:rotate(st.Position.X * dt * 160, -st.Position.Y * dt * 80)
			preview.spinPause = os.clock() + 2
		end
	end
end)

---------------------------------------------------------------------------
-- AFK heartbeat: the time since this client's last input, every few seconds.
-- (Bulk crafting stops at the cutoff; nothing here ever counts as input.)
---------------------------------------------------------------------------
local lastInput = os.clock()
UserInputService.InputBegan:Connect(function() lastInput = os.clock() end)
UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Gamepad1
		or input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseWheel then
		lastInput = os.clock()
	end
end)
task.spawn(function()
	while true do
		task.wait(R.Bulk.HeartbeatSeconds)
		craftEvent:FireServer("Activity", os.clock() - lastInput)
	end
end)

-- a queue from before this script loaded (respawn, rejoin into the same server)
task.delay(3, function()
	local ok = pcall(fetch)
	if ok then refreshQueue() end
end)
