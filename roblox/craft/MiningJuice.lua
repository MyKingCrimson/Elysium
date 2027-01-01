--!nonstrict
-- MiningJuice: how the active mining minigame looks, sounds and pays out on one player's machine.
-- Put this ModuleScript in ReplicatedStorage.Craft, named "MiningJuice". CraftClient calls it.
--
-- What it draws (every number is in CraftConfig.Mining.Active.Juice, every colour an ElysiumTheme token):
--   the soft spot      a sphere in the colour of your heat, with a ring that closes on it; strike as it closes
--                      for a PERFECT (the server judges it, from the time you struck)
--   a strike           a word and number that punch out of the rock: weak, the damage, PERFECT, CRIT
--                      plus a short camera kick that grows with the blow; VeinLook still breaks the stone
--   heat               a meter under the vein's bar: Cold, Warm, Hot, Blazing. Embers rise off it when Blazing
--   the break          a tally that counts itself up line by line (ore, lucky strikes, heat, perfects,
--                      a perfect finish) with a tick that climbs in pitch, then slams the total down
--   rare finds         a beam of light on the vein, in the grade's colour, for anything Fine or better
--   a level gained     Mining and Smithing: a ring of light round you, a fanfare and a banner, once
--   the camera         settles over your shoulder onto the vein while you strike; you can look round it a little
--
-- Rules kept (VFX master prompt): Neon off, LightEmission <= 0.3, lights range <= 8 without shadows,
-- particle counts by the player's Quality (0-3), nothing past CFG.Far studs, gold never used (holy magic's).
-- Reduced motion (ElysiumUI setting) turns off the camera kick, the shaking and the punch.
--
-- API: J.marker(r) -> Part, J.frame(marker, spot, t, combo), J.hud(active|nil), J.hit(vein, at, onSpot, combo, dmg, info),
--      J.tally(vein, loot, tally), J.levelUp(skill, level), J.camera(dt)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local Craft = script.Parent
local D = require(Craft:WaitForChild("CraftData"))
local C = D.C
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI"))

local J = {}
local player = Players.LocalPlayer
local function cfg() return C.Mining.Active.Juice end

---------------------------------------------------------------------------
-- small helpers
---------------------------------------------------------------------------
local function reduced() return UI.Settings and UI.Settings.ReducedMotion end
local function quality()
	local q = player:GetAttribute("Quality")
	return math.clamp(type(q) == "number" and q or 2, 0, 3)
end
local function color(token) return UI.Color[token] or UI.Color.Ink end
local function heatColor(tier)
	local H = cfg().Heat[tier + 1] or cfg().Heat[1]
	return color(H.color)
