-- Elysium: Ringbearers — skills window, mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   J (printed letter) or the Skills button in the character menu (C): the Skills
--     window. Every skill's level, XP bar and current bonuses (Strength, Dexterity,
--     Magic Attunement, Hunting, plus Mining / Smithing / Crafting when present),
--     the skinning knife carried and the placeholder spells.
--   Z / X / V: Ember Bolt / Mend / Aegis (placeholder spells). The server picks
--     the target from where the camera looks.
--   XP popups, the mana bar, the skinning progress bar and spell effects.
--   Creature legs, necks and tails swing from their speed (CreatureModels.animate).
-- The server decides everything; this script draws it and asks.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local Skills = ReplicatedStorage:WaitForChild("Skills")
local D = require(Skills:WaitForChild("SkillData"))
local MODELS = require(Skills:WaitForChild("CreatureModels"))
local K = D.K
-- [ElysiumControls] a spell's key: by position (keyCode) when it has one, else by printed letter
local function spellKeyText(sp)
	if sp.keyCode then
		local ok, s = pcall(UserInputService.GetStringForKeyCode, UserInputService, sp.keyCode)
		if ok and type(s) == "string" and s ~= "" then return string.upper(s) end
	end
	return sp.key
end
local function spellKeyIs(input, sp)
	if sp.keyCode then return input.KeyCode == sp.keyCode end
	return UI.keyIs(input, sp.key)
end
local skillRemote = ReplicatedStorage:WaitForChild("SkillRemote", 60)
local skillEvent = ReplicatedStorage:WaitForChild("SkillEvent", 60)
local Col = UI.Color

local CFG = {
	OpenKey = "J",
	PanelSize = Vector2.new(980, 700),
	ManaColor = Col.Mana,
	-- a skill is told by its name, not a colour of its own: lines fill in ink-soft
	SkillColor = { Strength = Col.InkSoft, Dexterity = Col.InkSoft, Magic = Col.InkSoft, Hunting = Col.InkSoft },
	AnimRadius = 260,
}

local toggleHook = Instance.new("BindableEvent")
toggleHook.Name = "ToggleSkills"
toggleHook.Parent = script

local function playing() return player:GetAttribute("CharacterName") ~= nil end

---------------------------------------------------------------------------
-- HUD: mana, shield, spell keys, XP popups, skinning bar
---------------------------------------------------------------------------
local hudRoot = UI.screen("SkillsHUD", 5)
local hud = UI.new("Frame", {
	Name = "Magic", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118),
	Size = UDim2.fromOffset(300, 46), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
})
local manaBar = UI.new("Frame", { Size = UDim2.new(1, 0, 0, 6), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = hud })
UI.stroke(manaBar, Col.Line)
local manaFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = CFG.ManaColor, BorderSizePixel = 0, Parent = manaBar })
local shieldLabel = UI.text("Caption", "", { Position = UDim2.fromOffset(0, -18), Size = UDim2.new(1, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = Col.Tide, Parent = hud })
local spellRow = UI.new("Frame", { Position = UDim2.fromOffset(0, 12), Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, Parent = hud })
UI.list(spellRow, 8, Enum.FillDirection.Horizontal, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)
local spellTiles = {}
for i, id in ipairs(K.Spells.Order) do
	local sp = K.Spells[id]
	local tile = UI.new("Frame", { LayoutOrder = i, Size = UDim2.fromOffset(92, 28), BackgroundColor3 = Col.Panel2, BackgroundTransparency = 0.25, BorderSizePixel = 0, Parent = spellRow })
	UI.stroke(tile, Col.Line)
	UI.text("Caption", spellKeyText(sp) .. "  " .. sp.name, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = tile })
	local cd = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.Black, BackgroundTransparency = 0.45, BorderSizePixel = 0, Parent = tile })
	spellTiles[id] = { tile = tile, cd = cd, readyAt = 0, dur = sp.cooldown or 1 }
	if sp.via == "Magic" then
		-- run by MagicService (its key is bound by MagicClient): the tile follows the cooldown it publishes
		local name = "CD_" .. id
		local function follow()
			local at = player:GetAttribute(name)
			if typeof(at) ~= "number" then return end
			local left = at - workspace:GetServerTimeNow()
			spellTiles[id].readyAt = os.clock() + left
			spellTiles[id].dur = math.max(left, 0.1)
		end
		player:GetAttributeChangedSignal(name):Connect(follow)
		follow()
	end
end

