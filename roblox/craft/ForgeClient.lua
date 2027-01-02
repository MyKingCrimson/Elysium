-- Elysium: Ringbearers — furnaces, anvils, jeweller's benches, supplier, forging minigame (client)
-- Put this LocalScript in StarterPlayerScripts, named "ForgeClient".
--
-- Opens when the server says a station prompt was used. Lists what can be
-- made here, then plays the forging minigame:
--   1 HEAT    hold (mouse / Space / R2 / the Bellows button) to pump the
--             bellows and keep the temperature inside the moving band
--   2 HAMMER  strike each mark as its ring closes (mouse/touch: click the
--             mark; keyboard/gamepad: Space / A strikes the current mark)
--   3 QUENCH  hold to lift the work, release when the needle is in the gilt zone
-- The client only records inputs; the server re-scores them and rolls the grade.
--
-- (crafting framework) Stations now open the shared recipe book (CraftBookClient).
-- This script keeps the supplier and plays the forging minigame for the book:
--   script.ForgeRun:Invoke(info, stationPart) -> raw inputs { presses, hits, release }
-- info = { seed, hits (0 = smelt: heat + quench), jewel, length } from CraftBegin.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ANIM = require(Craft:WaitForChild("CraftAnim"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local ITEMS = require(ReplicatedStorage:WaitForChild("ItemData"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")

local root = UI.screen("CraftForge", 12)
local inv = { bag = {}, bar = {} }
ReplicatedStorage:WaitForChild("InventoryRemote").OnClientEvent:Connect(function(kind, data)
	if kind == "Sync" and type(data) == "table" then inv = data end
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

-- news goes to the shared toast stack on the right edge
local function notice(text, color)
	UI.toast("Forge", text, nil, color == UI.Color.Danger and "warn" or nil)
end

---------------------------------------------------------------------------
-- Window
---------------------------------------------------------------------------
local win = UI.panel({ Name = "Station", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0), Size = UDim2.fromOffset(760, 560), Visible = false, Parent = root })
UI.padding(win, 18, 22)
local title = UI.text("Title", "Anvil", { Size = UDim2.new(1, -120, 0, 44), Parent = win })
local sub = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 16), Parent = win })
local closeBtn = UI.button("Close", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(110, 34), Parent = win })
local tabs = UI.new("Frame", { Position = UDim2.fromOffset(0, 70), Size = UDim2.new(1, 0, 0, 32), BackgroundTransparency = 1, Parent = win })
UI.list(tabs, 6, Enum.FillDirection.Horizontal)
local listFrame = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(0, 110), Size = UDim2.new(0.5, -8, 1, -110), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = UI.Color.LineHi, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), Parent = win,
})
UI.list(listFrame, 4)
local detail = UI.new("Frame", { Position = UDim2.new(0.5, 8, 0, 110), Size = UDim2.new(0.5, -8, 1, -110), BackgroundTransparency = 1, Parent = win })

local current = { part = nil, kind = nil }
local function close()
	win.Visible = false
	UI.setOverlay("CraftForge", false)
	current.part = nil
end
closeBtn.Activated:Connect(close)

local function clear(f)
	for _, c in ipairs(f:GetChildren()) do
		if c:IsA("GuiObject") then c:Destroy() end
	end
end