end
local function heatOf(combo) return D.heatOf(combo) end
local function tween(inst, t, props, style, dir)
	local tw = TweenService:Create(inst, TweenInfo.new(reduced() and 0 or t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end
local function near(pos)
	local cam = workspace.CurrentCamera
	return cam and (cam.CFrame.Position - pos).Magnitude <= cfg().Far
end

local soundCache = {}
local function sound(id, parent, speed, volume)
	if not id or id == "" then return end
	local s = Instance.new("Sound")
	s.SoundId = id
	s.PlaybackSpeed = speed or 1
	s.Volume = volume or 0.5
	s.RollOffMaxDistance = 80
	s.Parent = parent or workspace.CurrentCamera
	s:Play()
	Debris:AddItem(s, 4)
	soundCache[id] = true
	return s
end

---------------------------------------------------------------------------
-- camera: a kick that eases off (added on top of CraftClient's shake)
---------------------------------------------------------------------------
local kick = 0 -- degrees of pitch still to settle
local fovKick = 0 -- degrees of field of view still to settle
local appliedFov = 0

-- framing: while you strike, the camera settles over your shoulder onto the vein. You can still look
-- round it (right mouse drag, right stick, one-finger drag on a phone) inside a few degrees; it drifts
-- back when you let go. Camera.Mode = "free" in the config leaves the camera alone.
local UserInputService = game:GetService("UserInputService")
local lock = nil -- { vein, yaw, pitch, held, t, from }
local function camCfg() return cfg().Camera or {} end
-- what the camera frames: a vein model (its PrimaryPart) or a part such as an anvil
local function focusOf(target)
	if typeof(target) ~= "Instance" then return nil end
	if target:IsA("BasePart") then return target end
	return target:IsA("Model") and target.PrimaryPart or nil
end
function J.lock(vein)
	if camCfg().Mode == "free" then return end
	local cam = workspace.CurrentCamera
	if not (cam and focusOf(vein)) then return end
	if lock and lock.vein == vein then return end
	lock = { vein = vein, yaw = 0, pitch = 0, held = 0, t = 0, from = cam.CFrame, oldType = lock and lock.oldType or cam.CameraType }
	cam.CameraType = Enum.CameraType.Scriptable
end
function J.unlock()
	if not lock then return end
	local cam = workspace.CurrentCamera
	if cam then cam.CameraType = (lock.oldType == Enum.CameraType.Scriptable) and Enum.CameraType.Custom or lock.oldType end
	lock = nil
end
UserInputService.InputChanged:Connect(function(input, processed)
	if not lock then return end
	local K = camCfg()
	if input.UserInputType == Enum.UserInputType.MouseMovement and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		lock.yaw = math.clamp(lock.yaw - input.Delta.X * 0.25, -K.Yaw, K.Yaw)
		lock.pitch = math.clamp(lock.pitch - input.Delta.Y * 0.25, -K.Pitch, K.Pitch)
		lock.held = K.Return
	elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
		lock.yaw = math.clamp(lock.yaw - input.Position.X * 2, -K.Yaw, K.Yaw)
		lock.pitch = math.clamp(lock.pitch + input.Position.Y * 1.2, -K.Pitch, K.Pitch)
		lock.held = K.Return
	elseif input.UserInputType == Enum.UserInputType.Touch and not processed and input.Delta.Magnitude > 4 then
		lock.yaw = math.clamp(lock.yaw - input.Delta.X * 0.2, -K.Yaw, K.Yaw)
		lock.pitch = math.clamp(lock.pitch - input.Delta.Y * 0.2, -K.Pitch, K.Pitch)
		lock.held = K.Return
	end
end)
local function framed(dt)
	local cam = workspace.CurrentCamera
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local rock = focusOf(lock.vein)
	if not (cam and root and rock and lock.vein.Parent) then J.unlock() return end
	local K = camCfg()
	lock.t += dt
	lock.held = math.max(0, lock.held - dt)
	if lock.held <= 0 then -- let go: drift back to the framing
		local k = math.exp(-dt * 4)
		lock.yaw *= k
		lock.pitch *= k
	end
	local flat = Vector3.new(rock.Position.X - root.Position.X, 0, rock.Position.Z - root.Position.Z)
	if flat.Magnitude < 0.1 then flat = root.CFrame.LookVector end
	local dir = flat.Unit
	local right = dir:Cross(Vector3.yAxis)
	local look = rock.Position:Lerp(root.Position, 0.25) + Vector3.new(0, K.LookUp, 0)
	local pos = root.Position - dir * K.Back + Vector3.yAxis * K.Up + right * K.Side
	-- look round it: turn the camera about the point it looks at
	local orbit = CFrame.new(look) * CFrame.Angles(0, math.rad(lock.yaw), 0) * CFrame.fromAxisAngle(right, math.rad(lock.pitch))
	pos = (orbit * CFrame.new(look):Inverse() * CFrame.new(pos)).Position
	local goal = CFrame.lookAt(pos, look)
	local a = math.clamp(lock.t / math.max(0.01, K.Ease), 0, 1)
	a = reduced() and 1 or a * a * (3 - 2 * a)
	cam.CFrame = lock.from:Lerp(goal, a)
	if a >= 1 then lock.from = cam.CFrame end
end

function J.camera(dt)
	local cam = workspace.CurrentCamera
	if not cam then return end
	if appliedFov ~= 0 then cam.FieldOfView -= appliedFov appliedFov = 0 end
	if lock then framed(dt) end
	if reduced() then kick, fovKick = 0, 0 return end
	if kick > 0.001 then
		-- the pitch kick only when framed: the free camera keeps last frame's look, so a kick there would add up
		if lock then cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(kick), 0, 0) end
		kick = kick * math.exp(-dt * cfg().KickSettle)
	end
	if fovKick > 0.01 then
		appliedFov = fovKick
		cam.FieldOfView += appliedFov
		fovKick = fovKick * math.exp(-dt * cfg().KickSettle)
	end
end
local function punchCamera(pitch, fov)
	kick = math.max(kick, pitch)
	fovKick = math.max(fovKick, fov)
end

---------------------------------------------------------------------------
-- the soft spot and its closing ring
---------------------------------------------------------------------------
function J.marker(r)
	local J_ = cfg()
	local m = Instance.new("Part")
	m.Name = "SoftSpot"
	m.Shape = Enum.PartType.Ball
	m.Anchored = true
	m.CanCollide = false
	m.CanQuery = false
	m.CastShadow = false
	m.Material = Enum.Material.Glass
	m.Color = heatColor(0)
	m.Transparency = 0.3
	m.Size = Vector3.one * r * 1.5
	local l = Instance.new("PointLight")
	l.Name = "Glow"
	l.Color = heatColor(0)
	l.Range = J_.SpotLight
	l.Brightness = 1.4
	l.Shadows = false
	l.Parent = m
	local hl = Instance.new("Highlight") -- seen through the rock and the character
	hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	hl.FillColor = heatColor(0)
	hl.FillTransparency = 0.45
	hl.OutlineColor = color("Ink")
	hl.OutlineTransparency = 0.2
	hl.Adornee = m
	hl.Parent = m
	-- the ring that closes on the spot; the inner ring marks where it must be when you strike
	local b = Instance.new("BillboardGui")
	b.Name = "Rings"
	b.Size = UDim2.fromScale(r * 3.4, r * 3.4)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.Parent = m
	local function ring(name, size, thick, tr)
		local f = Instance.new("Frame")
		f.Name = name
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.fromScale(0.5, 0.5)
		f.Size = UDim2.fromScale(size, size)
		f.BackgroundTransparency = 1
		f.Parent = b
		local cr = Instance.new("UICorner")
		cr.CornerRadius = UDim.new(1, 0)
		cr.Parent = f
		local st = Instance.new("UIStroke")
		st.Color = color("Ink")
		st.Thickness = thick
		st.Transparency = tr
		st.Parent = f
		return f, st
	end
	ring("Target", J_.RingTarget, 1.5, 0.35)
	ring("Closing", 1, 3, 0.1)
	m.Parent = workspace
	return m
end

-- how far from the moment a ring closes (seconds); math.huge before the first close
local function ringOff(spot, t)
	return D.ringOff(spot, t)
end

function J.frame(marker, spot, t, combo)
	if not (marker and spot) then return end
	local J_ = cfg()
	local tier = heatOf(combo or 0)
	local col = heatColor(tier)
	local rings = marker:FindFirstChild("Rings")
	local closing = rings and rings:FindFirstChild("Closing")
	if closing then
		local P = J_.RingPeriod
		local u = math.max(0, t - spot.t0) / P
		local frac = u - math.floor(u) -- 0 just after a close, 1 at the next
		if u < 0.5 then frac = math.max(frac, 0) end
		local size = J_.RingTarget + (J_.RingFrom - J_.RingTarget) * (1 - frac)
		closing.Size = UDim2.fromScale(size, size)
		local st = closing:FindFirstChildOfClass("UIStroke")
		local off = ringOff(spot, t)
		local inWindow = off <= J_.Perfect
		if st then
			st.Color = inWindow and color("Ink") or col
			st.Thickness = inWindow and 4 or 2.5
			st.Transparency = 0.05 + 0.5 * (1 - frac) * (1 - frac)
		end
		local target = rings:FindFirstChild("Target")
		local ts = target and target:FindFirstChildOfClass("UIStroke")
		if ts then ts.Color = inWindow and color("Ink") or col end
	end
	marker.Color = col
	local glow = marker:FindFirstChild("Glow")
	if glow then glow.Color = col end
	local hl = marker:FindFirstChildOfClass("Highlight")
	if hl then hl.FillColor = col end
end

---------------------------------------------------------------------------
-- heat meter and combo counter
---------------------------------------------------------------------------
local hudRoot, hud
local function buildHud()
	if hud then return hud end
	hudRoot = UI.screen("MiningJuice", 6)
	local f = UI.new("Frame", {
		Name = "Heat", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -118),
		Size = UDim2.fromOffset(320, 26), BackgroundTransparency = 1, Visible = false, Parent = hudRoot,
	})
	local track = UI.new("Frame", {
		Name = "Track", Position = UDim2.fromOffset(0, 14), Size = UDim2.new(1, 0, 0, 6),
		BackgroundColor3 = color("Surface2"), BorderSizePixel = 0, Parent = f,
	})
	local fill = UI.new("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = heatColor(0), BorderSizePixel = 0, Parent = track })
	-- notches where each heat begins
	local top = cfg().Heat[#cfg().Heat].combo
	for i = 2, #cfg().Heat do
		UI.new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(cfg().Heat[i].combo / top, 0), Size = UDim2.new(0, 1, 1, 0),
			BackgroundColor3 = color("Bg"), BorderSizePixel = 0, ZIndex = 2, Parent = track,
		})
	end
	local name = UI.text("HudLabel", "Cold", { Name = "Name", Size = UDim2.new(0.5, 0, 0, 12), Parent = f })
	local combo = UI.text("Damage", "", {
		Name = "Combo", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, 12), Size = UDim2.new(0.5, 0, 0, 28),
		TextXAlignment = Enum.TextXAlignment.Right, Parent = f,
	})
	local scale = Instance.new("UIScale")
	scale.Parent = combo
	hud = { frame = f, fill = fill, name = name, combo = combo, scale = scale, lastCombo = 0, lastTier = 0, embers = {} }
	return hud