local skinBack = UI.new("Frame", {
	AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.62, 0), Size = UDim2.fromOffset(260, 34),
	BackgroundColor3 = Col.Panel, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, Parent = hudRoot,
})
UI.stroke(skinBack, Col.Line)
local skinText = UI.text("Caption", "Skinning", { Position = UDim2.fromOffset(10, 2), Size = UDim2.new(1, -20, 0, 16), Parent = skinBack })
local skinTrack = UI.new("Frame", { Position = UDim2.fromOffset(10, 21), Size = UDim2.new(1, -20, 0, 5), BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = skinBack })
local skinFill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = skinTrack })
local skinning = nil -- { t0, dur }

local popY = 0
local function popup(text, color)
	popY = (popY + 1) % 4
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 500 + popY * 20), Size = UDim2.fromOffset(300, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or Col.Ink, Parent = hudRoot,
	})
	UI.halo(t)
	UI.tween(t, 1.8, { TextTransparency = 1 })
	Debris:AddItem(t, 1.9)
end

local function refreshHUD()
	local char = player.Character
	local mx = char and char:GetAttribute("MaxMana")
	hud.Visible = playing() and mx ~= nil and not UI.anyOverlay("SkillsHUD")
	if mx then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / mx, 0, 1), 1)
		local sh = char:GetAttribute("Shield")
		shieldLabel.Text = sh and ("Aegis  %d"):format(sh) or ""
	end
end

---------------------------------------------------------------------------
-- Skills window
---------------------------------------------------------------------------
local root, gui = UI.screen("ElysiumSkills", 33)
gui.Enabled = false
local dim = UI.new("TextButton", {
	AutoButtonColor = false, Text = "", Modal = true, BackgroundColor3 = Col.Bg, BackgroundTransparency = 1,
	BorderSizePixel = 0, Selectable = false, Size = UDim2.fromScale(1, 1), Parent = root,
})
local panel = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, UI.Size.HudMargin, 0.5, 0),
	Size = UDim2.fromOffset(CFG.PanelSize.X, CFG.PanelSize.Y), Parent = root,
})
local scale = UI.new("UIScale", { Parent = panel })
local function fit()
	local s = root.AbsoluteSize
	local ui = root:FindFirstChildOfClass("UIScale")
	local k = ui and ui.Scale or 1
	scale.Scale = math.min(1, (s.X / k - 24) / CFG.PanelSize.X, (s.Y / k - 24) / CFG.PanelSize.Y)
end
root:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
fit()
UI.text("Title", "Skills", { Position = UDim2.fromOffset(32, 22), Size = UDim2.fromOffset(300, 46), Parent = panel })
local sub = UI.text("Caption", "Levels 1-99 · bonuses grow with every level", { Position = UDim2.fromOffset(34, 68), Size = UDim2.fromOffset(600, 16), Parent = panel })
local closeBtn = UI.button("X", nil, { AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -28, 0, 26), Size = UDim2.fromOffset(44, 44), Parent = panel }, "ghost")
local body = UI.new("ScrollingFrame", {
	Position = UDim2.fromOffset(32, 96), Size = UDim2.new(1, -64, 1, -120), BackgroundTransparency = 1, BorderSizePixel = 0,
	ScrollBarThickness = 4, ScrollBarImageColor3 = Col.Line, CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, Parent = panel,
})
UI.list(body, 10, Enum.FillDirection.Vertical, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

local cards = {}
local function card(order, title, color)
	local c = UI.new("Frame", { LayoutOrder = order, Size = UDim2.new(1, -8, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = Col.Surface2, BorderSizePixel = 0, Parent = body })
	UI.stroke(c, Col.Line)
	UI.padding(c, 12, 16)
	local name = UI.text("Subheading", title, { Size = UDim2.new(0.6, 0, 0, 24), Parent = c })
	local lvl = UI.text("Heading", "1", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.4, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Col.Ink, Parent = c })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 3), BackgroundColor3 = Col.Bg, BorderSizePixel = 0, Parent = c })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.InkSoft, BorderSizePixel = 0, Parent = track })
	local xp = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 16), Parent = c })
	local lines = UI.text("Small", "", { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
		TextWrapped = true, TextYAlignment = Enum.TextYAlignment.Top, TextColor3 = Col.Muted, Parent = c })
	return { frame = c, lvl = lvl, fill = fill, xp = xp, lines = lines }