local function row(text, rightText, onClick, ok)
	local b = UI.new("TextButton", {
		AutoButtonColor = false, Size = UDim2.new(1, -6, 0, 34), BackgroundColor3 = UI.Color.Panel2, BackgroundTransparency = 0.2,
		BorderSizePixel = 0, Text = "", Parent = listFrame,
	})
	UI.corner(b)
	UI.stroke(b, UI.Color.Line)
	UI.selectable(b)
	UI.text("Body", text, { Position = UDim2.fromOffset(10, 0), Size = UDim2.new(0.72, -10, 1, 0), TextColor3 = ok == false and UI.Color.Muted or UI.Color.Ink, TextTruncate = Enum.TextTruncate.AtEnd, Parent = b })
	UI.text("Small", rightText or "", { Position = UDim2.new(0.72, 0, 0, 0), Size = UDim2.new(0.28, -10, 1, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.Color.Muted, Parent = b })
	b.Activated:Connect(onClick)
	return b
end

local function inputsText(inputs)
	local lines, okAll = {}, true
	for id, n in pairs(inputs) do
		local h = have(id)
		local def = D.get(id)
		local ok = h >= n
		okAll = okAll and ok
		table.insert(lines, ("<font color=\"%s\">%s  %d/%d</font>"):format(ok and "#7c9c84" or "#d0533f", def and def.name or id, h, n))
	end
	table.sort(lines)
	return table.concat(lines, "\n"), okAll
end

local function statsText(stats)
	local out = {}
	for _, k in ipairs({ "Damage", "Armor", "Poise", "Ward", "Health", "Resolve", "Speed", "Durability", "Magic" }) do
		if stats[k] and stats[k] ~= 0 then table.insert(out, ("%s %s"):format(k == "Armor" and "Armour" or k, tostring(stats[k]))) end
	end
	return table.concat(out, " · ")
end

---------------------------------------------------------------------------
-- Furnaces
---------------------------------------------------------------------------
local function showSmelt()
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local ids = {}
	for barId in pairs(C.Smithing.Smelt) do table.insert(ids, barId) end
	table.sort(ids, function(a, b) return C.Smithing.Smelt[a].lvl < C.Smithing.Smelt[b].lvl end)
	local lvl = level("Smithing")
	for _, barId in ipairs(ids) do
		local r = C.Smithing.Smelt[barId]
		local ok = (not r.station or r.station == current.kind) and not r.disabled
		local name = (C.Materials[barId] and C.Materials[barId].name or barId) .. " Bar"
		local right = r.disabled and "not yet" or (r.station and r.station ~= current.kind and (C.Smithing.Stations[r.station] and C.Smithing.Stations[r.station].name or "elsewhere")) or ("lvl " .. r.lvl)
		row(name, right, function()
			clear(detail)
			UI.text("Heading", name, { Size = UDim2.new(1, 0, 0, 34), Parent = detail })
			local txt, okAll = inputsText(r.inputs)
			UI.text("Body", txt, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 80), TextYAlignment = Enum.TextYAlignment.Top, TextWrapped = true, Parent = detail })
			UI.text("Small", ("Smithing %d · %d xp per bar%s"):format(r.lvl, r.xp, r.residue and (" · %d%% Iron Residue"):format(C.Smithing.IronResidueChance * 100) or ""),
				{ Position = UDim2.fromOffset(0, 124), Size = UDim2.new(1, 0, 0, 18), TextColor3 = lvl >= r.lvl and UI.Color.Muted or UI.Color.Danger, Parent = detail })
			if r.note then UI.text("Small", r.note, { Position = UDim2.fromOffset(0, 144), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, TextColor3 = UI.Color.Danger, Parent = detail }) end
			local y = 190
			for i, q in ipairs({ 1, 5, 14, 28 }) do
				UI.button(("Smelt %d"):format(q), function()
					local okR, msg = craftRemote:InvokeServer("Smelt", current.part, barId, q)
					if not okR then notice(msg or "That cannot be smelted.", UI.Color.Danger) else notice("Smelting") end
				end, { Position = UDim2.fromOffset(((i - 1) % 2) * 170, y + math.floor((i - 1) / 2) * 44), Size = UDim2.fromOffset(160, 36), Parent = detail }, i == 1 and "primary" or "ghost")
			end
			UI.button("Stop", function() craftRemote:InvokeServer("StopSmelt") end, { Position = UDim2.fromOffset(0, y + 96), Size = UDim2.fromOffset(160, 36), Parent = detail })
		end, ok and lvl >= r.lvl)
	end
end

---------------------------------------------------------------------------
-- Anvil / jeweller's bench
---------------------------------------------------------------------------
local CATS = {
	Anvil = { { "Tools", { "Pickaxe", "Hammer", "Hatchet" } }, { "Weapons", { "Dagger", "Sword", "Mace", "Spear", "Battleaxe", "Rapier", "Sabre", "Longsword", "Katana", "Greatsword" } },
		{ "Armour", { "Helm", "Cuirass", "Gauntlets", "Greaves", "Sabatons" } }, { "Duelist armour", { "DexHelm", "DexCuirass", "DexBracers", "DexGreaves", "DexBoots" } },
		{ "Spellward armour", { "ArcaneCrown", "ArcaneRobe", "ArcaneCuffs", "ArcaneLeggings", "ArcaneShoes" } }, { "Ammo", { "Arrowheads" } } },
	Jeweller = { { "Rings", { "Ring" } }, { "Amulets", { "Amulet" } }, { "Cut gems", { "Gem" } } },
}