end

local function ember(h, col)
	if reduced() or quality() == 0 then return end
	local e = UI.new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(math.random(), 0, 0, 16), Size = UDim2.fromOffset(3, 3),
		BackgroundColor3 = col, BorderSizePixel = 0, Parent = h.frame,
	})
	UI.corner(e, 2)
	tween(e, 0.9 + math.random() * 0.5, { Position = e.Position + UDim2.fromOffset(math.random(-12, 12), -30 - math.random(0, 26)), BackgroundTransparency = 1 })
	Debris:AddItem(e, 1.6)
end

local emberClock = 0
RunService.RenderStepped:Connect(function(dt)
	if hud and hud.frame.Visible and hud.lastTier >= #cfg().Heat - 1 then
		emberClock += dt
		local every = 0.5 / (1 + quality())
		while emberClock > every do
			emberClock -= every
			ember(hud, heatColor(hud.lastTier))
		end
	end
end)

function J.hud(active)
	local h = buildHud()
	player:SetAttribute("Mining", active ~= nil) -- the combat client leaves left and right click alone while this is set
	if active then J.lock(active.vein) else J.unlock() end
	if not active then
		h.frame.Visible = false
		h.lastCombo, h.lastTier = 0, 0
		return
	end
	h.frame.Visible = true
	local combo = active.combo or 0
	local tier = heatOf(combo)
	local top = cfg().Heat[#cfg().Heat].combo
	local col = heatColor(tier)
	tween(h.fill, 0.12, { Size = UDim2.fromScale(math.clamp(combo / top, 0, 1), 1), BackgroundColor3 = col })
	h.name.Text = UI.styleText("HudLabel", cfg().Heat[tier + 1].name)
	h.name.TextColor3 = col
	h.combo.Text = combo > 0 and ("x%d"):format(combo) or ""
	h.combo.TextColor3 = col
	if combo > h.lastCombo and not reduced() then
		h.scale.Scale = 1.35 + math.min(combo, 12) * 0.03
		tween(h.scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	if tier > h.lastTier then
		-- a new heat: say its name big, once
		local word = UI.text("Judgement", cfg().Heat[tier + 1].name, {
			AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -6), Size = UDim2.fromOffset(320, 34),
			TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = col, Parent = h.frame,
		})
		UI.halo(word)
		local s = Instance.new("UIScale")
		s.Scale = reduced() and 1 or 1.6
		s.Parent = word
		tween(s, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(0.7, function() tween(word, 0.4, { TextTransparency = 1, Position = word.Position - UDim2.fromOffset(0, 16) }) end)
		Debris:AddItem(word, 1.3)
		sound(cfg().Sounds.Heat, nil, 0.9 + tier * 0.12, 0.4)
	end
	h.lastCombo, h.lastTier = combo, tier
end

---------------------------------------------------------------------------
-- a strike: the word, the number, sparks, camera
---------------------------------------------------------------------------
local function popup(at, text, col, size, rise, life)
	local a = Instance.new("Attachment")
	a.WorldPosition = at
	a.Parent = workspace.Terrain
	local b = Instance.new("BillboardGui")
	b.Size = UDim2.fromOffset(220, 60)
	b.AlwaysOnTop = true
	b.LightInfluence = 0
	b.MaxDistance = cfg().Far
	b.Adornee = a
	b.Parent = a
	local t = UI.text("Damage", text, {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + (math.random() - 0.5) * 0.2, 0.6), Size = UDim2.fromScale(1, 0.6),
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = col, TextSize = size, Rotation = (math.random() - 0.5) * 12, Parent = b,
	})
	UI.halo(t)
	local s = Instance.new("UIScale")
	s.Scale = reduced() and 1 or 1.8
	s.Parent = t
	tween(s, 0.18, { Scale = 1 }, Enum.EasingStyle.Back)
	tween(b, life, { StudsOffsetWorldSpace = Vector3.new(0, rise, 0) })
	task.delay(life * 0.55, function() tween(t, life * 0.45, { TextTransparency = 1 }) end)
	Debris:AddItem(a, life + 0.1)
end

local function sparks(at, col, count, speed)
	if count <= 0 or not near(at) then return end
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch = true, false, false, false
	p.Transparency = 1
	p.Size = Vector3.one * 0.2
	p.CFrame = CFrame.new(at)
	p.Parent = workspace
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(col, color("Ink"))
	e.LightEmission = 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.25, 0.55)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Acceleration = Vector3.new(0, -30, 0)
	e.Drag = 3
	e.Rate = 0
	e.Parent = p
	e:Emit(count)
	Debris:AddItem(p, 1)
