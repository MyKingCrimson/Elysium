--!strict
-- Purpose: the ship's book (ship, crew, hold, yard, log) at a harbour or at the wheel, and the crew's plate on the HUD at sea.
-- Dependencies: ReplicatedStorage.Ships (Company, CompanyData, ShipConfig), CompanyRemotes, ElysiumUI, ItemData; optional Leviathans.LeviathanItems, ShipMeshes, FogService, WorldTime.
-- Public: CompanyClient.start(), .open(tab?), .close(), .act(what, args?), .isOpen(), .refresh().

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Ships = script.Parent :: any
local Company = require(Ships:WaitForChild("Company")) :: any
local Data = require(Ships:WaitForChild("CompanyData")) :: any
local ShipConfig = require(Ships:WaitForChild("ShipConfig")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local Items = (require(ReplicatedStorage:WaitForChild("ItemData")) :: any).Items

local C, R = UI.Color, Data.Rules
local V2, U, off = Vector2.new, UDim2.new, UDim2.fromOffset
local RIGHT, TOP = Enum.TextXAlignment.Right, Enum.TextYAlignment.Top
local ROW, H_ALIGN = Enum.FillDirection.Horizontal, Enum.HorizontalAlignment

local CFG = {
	Width = 780, Height = 800, Left = 424, -- the book, and its left page
	TABS = { { "Ship", "ship" }, { "Posts", "posts" }, { "Crew", "crew" }, { "Hold", "hold" }, { "Yard", "yard" }, { "Works", "works" }, { "Log", "log" } },
	-- where the slots sit above and below the drawing of the ship, in pixels of the left page
	SLOTS = ({
		figurehead = { 0, 0 }, lantern = { 92, 0 }, deck = { 184, 0 }, sails = { 276, 0 }, bows = { 368, 0 }, ram = { 0, 376 }, plating = { 123, 376 }, keel = { 245, 376 }, rudder = { 368, 376 },
	} :: any) :: { [string]: { number } },
	SlotNames = { ram = "Ram", keel = "Keel", figurehead = "Figurehead", sails = "Sails", plating = "Plating", lantern = "Lantern", bows = "Bows", rudder = "Rudder", deck = "On deck" },
	-- stat lines on the ship page: { name, key, lower is better }
	STATS = {
		{ "Hull", "hullHealth" }, { "Speed", "speed" }, { "Turning", "turn" }, { "Gathers way", "accel" }, { "Bolt damage", "damage" }, { "Loading", "reload", true },
		{ "Ramming", "ram" }, { "Hurt by waves", "waveDamage", true }, { "Leaks", "flood", true }, { "Burns on", "burn", true }, { "Reach of her lines", "board" }, { "Heard from afar", "noise", true }, { "Dread grows", "dread", true },
		{ "Stores used", "stores", true }, { "Hands lost", "losses", true },
	},
	Regions = ({
		orchard = "The Orchard's Sea", storm = "The Western Waters", north = "The Beleth Sea", reefs = "The Eastern Reefs", south = "The Southern Deep", cradle = "The Cradle", bay = "The Fishing Bay", sunless = "The Sunless Sea",
	} :: any) :: { [string]: string },
}

local CompanyClient = {}
local remotes: any
local view: any = nil -- the server's last word (CompanyService.view)
local gui: any, book: any, dock: any, hud: any
local tab = "ship"
local slot: string? = nil -- picked on the ship page
local officer: string? = nil -- picked on the crew page
local tale: any = nil -- a chapter or an ending being read: { title, text, id }
local isOpen, busy = false, false
local render: () -> ()

---------------------------------------------------------------------- small pieces

local function frame(parent: any, pos: UDim2, size: UDim2, props: any?): any
	local f = UI.new("Frame", { BackgroundTransparency = 1, BorderSizePixel = 0, Position = pos, Size = size, Parent = parent })
	for k, v in props or {} do
		f[k] = v
	end
	return f
end

local function wrap(kind: string, text: string, parent: any, order: number?, props: any?): any
	local t = UI.text(kind, text, { TextWrapped = true, AutomaticSize = Enum.AutomaticSize.Y, Size = U(1, 0, 0, 0), TextYAlignment = TOP, LayoutOrder = order or 0, Parent = parent })
	for k, v in props or {} do
		t[k] = v
	end
	return t
end

local function column(parent: any, pos: UDim2, size: UDim2, gap: number): any
	local f = frame(parent, pos, size)
	UI.list(f, gap)
	return f
end

local function scroller(parent: any, pos: UDim2, size: UDim2, gap: number): any
	local s = UI.new("ScrollingFrame", {
		Position = pos, Size = size, BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 4, ScrollBarImageColor3 = C.WineSoft,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = U(), ScrollingDirection = Enum.ScrollingDirection.Y, Parent = parent,
	})
	UI.list(s, gap)
	return s
end

local function itemName(id: string): string
	local def = Items[id] or Company.part(id)
	return def and def.name or id
end

local function percent(k: number): string
	local n = math.round((k - 1) * 100)
	return n == 0 and "as built" or (n > 0 and "+" or "\u{2212}") .. math.abs(n) .. "%"
end

-- What a thing costs, line by line; what is missing stands in alarm. Returns whether it can be paid.
local function costLines(cost: any): (string, boolean)
	local out, ok = {}, true
	local function part(text: string, has: boolean)
		ok = ok and has
		table.insert(out, has and text or ('<font color="#%s">%s</font>'):format(C.Alarm:ToHex(), text))
	end
	if cost.gold > 0 then
		part(cost.gold .. " g", view.gold >= cost.gold)
	end
	local ids = {}
	for id in cost.items do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local have, need = view.have[id] or view.parts[id] or 0, cost.items[id]
		part(("%s: needs %d, you have %d"):format(itemName(id), need, have), have >= need)
	end
	return #out == 0 and "Free" or table.concat(out, "  ·  "), ok
end

local function quote(what: string, args: any): (any, string?)
	return Company.quote(view.c, what, args, view.place.harbour, view.place)
end

local function run(what: string, args: any?)
	CompanyClient.act(what, args)
end

-- What a mate may order from the captain's book; the captain may order everything.
local function mates(what: string): boolean
	local ship = require(Ships:WaitForChild("ShipStation")) :: any
	return ship.rank() == "mate" and (what == "lamp" or what == "mend")
end

-- A button that asks the server for `what`; greyed, with the reason beside it, when the rules say no.
local function deal(parent: any, label: string, what: string, args: any, props: any, variant: string?): (any, string?, boolean)
	local cost, why = quote(what, args)
	if view.crew and not mates(what) then
		cost, why = nil, nil
	end
	local ok = cost ~= nil
	if cost then
		local _, pays = costLines(cost)
		ok = pays
	end
	local b = UI.button(label, function()
		if ok then
			run(what, args)
		end
	end, props, variant)
	b.Active = ok
	b.Visible = ok or not view.crew -- on somebody else's ship the captain's business is not on offer
	b.Parent = parent
	return b, why, ok
end

local function bar(parent: any, label: string, value: string, share: number, color: Color3, order: number?): any
	local f = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 32), LayoutOrder = order or 0, Parent = parent })
	UI.text("HudLabel", label, { Size = U(0.6, 0, 0, 16), Parent = f })
	UI.text("HudValue", value, { Size = U(0.4, 0, 0, 16), Position = U(0.6, 0, 0, 0), TextXAlignment = RIGHT, Parent = f })
	local back = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Size = U(1, 0, 0, 8), Position = off(0, 20), Parent = f })
	UI.new("Frame", { Name = "Fill", BackgroundColor3 = color, BorderSizePixel = 0, Size = UDim2.fromScale(math.clamp(share, 0, 1), 1), Parent = back })
	return f