local startForge -- defined below

local function showRecipe(typeId, matId, gemId)
	clear(detail)
	local T = C.Smithing.Types[typeId]
	local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId, gemId)
	local inputs, out = D.forgeInputs(typeId, matId, gemId)
	local name = T.cut and C.Materials[matId].name or (C.Materials[matId].name .. " " .. T.name .. (gemId and (" with " .. C.Materials[gemId].name) or ""))
	UI.text("Heading", name .. (out > 1 and (" x" .. out) or ""), { Size = UDim2.new(1, 0, 0, 34), TextWrapped = true, Parent = detail })
	local txt = inputsText(inputs)
	UI.text("Body", txt, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 90), TextYAlignment = Enum.TextYAlignment.Top, Parent = detail })
	local my = level("Smithing")
	UI.text("Small", ("Smithing %d · %d hammer strikes · %d xp"):format(lvl, T.hits, T.cut and math.floor(C.Ores[matId].xp * 0.6) or D.forgeXP(typeId, matId, gemId)),
		{ Position = UDim2.fromOffset(0, 134), Size = UDim2.new(1, 0, 0, 18), TextColor3 = my >= lvl and UI.Color.Muted or UI.Color.Danger, Parent = detail })
	if not T.cut then
		local s = D.stats(typeId, matId, gemId, "Common")
		UI.text("Small", "Common: " .. statsText(s), { Position = UDim2.fromOffset(0, 156), Size = UDim2.new(1, 0, 0, 36), TextWrapped = true, Parent = detail })
		UI.text("Caption", "Grade: Poor x0.85 · Common x1 · Fine x1.1 · Superior x1.25 · Masterwork x1.4 · Mythic x1.6", { Position = UDim2.fromOffset(0, 196), Size = UDim2.new(1, 0, 0, 30), TextWrapped = true, Parent = detail })
	end
	if T.note then UI.text("Small", T.note, { Position = UDim2.fromOffset(0, 230), Size = UDim2.new(1, 0, 0, 18), TextColor3 = UI.Color.Danger, Parent = detail }) end
	if T.gems then
		local gy = 256
		UI.text("Caption", "Set a gem (optional)", { Position = UDim2.fromOffset(0, gy), Size = UDim2.new(1, 0, 0, 14), Parent = detail })
		local opts = { { "None", nil } }
		for _, g in ipairs({ "Amethyst", "Sapphire", "Emerald", "Ruby", "Diamond" }) do table.insert(opts, { g, g }) end
		for i, o in ipairs(opts) do
			local b = UI.button(o[1], function() showRecipe(typeId, matId, o[2]) end,
				{ Position = UDim2.fromOffset(((i - 1) % 3) * 118, gy + 18 + math.floor((i - 1) / 3) * 38), Size = UDim2.fromOffset(112, 32), Parent = detail })
			if o[2] == gemId then UI.stroke(b, UI.Color.Accent, 2) end
		end
	end
	UI.button(T.cut and "Cut" or "Forge", function() startForge(typeId, matId, gemId) end,
		{ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.fromOffset(200, 40), Parent = detail }, "primary")
end

