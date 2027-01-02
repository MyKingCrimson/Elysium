-- Elysium: Ringbearers — mining input, vein visuals, skills HUD (client)
-- Put this LocalScript in StarterPlayerScripts, named "CraftClient".
--
-- Renders only: the server decides every roll and reward.
--   * your own copy of each vein: cracks in 3 stages, crumble, regrow
--     (depletion is per player), and a subtle glint so ores can be found
--   * static veins: click once (or the prompt) and the server swings for you
--   * active veins: strike the glowing soft spot. Mouse: click. Touch: tap.
--     Gamepad: steer the reticle with the left stick, R2 / A to strike,
--     B to stop. Each spot hit: flash, a chunk flies off, light camera
--     shake, and the pitch rises with the combo.
--   * HUD: gold, Mining and Smithing levels with xp bars, xp drops.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local player = Players.LocalPlayer
local Craft = ReplicatedStorage:WaitForChild("Craft")
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local ANIM = require(Craft:WaitForChild("CraftAnim"))
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))
local craftEvent = ReplicatedStorage:WaitForChild("CraftEvent")
local craftRemote = ReplicatedStorage:WaitForChild("CraftRemote")
local VeinLook = require(ReplicatedStorage:WaitForChild("VeinLook")) -- [Workplaces] modelled veins break in stages

local function serverNow() return workspace:GetServerTimeNow() end
local caveFade -- set in the caves section below

---------------------------------------------------------------------------
-- Sounds (stand-ins until real assets are uploaded: see CraftConfig.Sounds)
---------------------------------------------------------------------------
local function sound(id, parent, speed, volume)
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.5
	s.RollOffMaxDistance = 80
	s.Parent = parent or workspace
	s:Play()
	Debris:AddItem(s, 3)
	return s
end

---------------------------------------------------------------------------
-- Vein visuals (local copy per player)
---------------------------------------------------------------------------
local veinState = {} -- [vein] = { stage, cracks = {}, hidden, orig = { [part] = {size, transp, cf} } }

local function vs(vein)
	local s = veinState[vein]
	if not s then
		s = { stage = 0, cracks = {}, hidden = false, orig = {} }
		for _, p in ipairs(vein:GetDescendants()) do
			if p:IsA("BasePart") and p:GetAttribute("Piece") == nil then s.orig[p] = { size = p.Size, tr = p.Transparency, cf = p.CFrame, color = p.Color } end
		end
		veinState[vein] = s
	end
	return s
end