end

local function tile(parent: any, props: any, selected: boolean, onClick: () -> ()): any
	local b = UI.new("TextButton", { AutoButtonColor = false, Text = "", BorderSizePixel = 0, BackgroundColor3 = selected and C.Wine or C.Surface2, BackgroundTransparency = selected and UI.Alpha.Wash or 0 })
	UI.corner(b, UI.RadiusXS)
	UI.stroke(b, selected and C.WineSoft or C.Rule)
	UI.selectable(b)
	b.Activated:Connect(onClick)
	for k, v in props do
		b[k] = v
	end
	b.Parent = parent
	return b
end

local function hulk(): any
	return Company.hulk(view.c)
end

---------------------------------------------------------------------- the ship page

local function drawing(parent: any, hullId: string)
	-- the real ship, from the side: one viewport, only while this page is open
	local meshes = ReplicatedStorage:FindFirstChild("ShipMeshes")
	local model = meshes and meshes:FindFirstChild(hullId)
	if not model then
		return
	end
	local vp = UI.new("ViewportFrame", {
		Name = "Drawing", BackgroundTransparency = 1, Position = off(0, 86), Size = off(CFG.Left, 278), Ambient = C.InkSoft, LightColor = C.Ink, LightDirection = Vector3.new(1, -1, -1), Parent = parent,
	})
	vp:SetAttribute("Hull", hullId)
	local shown = model:Clone()
	local fits = (meshes :: Instance):FindFirstChild(hullId .. "Fits")
	for _, slotId in ShipConfig.Slots do
		local id = hulk().fit[slotId]
		for _, tail in id and fits and { "", "Dark", "Light", "Glow" } or {} do
			local mesh = (fits :: Instance):FindFirstChild("Fit_" .. id .. tail)
			if mesh then
				mesh:Clone().Parent = shown
			end
		end
	end
	for id, step in fits and hulk().work or {} do
		for n = 1, step do
			for _, tail in { "", "Light" } do
				local mesh = (fits :: Instance):FindFirstChild("Fit_Work_" .. id .. n .. tail)
				if mesh then
					mesh:Clone().Parent = shown
				end
			end
		end
	end
	shown.Parent = vp
	local hull, cam = ShipConfig.hull(hullId), Instance.new("Camera")
	cam.FieldOfView = 14
	local mid = Vector3.new(0, hull.mast.top * 0.42, 0)
	cam.CFrame = CFrame.lookAt(mid + Vector3.new(-hull.length * 4.2, hull.length * 0.5, -hull.length * 1.5), mid)
	cam.Parent = vp
	vp.CurrentCamera = cam
end