local function showForge(kind)
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local cats = CATS[kind]
	local function showCat(i)
		clear(listFrame)
		local my = level("Smithing")
		local entries = {}
		for _, typeId in ipairs(cats[i][2]) do
			local T = C.Smithing.Types[typeId]
			for _, matId in ipairs(T.metals) do
				local lvl = T.cut and C.Materials[matId].smith or D.recipeLevel(typeId, matId)
				table.insert(entries, { typeId = typeId, matId = matId, lvl = lvl, T = T })
			end
		end
		table.sort(entries, function(a, b) if a.lvl ~= b.lvl then return a.lvl < b.lvl end return a.typeId < b.typeId end)
		for _, e in ipairs(entries) do
			local name = e.T.cut and ("Cut " .. C.Materials[e.matId].name) or (C.Materials[e.matId].name .. " " .. e.T.name)
			row(name, "lvl " .. e.lvl, function() showRecipe(e.typeId, e.matId, nil) end, my >= e.lvl)
		end
	end
	for i, cat in ipairs(cats) do
		UI.button(cat[1], function() showCat(i) end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = i, Parent = tabs })
	end
	if kind == "Anvil" then
		UI.button("Repair", function()
			local okQ, cost = craftRemote:InvokeServer("RepairQuote")
			if not okQ or (cost or 0) <= 0 then notice("Nothing needs repair.") return end
			local okR, res = craftRemote:InvokeServer("Repair", current.part)
			if okR then notice(("Repaired for %d g."):format(res), UI.Color.Accent) else notice(res or "That cannot be repaired.", UI.Color.Danger) end
		end, { Size = UDim2.fromOffset(130, 30), LayoutOrder = 99, Parent = tabs }, "primary")
	end
	showCat(1)
end

---------------------------------------------------------------------------
-- Supplier (placeholder components)
---------------------------------------------------------------------------
local function showSupplier()
	clear(tabs)
	clear(listFrame)
	clear(detail)
	local ids = {}
	for id in pairs(C.SupplierTools or {}) do table.insert(ids, id) end
	for id in pairs(C.Components) do table.insert(ids, id) end
	table.sort(ids, function(a, b)
		local ta, tb = C.SupplierTools[a] ~= nil, C.SupplierTools[b] ~= nil
		if ta ~= tb then return ta end
		return a < b
	end)
	for _, id in ipairs(ids) do
		local comp = C.Components[id]
		if not comp then
			local def = D.get(id)
			comp = { name = def and def.name or id, price = C.SupplierTools[id], note = "a starter tool: better pickaxes are forged at an anvil" }
		end
		row(comp.name, ("%d gold"):format(comp.price), function()
			clear(detail)
			UI.text("Heading", comp.name, { Size = UDim2.new(1, 0, 0, 34), Parent = detail })
			local isTool = C.SupplierTools[id] ~= nil
			local blurb = isTool and ("A starter tool. Better pickaxes are forged at an anvil. You have " .. have(id) .. ".")
				or ("Placeholder until " .. comp.note:gsub(" %(not built yet%)", "") .. " exists. You have " .. have("Comp_" .. id) .. ".")
			UI.text("Small", blurb, { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 40), TextWrapped = true, Parent = detail })
			for i, q in ipairs(isTool and { 1 } or { 1, 10 }) do
				UI.button(("Buy %d (%d gold)"):format(q, q * comp.price), function()
					local okB, msg = craftRemote:InvokeServer("BuyComp", current.part, id, q)
					if okB then notice(("Bought %d %s."):format(q, comp.name)) else notice(msg or "That cannot be bought.", UI.Color.Danger) end
				end, { Position = UDim2.fromOffset((i - 1) * 180, 96), Size = UDim2.fromOffset(170, 36), Parent = detail }, i == 1 and "primary" or "ghost")
			end
		end)
	end
end

local function open(part, kind)
	current.part, current.kind = part, kind
	local st = C.Smithing.Stations[kind]
	title.Text = kind == "Supplier" and "Smithy supplier" or (st and st.name or kind)
	sub.Text = string.upper(("Smithing %d · %d gold"):format(level("Smithing"), player:GetAttribute("Gold") or 0))
	win.Visible = true
	UI.setOverlay("CraftForge", true)
	if kind == "Supplier" then showSupplier()
	elseif st and st.does == "smelt" then showSmelt()
	elseif st and st.does == "forge" then showForge("Anvil")
	elseif st and st.does == "jewel" then showForge("Jeweller") end
end