local function setStage(vein, stage)
	local s = vs(vein)
	local rock = vein.PrimaryPart
	if not rock then return end
	stage = math.clamp(stage, 0, 3)
	if stage == s.stage then return end
	s.stage = stage
	if VeinLook.owns(vein) then VeinLook.stage(vein, stage) return end -- [Workplaces]
	for _, c in ipairs(s.cracks) do c:Destroy() end
	s.cracks = {}
	local rng = Random.new(#vein:GetAttribute("VeinId") * 13)
	local h = rock.Size / 2
	for i = 1, stage * 3 do
		local face = rng:NextInteger(1, 4)
		local x = (rng:NextNumber() - 0.5) * rock.Size.X * 0.8
		local y = (rng:NextNumber() - 0.3) * rock.Size.Y * 0.7
		local z = (rng:NextNumber() - 0.5) * rock.Size.Z * 0.8
		local lp = (face == 1 and Vector3.new(h.X + 0.02, y, z)) or (face == 2 and Vector3.new(-h.X - 0.02, y, z))
			or (face == 3 and Vector3.new(x, y, h.Z + 0.02)) or Vector3.new(x, y, -h.Z - 0.02)
		local crack = Instance.new("Part")
		crack.Name = "Crack"
		crack.Anchored = true
		crack.CanCollide = false
		crack.CanQuery = false
		crack.Color = Color3.fromHex("#120f0d")
		crack.Material = Enum.Material.SmoothPlastic
		crack.Size = Vector3.new(0.08, 0.6 + rng:NextNumber() * 1.2 * stage / 2, 0.08)
		crack.CFrame = rock.CFrame * CFrame.new(lp) * CFrame.Angles(0, 0, rng:NextNumber() * 2 - 1)
		crack.Parent = vein
		table.insert(s.cracks, crack)
	end
	rock.Color = s.orig[rock] and s.orig[rock].color:Lerp(Color3.new(0, 0, 0), stage * 0.08) or rock.Color
end

local function setHidden(vein, hidden)
	local s = vs(vein)
	s.hidden = hidden
	if hidden and VeinLook.owns(vein) then VeinLook.hide(vein) end -- [Workplaces]
	for p, o in pairs(s.orig) do
		if p.Parent then
			p.CanCollide = not hidden and (p.Name == "Rock" or p.Name == "Base")
			p.CanQuery = not hidden
			p.Transparency = hidden and 1 or o.tr
			p.Size = o.size
			p.CFrame = o.cf
		end
	end
	for _, d in ipairs(vein:GetDescendants()) do
		if d:IsA("ProximityPrompt") then d.Enabled = not hidden end
		if d:IsA("ClickDetector") then d.MaxActivationDistance = hidden and 0 or (C.Mining.Range + 8) end
		if d:IsA("PointLight") or d:IsA("ParticleEmitter") then d.Enabled = not hidden end
	end
	if hidden then
		for _, c in ipairs(s.cracks) do c:Destroy() end
		s.cracks = {}
		s.stage = 0
	end
end

local function debris(pos, color, n, speed, size)
	for _ = 1, n do
		local p = Instance.new("Part")
		p.Size = Vector3.one * (size or 0.35) * (0.6 + math.random() * 0.8)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
		p.Color = color
		p.Material = Enum.Material.Slate
		p.CanCollide = false
		p.CanQuery = false
		p.Massless = true
		p.Parent = workspace
		p.AssemblyLinearVelocity = Vector3.new(math.random() - 0.5, math.random() * 0.8 + 0.4, math.random() - 0.5) * (speed or 18)
		Debris:AddItem(p, 1.2)
		TweenService:Create(p, TweenInfo.new(1.1), { Transparency = 1 }):Play()
	end
end

local function crumble(vein, respawn)
	local s = vs(vein)
	local rock = vein.PrimaryPart
	if not rock then return end
	sound(C.Sounds.Crumble, rock, 0.8, 0.5)
	if VeinLook.owns(vein) then VeinLook.burst(vein) end -- [Workplaces]
	for p, o in pairs(s.orig) do
		if p.Parent then
			TweenService:Create(p, TweenInfo.new(C.Mining.Respawn.Crumble, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Size = o.size * 0.35, CFrame = o.cf * CFrame.new(0, -o.size.Y * 0.4, 0), Transparency = 1,
			}):Play()
		end
	end
	if not VeinLook.owns(vein) then debris(rock.Position, rock.Color, 14, 22, 0.5) end -- [Workplaces]
	task.delay(C.Mining.Respawn.Crumble, function()
		if veinState[vein] == s then setHidden(vein, true) end
	end)
end

local function regrow(vein)
	local s = vs(vein)
	setHidden(vein, false)
	if VeinLook.owns(vein) then VeinLook.whole(vein) end -- [Workplaces]
	for p, o in pairs(s.orig) do
		if p.Parent then
			p.Size = o.size * 0.2
			p.CFrame = o.cf * CFrame.new(0, -o.size.Y * 0.4, 0)
			p.Transparency = 1
			TweenService:Create(p, TweenInfo.new(1.4, Enum.EasingStyle.Back), { Size = o.size, CFrame = o.cf, Transparency = o.tr }):Play()
		end
	end
	local rock = vein.PrimaryPart
	if rock and s.orig[rock] then rock.Color = s.orig[rock].color end
end

-- glint: a few slow sparkles on the crystals
local function addGlint(vein)
	local o = C.Ores[vein:GetAttribute("Ore") or ""]
	if not o then return end
	for _, p in ipairs(vein:GetChildren()) do
		if p.Name == "Crystal" and not p:FindFirstChild("Glint") then
			local e = Instance.new("ParticleEmitter")
			e.Name = "Glint"
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Rate = 0.25 + o.glint * 0.6
			e.Lifetime = NumberRange.new(0.4, 0.8)
			e.Speed = NumberRange.new(0)
			e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.5, 0.35 + o.glint * 0.3), NumberSequenceKeypoint.new(1, 0) })
			e.Color = ColorSequence.new(p.Color:Lerp(Color3.new(1, 1, 1), 0.6))
			e.LightEmission = 1
			e.Transparency = NumberSequence.new(0.2)
			e.Parent = p
		end
	end