local function partCard(parent: any, id: string, order: number)
	local p = Company.part(id)
	local card = UI.panel({ Size = U(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, LayoutOrder = order, Parent = parent }, { raised = true })
	UI.padding(card, 10, 12)
	UI.list(card, 4)
	wrap("CardTitle", p.name, card, 1)
	local note = p.note
	if not note then
		-- a leviathan's part brings its own words; the numbers are read from its stats
		local out = {}
		for stat, k in p.stats do
			table.insert(out, ("%s %s"):format(stat, percent(k)))
		end
		note = table.concat(out, ", ")
	end
	wrap("Small", p.great and p.desc or note, card, 2)
	if not p.great then
		wrap("Document", p.desc, card, 3, { TextSize = 15, TextColor3 = C.InkSoft })
	end
	return card
end

local function slotPage(right: any, at: string)
	local list = scroller(right, off(0, 0), U(1, 0, 1, 0), 8)
	UI.text("Eyebrow", CFG.SlotNames[at], { LayoutOrder = 1, Parent = list })
	local h = hulk()
	local on = h.fit[at]
	if on then
		local card = partCard(list, on, 2)
		deal(card, "Take it off", "unfit", { slot = at }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 })
	else
		wrap("Small", "Nothing is fitted here.", list, 2)
	end
	local order = 10
	local function offer(id: string)
		local p = Company.part(id)
		if p.slot ~= at or id == on then
			return
		end
		local have, sold = (view.parts[id] or 0) > 0, p.yard == view.place.harbour and not p.great
		if not have and not sold then
			return
		end
		order += 1
		local card = partCard(list, id, order)
		if have then
			local _, why = deal(card, "Fit it", "fit", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 }, "primary")
			if why then
				wrap("Small", why, card, 10, { TextColor3 = C.Alarm })
			end
		else
			local cost = quote("buyPart", { id = id })
			wrap("Small", (costLines(cost)), card, 8)
			deal(card, "Have it made", "buyPart", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 9 })
		end
	end
	for _, id in Data.PartOrder do
		offer(id)
	end
	for id in Company.greatParts() do
		offer(id)
	end
	if order == 10 then
		local yards = {}
		for _, id in Data.PartOrder do
			local p = Data.Parts[id]
			if p.slot == at and id ~= on then
				table.insert(yards, p.name .. ": " .. Data.Harbours[p.yard].name)
			end
		end
		wrap("Small", #yards > 0 and "Made elsewhere:\n" .. table.concat(yards, "\n") or "You carry nothing that fits.", list, 11)
	end
	UI.button("Back to the ship", function()
		slot = nil
		render()
	end, { Size = U(1, 0, 0, 32), LayoutOrder = 999, Parent = list })
end

local function shipPage(body: any)
	local h = hulk()
	if not h then
		local list = column(body, off(0, 20), U(1, 0, 0, 0), 10)
		wrap("Lede", "You own no ship yet.", list, 1)
		wrap("Prose", view.place.harbour and "The yard here will sell you one." or view.place.pier and "They have a skiff to sell here. For anything larger, find a harbour with a yard." or "Any harbour with a yard will sell you one, and every landing has a skiff.", list, 2)
		if view.place.pier then
			UI.button(view.place.harbour and "To the yard" or "Look at the skiff", function()
				tab = "yard"
				render()
			end, { LayoutOrder = 3, Size = off(200, 36), Parent = list }, "primary")
		end
		return
	end
	local left = frame(body, off(0, 0), off(CFG.Left, 490))
	drawing(left, view.c.ship)
	for _, id in ShipConfig.Slots do
		local at = CFG.SLOTS[id]
		local on = h.fit[id]
		local b = tile(left, { Name = "Slot_" .. id, Position = off(at[1], at[2]), Size = off(56, 56) }, slot == id, function()
			slot = slot ~= id and id or nil
			render()
		end)
		if on then
			UI.itemIcon(Items[on] or {}, b)
		end
		UI.text("HudLabel", CFG.SlotNames[id], { Position = off(-20, 58), Size = off(96, 14), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = on and C.Ink or C.InkFaint, Parent = b })
	end
	local right = frame(body, off(CFG.Left + 20, 0), U(1, -(CFG.Left + 20), 1, 0))
	if slot then
		slotPage(right, slot :: string)
	else
		local list = column(right, off(0, 0), U(1, 0, 1, 0), 5)
		local hp, sl = view.out and view.out.hp or h.hp, view.out and view.out.sl or h.sl
		bar(list, "Hull", math.round(hp * 100) .. "%", hp, C.Health, 1)
		bar(list, "Sails", math.round(sl * 100) .. "%", sl, C.InkSoft, 2)
		UI.divider({ LayoutOrder = 3, Parent = list })
		local stats = Company.stats(view.c)
		for i, s in CFG.STATS do
			local k = stats[s[2]] or 1
			local row = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 22), LayoutOrder = 10 + i, Parent = list })
			UI.text("Table", s[1], { Size = U(0.6, 0, 1, 0), TextColor3 = C.InkSoft, Parent = row })
			UI.text("Table", percent(k), { Size = U(0.4, 0, 1, 0), Position = U(0.6, 0, 0, 0), TextXAlignment = RIGHT, TextColor3 = math.abs(k - 1) < 0.005 and C.InkFaint or C.Ink, Parent = row })
		end
	end
	-- what can be done with her, along the foot of the page
	local foot = frame(body, U(0, 0, 1, -44), U(0, CFG.Left, 0, 44))
	UI.list(foot, 8, ROW)
	if view.crew then
		if mates("mend") then
			UI.button(view.mending and "Stop the repairs" or "Hands to repairs", function()
				run("mend")
			end, { Size = off(180, 40), Parent = foot })
		else
			UI.text("Small", "You sail on this ship. What she carries is the captain's to spend.", { Size = U(1, 0, 0, 40), Parent = foot })
		end
	elseif view.out then
		if view.place.away then
			UI.button("Call her here", function()
				run("launch")
			end, { Size = off(160, 40), Parent = foot }, "primary")
		end
		local yours = UI.button("Tie her up", function()
			run("moor")
		end, { Size = off(150, 40), Parent = foot }, if view.place.away then nil else "primary")
		yours.Active = view.place.pier ~= nil
		UI.button(view.mending and "Stop the repairs" or "Hands to repairs", function()
			run("mend")
		end, { Size = off(180, 40), Parent = foot })
	elseif h.down then
		local cost = quote("raise", {})
		deal(foot, cost and ("Raise her  ·  %d g"):format(cost.gold) or "She lies on the bottom", "raise", {}, { Size = off(240, 40) }, "primary")
	else
		local b = UI.button("Put to sea", function()
			run("launch")
		end, { Size = off(180, 40), Parent = foot }, "primary")
		b.Active = view.place.pier ~= nil
	end
end

---------------------------------------------------------------------- the crew page

local function read(story: any)
	tale = story
	render()
end