---------------------------------------------------------------------------
-- Forging minigame
---------------------------------------------------------------------------
local game_ = UI.panel({ Name = "Forging", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -130), Size = UDim2.fromOffset(640, 190), Visible = false, Parent = root })
UI.padding(game_, 14, 18)
local gTitle = UI.text("Heading", "Heat", { Size = UDim2.new(1, 0, 0, 30), Parent = game_ })
local gHint = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 32), Size = UDim2.new(1, 0, 0, 14), Parent = game_ })
local gField = UI.new("Frame", { Position = UDim2.fromOffset(0, 60), Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = game_ })
UI.corner(gField)
UI.stroke(gField, UI.Color.Line)
local band = UI.new("Frame", { Size = UDim2.new(0.2, 0, 1, 0), BackgroundColor3 = UI.Color.Alarm, BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = gField })
local needle = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0), Size = UDim2.new(0, 4, 1, 0), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = gField })
local marksFrame = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = gField })
local gScore = UI.text("Small", "", { Position = UDim2.fromOffset(0, 128), Size = UDim2.new(1, 0, 0, 18), Parent = game_ })
local bellowsBtn = UI.button("Bellows", nil, { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.fromOffset(150, 34), Parent = game_ }, "primary")

local run = nil -- { plan, t0, presses, hits, release, holding, downAt, part, beatIdx }
local bindKeys -- set below

local function runT() return run and (os.clock() - run.t0) or 0 end

local function workPiece(part)
	-- the glowing metal on the anvil (local only)
	local p = Instance.new("Part")
	p.Name = "WorkPiece"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = Vector3.new(0.5, 0.25, 1.6)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#7a3a1a")
	p.CFrame = part.CFrame * CFrame.new(0, part.Size.Y / 2 + 0.15, 0)
	p.Parent = workspace
	return p
end

local function sparks(at, n)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#ffb347"))
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.2, 0.45)
	e.Speed = NumberRange.new(8, 16)
	e.SpreadAngle = Vector2.new(80, 80)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Size = NumberSequence.new(0.18, 0)
	e.Rate = 0
	e.Parent = a
	e:Emit(n or 14)
	Debris:AddItem(a, 1)
end

local function snd(id, speed, parent)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = 0.45
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 3)
end

local function phaseOf(t)
	local p = run.plan
	if p.heat and t < p.heat.t1 then return "heat" end
	if p.quench and (t >= p.quench.t0 - 0.4 or #p.beats == 0) then return "quench" end
	return "hammer"
end

local function press(down)
	if not run then return end
	local t = runT()
	local ph = phaseOf(t)
	if ph == "heat" then
		if down and not run.holding then
			run.holding, run.downAt = true, t
		elseif not down and run.holding then
			run.holding = false
			table.insert(run.presses, { run.downAt, t })
		end
		ANIM.localPhase("heat", down)
	elseif ph == "quench" then
		if down then
			run.lifted = true
			ANIM.localPhase("quench", false)
		elseif run.lifted and not run.release and t >= run.plan.quench.t0 then
			run.release = t
			ANIM.localPhase("quench", true)
			snd(C.Sounds.Quench, 1, run.piece)
			local q = D.quenchScore(run.plan, t)
			gScore.Text = q >= 0.99 and "PERFECT QUENCH" or (q > 0.2 and "Good quench" or "The quench was off")
		end
	end
end

local function strike(x)
	if not run then return end
	local t = runT()
	if phaseOf(t) ~= "hammer" then return end
	-- keyboard / gamepad strike at the mark that is due
	if not x then
		local best, bd
		for _, b in ipairs(run.plan.beats) do
			local d = math.abs(b.t - t)
			if not bd or d < bd then best, bd = b, d end
		end
		x = best and best.x or 0.5
	end
	table.insert(run.hits, { t, x })
	ANIM.tap()
	if run.part then sparks(run.part.Position + Vector3.new(0, run.part.Size.Y / 2 + 0.3, 0), 16) end
	snd(C.Sounds.Hammer, 1.6 + math.random() * 0.2, run.piece)
	local sc, marks = D.hammerScore(run.plan, run.hits)
	local last = 0
	for i, m in ipairs(marks) do if m ~= "miss" or run.plan.beats[i].t < t + 0.2 then last = i end end
	local m = marks[last] or "miss"
	gScore.Text = string.upper(m)
	gScore.TextColor3 = m == "perfect" and UI.Color.Ink or (m == "good" and UI.Color.InkSoft or UI.Color.Alarm)
end

local function finish()
	if not run then return end
	local r = run
	run = nil
	bindKeys(false)
	game_.Visible = false
	UI.setOverlay("CraftForgeGame", false)
	if r.holding then table.insert(r.presses, { r.downAt, os.clock() - r.t0 }) end
	if r.piece then r.piece:Destroy() end
	ANIM.localPhase(nil, nil)
	if r.onDone then -- the recipe book plays this run: hand back the raw inputs
		r.onDone({ presses = r.presses, hits = r.hits, release = r.release })
		return
	end
	local ok, res = craftRemote:InvokeServer("ForgeFinish", { presses = r.presses, hits = r.hits, release = r.release })
	if ok and type(res) == "table" then
		local def = D.get(res.id)
		local gradeColor = res.grade and Color3.fromHex(C.Smithing.Grades[res.grade].color) or UI.Color.Ink
		notice(("%s%s  (score %d)"):format(def and def.name or res.id, res.count > 1 and (" x" .. res.count) or "", res.score), gradeColor)
	else
		notice(res or "The work was spoiled.", UI.Color.Danger)
	end
	if current.part then open(current.part, current.kind) end
end

local function playRun(info, part, onDone)
	local plan = D.forgePlan(info.seed, info.hits, info.jewel)
	run = { plan = plan, t0 = os.clock(), presses = {}, hits = {}, holding = false, part = part, piece = part and workPiece(part), onDone = onDone }
	game_.Visible = true
	UI.setOverlay("CraftForgeGame", true)
	bindKeys(true)
	clear(marksFrame)
	run.markUI = {}
	for i, b in ipairs(plan.beats) do
		local mk = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(b.x, 0.5), Size = UDim2.fromOffset(18, 18), Active = false,
			BackgroundColor3 = UI.Color.Accent, BorderSizePixel = 0, Visible = false, Parent = marksFrame })
		UI.corner(mk, 9)
		local ring = UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(60, 60), BackgroundTransparency = 1, Parent = mk })
		UI.corner(ring, 30)
		UI.stroke(ring, UI.Color.AccentHi, 2)
		run.markUI[i] = { mk = mk, ring = ring }
	end
