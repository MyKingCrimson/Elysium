-- Elysium: Ringbearers — mana, spells, skinning and creature animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts, named "SkillsClient".
--
--   The window (key J) is ProgressionClient's since [ElysiumProgression].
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
	ManaColor = Col.Mana,
	AnimRadius = 260,
}

-- the character menu's "Skills" button fires this; ProgressionClient opens the window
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

player:GetAttributeChangedSignal("CharacterName"):Connect(function()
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