end
for i, skill in ipairs(K.Skills.Order) do cards[skill] = card(i, K.Skills.Names[skill], CFG.SkillColor[skill]) end
for i, skill in ipairs(K.Skills.Others) do cards[skill] = card(10 + i, skill) end
-- [ElysiumMastery] one card per weapon class, with the weapons of that class you have used
for i, class in ipairs(K.Skills.Weapons) do cards[class] = card(20 + i, K.Skills.Names[class]) end
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local GRADE_FROM = require(ReplicatedStorage:WaitForChild("AnimConfig")).Mastery.From
local function weaponLines(class, classLevel)
	local used = {}
	for weapon, of in pairs(K.Mastery.Class) do
		local xp = of == class and player:GetAttribute("WeaponXP_" .. weapon)
		if xp then
			local own = D.levelForXp("Weapon", xp)
			local all = D.mastery(own, classLevel)
			local look = all >= GRADE_FROM[3] and "master" or all >= GRADE_FROM[2] and ("adept, master at %d"):format(GRADE_FROM[3]) or ("adept at %d"):format(GRADE_FROM[2])
			table.insert(used, { own = own, text = ("%s: weapon level %d, mastery %d (%s)"):format(WEAPONS[weapon] and WEAPONS[weapon].Name or weapon, own, all, look) })
		end
	end
	if #used == 0 then return "Fight with one of these weapons to learn it." end
	table.sort(used, function(a, b) return a.own > b.own or (a.own == b.own and a.text < b.text) end)
	for i, u in ipairs(used) do used[i] = u.text end
	return table.concat(used, "\n")
end
local extra = card(30, "Hunting kit and spells", Col.Ink)
extra.lvl.Text = ""
extra.fill.Parent.Visible = false

local snap -- last snapshot from the server

local function fmt(n) return tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") end

local function refreshWindow()
	if not gui.Enabled then return end
	for _, skill in ipairs(K.Skills.Order) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP") or 0
		local p, l = D.progress(skill, xp)
		cdata.lvl.Text = tostring(l)
		cdata.fill.Size = UDim2.fromScale(p, 1)
		local nextXp = l < K.Skills.MaxLevel and D.xpForLevel(skill, l + 1) or nil
		cdata.xp.Text = nextXp and ("%s / %s XP  ·  %s to level %d"):format(fmt(xp), fmt(nextXp), fmt(nextXp - xp), l + 1) or (fmt(xp) .. " XP  ·  max level")
		local txt = {}
		for _, b in ipairs(D.bonusLines(skill, l)) do table.insert(txt, b.text) end
		if skill == "Hunting" then table.insert(txt, ("Levels %.1fx faster than combat skills"):format(K.Skills.Speed.Hunting or 1)) end
		cdata.lines.Text = table.concat(txt, "   ·   ")
	end
	for _, skill in ipairs(K.Skills.Others) do
		local cdata = cards[skill]
		local xp = player:GetAttribute(skill .. "XP")
		cdata.frame.Visible = xp ~= nil
		if xp then
			local p, l = D.progress(skill, xp)
			cdata.lvl.Text = tostring(l)
			cdata.fill.Size = UDim2.fromScale(p, 1)
			cdata.xp.Text = ("%s XP"):format(fmt(xp))
			cdata.lines.Text = ""
		end
	end
	for _, class in ipairs(K.Skills.Weapons) do -- [ElysiumMastery]
		local cdata = cards[class]
		local xp = player:GetAttribute(class .. "XP") or 0
		local p, l = D.progress(class, xp)
		cdata.lvl.Text = tostring(l)
		cdata.fill.Size = UDim2.fromScale(p, 1)
		cdata.xp.Text = l < K.Skills.MaxLevel and ("%s / %s XP"):format(fmt(xp), fmt(D.xpForLevel(class, l + 1))) or (fmt(xp) .. " XP  ·  max level")
		cdata.lines.Text = weaponLines(class, l)
	end
	local t = {}
	if snap and snap.knife then
		table.insert(t, ("Skinning knife: %s (tier %d), %.1f s per skin"):format(snap.knife.mat, snap.knife.tier, D.skinSeconds(snap.knife.tier)))
	else
		table.insert(t, "No skinning knife: forge one at an anvil (Smithing) to skin what you hunt.")
	end
	local char = player.Character
	local cost = char and char:GetAttribute("SkillSpellCost") or 1
	for _, id in ipairs(K.Spells.Order) do
		local sp = K.Spells[id]
		table.insert(t, ("[%s] %s: %d mana, %.1f s. %s"):format(spellKeyText(sp), sp.name, math.floor(sp.cost * cost + 0.5), sp.cooldown, sp.desc))
	end
	extra.xp.Text = ""
	extra.lines.Text = table.concat(t, "\n")