end

startForge = function(typeId, matId, gemId)
	local ok, info = craftRemote:InvokeServer("ForgeBegin", current.part, typeId, matId, gemId)
	if not ok then notice(info or "That cannot be forged.", UI.Color.Danger) return end
	win.Visible = false
	UI.setOverlay("CraftForge", false)
	playRun(info, current.part, nil)
end

-- the recipe book asks for a forging run and waits for its raw inputs
local forgeRun = Instance.new("BindableFunction")
forgeRun.Name = "ForgeRun"
forgeRun.OnInvoke = function(info, part)
	if run then return nil end
	local result
	local doneEv = Instance.new("BindableEvent")
	playRun(info, part, function(inputs)
		result = inputs
		doneEv:Fire()
	end)
	doneEv.Event:Wait()
	doneEv:Destroy()
	return result
end
forgeRun.Parent = script

-- mouse / touch on the field: a strike at that x
gField.InputBegan:Connect(function(input)
	if not run then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		local t = runT()
		local ph = phaseOf(t)
		if ph == "hammer" then
			local x = (input.Position.X - gField.AbsolutePosition.X) / math.max(1, gField.AbsoluteSize.X)
			strike(math.clamp(x, 0, 1))
		else
			press(true)
		end
	end
end)
gField.InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then press(false) end
end)
bellowsBtn.MouseButton1Down:Connect(function() press(true) end)
bellowsBtn.MouseButton1Up:Connect(function() press(false) end)