end

local function ringBurst(at, col, radius, time)
	if reduced() or not near(at) then return end
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Material = Enum.Material.Glass
	p.Color = col
	p.Transparency = 0.35
	p.Size = Vector3.new(0.05, 0.6, 0.6)
	local cam = workspace.CurrentCamera
	local face = cam and CFrame.lookAt(at, cam.CFrame.Position) or CFrame.new(at)
	p.CFrame = face * CFrame.Angles(0, math.rad(90), 0)
	p.Parent = workspace
	tween(p, time, { Size = Vector3.new(0.05, radius * 2, radius * 2), Transparency = 1 })
	Debris:AddItem(p, time + 0.05)
end

-- onSpot, combo, dmg come from the server; info = { perfect, crit, heat } (older servers send nothing)
function J.hit(vein, at, onSpot, combo, dmg, info)
	info = info or {}
	if typeof(at) ~= "Vector3" then return end
	local J_ = cfg()
	local q = quality()
	local tier = heatOf(combo or 0)
	local dmgText = tostring(math.floor((dmg or 0) + 0.5))
	if not onSpot then
		popup(at, dmgText, color("InkSoft"), 18, 1.6, 0.6)
		return
	end
	local col = heatColor(tier)
	if info.crit and info.perfect then
		popup(at + Vector3.new(0, 0.8, 0), "PERFECT CRIT", color(J_.CritColor), 34, 3.2, 1.1)
		popup(at, dmgText, color("Ink"), 30, 2.2, 0.9)
		sound(J_.Sounds.Crit, nil, 1.05, 0.55)
		sound(J_.Sounds.Perfect, nil, 1.2, 0.45)
		punchCamera(J_.KickCrit, J_.FovCrit)
		sparks(at, color(J_.CritColor), ({ 4, 14, 26, 40 })[q + 1], 26)
		ringBurst(at, color(J_.CritColor), 4.5, 0.32)
	elseif info.crit then
		popup(at + Vector3.new(0, 0.8, 0), "CRIT", color(J_.CritColor), 30, 2.8, 0.9)
		popup(at, dmgText, color("Ink"), 26, 2, 0.8)
		sound(J_.Sounds.Crit, nil, 1, 0.5)
		punchCamera(J_.KickCrit, J_.FovCrit * 0.7)
		sparks(at, color(J_.CritColor), ({ 3, 10, 20, 30 })[q + 1], 22)
		ringBurst(at, color(J_.CritColor), 3.5, 0.28)
	elseif info.perfect then
		popup(at + Vector3.new(0, 0.7, 0), "PERFECT", color(J_.PerfectColor), 28, 2.6, 0.85)
		popup(at, dmgText, color("Ink"), 24, 1.9, 0.75)
		sound(J_.Sounds.Perfect, nil, 1 + math.min(combo, 12) * 0.04, 0.45)
		punchCamera(J_.KickPerfect, J_.FovPerfect)
		sparks(at, color(J_.PerfectColor), ({ 2, 8, 14, 22 })[q + 1], 18)
		ringBurst(at, color(J_.PerfectColor), 3, 0.25)
	else
		popup(at, dmgText, col, 22, 1.8, 0.7)
		punchCamera(J_.KickHit, 0)
		sparks(at, col, ({ 0, 4, 8, 12 })[q + 1], 14)
	end