end

task.spawn(function()
	local world = workspace:WaitForChild("CraftWorld", 60)
	local veins = world and world:WaitForChild("Veins", 60)
	if not veins then return end
	for _, v in ipairs(veins:GetChildren()) do addGlint(v) end
	veins.ChildAdded:Connect(function(v) task.wait() addGlint(v) end)
end)

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
-- [ElysiumSkills] combat and hunting skills join the gathering skills in this panel
local SKILL_CFG, SKILL_DATA
do
	local f = game:GetService("ReplicatedStorage"):FindFirstChild("Skills")
	local okC, rc = pcall(function() return require(f.SkillConfig) end)
	local okD, rd = pcall(function() return require(f.SkillData) end)
	if okC and okD then SKILL_CFG, SKILL_DATA = rc, rd end
end
local HUD_SKILLS = table.clone(C.Skills.Order)
if SKILL_CFG then for _, s in ipairs(SKILL_CFG.Skills.Order) do table.insert(HUD_SKILLS, s) end end
local HUD_EXTRA = 34 * (#HUD_SKILLS - #C.Skills.Order)
local function isNewSkill(s) return SKILL_CFG ~= nil and table.find(SKILL_CFG.Skills.Order, s) ~= nil end
local hudRoot = UI.screen("CraftHUD", 4)
local hud = UI.panel({
	Name = "Skills", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 170),
	Size = UDim2.fromOffset(230, 36 + 34 * #HUD_SKILLS), Visible = false, Parent = hudRoot,
}, { transparency = 0.18 })
UI.padding(hud, 10, 12)
local goldLabel = UI.text("Number", "0 g", { Size = UDim2.new(1, 0, 0, 20), Parent = hud })
local bars = {}
for i, skill in ipairs(HUD_SKILLS) do
	local y = 24 + (i - 1) * 34
	local name = UI.text("Label", (isNewSkill(skill) and SKILL_CFG.Skills.Names[skill]) or skill, { Position = UDim2.fromOffset(0, y), Size = UDim2.new(0.6, 0, 0, 16), TextColor3 = UI.Color.Ink, Parent = hud })
	local lvl = UI.text("Number", "1", { Position = UDim2.new(0.6, 0, 0, y), Size = UDim2.new(0.4, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, Parent = hud })
	local track = UI.new("Frame", { Position = UDim2.fromOffset(0, y + 19), Size = UDim2.new(1, 0, 0, 5), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = hud })
	local fill = UI.new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = UI.Color.InkSoft, BorderSizePixel = 0, Parent = track })
	bars[skill] = { lvl = lvl, fill = fill, name = name }
end

local function refreshHUD()
	local playing = player:GetAttribute("CharacterName") ~= nil
	hud.Visible = playing and not UI.anyOverlay("CraftHUD")
	goldLabel.Text = ("%d gold"):format(player:GetAttribute("Gold") or 0)
	for skill, b in pairs(bars) do
		local xp = player:GetAttribute(skill .. "XP") or 0
		local l, frac
		if isNewSkill(skill) then
			frac, l = SKILL_DATA.progress(skill, xp) -- [ElysiumSkills] own curve (Hunting is 1.3x)
		else
			l = D.levelForXp(xp)
			local a, z = D.xpForLevel(l), D.xpForLevel(l + 1)
			frac = l >= C.Skills.MaxLevel and 1 or math.clamp((xp - a) / math.max(1, z - a), 0, 1)
		end
		b.lvl.Text = tostring(l)
		b.fill.Size = UDim2.fromScale(frac, 1)
	end
end
local watched = { "Gold", "CharacterName" }
for _, skill in ipairs(HUD_SKILLS) do table.insert(watched, skill .. "XP") end -- [ElysiumSkills]
for _, a in ipairs(watched) do
	player:GetAttributeChangedSignal(a):Connect(refreshHUD)
end
UI.OverlayChanged:Connect(refreshHUD)
refreshHUD()