-- One officer: who they are, what they bring, and how far their story has come.
local function officerPage(right: any, id: string)
	local def, o = Data.Officers[id], view.c.offs[id]
	local list = scroller(right, off(0, 0), U(1, 0, 1, 0), 8)
	UI.text("Eyebrow", Data.Posts[def.post].name .. " · " .. def.from, { LayoutOrder = 1, Parent = list })
	wrap("Heading", def.name, list, 2)
	wrap("Small", def.look, list, 3)
	wrap("Document", def.hello, list, 4, { TextSize = 17 })
	UI.divider({ LayoutOrder = 5, Parent = list })
	local out = {}
	local names: { [string]: string } = {}
	for _, s in CFG.STATS do
		names[s[2]] = s[1]
	end
	names.lamp, names.timber, names.calm = "Lantern oil used", "Timber for repairs", "Calmed by petition"
	if o and o.path then
		for stat, k in def.paths[o.path].stats do
			if math.abs(k - 1) > 0.004 then
				table.insert(out, (names[stat] or stat) .. " " .. percent(k))
			end
		end
	end
	wrap("Small", #out > 0 and table.concat(out, "\n") or def.note, list, 6, { TextColor3 = C.Ink })
	if not o then
		local cost, why = quote("hire", { id = id })
		deal(list, ("Sign on  ·  %d g"):format(def.fee), "hire", { id = id }, { Size = U(1, 0, 0, 38), LayoutOrder = 8 }, "primary")
		if not cost and why then
			wrap("Small", why, list, 9, { TextColor3 = C.Alarm })
		elseif cost and view.gold < def.fee then
			wrap("Small", "You are short of gold.", list, 9, { TextColor3 = C.Alarm })
		end
		return
	end
	local row = UI.new("Frame", { BackgroundTransparency = 1, Size = U(1, 0, 0, 20), LayoutOrder = 10, Parent = list })
	UI.text("HudLabel", "Their story", { Size = U(0.5, 0, 1, 0), Parent = row })
	local pips = UI.pips(3, C.Rule, row, 10)
	pips.AnchorPoint, pips.Position = V2(1, 0.5), UDim2.fromScale(1, 0.5)
	for i = 1, 3 do
		local pip = pips:FindFirstChild("Pip" .. i)
		if pip and i <= o.ch then
			if pip:IsA("ImageLabel") then
				pip.ImageColor3 = C.Wine
			else
				pip.BackgroundColor3 = C.Wine
			end
		end
	end
	if o.path then
		wrap("Small", "It is told.", list, 11)
	elseif o.ch >= #def.chapters then
		wrap("Small", def.name .. " waits for your answer.", list, 11)
		local b = UI.button("Answer", function()
			read({ id = id, title = def.chapters[3].title, text = def.chapters[3].text, choose = true })
		end, { Size = U(1, 0, 0, 38), LayoutOrder = 12, Parent = list }, "primary")
		b.Visible = not view.crew
	else
		local open, _, ch = Company.chapter(view.c, id, view.place)
		wrap("CardTitle", ch.title, list, 11)
		wrap("Small", ch.asks, list, 12, { TextColor3 = open and C.InkSoft or C.Alarm })
		local b = UI.button("Listen", function()
			local ok = CompanyClient.act("story", { id = id })
			if ok then
				read({ id = id, title = ch.title, text = ch.text, choose = o.ch + 1 >= #def.chapters })
			end
		end, { Size = U(1, 0, 0, 38), LayoutOrder = 13, Parent = list }, "primary")
		local cost = open and quote("story", { id = id })
		b.Active, b.Visible = cost ~= nil and cost ~= false and select(2, costLines(cost)) == true, not view.crew
	end
	if view.place.harbour then
		deal(list, "Put ashore", "dismiss", { id = id }, { Size = U(1, 0, 0, 32), LayoutOrder = 20 })
	end
end

local function crewPage(body: any)
	local c = view.c
	local left = column(body, off(0, 0), off(CFG.Left, 600), 6)
	local waiting: { [string]: { string } } = {}
	if view.place.harbour then
		for _, id in view.crew and {} or Data.OfficerOrder do
			local def = Data.Officers[id]
			if def.harbour == view.place.harbour and not c.offs[id] and not c.gone[id] then
				waiting[def.post] = waiting[def.post] or {}
				table.insert(waiting[def.post], id)
			end
		end
	end
	local order = 0
	local function line(post: string, id: string?, ashore: boolean)
		order += 1
		local def = id and Data.Officers[id]
		local b = tile(left, { Size = U(1, 0, 0, 44), LayoutOrder = order }, id ~= nil and officer == id, function()
			officer = id
			render()
		end)
		b.BackgroundTransparency = id and b.BackgroundTransparency or 1
		UI.text("HudLabel", Data.Posts[post].name, { Position = off(12, 0), Size = off(104, 44), Parent = b })
		UI.text(def and "CardTitle" or "Small", def and def.name or "Nobody yet", { Position = off(116, 0), Size = off(190, 44), TextColor3 = def and C.Ink or C.InkFaint, Parent = b })
		if ashore then
			UI.text("Flag", "On the pier", { Position = U(1, -112, 0, 0), Size = off(100, 44), TextXAlignment = RIGHT, TextColor3 = C.InkSoft, Parent = b })
		elseif def then
			local open = Company.chapter(c, id, view.place)
			local o = c.offs[id :: string]
			local word = open and "Wants a word" or not o.path and o.ch >= 3 and "Waits" or ""
			UI.text("Flag", word, { Position = U(1, -112, 0, 0), Size = off(100, 44), TextXAlignment = RIGHT, TextColor3 = C.Ink, Parent = b })
			if word ~= "" then
				local wedge = UI.pips(1, C.Wine, b, 9)
				wedge.AnchorPoint, wedge.Position = V2(1, 0.5), U(1, -110, 0.5, 0)
			end
		end
	end
	for _, post in Data.PostOrder do
		local on = Company.officerAt(c, post)
		if on then
			line(post, on, false)
		end
		for _, id in waiting[post] or {} do
			line(post, id, true)
		end
		if not on and not waiting[post] then
			line(post, nil, false)
		end
	end
	-- the hands
	local quarters = Company.quarters(c)
	local foot = frame(body, U(0, 0, 1, -112), off(CFG.Left, 112))
	local short = c.hands < quarters * R.HalfCrew
	bar(foot, "Hands", ("%d / %d"):format(c.hands, quarters), quarters > 0 and c.hands / quarters or 0, short and C.Alarm or C.InkSoft)
	UI.text("Small", short and quarters > 0 and "Too few to work her well." or ("Wages at the next pier: %d g"):format(view.wages), { Position = off(0, 36), Size = U(1, 0, 0, 20), TextColor3 = short and quarters > 0 and C.Alarm or C.InkSoft, Parent = foot })
	if view.place.harbour then
		local row = frame(foot, off(0, 68), off(CFG.Left, 40))
		UI.list(row, 8, ROW)
		local each = Data.Harbours[view.place.harbour].hand
		deal(row, ("Hire one  ·  %d g"):format(each), "hands", { n = 1 }, { Size = off(128, 38) })
		local all = math.min(quarters - c.hands, 99)
		if all > 1 then
			deal(row, ("Hire %d  ·  %d g"):format(all, all * each), "hands", { n = all }, { Size = off(140, 38) })
		end
		if c.lost > 0 and Data.Harbours[view.place.harbour].funeral then
			deal(row, ("Loud funeral  ·  %d g"):format(c.lost * R.FuneralGold), "funeral", {}, { Size = off(168, 38) })
		end
	end
	local right = frame(body, off(CFG.Left + 20, 0), U(1, -(CFG.Left + 20), 1, 0))
	if officer and (c.offs[officer] or waiting[Data.Officers[officer].post] and table.find(waiting[Data.Officers[officer].post], officer)) then
		officerPage(right, officer :: string)
	else
		local list = column(right, off(0, 0), U(1, 0, 1, 0), 8)
		local band = Data.Bands[Company.band(c)]
		bar(list, "Dread", band.name, c.dread / 100, c.dread >= 50 and C.Alarm or C.InkSoft, 1)
		wrap("Small", view.why ~= "" and view.why or "Quiet", list, 2)
		if c.lost > 0 then
			wrap("Small", ("%d names are still to be read out loud."):format(c.lost), list, 3)
		end
		UI.divider({ LayoutOrder = 4, Parent = list })
		wrap("Lede", "Pick a post to see who holds it.", list, 5)
	end
end

---------------------------------------------------------------------- the hold

local function holdPage(body: any)
	local c = view.c
	local room, load = Company.room(c), Company.load(c)
	local list = column(body, off(0, 0), U(1, 0, 0, 470), 10)
	bar(list, "Hold", ("%d / %d"):format(load, room), room > 0 and load / room or 0, C.InkSoft, 0)
	for i, id in Data.GoodsOrder do
		local g, n = Data.Goods[id], c.hold[id]
		local row = UI.panel({ Size = U(1, 0, 0, 84), LayoutOrder = i, Parent = list }, { raised = true })
		UI.text("Heading", tostring(n), { Position = off(14, 0), Size = off(54, 84), Parent = row })
		UI.text("CardTitle", g.name, { Position = off(74, 16), Size = off(250, 24), Parent = row })
		local note = g.note
		if id == "stores" and c.hands > 0 then
			note = ("About %d minutes for %d hands"):format(math.floor(n / (c.hands * R.StoresPerHand * (Company.stats(c).stores or 1))), c.hands)
		elseif id == "oil" then
			note = ("%d minutes of light, or %d volleys of oil bolts"):format(math.floor(n / (R.Lamp * (Company.stats(c).lamp or 1))), math.floor(n / R.Spend.OilBolt))
		end
		UI.text("Small", note, { Position = off(74, 42), Size = off(340, 20), Parent = row })
		local buttons = frame(row, U(1, -330, 0, 23), off(318, 38))
		UI.list(buttons, 6, ROW, H_ALIGN.Right)
		if view.place.harbour then
			local price = Data.Harbours[view.place.harbour].prices[id]
			if g.item and (view.have[g.item] or 0) > 0 then
				deal(buttons, "From pack", "stow", { id = id }, { Size = off(100, 38) })
			end
			deal(buttons, ("1  ·  %d g"):format(price), "buy", { id = id, n = 1 }, { Size = off(84, 38) })
			deal(buttons, ("10  ·  %d g"):format(price * 10), "buy", { id = id, n = 10 }, { Size = off(100, 38) })
		else
			deal(buttons, "Overboard", "drop", { id = id, n = 1 }, { Size = off(120, 38) })
		end
	end
	local foot = frame(body, U(0, 0, 1, -44), U(1, 0, 0, 44))
	UI.list(foot, 8, ROW)
	deal(foot, c.lamp and "Put the lantern out" or "Light the lantern", "lamp", {}, { Size = off(210, 40) })
	if view.out and not view.place.harbour and not view.crew then
		local wait = view.prayed
		local b = UI.button(wait > 0 and ("Sailor's Petition  ·  %d min"):format(math.ceil(wait / 60)) or "Sailor's Petition", function()
			run("petition")
		end, { Size = off(250, 40), Parent = foot })
		b.Active = wait <= 0
		UI.text("Small", "Coin, fish and name. It calms them.", { Size = off(240, 40), Parent = foot })
	end
end

---------------------------------------------------------------------- the yard

-- Ten small works: what has been done for each, how far the next step is, and what a yard asks for it once it is earned.
local function worksPage(body: any)
	local c, h = view.c, hulk()
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 6)
	if not h then
		wrap("Lede", "You own no ship yet.", list, 1)
		return
	end
	wrap("Small", "Small things, earned by what you do at sea. The deeds are yours and stay with you; each ship is fitted for a small price, at any yard.", list, 1)
	for i, id in Data.WorkOrder do
		local w, step, earned, done = Data.Works[id], h.work[id] or 0, Company.earned(c, id), math.floor(c.deeds[id] or 0)
		local ready, next = earned > step, math.min(3, step + 1)
		local goal = w.need[next]
		local row = UI.panel({ Name = "Work_" .. id, Size = U(1, -8, 0, 100), LayoutOrder = 10 + i, Parent = list }, { raised = true })
		UI.text("CardTitle", w.name, { Position = off(14, 8), Size = off(170, 22), Parent = row })
		local pips = UI.pips(3, C.Rule, row, 10)
		pips.Position = off(190, 14)
		for n = 1, earned do -- white when fitted, grey when earned and still to be paid for
			local pip = pips:FindFirstChild("Pip" .. n)
			if pip then
				pip[pip:IsA("ImageLabel") and "ImageColor3" or "BackgroundColor3"] = n <= step and C.Ink or C.InkFaint
			end
		end
		local function gives(n: number): string
			return n > 0 and percent(1 + w.per * n) or "nothing yet"
		end
		UI.text("Flag", step == 3 and ("%s  %s"):format(w.does, gives(3)) or ("%s  %s now, %s after"):format(w.does, gives(step), gives(next)), { Position = off(250, 8), Size = off(330, 22), TextColor3 = C.InkSoft, Parent = row })
		-- a step that waits for the yard is told first; the next one counts only when this one is on her
		local words = step == 3 and ("All three: %s."):format(w.looks[3]) or ready and ("Step %d is ready: %s."):format(next, w.looks[next]) or ("Step %d: %s."):format(next, w.looks[next])
		UI.text("Small", words, { Position = off(14, 32), Size = off(556, 18), TextColor3 = ready and C.Ink or C.InkSoft, Parent = row })
		local back = UI.new("Frame", { BackgroundColor3 = C.Surface2, BorderSizePixel = 0, Size = off(556, 6), Position = off(14, 56), Parent = row })
		UI.new("Frame", { Name = "Fill", BackgroundColor3 = (ready or step == 3) and C.Ink or C.InkSoft, BorderSizePixel = 0, Size = UDim2.fromScale((ready or step == 3) and 1 or math.clamp(done / goal, 0, 1), 1), Parent = back })
		local price, why = Company.workCost(c, id)
		local below = step == 3 and ("%s: %d"):format(w.deed, done) or ready and price and (costLines(price)) or ("%s: needs %d, you have %d"):format(w.deed, goal, done)
		UI.text("Small", below, { Name = "Needs", Position = off(14, 70), Size = off(556, 20), Parent = row })
		if step == 3 then
			UI.text("Small", "Done", { Position = U(1, -144, 0, 39), Size = off(130, 22), TextXAlignment = Enum.TextXAlignment.Center, Parent = row })
		elseif not view.crew then
			local b = deal(row, why and "Not yet" or view.place.harbour and ("Fit step %d"):format(next) or "At a yard", "work", { id = id }, { Position = U(1, -144, 0, 26), Size = off(130, 48) }, not why and "primary" or nil)
			b.Active = b.Active and not view.out
		end
	end
end

local function yardPage(body: any)
	local c, at = view.c, view.place.harbour
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 8)
	if not at and not view.place.pier then
		wrap("Lede", "No yard out here. Hands, timber and sailcloth can keep her afloat until the next one.", list, 1)
		return
	end
	local h = hulk()
	if h and view.out then
		wrap("Lede", "She has to be tied up before the yard can touch her.", list, 1)
	end
	if h and not h.down then
		local row = UI.panel({ Size = U(1, -8, 0, 64), LayoutOrder = 2, Parent = list }, { raised = true })
		UI.text("CardTitle", "Repairs", { Position = off(14, 10), Size = off(200, 22), Parent = row })
		UI.text("Small", ("Hull %d%%, sails %d%%"):format(math.round(h.hp * 100), math.round(h.sl * 100)), { Position = off(14, 33), Size = off(300, 20), Parent = row })
		local price = Company.yardRepair(c, at)
		local b = deal(row, price > 0 and ("Make her whole  ·  %d g"):format(price) or "She is whole", "repair", {}, { Position = U(1, -234, 0, 13), Size = off(220, 38) }, price > 0 and not view.out and "primary" or nil)
		b.Active = b.Active and not view.out
	end
	if not at then
		wrap("Small", "No yard here, only people with rope and timber: they patch her, raise her and sell a skiff. Improvements wait for a harbour.", list, 3)
	end
	if h and at then
		for i, key in ShipConfig.UpgradeOrder do
			local up, lv = ShipConfig.Upgrades[key], h.lv[key] or 0
			local row = UI.panel({ Size = U(1, -8, 0, 64), LayoutOrder = 10 + i, Parent = list }, { raised = true })
			UI.text("CardTitle", up.name, { Position = off(14, 10), Size = off(110, 22), Parent = row })
			local pips = UI.pips(up.levels, C.Rule, row, 10)
			pips.Position = off(132, 16)
			for n = 1, lv do
				local pip = pips:FindFirstChild("Pip" .. n)
				if pip then
					if pip:IsA("ImageLabel") then
						pip.ImageColor3 = C.Ink
					else
						pip.BackgroundColor3 = C.Ink
					end
				end
			end
			UI.text("Flag", percent(1 + up.per * lv), { Position = off(212, 10), Size = off(80, 22), TextColor3 = C.InkSoft, Parent = row })
			local cost, why = quote("upgrade", { key = key })
			local words = cost and (costLines(cost)) or why or ""
			if why and lv < up.levels then
				local price = Company.upgradeCost(c, key)
				words = why
				if price and price.items[up.last] then
					words = why .. "  ·  " .. itemName(up.last)
				end
			end
			UI.text("Small", words, { Position = off(14, 34), Size = off(520, 20), TextTruncate = Enum.TextTruncate.AtEnd, Parent = row })
			local b = deal(row, "Improve", "upgrade", { key = key }, { Position = U(1, -134, 0, 13), Size = off(120, 38) })
			b.Active = b.Active and not view.out
		end
	end
	if h then
		UI.divider({ LayoutOrder = 20, Size = U(1, -8, 0, 9), Parent = list })
	end
	for i, id in ShipConfig.HullOrder do
		local own, sold = c.ships[id], table.find((at and Data.Harbours[at] or Data.Landing).hulls, id)
		if own or sold then
			local hull, ship = ShipConfig.hull(id), Data.Ships[id]
			local row = UI.panel({ Size = U(1, -8, 0, 84), LayoutOrder = 20 + i, Parent = list }, { raised = true })
			UI.text("CardTitle", hull.name, { Position = off(14, 10), Size = off(300, 22), Parent = row })
			UI.text("Flag", ("%d hands  ·  %d cabins  ·  hold %d"):format(ship.hands, ship.posts, ship.hold), { Position = off(270, 10), Size = off(260, 22), Parent = row })
			if own then
				UI.text("Small", id == c.ship and "Your ship" or "Laid up here for you", { Position = off(14, 40), Size = off(420, 20), Parent = row })
				if id ~= c.ship then
					deal(row, "Take her", "pickShip", { id = id }, { Position = U(1, -134, 0, 23), Size = off(120, 38) })
				end
			else
				local cost = quote("buyShip", { id = id })
				UI.text("Small", cost and (costLines(cost)) or "", { Position = off(14, 36), Size = off(560, 38), TextWrapped = true, TextYAlignment = TOP, Parent = row })
				deal(row, "Buy her", "buyShip", { id = id }, { Position = U(1, -134, 0, 23), Size = off(120, 38) }, not c.ship and "primary" or nil)
			end
		end
	end
end

---------------------------------------------------------------------- the log

local function logPage(body: any)
	local c = view.c
	local list = scroller(body, off(0, 0), U(1, 0, 1, 0), 6)
	bar(list, "Entries in the log", tostring(c.sound), 0, C.InkSoft, 1)
	wrap("Small", "Every new water, every new harbour and every voyage brought home makes one. Officers remember them, too.", list, 2)
	UI.divider({ LayoutOrder = 3, Parent = list })
	local order = 10
	for _, id in Data.HarbourOrder do
		order += 1
		local seen = c.seen[id] == true
		wrap(seen and "Prose" or "Small", seen and Data.Harbours[id].name .. ".  " .. Data.Harbours[id].line or "? ? ?", list, order, { TextColor3 = seen and C.Ink or C.InkFaint })
	end
	UI.divider({ LayoutOrder = 30, Parent = list })
	order = 30
	for id, name in CFG.Regions do
		if c.seen["region:" .. id] then
			order += 1
			wrap("Prose", name, list, order)
		end
	end
	if order == 30 then
		wrap("Small", "No waters yet.", list, 31)
	end
end

---------------------------------------------------------------------- a chapter, read on paper

local function talePage(body: any)
	local P = UI.Vellum
	local sheet = UI.new("Frame", { BackgroundColor3 = P.Bg or P.Surface, BorderSizePixel = 0, AnchorPoint = V2(0.5, 0), Position = U(0.5, 0, 0, 8), Size = off(560, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = body })
	UI.padding(sheet, 34, 40)
	UI.list(sheet, 14)
	local def = Data.Officers[tale.id]
	wrap("Eyebrow", def.name, sheet, 1, { TextColor3 = P.InkFaint })
	wrap("Heading", tale.title, sheet, 2, { TextColor3 = P.Ink })
	wrap("Document", tale.text, sheet, 3, { TextColor3 = P.Ink, TextSize = 21, LineHeight = 1.25 })
	local function answer(text: string, order: number, onClick: () -> ())
		local b = UI.new("TextButton", {
			AutoButtonColor = false, BackgroundTransparency = 1, BorderSizePixel = 0, FontFace = UI.Font.HandItalic, TextSize = 20, TextColor3 = P.Wine, Text = text, TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left, Size = U(1, 0, 0, 44), LayoutOrder = order, Parent = sheet,
		})
		UI.selectable(b)
		b.Activated:Connect(onClick)
		UI.select(b)
	end
	if tale.choose then
		for i, key in { "a", "b" } do
			answer(def.paths[key].label, 10 + i, function()
				if CompanyClient.act("choose", { id = tale.id, path = key }) then
					if def.paths[key].leaves then
						officer = nil
					end
					read({ id = tale.id, title = tale.title, text = def.paths[key].text })
				end
			end)
		end
	else
		answer("Close the page", 20, function()
			read(nil)
		end)
	end
end

---------------------------------------------------------------------- the posts

local function postsPage(body: any)
	local page = require(Ships:WaitForChild("MusterClient")) :: any
	page.page(body, { column = column, scroller = scroller, wrap = wrap, render = render })
end

---------------------------------------------------------------------- the book

local PAGES: { [string]: (any) -> () } = { ship = shipPage, posts = postsPage, crew = crewPage, hold = holdPage, yard = yardPage, works = worksPage, log = logPage }

render = function()
	if not isOpen or not view then
		return
	end
	local old = book:FindFirstChild("Page")
	if old then
		old:Destroy()
	end
	local c, at = view.c, view.place.harbour
	local harbour = at and Data.Harbours[at]
	local page = frame(book, off(0, 0), UDim2.fromScale(1, 1), { Name = "Page" })
	UI.padding(page, 22, 26)
	UI.text("Eyebrow", view.crew and "Captain " .. view.crew or (harbour and harbour.name or view.place.pierName) or view.out and "At sea" or "Ashore", { Size = U(1, -260, 0, 16), Parent = page })
	UI.text("WindowTitle", c.ship and ShipConfig.hull(c.ship).name or "Your ship", { Position = off(0, 20), Size = U(1, -260, 0, 30), Parent = page })
	UI.text("Number", view.crew and "" or view.gold .. " g", { Position = U(1, -250, 0, 8), Size = off(190, 24), TextXAlignment = RIGHT, Parent = page })
	UI.button("X", CompanyClient.close, { Position = U(1, -44, 0, 0), Size = off(44, 38), Parent = page })
	if harbour then
		UI.text("Lede", harbour.line, { Position = off(0, 50), Size = U(1, 0, 0, 24), TextSize = 15, TextTruncate = Enum.TextTruncate.AtEnd, Parent = page })
	end
	local tabs = frame(page, off(0, 82), U(1, 0, 0, 42))
	UI.list(tabs, 6, ROW)
	for i, t in CFG.TABS do
		if view.crew and t[2] == "yard" then
			continue
		end
		local b, set = UI.tabButton(t[1], tabs)
		b.LayoutOrder, b.Size = i, off(98, 42)
		set(tab == t[2] and not tale)
		b.Activated:Connect(function()
			tab, tale, slot = t[2], nil, nil
			render()
		end)
	end
	UI.divider({ Position = off(0, 122), Parent = page })
	local body = frame(page, off(0, 140), U(1, 0, 1, -140))
	if tale then
		talePage(body)
	else
		PAGES[tab](body)
	end
	if UI.isGamepad() then
		UI.select(tabs:FindFirstChildWhichIsA("TextButton"))
	end
end

function CompanyClient.act(what: string, args: any?): boolean
	if busy or not remotes then
		return false
	end
	busy = true
	local ok, done, line, now = pcall(function()
		return remotes.Ask:InvokeServer(what, args)
	end)
	busy = false
	if not ok then
		UI.toast("Ship", "No answer", nil, "warn")
		return false
	end
	view = now or view
	if line then
		UI.toast("Ship", line, nil, not done and "warn" or nil)
	end
	if done and what == "launch" then
		CompanyClient.close()
	else
		render()
	end
	return done == true
end

-- Something the book shows has changed from another side: the posts.
function CompanyClient.refresh()
	if isOpen and tab == "posts" then
		render()
	end
end

function CompanyClient.isOpen(): boolean
	return isOpen
end

function CompanyClient.open(which: string?)
	if isOpen or not remotes then
		return
	end
	local ok, _, _, now = pcall(function()
		return remotes.Ask:InvokeServer("open")
	end)
	if not ok or not now then
		return
	end
	view, tab, tale, slot = now, which or tab, nil, nil
	if view.crew and tab == "yard" then
		tab = "ship"
	end
	isOpen = true
	gui.Enabled = true
	UI.setOverlay("ShipBook", true)
	dock.show()
	render()
end

function CompanyClient.close()
	if not isOpen then
		return
	end
	isOpen, tale = false, nil
	UI.setOverlay("ShipBook", false)
	UI.clearSelection()
	dock.hide()
	task.delay(UI.dur(UI.Motion.Panel), function()
		if not isOpen then
			gui.Enabled = false
			local old = book:FindFirstChild("Page")
			if old then
				old:Destroy()
			end
		end
	end)
end

---------------------------------------------------------------------- the plate at sea

-- Above the vitals, bottom left: how afraid they are and why, and what is left. Changes once a second at most.
local function buildHud()
	local root, screen = UI.screen("ShipCompany", 6)
	local plate = UI.panel({ Name = "Crew", AnchorPoint = V2(0, 1), Position = U(0, UI.Size.HudMargin, 1, -178), Size = off(286, 104), Parent = root }, { plate = true })
	UI.padding(plate, 12, 14)
	local word = UI.text("HudValue", "", { Size = U(0.5, 0, 0, 14), Position = U(0.5, 0, 0, 0), TextXAlignment = RIGHT, Parent = plate })
	UI.text("HudLabel", "Dread", { Size = U(0.5, 0, 0, 14), Parent = plate })
	local fear = UI.bar(C.InkSoft, 6, { Position = off(0, 19), Parent = plate })
	local why = UI.text("Small", "", { Size = U(1, 0, 0, 18), Position = off(0, 30), TextSize = 13, Parent = plate })
	local cells = {}
	for i, name in { "Hands", "Stores", "Oil", "Timber" } do
		local x = (i - 1) / 4
		UI.text("HudLabel", name, { Position = U(x, 0, 0, 54), Size = U(0.25, 0, 0, 12), Parent = plate })
		cells[i] = UI.text("Number", "", { Position = U(x, 0, 0, 66), Size = U(0.25, 0, 0, 16), Parent = plate })
	end
	screen.Enabled = false
	hud = { gui = screen, word = word, bar = fear, why = why, cells = cells }
end

-- Fear in the air, after dark: thicker mist for those aboard, held off by the lantern. It eases in and out by itself.
local function mood(dread: number?, lit: boolean)
	local fog, time = ReplicatedStorage:FindFirstChild("FogService"), ReplicatedStorage:FindFirstChild("WorldTime")
	if not fog or not time then
		return
	end
	local air = dread and Company.mood(dread, lit, (require(time) :: any).clock()) or nil
	if air then
		air.Color, air.Weight = UI.Sky and UI.Sky.Fog.Night or C.Fog, 1
	end
	(require(fog) :: any).setContribution("ShipDread", air)
end

local function onTick(dread: number, rate: number, why: string, hands: number, stores: number, oil: number, timber: number, canvas: number, lamp: boolean, mending: boolean, harbour: string?, most: number?, pier: string?, pierName: string?)
	if view then
		local c = view.c
		c.dread, c.hands, c.lamp = dread, hands, lamp
		c.hold.stores, c.hold.oil, c.hold.timber, c.hold.canvas = stores, oil, timber, canvas
		view.mending, view.rate, view.why, view.place.harbour = mending, rate, why, harbour
		view.place.pier, view.place.pierName = pier, pierName
	end
	hud.gui.Enabled = not isOpen
	mood(dread, lamp and oil > 0)
	local afraid = dread >= 50
	local band = 1
	for i, b in Data.Bands do
		if dread >= b.from then
			band = i
		end
	end
	hud.word.Text = Data.Bands[band].name .. (rate > 0.05 and "  \u{25B2}" or rate < -0.05 and dread > 0 and "  \u{25BC}" or "")
	hud.word.TextColor3 = afraid and C.Alarm or C.Ink
	hud.bar.fill.BackgroundColor3 = afraid and C.Alarm or C.InkSoft
	hud.bar.set(dread / 100)
	hud.why.Text = mending and "The hands are at repairs" or why
	local quarters = most or view and Company.quarters(view.c) or hands
	for i, n in { hands, stores, oil, timber } do
		hud.cells[i].Text = i == 1 and ("%d / %d"):format(hands, quarters) or tostring(n)
		hud.cells[i].TextColor3 = (i == 1 and hands < quarters / 2 or i == 2 and stores <= 3 or i == 3 and lamp and oil <= 2) and C.Alarm or C.Ink
	end
end

local on: { [string]: (...any) -> () } = {}
function on.State(now)
	view = now
	if now.crew and tab == "yard" then
		tab = "ship"
	end
	if not now.out then
		hud.gui.Enabled = false
		mood(nil, false)
	end
	render()
end
on.Tick = onTick
function on.Open()
	CompanyClient.open("ship")
end
function on.Say(title, text, warn)
	UI.toast("Ship", title, text, warn and "warn" or nil, 5)
end

function CompanyClient.start()
	if remotes then
		return
	end
	remotes = ReplicatedStorage:WaitForChild("CompanyRemotes")
	local beasts = ReplicatedStorage:FindFirstChild("Leviathans")
	local items = beasts and beasts:FindFirstChild("LeviathanItems")
	if items then
		local I = require(items) :: any
		Company.learn(I.Fittings, I.Items)
	end
	local root, screen = UI.screen("ShipBook", 14)
	gui = screen
	screen.Enabled = false
	book = UI.panel({ Name = "Book", Visible = false, Parent = root }, { frieze = false })
	dock = UI.dock(book, "left", CFG.Width, CFG.Height)
	buildHud()
	remotes.Tell.OnClientEvent:Connect(function(name, ...)
		local fn = on[name]
		if fn then
			fn(...)
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if isOpen and (input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB) then
			CompanyClient.close()
		end
	end)
end

return CompanyClient