end

---------------------------------------------------------------------------
-- the break: a tally that counts up, then the finds
---------------------------------------------------------------------------
local tallyBusy = 0
local function tick(n, i)
	sound(cfg().Sounds.Tick, nil, 1 + i * 0.06 + n * 0.015, 0.3)
end

local function beam(vein, gradeKey, height)
	local rock = vein and vein.PrimaryPart
	if not rock or not near(rock.Position) then return end
	local G = UI.Grade[gradeKey]
	if not G then return end
	local col = gradeKey == "mythic" and color(cfg().MythicColor) or G.color -- gold is holy magic's
	local base = rock.Position - Vector3.new(0, rock.Size.Y / 2, 0)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(base)
	p.Parent = workspace
	local a0 = Instance.new("Attachment")
	a0.Parent = p
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, height, 0)
	a1.Parent = p
	local bm = Instance.new("Beam")
	bm.Attachment0, bm.Attachment1 = a0, a1
	bm.Color = ColorSequence.new(col)
	bm.LightEmission = 0.3
	bm.LightInfluence = 0
	bm.FaceCamera = true
	bm.Width0, bm.Width1 = 1.6, 0.4
	bm.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.7, 0.55), NumberSequenceKeypoint.new(1, 1) })
	bm.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	bm.TextureSpeed = 0.6
	bm.TextureLength = 4
	bm.Parent = p
	local l = Instance.new("PointLight")
	l.Color = col
	l.Range = 8
	l.Brightness = 1.5
	l.Shadows = false
	l.Parent = p
	if quality() >= 1 then
		local e = Instance.new("ParticleEmitter")
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(col)
		e.LightEmission = 0.3
		e.Size = NumberSequence.new(0.25, 0)
		e.Lifetime = NumberRange.new(1, 1.8)
		e.Speed = NumberRange.new(2, 5)
		e.SpreadAngle = Vector2.new(12, 12)
		e.EmissionDirection = Enum.NormalId.Top
		e.Rate = 6 * quality()
		e.Parent = a0
	end
	-- it fades after a while
	task.delay(cfg().BeamSeconds, function()
		tween(bm, 1, { Width0 = 0, Width1 = 0 })
		tween(l, 1, { Brightness = 0 })
		Debris:AddItem(p, 1.1)
	end)
	return p