local function drop(text, color)
	local t = UI.text("Number", text, {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -24, 0, 214 + 34 * #HUD_SKILLS), Size = UDim2.fromOffset(260, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = color or UI.Color.InkSoft, Parent = hudRoot,
	})
	UI.tween(t, 1.6, { Position = UDim2.new(1, -24, 0, 170 + 34 * #HUD_SKILLS), TextTransparency = 1 }, Enum.EasingStyle.Quad)
	Debris:AddItem(t, 1.7)
end

---------------------------------------------------------------------------
-- Active mining
---------------------------------------------------------------------------
local active = nil -- { vein, spot, combo, hp, maxHp, marker }
local camShake = 0

local function spotWorld()
	if not (active and active.spot and active.vein.PrimaryPart) then return nil end
	return active.vein.PrimaryPart.CFrame * D.spotAt(active.spot, serverNow())
end

local function clearMarker()
	if active and active.marker then active.marker:Destroy() active.marker = nil end
end

local function makeMarker(r)
	local m = Instance.new("Part")
	m.Name = "SoftSpot"
	m.Shape = Enum.PartType.Ball
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.Material = Enum.Material.Neon
	m.Color = Color3.fromHex("#ffcf6a")
	m.Transparency = 0.25
	m.Size = Vector3.one * r * 1.6
	local l = Instance.new("PointLight")
	l.Color = Color3.fromHex("#ffb347")
	l.Range = 6
	l.Brightness = 2
	l.Parent = m
	local hl = Instance.new("Highlight") -- seen through the rock and the character
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = Color3.fromHex("#ffcf6a")
	hl.FillTransparency = 0.35
	hl.OutlineColor = Color3.fromHex("#fff1c8")
	hl.OutlineTransparency = 0.1
	hl.Adornee = m
	hl.Parent = m
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromScale(r * 3.2, r * 3.2)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Parent = m
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Parent = b
	local cr = Instance.new("UICorner")
	cr.CornerRadius = UDim.new(1, 0)
	cr.Parent = ring
	local st = Instance.new("UIStroke")
	st.Color = Color3.fromHex("#ffe3a0")
	st.Thickness = 2
	st.Transparency = 0.2
	st.Parent = ring
	m.Parent = workspace
	return m
end

-- minigame HUD: hp bar and combo
local mg = UI.panel({ Name = "ActiveMining", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -150), Size = UDim2.fromOffset(320, 58), Visible = false, Parent = hudRoot }, { transparency = 0.2 })
UI.padding(mg, 8, 12)
local mgTitle = UI.text("Label", "Vein", { Size = UDim2.new(0.7, 0, 0, 16), TextColor3 = UI.Color.Ink, Parent = mg })
local mgCombo = UI.text("Number", "", { Position = UDim2.new(0.7, 0, 0, 0), Size = UDim2.new(0.3, 0, 0, 16), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = UI.Color.Ink, Parent = mg })
local mgTrack = UI.new("Frame", { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 8), BackgroundColor3 = UI.Color.Panel2, BorderSizePixel = 0, Parent = mg })
local mgFill = UI.new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = UI.Color.Danger, BorderSizePixel = 0, Parent = mgTrack })
local mgHint = UI.text("Caption", "", { Position = UDim2.fromOffset(0, 34), Size = UDim2.new(1, 0, 0, 14), Parent = mg })