end

local function setOpen(on)
	if on and not playing() then return end
	gui.Enabled = on
	UI.setOverlay("ElysiumSkills", on)
	if on then
		task.spawn(function()
			local ok, s = pcall(skillRemote.InvokeServer, skillRemote, "snapshot")
			if ok and s then snap = s end
			refreshWindow()
		end)
		refreshWindow()
	end
	refreshHUD()
end
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)
dim.MouseButton1Click:Connect(function() setOpen(false) end)
-- opened from the character menu (C): drawn on top of it; closing returns there
toggleHook.Event:Connect(function() setOpen(not gui.Enabled) end)

for _, skill in ipairs(K.Skills.Order) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
for _, skill in ipairs(K.Skills.Others) do
	player:GetAttributeChangedSignal(skill .. "XP"):Connect(refreshWindow)
end
for _, class in ipairs(K.Skills.Weapons) do -- [ElysiumMastery]
	player:GetAttributeChangedSignal(class .. "XP"):Connect(refreshWindow)
end
for weapon in pairs(K.Mastery.Class) do
	player:GetAttributeChangedSignal("WeaponXP_" .. weapon):Connect(refreshWindow)
end
player:GetAttributeChangedSignal("CharacterName"):Connect(function()
	if not playing() then setOpen(false) end
	refreshHUD()
end)
UI.OverlayChanged:Connect(refreshHUD)

---------------------------------------------------------------------------
-- Input
---------------------------------------------------------------------------
local camera = workspace.CurrentCamera
local function cast(id)
	local tile = spellTiles[id]
	if not tile or os.clock() < tile.readyAt then return end
	-- a spell run by MagicService (Mend): MagicClient has its key, pad button and touch button
	if K.Spells[id].via then return end
	local look = (workspace.CurrentCamera or camera).CFrame.LookVector
	task.spawn(function()
		local ok, done = pcall(skillRemote.InvokeServer, skillRemote, "cast", id, look)
		if ok and done then
			tile.readyAt = os.clock() + K.Spells[id].cooldown
		end
	end)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed or UserInputService:GetFocusedTextBox() then return end
	if input.UserInputType ~= Enum.UserInputType.Keyboard then return end
	if UI.keyIs(input, CFG.OpenKey) then
		setOpen(not gui.Enabled)
		return
	end
	if input.KeyCode == Enum.KeyCode.Escape and gui.Enabled then
		setOpen(false)
		return
	end
	if not playing() or UI.anyOverlay() then return end
	for _, id in ipairs(K.Spells.Order) do
		if spellKeyIs(input, K.Spells[id]) then cast(id) return end
	end
end)

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SkillFX"
fxFolder.Parent = workspace

local function bolt(from, to)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(0.8, 0.8, 0.8)
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromHex("#ff8a3a")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.CFrame = CFrame.new(from)
	local fire = Instance.new("Fire")
	fire.Size = 3
	fire.Heat = 4
	fire.Parent = p
	local light = Instance.new("PointLight")
	light.Color = p.Color
	light.Range = 12
	light.Parent = p
	p.Parent = fxFolder
	local dist = (to - from).Magnitude
	local tw = game:GetService("TweenService"):Create(p, TweenInfo.new(math.clamp(dist / 120, 0.08, 0.5), Enum.EasingStyle.Linear), { CFrame = CFrame.new(to) })
	tw:Play()
	tw.Completed:Connect(function()
		fire.Enabled = false
		p.Transparency = 1
		Debris:AddItem(p, 1)
	end)
end

local function sparkle(model, color)
	local r = model and (model:FindFirstChild("HumanoidRootPart") or model.PrimaryPart)
	if not r then return end
	local a = Instance.new("Attachment")
	a.Parent = r
	local pe = Instance.new("ParticleEmitter")
	pe.Color = ColorSequence.new(color)
	pe.LightEmission = 1
	pe.Size = NumberSequence.new(0.35, 0)
	pe.Lifetime = NumberRange.new(0.6, 1)
	pe.Speed = NumberRange.new(2, 4)
	pe.SpreadAngle = Vector2.new(180, 180)
	pe.Rate = 0
	pe.Parent = a
	pe:Emit(30)
	Debris:AddItem(a, 1.5)
end

skillEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e)
	if kind == "XP" then
		-- a = skill, b = amount (SkillService batches them)
		local n = tonumber(b) or 0
		popup(("+%s %s"):format(n >= 10 and tostring(math.floor(n)) or ("%.1f"):format(n), K.Skills.Names[a] or tostring(a)), Col.InkSoft)
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered: the one gold thing on the HUD
		UI.toast("Level gained", ("%s %d"):format(K.Skills.Names[a] or a, b), nil, "hope")
	elseif kind == "Kill" then
		popup(("%s hunted"):format(a), Col.Ink)
	elseif kind == "SkinStart" then
		skinning = { t0 = os.clock(), dur = a }
		skinText.Text = "Skinning " .. tostring(b or "")
		skinBack.Visible = true
	elseif kind == "SkinEnd" then
		skinning = nil
		skinBack.Visible = false
		local why = ({ moved = "You moved: skinning stopped.", hit = "You were struck: skinning stopped.", taken = "Someone else took it first." })[a]
		if why then UI.toast("Skinning", why, nil, "warn") end
	elseif kind == "SkinDone" then
		skinning = nil
		skinBack.Visible = false
		for _, g in ipairs(a or {}) do
			local def = require(ReplicatedStorage:WaitForChild("ItemData")).Items[g.id]
			popup(("%d x %s"):format(g.n, def and def.name or g.id), Col.Ink)
		end
	elseif kind == "CastFX" then
		-- a = caster, b = spell, c = from, d = to, e = target
		if b == "EmberBolt" and typeof(c) == "Vector3" and typeof(d) == "Vector3" then
			bolt(c, d)
		elseif b == "Mend" then
			sparkle(e or a, Color3.fromHex("#9fe0a0"))
		elseif b == "Aegis" then
			sparkle(e or a, Color3.fromHex("#9fb4ff"))
		end
	end
end)

---------------------------------------------------------------------------
-- Per frame: HUD bars, spell cooldowns, shields, creatures
---------------------------------------------------------------------------
local animState = setmetatable({}, { __mode = "k" })
local bubbles = {} -- [char] = sphere
RunService.RenderStepped:Connect(function(dt)
	local t = os.clock()
	for _, tile in pairs(spellTiles) do
		local left = tile.readyAt - t
		tile.cd.Size = UDim2.fromScale(left > 0 and math.clamp(left / tile.dur, 0, 1) or 0, 1)
	end
	if skinning then
		skinFill.Size = UDim2.fromScale(math.clamp((t - skinning.t0) / skinning.dur, 0, 1), 1)
	end
	local char = player.Character
	if char and char:GetAttribute("MaxMana") then
		manaFill.Size = UDim2.fromScale(math.clamp((char:GetAttribute("Mana") or 0) / char:GetAttribute("MaxMana"), 0, 1), 1)
	end
	-- Aegis bubbles on every shielded character in view
	for _, p in ipairs(Players:GetPlayers()) do
		local ch = p.Character
		local r = ch and ch:FindFirstChild("HumanoidRootPart")
		local sh = ch and ch:GetAttribute("Shield")
		local b = ch and bubbles[ch]
		if sh and r then
			if not b then
				b = Instance.new("Part")
				b.Shape = Enum.PartType.Ball
				b.Size = Vector3.new(7, 7, 7)
				b.Material = Enum.Material.ForceField
				b.Color = Color3.fromHex("#9fb4ff")
				b.Anchored, b.CanCollide, b.CanQuery, b.CanTouch, b.CastShadow = true, false, false, false, false
				b.Parent = fxFolder
				bubbles[ch] = b
			end
			b.CFrame = r.CFrame
		elseif b then
			b:Destroy()
			bubbles[ch] = nil
		end
	end
	for ch, b in pairs(bubbles) do
		if not ch.Parent then b:Destroy() bubbles[ch] = nil end
	end
	-- creatures
	local cf = workspace:FindFirstChild("Creatures")
	local cam = workspace.CurrentCamera
	if cf and cam then
		local cp = cam.CFrame.Position
		for _, m in ipairs(cf:GetChildren()) do
			local r = m.PrimaryPart
			if r and (r.Position - cp).Magnitude < CFG.AnimRadius then
				local st = animState[m]
				if not st then st = {} animState[m] = st end
				MODELS.animate(m, st, dt)
			end
		end
	end
end)

local function watchChar(char)
	char:GetAttributeChangedSignal("Mana"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("Shield"):Connect(refreshHUD)
	char:GetAttributeChangedSignal("MaxMana"):Connect(refreshHUD)
	refreshHUD()
end
player.CharacterAdded:Connect(watchChar)
if player.Character then watchChar(player.Character) end
refreshHUD()