end

local function lineRow(parent, order, label, value, col)
	local row = UI.new("Frame", { Name = "Line" .. order, LayoutOrder = order, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Parent = parent })
	local l = UI.text("HudValue", label, { Size = UDim2.new(0.7, 0, 1, 0), TextColor3 = color("InkSoft"), TextTransparency = 1, Parent = row })
	local v = UI.text("Damage", "", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.3, 0, 1, 0), TextSize = 18,
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = col or color("Ink"), Parent = row,
	})
	tween(l, 0.12, { TextTransparency = 0 })
	return row, v
end

-- loot = { {itemId, n} ... }; tally = { lines = { {label, value, kind} }, total, xp, heat, best, perfects, crits }
function J.tally(vein, loot, tally)
	if not tally then return false end
	local J_ = cfg()
	tallyBusy += 1
	local my = tallyBusy
	buildHud()
	local panel = UI.panel({
		Name = "Tally", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -170),
		Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, Parent = hudRoot,
	}, { plate = true })
	UI.padding(panel, 10, 14)
	UI.list(panel, 2)
	local ore = C.Ores[vein and vein:GetAttribute("Ore") or ""]
	local title = UI.text("WindowTitle", ore and ore.name or "Vein", { LayoutOrder = 0, Parent = panel })
	local hcol = heatColor(tally.heat or 0)
	local sub = UI.text("HudLabel", ("Best x%d  ·  %d perfect  ·  %d crit"):format(tally.best or 0, tally.perfects or 0, tally.crits or 0), {
		LayoutOrder = 1, TextColor3 = hcol, Parent = panel,
	})
	local scale = Instance.new("UIScale")
	scale.Scale = reduced() and 1 or 0.85
	scale.Parent = panel
	tween(scale, 0.2, { Scale = 1 }, Enum.EasingStyle.Back)
	task.spawn(function()
		local running = 0
		for i, ln in ipairs(tally.lines or {}) do
			if my ~= tallyBusy then break end
			local kind = ln[3]
			local col = kind == "heat" and hcol or kind == "perfect" and color(J_.PerfectColor) or kind == "luck" and color("Verdigris") or color("Ink")
			local _, v = lineRow(panel, 10 + i, ln[1], ln[2], col)
			-- count this line up with a tick each step
			local n = ln[2]
			local steps = math.clamp(n, 1, 8)
			for k = 1, steps do
				local shown = math.floor(n * k / steps + 0.5)
				v.Text = (i == 1 and "" or "+") .. shown
				tick(running + shown, i)
				task.wait(reduced() and 0 or J_.TickSeconds)
			end
			running += n
			local s = Instance.new("UIScale")
			s.Scale = reduced() and 1 or 1.3
			s.Parent = v
			tween(s, 0.15, { Scale = 1 }, Enum.EasingStyle.Back)
			task.wait(reduced() and 0 or J_.LineSeconds)
		end
		-- the total slams down
		UI.divider({ LayoutOrder = 90, Parent = panel })
		local row = UI.new("Frame", { LayoutOrder = 91, Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1, Parent = panel })
		UI.text("Judgement", "Ore", { Size = UDim2.new(0.5, 0, 1, 0), TextSize = 22, Parent = row })
		local tv = UI.text("Judgement", tostring(tally.total or running), {
			AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.new(0.5, 0, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = hcol, Parent = row,
		})
		local s = Instance.new("UIScale")
		s.Scale = reduced() and 1 or 2.2
		s.Parent = tv
		tween(s, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
		local big = (tally.total or running) / math.max(1, J_.TotalForMaxKick)
		punchCamera(J_.KickCrit * math.clamp(big, 0.3, 1.2), J_.FovCrit * math.clamp(big, 0.3, 1))
		sound(J_.Sounds.Total, nil, 0.9 + math.clamp(big, 0, 1) * 0.3, 0.55)
		if (tally.xp or 0) > 0 then
			UI.text("HudLabel", ("+%d mining xp"):format(math.floor(tally.xp + 0.5)), { LayoutOrder = 92, TextColor3 = color("InkSoft"), Parent = panel })
		end
		-- every find, the best grade first: a beam for Fine and better
		local bestKey, bestRank = nil, 0
		for _, l in ipairs(loot or {}) do
			local def = D.get(l[1])
			if def and l[2] > 0 then
				local word = def.rarity or (C.Ores[(l[1]:gsub("^Ore_", ""))] or {}).rarity
				local key = UI.gradeKey and UI.gradeKey(word) or "common"
				local rank = table.find(UI.GradeOrder, key) or 2
				local extra = l[1] ~= "Ore_" .. (vein and vein:GetAttribute("Ore") or "")
				local row2 = UI.new("Frame", { LayoutOrder = 100 + rank, Size = UDim2.new(1, 0, 0, 22), BackgroundTransparency = 1, Parent = panel })
				UI.text("HudValue", ("%s%d  %s"):format(extra and "found  " or "", l[2], def.name or l[1]), { Size = UDim2.new(0.68, 0, 1, 0), Parent = row2 })
				if UI.grade and rank >= 3 then
					pcall(function()
						UI.grade(word, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.fromScale(1, 0.5), Parent = row2 })
					end)
				end
				if rank > bestRank then bestKey, bestRank = key, rank end
			end
		end
		if bestKey and bestRank >= 3 then
			beam(vein, bestKey, J_.BeamHeight[bestKey] or 12)
			sound(J_.Sounds.Rare, nil, 0.9 + (bestRank - 3) * 0.08, 0.6)
		end
		task.wait(J_.TallyHold)
		tween(panel, 0.4, { Position = panel.Position + UDim2.fromOffset(0, 20) })
		for _, d in ipairs(panel:GetDescendants()) do
			if d:IsA("TextLabel") then tween(d, 0.4, { TextTransparency = 1 }) end
		end
		tween(panel, 0.4, { BackgroundTransparency = 1 })
		Debris:AddItem(panel, 0.5)
	end)
	return true
end

---------------------------------------------------------------------------
-- a level gained (Mining and Smithing are cheered; other skills keep the plain notice)
---------------------------------------------------------------------------
-- the shared pieces, for smithing (SmithJuice) and the other jobs: one look, one feel
J.fx = {
	popup = function(...) return popup(...) end,
	sparks = function(...) return sparks(...) end,
	ringBurst = function(...) return ringBurst(...) end,
	punch = function(...) return punchCamera(...) end,
	tick = function(...) return tick(...) end,
	sound = function(...) return sound(...) end,
	tween = function(...) return tween(...) end,
	reduced = reduced,
	quality = quality,
	color = color,
}

-- skills that get the ring and banner; other jobs join with CraftJuice.juiceSkill(name)
J.JuicedSkills = { Mining = true, Smithing = true }
function J.levelUp(skill, level)
	if not J.JuicedSkills[skill] then return false end
	local J_ = cfg()
	buildHud()
	sound(J_.Sounds.Level, nil, 1, 0.6)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if root then
		local col = color(J_.LevelColor)
		for i = 0, 2 do
			task.delay(i * 0.12, function()
				local p = Instance.new("Part")
				p.Shape = Enum.PartType.Cylinder
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Material = Enum.Material.Glass
				p.Color = col
				p.Transparency = 0.3
				p.Size = Vector3.new(0.1, 1, 1)
				p.CFrame = CFrame.new(root.Position - Vector3.new(0, 2.6 - i * 1.4, 0)) * CFrame.Angles(0, 0, math.rad(90))
				p.Parent = workspace
				tween(p, 0.8, { Size = Vector3.new(0.1, 14, 14), Transparency = 1 })
				Debris:AddItem(p, 0.85)
			end)
		end
		if quality() >= 1 then
			local a = Instance.new("Attachment")
			a.Parent = root
			local e = Instance.new("ParticleEmitter")
			e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			e.Color = ColorSequence.new(col, color("Ink"))
			e.LightEmission = 0.3
			e.Size = NumberSequence.new(0.4, 0)
			e.Lifetime = NumberRange.new(0.8, 1.4)
			e.Speed = NumberRange.new(6, 12)
			e.SpreadAngle = Vector2.new(25, 25)
			e.EmissionDirection = Enum.NormalId.Top
			e.Acceleration = Vector3.new(0, -12, 0)
			e.Rate = 0
			e.Parent = a
			e:Emit(10 * quality())
			Debris:AddItem(a, 2)
		end
	end
	local banner = UI.text("RegionTitle", ("%s %d"):format(skill, level), {
		AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.28), Size = UDim2.fromOffset(640, 60),
		TextXAlignment = Enum.TextXAlignment.Center, TextColor3 = color(J_.LevelColor), TextTransparency = 1, Parent = hudRoot,
	})
	UI.halo(banner)
	local eyebrow = UI.text("Eyebrow", "Level gained", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0.28, -32), Size = UDim2.fromOffset(640, 16),
		TextXAlignment = Enum.TextXAlignment.Center, TextTransparency = 1, Parent = hudRoot,
	})
	local s = Instance.new("UIScale")
	s.Scale = reduced() and 1 or 1.25
	s.Parent = banner
	tween(banner, UI.Motion.Reveal * 0.4, { TextTransparency = 0 })
	tween(eyebrow, UI.Motion.Reveal * 0.4, { TextTransparency = 0 })
	tween(s, UI.Motion.Reveal, { Scale = 1 }, Enum.EasingStyle.Back)
	task.delay(2.6, function()
		tween(banner, 0.6, { TextTransparency = 1 })
		tween(eyebrow, 0.6, { TextTransparency = 1 })
		Debris:AddItem(banner, 0.7)
		Debris:AddItem(eyebrow, 0.7)
	end)
	return true
end

return J