local reticle = UI.new("Frame", { Name = "Reticle", AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(26, 26), BackgroundTransparency = 1, Visible = false, Parent = hudRoot })
do
	UI.corner(reticle, 13)
	UI.stroke(reticle, UI.Color.Ink, 2)
	UI.new("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 4), BackgroundColor3 = UI.Color.Ink, BorderSizePixel = 0, Parent = reticle })
end
local reticlePos = nil -- screen position (pixels) for the gamepad reticle

local function hintText()
	if UI.isGamepad() then return "Left stick aims · R2 / A strike · B stop" end
	if UI.isTouch() then return "Tap the glowing spot" end
	return "Click the glowing spot · move away to stop"
end

local function setActiveHUD()
	if not active then
		mg.Visible = false
		reticle.Visible = false
		return
	end
	mg.Visible = true
	local o = C.Ores[active.vein:GetAttribute("Ore")]
	mgTitle.Text = string.upper(o and o.name or "Vein")
	mgCombo.Text = active.combo > 0 and ("COMBO x%d"):format(active.combo) or ""
	mgFill.Size = UDim2.fromScale(math.clamp(active.hp / math.max(1, active.maxHp), 0, 1), 1)
	mgHint.Text = string.upper(hintText())
	reticle.Visible = UI.isGamepad()
end

local PromptService = game:GetService("ProximityPromptService")
-- while you work a vein the eye looks past your shoulder, so that neither you nor the pick stand in front of the rock
local SHOULDER = Vector3.new(2.6, 0.9, 0)
local function beside(on)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then TweenService:Create(hum, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { CameraOffset = on and SHOULDER or Vector3.zero }):Play() end
end
local function endActive()
	if active then beside(false) end
	PromptService.Enabled = true -- the E prompts come back
	clearMarker()
	active = nil
	reticlePos = nil
	ContextActionService:UnbindAction("CraftAim")
	setActiveHUD()
end

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Include

-- a strike is judged along the click ray, not on the rock's surface: the spot can
-- be hit from any angle, even through the rock or the character in the way
local function strikeAt(screenPos)
	if not active then return end
	local vein = active.vein
	local cam = workspace.CurrentCamera
	local ray = cam:ViewportPointToRay(screenPos.X, screenPos.Y)
	local dir = ray.Direction.Unit
	local point
	local sp = spotWorld()
	if sp then
		-- closest point on the click ray to the spot
		local t = math.max(0, (sp - ray.Origin):Dot(dir))
		local closest = ray.Origin + dir * t
		if (closest - sp).Magnitude <= active.spot.r * C.Mining.Active.SpotPickSlack then point = closest end
	end
	if not point then
		rayParams.FilterDescendantsInstances = { vein }
		local hit = workspace:Raycast(ray.Origin, dir * 200, rayParams)
		if not hit then return end
		point = hit.Position
	end
	local t = os.clock()
	if active.lastClick and t - active.lastClick < C.Mining.Active.ClickInterval then return end
	active.lastClick = t
	craftEvent:FireServer("MineHit", vein, point)
	ANIM.strike(point)
	-- face the vein
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local look = Vector3.new(point.X, root.Position.Y, point.Z)
		if (look - root.Position).Magnitude > 0.5 then root.CFrame = CFrame.lookAt(root.Position, look) end
	end
end

UserInputService.InputBegan:Connect(function(input, processed)
	if not active then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 and not processed then
		strikeAt(UserInputService:GetMouseLocation())
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed then
		strikeAt(Vector2.new(input.Position.X, input.Position.Y + game:GetService("GuiService"):GetGuiInset().Y))
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 or input.KeyCode == Enum.KeyCode.ButtonA then
		if reticlePos then strikeAt(reticlePos) end
	elseif input.KeyCode == Enum.KeyCode.ButtonB then
		craftEvent:FireServer("MineStop")
		endActive()
	end
end)

local function bindGamepadAim()
	ContextActionService:BindActionAtPriority("CraftAim", function(_, state, input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			active = active
			local v = input.Position
			local cam = workspace.CurrentCamera
			reticlePos = reticlePos or cam.ViewportSize / 2
			local dt = 1 / 60
			reticlePos = Vector2.new(
				math.clamp(reticlePos.X + v.X * 900 * dt, 0, cam.ViewportSize.X),
				math.clamp(reticlePos.Y - v.Y * 900 * dt, 0, cam.ViewportSize.Y))
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.ContextActionPriority.High.Value + 50, Enum.KeyCode.Thumbstick1)
end

RunService.RenderStepped:Connect(function(dt)
	if active then
		local wpos = spotWorld()
		if wpos then
			if not active.marker then active.marker = makeMarker(active.spot.r) end
			local pulse = 1 + 0.12 * math.sin(os.clock() * 9)
			active.marker.Size = Vector3.one * active.spot.r * 1.5 * pulse
			active.marker.CFrame = CFrame.new(wpos)
		end
		if reticlePos then
			local sc = hudRoot:FindFirstChildOfClass("UIScale")
			local s = sc and sc.Scale or 1
			reticle.Position = UDim2.fromOffset(reticlePos.X / s, reticlePos.Y / s)
		end
	end
end)

-- a struck rock shakes the camera round where the player looks. Roblox's camera script
-- starts each frame from the look the camera has, so last frame's shake comes off before
-- it runs. This shake goes on after ConditionClient's sway (+2), so it comes off first.
local shaken: { cam: Camera, clean: CFrame, shown: CFrame, offset: CFrame }? = nil

RunService:BindToRenderStep("ElysiumMiningShakeOff", Enum.RenderPriority.Camera.Value - 2, function()
	local last = shaken
	shaken = nil
	if not last or workspace.CurrentCamera ~= last.cam then return end
	local cam = last.cam
	local now = cam.CFrame
	if (now.LookVector - last.shown.LookVector).Magnitude < 1e-3 and (now.Position - last.shown.Position).Magnitude < 1e-3 then
		cam.CFrame = last.clean
	elseif cam.CameraType ~= Enum.CameraType.Scriptable then
		cam.CFrame = now * last.offset:Inverse() -- something moved the camera since: keep that move
	end
end)

RunService:BindToRenderStep("ElysiumMiningShake", Enum.RenderPriority.Camera.Value + 5, function(dt)
	if camShake <= 0 then return end
	local cam = workspace.CurrentCamera
	if not cam then return end
	local a = camShake
	local clean = cam.CFrame
	local offset = CFrame.Angles((math.random() - 0.5) * a * 0.02, (math.random() - 0.5) * a * 0.02, 0)
	cam.CFrame = clean * offset
	shaken = { cam = cam, clean = clean, shown = cam.CFrame, offset = offset }
	camShake = math.max(0, camShake - dt * 6)
end)

-- stop static mining when you walk off on purpose
local moveSince, ignoreMoveUntil = nil, 0
local mining = false
RunService.Heartbeat:Connect(function()
	if not mining then return end
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	if os.clock() < ignoreMoveUntil then moveSince = nil return end
	if hum.MoveDirection.Magnitude > 0.2 then
		moveSince = moveSince or os.clock()
		if os.clock() - moveSince > 0.35 then
			mining = false
			craftEvent:FireServer("MineStop")
		end
	else
		moveSince = nil
	end
end)

---------------------------------------------------------------------------
-- Sparks and chips at contact, for everyone mining in view
---------------------------------------------------------------------------
ANIM.onContact = function(char, action, aim)
	if not aim or not (action == "MineStatic" or action == "MineActive") then return end
	local att = Instance.new("Attachment")
	att.WorldPosition = aim
	att.Parent = workspace.Terrain
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromHex("#ffd27a"))
	e.LightEmission = 1
	e.Lifetime = NumberRange.new(0.15, 0.35)
	e.Speed = NumberRange.new(10, 18)
	e.SpreadAngle = Vector2.new(70, 70)
	e.Size = NumberSequence.new(0.25, 0)
	e.Rate = 0
	e.Parent = att
	e:Emit(12)
	Debris:AddItem(att, 1)
	debris(aim, Color3.fromHex("#6a625a"), 3, 12, 0.2)
	if char == player.Character or (player.Character and (char:GetPivot().Position - player.Character:GetPivot().Position).Magnitude < 60) then
		sound(C.Sounds.Pick, att, 1.4 + math.random() * 0.3, 0.35)
	end
end

---------------------------------------------------------------------------
-- Server events
---------------------------------------------------------------------------
craftEvent.OnClientEvent:Connect(function(kind, a, b, c, d, e, f, g, h)
	if kind == "VeinState" then
		local vein, state, stage = a, b, c
		if typeof(vein) ~= "Instance" then return end
		if state == "crumble" then crumble(vein, d)
		elseif state == "regrow" then regrow(vein)
		else setStage(vein, stage) end
	elseif kind == "MineStart" then
		mining = true
		ignoreMoveUntil = os.clock() + 0.5
	elseif kind == "MineSwing" then
		local vein, success, stage = a, b, c
		if typeof(vein) == "Instance" then setStage(vein, stage) end
		if success then
			local o = C.Ores[vein:GetAttribute("Ore")]
			drop("+1 " .. (o and o.name or "ore"), UI.Color.Ink)
		end
		if d and d <= 50 and d > 0 then drop(("Pickaxe worn: %d left"):format(math.floor(d)), UI.Color.Danger) end
	elseif kind == "MineMove" then
		ignoreMoveUntil = os.clock() + 4.5
	elseif kind == "MineEnd" then
		mining = false
		endActive()
	elseif kind == "Spot" then
		local vein, spot, combo, hp, maxHp = a, b, c, d, e
		if not active or active.vein ~= vein then
			endActive()
			active = { vein = vein, combo = 0 }
			beside(true)
			PromptService.Enabled = false -- no E prompt in the way while striking
			if UI.isGamepad() then
				bindGamepadAim()
				-- start the reticle on the rock, not wherever it was last
				local rock = typeof(vein) == "Instance" and vein.PrimaryPart
				if rock then
					local sp, on = workspace.CurrentCamera:WorldToViewportPoint(rock.Position)
					reticlePos = on and Vector2.new(sp.X, sp.Y) or nil
				end
			end
		end
		clearMarker()
		active.spot, active.combo, active.hp, active.maxHp = spot, combo, hp, maxHp
		setActiveHUD()
	elseif kind == "SpotHit" then
		local vein, onSpot, combo, dmg, hp, maxHp, dur, stage = a, b, c, d, e, f, g, h
		if active and active.vein == vein then
			active.combo, active.hp, active.maxHp = combo, hp, maxHp
			setActiveHUD()
		end
		if typeof(vein) == "Instance" then setStage(vein, stage) end
		local rock = vein.PrimaryPart
		if rock then
			if onSpot then
				local hl = Instance.new("Highlight")
				hl.FillColor = Color3.fromHex("#ffe3a0")
				hl.FillTransparency = 0.4
				hl.OutlineTransparency = 1
				hl.Parent = vein
				TweenService:Create(hl, TweenInfo.new(0.18), { FillTransparency = 1 }):Play()
				Debris:AddItem(hl, 0.2)
				local from = active and active.marker and active.marker.Position or rock.Position
				if VeinLook.owns(vein) then -- [Workplaces]
					VeinLook.hit(vein, from, true)
				else
					debris(from, rock.Color, 1, 28, 0.9) -- the chunk
					debris(from, Color3.fromHex(C.Ores[vein:GetAttribute("Ore")].color), 4, 20, 0.3)
				end
				camShake = math.min(1.2, 0.5 + combo * 0.05)
				sound(C.Sounds.Spot, rock, 1 + math.min(combo, 12) * 0.07, 0.35)
			else
				sound(C.Sounds.Pick, rock, 0.75, 0.35)
			end
		end
		if dur and dur <= 50 and dur > 0 and math.floor(dur) % 10 == 0 then drop(("Pickaxe worn: %d left"):format(math.floor(dur)), UI.Color.Danger) end
	elseif kind == "ActiveBreak" then
		local loot = b
		for _, l in ipairs(loot or {}) do
			local def = D.get(l[1])
			if l[2] > 0 then drop(("+%d %s"):format(l[2], def and def.name or l[1]), UI.Color.Ink) end
		end
		endActive()
	elseif kind == "XP" then
		drop(("+%d %s xp"):format(math.floor(b + 0.5), a))
	elseif kind == "LevelUp" then
		-- a level gained is announced, not cheered
		UI.toast("Level gained", ("%s %d"):format(a, b), nil, "hope")
	elseif kind == "CaveFade" then
		caveFade(a)
	end
end)

---------------------------------------------------------------------------
-- Caves: fade on the lift, dark cave lighting, echo and drips underground
---------------------------------------------------------------------------
local Lighting = game:GetService("Lighting")
local SoundService = game:GetService("SoundService")
local fadeGui = Instance.new("ScreenGui")
fadeGui.Name = "CaveFade"
fadeGui.IgnoreGuiInset = true
fadeGui.DisplayOrder = 50
fadeGui.ResetOnSpawn = false
fadeGui.Parent = player:WaitForChild("PlayerGui")
local fadeFrame = Instance.new("Frame")
fadeFrame.Size = UDim2.fromScale(1, 1)
fadeFrame.BackgroundColor3 = UI.Color.Abyss
fadeFrame.BackgroundTransparency = 1
fadeFrame.Parent = fadeGui
local fadeText = Instance.new("TextLabel")
fadeText.BackgroundTransparency = 1
fadeText.Size = UDim2.new(1, 0, 0, 60)
fadeText.Position = UDim2.fromScale(0, 0.45)
fadeText.FontFace = UI.Font[UI.Type.RegionTitle.font]
fadeText.TextSize = UI.Type.RegionTitle.size
fadeText.TextColor3 = UI.Color.Ink
fadeText.TextTransparency = 1
fadeText.Text = ""
fadeText.Parent = fadeFrame

caveFade = function(title)
	fadeText.Text = UI.styleText("RegionTitle", title or "")
	sound(C.Sounds and C.Sounds.Lift or "rbxasset://sounds/action_falling.mp3", workspace.CurrentCamera, 0.5, 0.25)
	TweenService:Create(fadeFrame, TweenInfo.new(0.4), { BackgroundTransparency = 0 }):Play()
	TweenService:Create(fadeText, TweenInfo.new(0.4), { TextTransparency = 0 }):Play()
	task.delay(1.1, function()
		TweenService:Create(fadeFrame, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
		TweenService:Create(fadeText, TweenInfo.new(0.6), { TextTransparency = 1 }):Play()
	end)
end

local saved, drips, dripLoop
local function applyCave(inCave)
	local L = C.CaveGen.Light
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if inCave and not saved then
		saved = { Ambient = Lighting.Ambient, OutdoorAmbient = Lighting.OutdoorAmbient, Brightness = Lighting.Brightness,
			ExposureCompensation = Lighting.ExposureCompensation, reverb = SoundService.AmbientReverb,
			envD = Lighting.EnvironmentDiffuseScale, envS = Lighting.EnvironmentSpecularScale, shift = Lighting.ColorShift_Top }
		if atmo then saved.atmo = { atmo.Density, atmo.Haze, atmo.Color, atmo.Decay, atmo.Glare, atmo.Offset } end
		Lighting:SetAttribute("SkyOverride", true) -- the sky system stops writing the lighting
		Lighting.Ambient = Color3.fromHex(L.Ambient)
		Lighting.OutdoorAmbient = Color3.fromHex(L.Outdoor)
		Lighting.Brightness = L.Brightness
		Lighting.ExposureCompensation = L.Exposure
		Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale = 0, 0.15 -- no blue sky light on the rock
		Lighting.ColorShift_Top = Color3.new(0, 0, 0)
		if atmo then
			atmo.Density, atmo.Haze, atmo.Glare, atmo.Offset = L.Density, 0.5, 0, 0
			atmo.Color, atmo.Decay = Color3.fromHex(L.Haze), Color3.fromHex(L.Haze)
		end
		SoundService.AmbientReverb = Enum.ReverbType.Cave
		drips = true
		dripLoop = task.spawn(function()
			local rng = Random.new()
			while drips do
				task.wait(1.5 + rng:NextNumber() * 4)
				if drips then sound(C.Sounds and C.Sounds.Drip or "rbxasset://sounds/impact_water.mp3", workspace.CurrentCamera, 1.6 + rng:NextNumber() * 0.6, 0.12 + rng:NextNumber() * 0.1) end
			end
		end)
	elseif not inCave and saved then
		drips = false
		Lighting.Ambient, Lighting.OutdoorAmbient = saved.Ambient, saved.OutdoorAmbient
		Lighting.Brightness, Lighting.ExposureCompensation = saved.Brightness, saved.ExposureCompensation
		Lighting.EnvironmentDiffuseScale, Lighting.EnvironmentSpecularScale, Lighting.ColorShift_Top = saved.envD, saved.envS, saved.shift
		if atmo and saved.atmo then
			atmo.Density, atmo.Haze, atmo.Color, atmo.Decay, atmo.Glare, atmo.Offset = table.unpack(saved.atmo)
		end
		SoundService.AmbientReverb = saved.reverb
		Lighting:SetAttribute("SkyOverride", nil)
		saved = nil
	end
end
-- [ElysiumMines] a refined mine brings its own light (MineView)
local function oldCave()
	local id = player:GetAttribute("InCave")
	if type(id) ~= "string" then return id ~= nil end
	local refined, ways = workspace:FindFirstChild("Mines"), workspace:FindFirstChild("Passages")
	return not (refined and refined:FindFirstChild(id) or ways and ways:FindFirstChild(id))
end
player:GetAttributeChangedSignal("InCave"):Connect(function()
	applyCave(oldCave())
end)
applyCave(oldCave())

-- veins already worked out when you (re)joined this server
task.spawn(function()
	repeat task.wait(1) until player:GetAttribute("CharacterName")
	local ok, state = pcall(function() return craftRemote:InvokeServer("State") end)
	if ok and type(state) == "table" then
		for _, e in ipairs(state.depleted or {}) do
			if typeof(e[1]) == "Instance" then setHidden(e[1], true) end
		end
	end
end)