-- Space / A / R2 drive the minigame (and do not jump while it runs)
local ContextActionService = game:GetService("ContextActionService")
bindKeys = function(on)
	if not on then
		ContextActionService:UnbindAction("ForgeInput")
		return
	end
	ContextActionService:BindActionAtPriority("ForgeInput", function(_, state)
		if not run then return Enum.ContextActionResult.Pass end
		if state == Enum.UserInputState.Begin then
			if phaseOf(runT()) == "hammer" then strike(nil) else press(true) end
		elseif state == Enum.UserInputState.End then
			press(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value + 60, Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
end

RunService.RenderStepped:Connect(function()
	if not run then return end
	local t = runT()
	local p = run.plan
	local ph = phaseOf(t)
	bellowsBtn.Visible = ph ~= "hammer"
	bellowsBtn.Label.Text = ph == "heat" and "BELLOWS" or "LIFT / RELEASE"
	if ph == "heat" then
		gTitle.Text = "1 · Heat"
		gHint.Text = string.upper("Hold to pump the bellows: keep the glow in the band")
		local c = D.heatBand(p, t)
		local w = C.Smithing.Minigame.Heat.BandWidth
		band.Visible = true
		band.Position = UDim2.fromScale(c - w / 2, 0)
		band.Size = UDim2.fromScale(w, 1)
		local presses = table.clone(run.presses)
		if run.holding then table.insert(presses, { run.downAt, t + 1 }) end
		local temp = D.heatTemp(p, presses, t)
		needle.Visible = true
		needle.Position = UDim2.fromScale(temp, 0)
		local inside = math.abs(temp - c) <= w / 2
		needle.BackgroundColor3 = inside and UI.Color.Ink or UI.Color.InkSoft
		if run.piece then run.piece.Color = Color3.fromHex("#5a2a10"):Lerp(Color3.fromHex("#ffd27a"), temp) end
		for _, m in pairs(run.markUI) do m.mk.Visible = false end
	elseif ph == "hammer" then
		gTitle.Text = p.jewel and "Set the stones" or "2 · Hammer"
		gHint.Text = string.upper(UI.isGamepad() and "A strikes as each ring closes" or (UI.isTouch() and "Tap each mark as its ring closes" or "Click each mark as its ring closes (or Space)"))
		band.Visible = false
		needle.Visible = false
		for i, b in ipairs(p.beats) do
			local m = run.markUI[i]
			local dt = b.t - t
			m.mk.Visible = dt < 1.2 and dt > -0.35
			if m.mk.Visible then
				local s = math.clamp(dt / 1.2, 0, 1)
				m.ring.Size = UDim2.fromOffset(18 + s * 70, 18 + s * 70)
			end
		end
	else
		gTitle.Text = "3 · Quench"
		gHint.Text = string.upper("Hold to lift, release in the gilt zone")
		for _, m in pairs(run.markUI) do m.mk.Visible = false end
		local q = p.quench
		local wq = C.Smithing.Minigame.Quench.Window
		band.Visible = true
		band.Position = UDim2.fromScale(q.target - wq / 2, 0)
		band.Size = UDim2.fromScale(wq, 1)
		local pos = math.clamp((t - q.t0) / q.sweep, 0, 1)
		needle.Visible = true
		needle.Position = UDim2.fromScale(pos, 0)
		if run.piece then run.piece.Color = Color3.fromHex("#ffd27a"):Lerp(Color3.fromHex("#3a3c3f"), run.release and 1 or pos * 0.3) end
	end
	if t > p.length + 0.25 then finish() end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b)
	if kind == "OpenStation" then
		-- the shared recipe book (CraftBookClient) opens stations now
		if not script.Parent:FindFirstChild("CraftBookClient") then open(a, b) end
	elseif kind == "OpenSupplier" then open(a, "Supplier")
	elseif kind == "Smelted" then
		if win.Visible and current.kind and C.Smithing.Stations[current.kind] and C.Smithing.Stations[current.kind].does == "smelt" then
			sub.Text = string.upper(("Smelted %d %s bars"):format(b, C.Materials[a] and C.Materials[a].name or a))
		end
		local f = current.part
		if f then sparks(f.Position + Vector3.new(0, 1, 0), 6) end
	elseif kind == "SmeltDone" then
		notice(("Smelted %d %s bar%s."):format(b, C.Materials[a] and C.Materials[a].name or a, b == 1 and "" or "s"))
	end
end)

-- walk away: close
RunService.Heartbeat:Connect(function()
	if win.Visible and current.part then
		local r = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if not r or (r.Position - current.part.Position).Magnitude > 16 then close() end
	end
end)
UserInputService.InputBegan:Connect(function(input, processed)
	if win.Visible and (input.KeyCode == Enum.KeyCode.ButtonB or (input.KeyCode == Enum.KeyCode.Escape)) then close() end
end)
