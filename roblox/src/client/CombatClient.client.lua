-- Elysium: Ringbearers — combat and movement animation (client)
-- Put this LocalScript in StarterPlayer > StarterPlayerScripts.
--
-- Every client animates every character locally, from the same keyframed
-- clips the server uses to decide hits (ReplicatedStorage.Clips, baked from
-- the weapon's moveset in ReplicatedStorage.Movesets). Nothing is uploaded
-- to Roblox and nothing is driven by physics: each joint is written every
-- frame as   movement (Locomotion)  *  combat (stance or clip)   and then
-- passed through CharacterLayers (flinches, hurt poses).
--
-- Controls (KeyCodes are key positions, so they sit the same on AZERTY):
--   Left click  light chain (the last hit is the flourish finisher)
--               while sprinting or right after a dash: the sprint attack
--               in the air: the falling attack
--   R           heavy (hold to charge where the weapon allows it)
--   T           the weapon's skill, if it has one
--   Right click feint (early in a light's wind-up)
--   F           parry on the press; held, the guard stays up as a block
--   Q           dash, by build: shoulder charge / roll, slide, backflip / blink
--   double-tap W or Left Ctrl   sprint         1-4   starter weapons
--   F6          weapon debug: edge direction, tip path and hitboxes (only after an admin has switched it on in F2, Tools)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")

local ACFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local KIN = require(ReplicatedStorage:WaitForChild("Kinematics"))
local CLIPS = require(ReplicatedStorage:WaitForChild("Clips"))
local MOVESETS = require(ReplicatedStorage:WaitForChild("Movesets"))
local REACTIONS = require(ReplicatedStorage:WaitForChild("Reactions"))
local WEAPONS = require(ReplicatedStorage:WaitForChild("WeaponData"))
local ANIM = require(ReplicatedStorage:WaitForChild("WeaponAnims"))
local LOCO = require(ReplicatedStorage:WaitForChild("Locomotion"))
local PARKOUR = ReplicatedStorage:FindFirstChild("Parkour") and require(ReplicatedStorage.Parkour) -- optional: momentum moves
-- [ElysiumFight] hit reactions / hurt poses (ConditionClient) and fist styles
local LAYERS = require(ReplicatedStorage:WaitForChild("CharacterLayers"))
local STYLES = require(ReplicatedStorage:WaitForChild("FightingStyles"))
local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local BOXES = require(ReplicatedStorage:WaitForChild("HitboxData"))
local WAY = ReplicatedStorage:FindFirstChild("SwingWay") and require(ReplicatedStorage.SwingWay) -- [ElysiumStrikes] optional: the strikes read the blade's exact way from it
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
local GUESS = require(ReplicatedStorage:WaitForChild("TouchGuess"))
local RECOIL = require(ReplicatedStorage:WaitForChild("Recoil")) -- a blade that steel stops goes back the way it came
local FIRST = require(ReplicatedStorage:WaitForChild("FirstWord")) -- what your own screen shows before the server has answered
local OWN: { [string]: any } = { down = false, downAt = 0, refused = false, early = false, parryReady = 0, dodgeReady = 0, skillReady = 0, rung = {} } -- your own keys and clocks
local TRAVEL = require(ReplicatedStorage:WaitForChild("TravelCam")) -- the field of view without the wide roaming view on top
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
-- riding poses, when the horse system is installed
local RIDING
do
	local mod = ReplicatedStorage:FindFirstChild("RidingAnim")
	local ok, res = pcall(function() return mod and require(mod) end)
	RIDING = ok and res or nil
end

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("CombatRemote")
local FPS = ACFG.FPS
local K = ACFG.Keying
local BASE_FOV = 70
local COMBAT_LINGER = 6 -- seconds the guard stays up after the last sign of a fight
local ZERO = { 0, 0, 0 }
local function clock() return os.clock() end

---------------------------------------------------------------------------
-- HUD (the prototype bars; skipped when the game's own HUD is installed)
---------------------------------------------------------------------------
local showPopup = function() end
if not script.Parent:FindFirstChild("HUDClient") then
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatHUD"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -24)
	frame.Size = UDim2.fromOffset(320, 64)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.Parent = frame
	local function makeBar(name, color)
		local back = Instance.new("Frame")
		back.Name = name
		back.Size = UDim2.new(1, 0, 0, 16)
		back.BackgroundColor3 = ACFG.Hue.bg
		back.BorderSizePixel = 0
		back.Parent = frame
		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		fill.Parent = back
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBold
		label.TextSize = 12
		label.TextColor3 = ACFG.Hue.ink
		label.Text = name
		label.Parent = back
		return fill, label
	end
	local hpFill, hpLabel = makeBar("Health", ACFG.Hue.health)
	local poiseFill, poiseLabel = makeBar("Poise", ACFG.Hue.stamina)
	local resFill, resLabel = makeBar("Resolve", ACFG.Hue.mana)
	local popup = Instance.new("TextLabel")
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.fromScale(0.5, 0.3)
	popup.Size = UDim2.fromOffset(400, 50)
	popup.BackgroundTransparency = 1
	popup.Font = Enum.Font.GothamBlack
	popup.TextSize = 36
	popup.TextStrokeTransparency = 0.3
	popup.Text = ""
	popup.Parent = gui
	local popupToken = 0
	showPopup = function(text, color)
		popupToken += 1
		local token = popupToken
		popup.Text = text
		popup.TextColor3 = color
		task.delay(0.8, function()
			if popupToken == token then popup.Text = "" end
		end)
	end
	RunService.RenderStepped:Connect(function()
		local char = player.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum then return end
		hpFill.Size = UDim2.fromScale(math.clamp(hum.Health / hum.MaxHealth, 0, 1), 1)
		hpLabel.Text = ("Health %d"):format(math.floor(hum.Health))
		local p, mp = char:GetAttribute("Poise") or 0, char:GetAttribute("MaxPoise") or 100
		local r, mr = char:GetAttribute("Resolve") or 0, char:GetAttribute("MaxResolve") or 100
		poiseFill.Size = UDim2.fromScale(p / mp, 1)
		poiseLabel.Text = ("Poise %d"):format(p)
		resFill.Size = UDim2.fromScale(r / mr, 1)
		resLabel.Text = ("Resolve %d"):format(r)
	end)
end

---------------------------------------------------------------------------
-- Effects: sounds, sparks, trails, the heavy glint
---------------------------------------------------------------------------
local fxFolder = Instance.new("Folder")
fxFolder.Name = "SwingFX"
fxFolder.Parent = workspace

local function playSound(def, parent, pitch)
	if not (def and parent and parent.Parent) then return end
	local s = Instance.new("Sound")
	s.SoundId = def.id
	s.Volume = def.volume or 0.5
	s.PlaybackSpeed = (def.speed or 1) * (pitch or 1)
	s.RollOffMaxDistance = 90
	s.RollOffMinDistance = 8
	s.Parent = parent
	s:Play()
	Debris:AddItem(s, 3)
end

-- effects are not spawned where they cannot be seen
local function tooFar(pos, range)
	local cam = workspace.CurrentCamera
	return cam ~= nil and (cam.CFrame.Position - pos).Magnitude > (range or ACFG.Feel.FxRange)
end

local function fxPart(size, cframe, transparency, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color or ACFG.Trail.Base
	p.Transparency = transparency
	p.Size = size
	p.CFrame = cframe
	p.Parent = fxFolder
	return p
end

-- a burst of sparks at a point (cosmetic only)
local function sparks(pos, dir, def)
	if not def or tooFar(pos) then return end
	local p = fxPart(Vector3.new(0.2, 0.2, 0.2), CFrame.lookAt(pos, pos + (dir.Magnitude > 0.01 and dir or Vector3.yAxis)), 1)
	local e = Instance.new("ParticleEmitter")
	e.Color = ColorSequence.new(def.color)
	e.LightEmission = 0.9
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.28), NumberSequenceKeypoint.new(1, 0) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.12, 0.3)
	e.Speed = NumberRange.new(def.speed * 0.5, def.speed)
	e.SpreadAngle = Vector2.new(55, 55)
	e.Acceleration = Vector3.new(0, -40, 0)
	e.Drag = 3
	e.Rate = 0
	e.EmissionDirection = Enum.NormalId.Front
	e.Parent = p
	e:Emit(def.count)
	Debris:AddItem(p, 0.6)
end

-- a ring that bursts out and fades (parry flash, heavy impact)
local function shockwave(pos, normal, size, color)
	if tooFar(pos) then return end
	local cf = CFrame.lookAt(pos, pos + normal) * CFrame.Angles(0, math.rad(90), 0)
	local p = fxPart(Vector3.new(0.08, 0.6, 0.6), cf, 0.15, color)
	p.Shape = Enum.PartType.Cylinder
	TweenService:Create(p, TweenInfo.new(0.2, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), {
		Size = Vector3.new(0.08, size, size), Transparency = 1,
	}):Play()
	Debris:AddItem(p, 0.25)
end

local function flashLight(pos, color, brightness)
	if tooFar(pos) then return end
	local p = fxPart(Vector3.new(0.4, 0.4, 0.4), CFrame.new(pos), 0.2, color)
	p.Shape = Enum.PartType.Ball
	local l = Instance.new("PointLight")
	l.Color = color
	l.Brightness = brightness
	l.Range = 16
	l.Parent = p
	TweenService:Create(p, TweenInfo.new(0.18), { Transparency = 1, Size = Vector3.new(2.4, 2.4, 2.4) }):Play()
	TweenService:Create(l, TweenInfo.new(0.18), { Brightness = 0 }):Play()
	Debris:AddItem(p, 0.22)
end

-- small camera kick toward the hit (your own heavy hits) or a shake (hits you take)
local kickToken = 0
local function cameraKick(magnitude, duration, shake)
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if not hum or magnitude <= 0 then return end
	kickToken += 1
	local token = kickToken
	local start = clock()
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = (clock() - start) / duration
		if u >= 1 or not hum.Parent or kickToken ~= token then
			conn:Disconnect()
			if kickToken == token then hum.CameraOffset = Vector3.zero end
			return
		end
		local k = magnitude * (1 - u) * (1 - u)
		if shake then
			hum.CameraOffset = Vector3.new((math.random() - 0.5) * k, (math.random() - 0.5) * k, 0)
		else
			hum.CameraOffset = Vector3.new(0, 0, -k)
		end
	end)
end

-- what strikes: the part that carries the trail, and where along it
local LIMB_PART = { RFist = "RightHand", LFist = "LeftHand", RFoot = "RightFoot", LFoot = "LeftFoot", RKnee = "RightLowerLeg",
	LKnee = "LeftLowerLeg", RElbow = "RightLowerArm", LElbow = "LeftLowerArm", Head = "Head", Shoulder = "RightUpperArm", Body = "UpperTorso" }

local function gripOf(char, name)
	local model = char:FindFirstChild(name)
	return model and (model.PrimaryPart or model:FindFirstChild("Grip")), model
end

local function strikerPart(char, wdef, src)
	if src == nil or src == "R" or src == "Butt" or src == "Both" then
		local grip = gripOf(char, "EquippedWeapon")
		if grip then
			local reach = wdef and wdef.Reach or 3
			if src == "Butt" then return grip, 0, -(wdef and wdef.Butt or 1) end
			if src == "Both" then return grip, -(wdef and wdef.Butt or 1), reach end
			return grip, reach * (wdef and wdef.StrikeFrom or 0.2), reach
		end
		src = "RFist"
	end
	if src == "L" then
		local grip = gripOf(char, "OffHandWeapon")
		if grip then
			local reach = wdef and wdef.Reach or 3
			return grip, reach * 0.2, reach
		end
		src = "LFist"
	end
	if src == "Shield" then
		local grip = gripOf(char, "OffHandWeapon")
		if grip then return grip, -1.2, 1.2 end
		src = "LElbow"
	end
	local part = char:FindFirstChild(LIMB_PART[src] or "RightHand")
	if part then return part, 0.3, -0.5 end
	return nil
end

-- The swing trail of a move: thin and pale for lights, thick and coloured for heavies.
local function setTrail(char, wdef, move, on)
	local part, from, to = strikerPart(char, wdef, move.src)
	if not part then return end
	local trail = part:FindFirstChild("SwingTrail")
	if not on then
		if trail then trail.Enabled = false end
		return
	end
	local T = ACFG.Trail[move.kind] or ACFG.Trail.light
	local a0, a1 = part:FindFirstChild("TrailBase"), part:FindFirstChild("TrailTip")
	if not trail then
		a0 = Instance.new("Attachment")
		a0.Name = "TrailBase"
		a0.Parent = part
		a1 = Instance.new("Attachment")
		a1.Name = "TrailTip"
		a1.Parent = part
		trail = Instance.new("Trail")
		trail.Name = "SwingTrail"
		trail.Attachment0, trail.Attachment1 = a0, a1
		trail.MinLength = 0
		trail.LightInfluence = 0
		trail.FaceCamera = false
		trail.Parent = part
	end
	-- the trail covers `width` of the striking length, measured back from the tip
	a1.Position = Vector3.new(0, to, 0)
	a0.Position = Vector3.new(0, to + (from - to) * T.width, 0)
	local base = char:GetAttribute("FxColor") or (wdef and wdef.TrailColor) or T.tint or ACFG.Trail.Base
	trail.Color = ColorSequence.new(base, base:Lerp(ACFG.Trail.Base, 0.5))
	trail.LightEmission = T.tint and 0.9 or 0.6
	trail.Lifetime = T.life
	trail.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, T.alpha), NumberSequenceKeypoint.new(1, 1) })
	trail.WidthScale = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.3) })
	trail.Enabled = true
end

-- Heavy startup: a glint on the weapon and an audio cue, so a heavy reads at once.
local function glint(char, wdef, move)
	local part, _, to = strikerPart(char, wdef, move.src)
	if not part or tooFar(part.Position) then return end
	local G = ACFG.Glint
	playSound(ACFG.Sounds.HeavyCue, part)
	local star = fxPart(Vector3.new(0.2, 0.2, 0.2), part.CFrame, 0, G.Color)
	star.Shape = Enum.PartType.Ball
	local light = Instance.new("PointLight")
	light.Color = G.Color
	light.Brightness = 3
	light.Range = 10
	light.Parent = star
	local start = clock()
	local life = G.Frames / FPS
	local conn
	conn = RunService.RenderStepped:Connect(function()
		local u = (clock() - start) / life
		if u >= 1 or not part.Parent then
			conn:Disconnect()
			star:Destroy()
			return
		end
		local s = G.Size * math.sin(u * math.pi) * 0.35 + 0.1
		star.Size = Vector3.new(s, s, s)
		star.Transparency = u * u
		star.CFrame = part.CFrame * CFrame.new(0, to * 0.85, 0)
	end)
end

---------------------------------------------------------------------------
-- Rigs: one per animated character
---------------------------------------------------------------------------
local rigs = {}

-- how long this body's legs are next to a stock body's: the stride is solved in that measure
local function legScale(r)
	local rig = KIN.rigOf(r.char)
	local hip, knee, ankle = rig.joints.RH, rig.joints.RK, rig.joints.RA
	if not (hip and knee and ankle) then return 1 end
	local len = (hip.fix * knee.p0).Position.Magnitude + (knee.fix * ankle.p0).Position.Magnitude
	return math.clamp(len / (KIN.Leg.Thigh + KIN.Leg.Shin), 0.6, 1.8)
end

local function getRig(char)
	local r = rigs[char]
	if r then return r end
	r = {
		char = char, joints = {}, loco = LOCO.new(), locoOpts = { armed = "none" },
		legW = 0, fullW = 0, scale = 1,
		stance = "Guard", guardMode = "off", combatUntil = 0, relaxed = false,
		carryW = 0, ikW = 0, welds = {}, carryPose = {}, chain = 0, chainExpires = 0,
	}
	for key, j in pairs(ANIM.Joints) do
		local part = char:FindFirstChild(j[1])
		local joint = part and part:FindFirstChild(j[2])
		if joint and (joint:IsA("Motor6D") or joint:IsA("AnimationConstraint")) then
			r.joints[key] = joint
		end
	end
	r.scale = legScale(r)
	-- stop any stock animation that still plays on this character
	local hum = char:FindFirstChildOfClass("Humanoid")
	local animator = hum and hum:FindFirstChildOfClass("Animator")
	if animator then
		for _, track in ipairs(animator:GetPlayingAnimationTracks()) do track:Stop(0) end
		animator.AnimationPlayed:Connect(function(track) track:Stop(0) end)
	end
	rigs[char] = r
	char.AncestryChanged:Connect(function(_, parent)
		if not parent then rigs[char] = nil end
	end)
	return r
end

-- Every change of what drives the body (a new clip, a cancel, a new stance) runs on
-- from the pose and the speed on screen (Clips.blendStart): nothing pops or freezes.
local function startFade(r, frames)
	CLIPS.blendStart(r, frames, clock())
end

local function refreshWeapon(r)
	local char = r.char
	local weapon = char:GetAttribute("Weapon")
	local style = char:GetAttribute("FightStyle")
	if r.weapon == weapon and r.style == style then return end
	r.weapon, r.style = weapon, style
	r.scale = legScale(r)
	r.wdef = weapon and WEAPONS[weapon] or nil
	r.set = r.wdef and MOVESETS.forWeapon(r.wdef, style) or nil
	REACTIONS.prepare(r.set and r.set.Guard)
	r.welds = {}
	r.chain = 0
	startFade(r, 12)
end

local function markCombat(char)
	local r = rigs[char]
	if r then r.combatUntil = clock() + COMBAT_LINGER end
end

local function frameOf(p, t)
	if p.holdAt then return p.holdAt end
	if p.freezeUntil and t < p.freezeUntil then return p.freezeFrame end
	return (t - p.t0) * FPS * p.rate
end

local function setRate(p, rate, t)
	local frame = frameOf(p, t)
	p.rate = rate
	p.t0 = math.max(t, p.freezeUntil or 0) - frame / (FPS * rate) -- (a freeze still runs to its end)
end

-- hit-stop: the clip freezes for a few frames on contact. `touched` = the frame of the clip in which the server saw the
-- weapon arrive: a fast blade that is still short of it here is shown in the target, and stands until its own time gets there.
local function freeze(p, frames, t, touched)
	if not p or p.holdAt then return end
	local feel, frame, ahead = ACFG.Feel, frameOf(p, t), 0
	if touched and p.kind == "attack" then
		ahead = math.min(touched + feel.HitStopIn, p.clip.marks.HitEnd) - frame
		if ahead < 0 or ahead > feel.HitStopAhead then ahead = 0 end -- already past it, or a blow of an earlier clip
	end
	p.freezeFrame = frame + ahead
	-- (a blow that meets two bodies stands still for both, one after the other, as on the server)
	p.freezeUntil = math.max(t, p.freezeUntil or 0) + (frames + ahead / p.rate) / FPS
	p.t0 = p.freezeUntil - p.freezeFrame / (FPS * p.rate)
end

local function bodyOf(char, at)
	return GUESS.body(char, at, Players:GetPlayerFromCharacter(char) ~= nil)
end

local function aimOf(r, root)
	local rig = KIN.rigOf(r.char)
	rig.scale = r.char:GetScale()
	return { root = root.CFrame, rig = rig, wdef = r.wdef, weapon = r.weapon }
end

-- it was no block after all: the blow goes on
local function unblock(r, p)
	if not p.blocked then return end
	p.blocked = nil
	if p.bounce then p.bounce = nil startFade(r, K.BlendIn) end
end

-- what a blow shows once it was blocked (Recoil): nil while it goes on as it was
local function rebound(r, p, frame)
	local b, cfg = p.bounce, ACFG.Recoil
	if not b then
		if not p.freezeFrame then return nil end -- the touch is still to come
		local at = frame - p.freezeFrame <= cfg.Late and p.freezeFrame or frame
		if at > p.clip.marks.HitEnd + cfg.Late or p.move.rehit then p.blocked = nil return nil end -- the word came too late, or a blow of many touches
		b = RECOIL.start(p.clip, at, r.wdef, p.move, cfg.Block.Tip)
		p.bounce = b
		if p.trailOn then setTrail(r.char, r.wdef, p.move, false) p.trailOn = false end
	elseif b.live and frame >= b.home then
		p.bounce, p.blocked = nil, nil -- the next strike of the same blow
		return nil
	end
	return b
end

-- Your own blow: word of a hit comes a whole ping after your blade went through. So it stops at the touch you see (TouchGuess), and the
-- server's word only settles how long. Whatever it does not confirm is made up for in small steps.
local function foresee(r, p, frame, t)
	local feel, marks = ACFG.Feel, p.clip.marks
	if not p.met then p.met, p.stops, p.told, p.owed, p.ticked = {}, {}, {}, 0, t end
	while p.stops[1] and t - p.stops[1].at > feel.HitStopWait do -- it was no hit
		p.owed += table.remove(p.stops, 1).frames
	end
	local most = (t - p.ticked) * FPS * feel.HitStopRepay
	p.ticked = t
	if p.freezeUntil and t < p.freezeUntil then return frame end
	local paid = math.clamp(p.owed, -most, most)
	p.owed, p.t0 = p.owed - paid, p.t0 - paid / FPS
	if p.blocked == "guess" and #p.stops == 0 then unblock(r, p) end
	local root = r.char:FindFirstChild("HumanoidRootPart")
	if not root or frame <= marks.HitStart or (p.swept or 0) >= marks.HitEnd then return frame end
	local bodies = {}
	for char, o in pairs(rigs) do
		local at = o ~= r and char:FindFirstChild("HumanoidRootPart")
		if at and (at.Position - root.Position).Magnitude <= (r.wdef.Reach or 3) + 6 * r.char:GetScale() then table.insert(bodies, bodyOf(char, at)) end
	end
	if #bodies == 0 then return frame end
	local body, touched = GUESS.sweep(p, frame, aimOf(r, root), bodies)
	if not body then return frame end
	local o, frames = rigs[body.char], p.told[body.char]
	if frames then
		p.told[body.char] = nil
	else
		frames = o and o.guardMode ~= "off" and feel.HitStop.block or feel.HitStop[p.move.kind] or feel.HitStop.light
		table.insert(p.stops, { who = body.char, frames = frames, at = t })
		OWN.touch(body.char, o, p.move)
		if o and o.guardMode ~= "off" and not p.blocked then p.blocked = "guess" end -- their guard is up: the blade springs back at once
	end
	p.freezeFrame = math.min(touched + feel.HitStopIn, marks.HitEnd)
	p.freezeUntil = t + frames / FPS
	p.t0 = p.freezeUntil - p.freezeFrame / (FPS * p.rate)
	return p.freezeFrame
end

-- The server's word on a blow: stops the clip, unless it stopped by itself already, or is about to.
local function hitStop(r, who, frames, t, touched)
	local p = r.play
	if p and p.met then
		for i, stop in ipairs(p.stops) do
			if stop.who == who then
				p.owed += stop.frames - frames
				table.remove(p.stops, i)
				return
			end
		end
		local root, at = r.char:FindFirstChild("HumanoidRootPart"), who:FindFirstChild("HumanoidRootPart")
		local body = root and at and bodyOf(who, at)
		if body and not (p.met[who] and p.met[who].shown) and GUESS.ahead(p, frameOf(p, t), aimOf(r, root), body) then
			p.told[who] = frames
			return
		end
		p.met[who] = { near = math.huge, shown = frameOf(p, t), wound = touched } -- (no second stop for the same touch)
	end
	freeze(p, frames, t, touched)
end

local function stopPlay(r, blendFrames)
	local p = r.play
	if not p then return end
	if p.move and p.trailOn then setTrail(r.char, r.wdef, p.move, false) end
	r.play = nil
	startFade(r, blendFrames or K.BlendOut)
end

local function play(r, clip, opts)
	local p = r.play
	if p and p.move and p.trailOn then setTrail(r.char, r.wdef, p.move, false) end
	startFade(r, opts.blend or K.BlendIn)
	local t = clock()
	p = { clip = clip, kind = opts.kind, move = opts.move, t0 = t, rate = opts.rate or 1, fired = {}, lastMove = 0 }
	if opts.startFrame then p.t0 = t - opts.startFrame / (FPS * p.rate) end
	r.play = p
	r.combatUntil = t + COMBAT_LINGER
	return p
end

local function startAttack(r, move, rate, predicted)
	if not (r.set and r.wdef) then return nil end
	-- the higher this weapon's level, the more the body does; frames and hits stay the same
	local grade = MOVESETS.grade(r.char:GetAttribute("WeaponLevel"))
	local clip = MOVESETS.clip(r.weapon, r.wdef, r.set, move, grade)
	local p = play(r, clip, { kind = "attack", move = move, rate = rate })
	p.predicted = predicted and clock() or nil
	if move.kind ~= "heavy" and move.kind ~= "skill" then
		r.lightLast = BOXES.last(p.t0 + clip.marks.HitStart / FPS / p.rate, r.weapon, move.slot == "Light" and move.index or nil, r.set.Chain)
	end
	r.guardMode = "off"
	return p
end

local ZERO_POSE = {}
local heavyDown = false -- your own heavy key, for charging
local function stancePose(r)
	local set = r.set
	if not set then return ZERO_POSE end
	if r.stance == "Block" then return set.Block or set.Guard or {} end
	if r.stance == "Idle" then return set.Idle or set.Guard or {} end
	return set.Guard or {}
end

-- how far the stance's bent knees lower the hips
local function stanceSink(r)
	local set = r.set
	local sink = set and set.Sink
	return sink and (sink[r.stance] or sink.Guard) or 0
end

---------------------------------------------------------------------------
-- The frame: build every joint of every character
---------------------------------------------------------------------------
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- the ground under the feet: only what a body can stand on, only for bodies near the camera
local footParams = RaycastParams.new()
footParams.FilterType = Enum.RaycastFilterType.Exclude
footParams.RespectCanCollide = true
local function standHeight(hum, root) return hum.HipHeight + root.Size.Y / 2 end
local function wireFeet(r, root, hum)
	r.ground = function(x, z, y)
		local stand = standHeight(hum, root)
		footParams.FilterDescendantsInstances = { r.char }
		local hit = workspace:Raycast(Vector3.new(x, y - stand + 1.6, z), Vector3.new(0, -3, 0), footParams)
		if not hit then return nil end
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if model and model:FindFirstChildOfClass("Humanoid") then return nil end -- never up on another's boots
		return hit.Position.Y + stand - y, hit.Normal
	end
	r.onFoot = function(side, x, z, y, kind, strength)
		-- (someone struck or falling has effects of their own)
		if r.play and r.play.kind == "react" then return end
		FOOTFALL.fire(r.char, side, Vector3.new(x, y - standHeight(hum, root), z), kind, strength)
	end
end
local TWIST = KIN.Twist -- the joints whose turn about their own length is told apart
local LEG_BLOWS = { LFoot = true, RFoot = true, LKnee = true, RKnee = true }
local LEGS = { RH = true, LH = true, RK = true, LK = true, RA = true, LA = true }
local clipScratch = {}
local scratchAngles = { 0, 0, 0 }

local function sourcePose(r, t)
	-- returns pose, roll, yaw, drop, full (the clip owns the whole body)
	local p = r.play
	if p and p.kind == "recoil" then
		local n = (t - p.t0) * FPS
		if n < p.total then
			local pose, roll, yaw, drop = RECOIL.parried(p.bounce, n, p.total, stancePose(r), stanceSink(r), clipScratch)
			return pose, roll, yaw, drop, false
		end
		stopPlay(r, K.BlendOut)
		p = nil
	end
	if p then
		local clip = p.clip
		local frame = frameOf(p, t)
		if frame >= clip.len and not clip.hold then
			-- finished: back to the stance (the clip ends on the guard, so this is seamless)
			if p.kind == "attack" then
				if p.move.kind == "finisher" then r.chain = 0 end
				r.chainExpires = t + ACFG.Input.ChainResetFrames / FPS
			end
			stopPlay(r, clip.settle or K.BlendOut)
			return stancePose(r), 0, 0, stanceSink(r), false
		end
		if p.predicted and t - p.predicted > 0.45 then
			stopPlay(r, K.CancelBlend) -- the server never confirmed this swing
			return stancePose(r), 0, 0, stanceSink(r), false
		end
		local marks = clip.marks
		if p.kind == "attack" and marks.ChargeAt and r.char == player.Character and not p.chargeDone then
			-- your own charge is held locally, exactly as the server holds it
			if not p.holdAt and frame >= marks.ChargeAt then
				if heavyDown then
					p.holdAt, p.holdT0 = marks.ChargeAt, t
				else
					p.chargeDone = true
				end
			elseif p.holdAt and (not heavyDown or (t - p.holdT0) * FPS >= clip.charge.max) then
				p.t0 = t - p.holdAt / (FPS * p.rate)
				p.holdAt, p.chargeDone = nil, true
			end
			frame = frameOf(p, t)
		end
		local bounce
		if p.kind == "attack" then
			local move = p.move
			if r.char == player.Character and not p.holdAt then frame = foresee(r, p, frame, t) end
			bounce = p.blocked and rebound(r, p, frame)
			if marks.Glint and not p.fired.glint and frame >= marks.Glint then
				p.fired.glint = true
				glint(r.char, r.wdef, move)
			end
			local on = if clip.windows then CLIPS.wounds(clip, frame, 2) else frame >= marks.HitStart - 2 and frame <= marks.HitEnd + K.FollowFrames
			if bounce then on = false end
			if WAY and not bounce then WAY.note(r.char, clip, move, r.wdef, frame) end
			if not on and clip.windows then p.fired.swing = nil end -- the second blow is heard as well
			if on and not p.fired.swing then
				p.fired.swing = true
				local heavy = move.kind ~= "light" and move.kind ~= "sprint"
				playSound(heavy and ACFG.Sounds.SwingHeavy or ACFG.Sounds.SwingLight, r.char:FindFirstChild("HumanoidRootPart"), 1 / math.max(0.6, p.rate) ^ 0.3)
			end
			if on ~= (p.trailOn or false) then
				p.trailOn = on
				setTrail(r.char, r.wdef, move, on)
			end
		elseif p.kind == "parry" then
			-- held past the window: the deflection settles into the block
			if r.guardMode == "parry" and frame > marks.ParryEnd + 1 then
				r.guardMode = "block"
				stopPlay(r, ACFG.Block.RaiseFrames)
				return stancePose(r), 0, 0, stanceSink(r), false
			end
		end
		if bounce then
			local pose, roll, yaw, drop = RECOIL.blocked(bounce, frame, stancePose(r), stanceSink(r), clipScratch)
			return pose, roll, yaw, drop, false
		end
		local pose, roll, yaw = CLIPS.sample(clip, math.min(frame, clip.len), clipScratch)
		local drop = clip.drop and CLIPS.track(clip.drop, frame) or 0
		if clip.alive and frame > clip.len then CLIPS.breathe(clip, pose, frame - clip.len) end
		if p.holdAt then
			-- a held charge trembles with the strain
			local s = math.sin(t * 38) * 1.4
			local rs = pose.RS
			if rs then rs[1] += s end
		end
		return pose, roll, yaw, drop, clip.full == true
	end
	return stancePose(r), 0, 0, stanceSink(r), false
end

RunService.PreSimulation:Connect(function(dt)
	local t = clock()
	OWN.tick(t)
	for char, r in pairs(rigs) do
		if r.guardMode == "whiff" and not (r.play and r.play.kind == "parry") then r.guardMode = "off" end -- the tapped parry has played out
		local root = char:FindFirstChild("HumanoidRootPart")
		local hum = char:FindFirstChildOfClass("Humanoid")
		-- far characters are left as they stand: nothing is posed beyond sight
		if char ~= player.Character and root and tooFar(root.Position, ACFG.Feel.AnimRange) then continue end
		local w = r.wdef
		local phase = char:GetAttribute("CombatPhase") or "idle"

		-- which stance the body rests in ------------------------------------------
		local busy = r.play ~= nil or r.guardMode ~= "off" or phase ~= "idle"
		if busy then r.combatUntil = math.max(r.combatUntil, t + 1) end
		local relaxed = (not busy) and t >= r.combatUntil
		local stance = (r.guardMode == "block" and "Block") or (relaxed and "Idle") or "Guard"
		if stance ~= r.stance then
			if not r.play then
				startFade(r, stance == "Idle" and 36 or (stance == "Block" and ACFG.Block.RaiseFrames or 10))
			end
			r.stance = stance
		end
		r.relaxed = relaxed

		-- combat layer: stance or clip, blended over what the last one left ------------------
		local src, roll, yaw, cdrop, full = sourcePose(r, t)
		local shown
		shown, roll, yaw, cdrop = CLIPS.blendApply(r, src, roll, yaw, cdrop, t)
		local attackingNow = r.play ~= nil and r.play.kind == "attack"
		-- how far a whole-body clip has taken over from the movement layer
		r.fullW += ((full and 1 or 0) - r.fullW) * (1 - math.exp(-22 * dt))
		if math.abs((full and 1 or 0) - r.fullW) < 0.01 then r.fullW = full and 1 or 0 end

		-- movement layer (its feet are solved under the hips of the combat layer) ------------
		local pose, drop, weights
		local riding = false
		local sprinting = char:GetAttribute("Sprinting") == true
		r.upperMove = (r.upperMove or 1) + ((attackingNow and 0.35 or 1) - (r.upperMove or 1)) * (1 - math.exp(-22 * dt)) -- eased: a blow out of a vault or a slide must not jump
		local carryClass = w and w.Carry ~= "none" and w.Carry or nil
		local wantCarry = carryClass and not r.play and r.guardMode == "off" and (relaxed or sprinting)
		if root and hum and hum.Health > 0 then
			rayParams.FilterDescendantsInstances = { char }
			local reach = hum.HipHeight + root.Size.Y / 2 + 0.9
			local grounded = workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), rayParams) ~= nil
			local set = r.set
			local opts = r.locoOpts
			opts.armed = (not w and "none") or ((not relaxed) and (w.LeftHand or w.OffHand or (set and set.Guard and set.Guard.LS)) and "two")
				or ((w.Class == "fists") and "none") or "one"
			opts.carry = wantCarry and carryClass or nil
			opts.hold = carryClass
			opts.long = carryClass == "shield" and (w.Reach or 0) > 4 and "shieldspear" or nil -- a spear beside a shield is still a long shaft in a vault
			opts.build = char:GetAttribute("Build")
			opts.load = math.clamp(((char:GetAttribute("GearArmor") or 0) - ACFG.Loco.Load.From) / (ACFG.Loco.Load.Full - ACFG.Loco.Load.From), 0, 1)
			opts.lifted = char:GetAttribute("Lifted") == true
			opts.parkour = char:GetAttribute("Traverse") or (char == player.Character and PARKOUR and PARKOUR.Local.state) or char:GetAttribute("Parkour") opts.lean = char:GetAttribute("TraverseLean")
			opts.baseR, opts.baseYaw, opts.sink = shown.R, yaw, cdrop
			opts.feet = set and set.Feet and (set.Feet[r.stance] or set.Feet.Guard) or nil
			opts.guard, opts.quiet, opts.upper = set ~= nil and not relaxed, math.max(r.legW, r.fullW), r.upperMove
			opts.scale, opts.skirt = r.scale, char:GetAttribute("LongSkirt") ~= nil
			local cam = workspace.CurrentCamera
			local near = not hum.SeatPart and cam and (cam.CFrame.Position - root.Position).Magnitude < ACFG.Loco.FeetRange
			if near and not r.ground then wireFeet(r, root, hum) end
			opts.ground, opts.onFoot = near and r.ground or nil, near and r.onFoot or nil
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
			local seat = hum.SeatPart
			if RIDING and seat and seat:GetAttribute("MountSeat") then
				pose, drop = RIDING.pose(seat.Parent)
				weights = { move = 1, run = 0, air = 0, full = 0 }
				riding = true
			end
		end
		weights = weights or { move = 0, run = 0, air = 0, full = 0 }
		drop = drop or 0
		r.riding = riding

		-- carry: travelling out of guard, the weapon is carried, not presented
		local carryTarget = wantCarry and weights.travel or 0 -- all of it, also in the slow sprint of short or loaded legs: half a carry has the blade in the arm
		r.carryW += (carryTarget - r.carryW) * (1 - math.exp(-(ACFG.Loco.CarryRate or 9) * dt))
		local carry = r.carryW > 0.01 and LOCO.carryPose(carryClass, weights.run, r.carryPose) or nil

		local combatW = 1 - (weights.full or 0)
		local moveW = 1 - r.fullW
		-- whose legs: the movement layer's (its feet stand on the ground, stance included), a
		-- clip's while it plays, shared when you strike on the move; a kick or knee always has its own
		local src = r.play and r.play.move and r.play.move.src
		local wantLegs = (full or src and LEG_BLOWS[src] and r.play.kind ~= "recoil") and 1 or (r.play and r.play.kind ~= "recoil" and 1 - 0.75 * math.max(weights.move, weights.air * 0.3)) or 0 -- (thrown back, he finds his own feet)
		if r.play and r.play.clip.settle and r.play.move.kind == "air" and weights.air < 0.5 then wantLegs = 0 end -- landed, whenever that was: his own feet take the weight
		r.legW += (wantLegs - r.legW) * (1 - math.exp(-16 * dt))
		if math.abs(wantLegs - r.legW) < 0.01 then r.legW = wantLegs end
		-- the upper body of the stride gives way to an attack so the blade goes where the clip says
		local upperMove = r.upperMove

		for key, joint in pairs(r.joints) do
			local c = shown[key] or ZERO
			local cx, cy, cz = c[1], c[2], c[3]
			if carry and LOCO.CarryJoints[key] then
				local cp = carry[key] or ZERO
				local cw = r.carryW
				cx, cy, cz = cx + (cp[1] - cx) * cw, cy + (cp[2] - cy) * cw, cz + (cp[3] - cz) * cw
			end
			local mp = pose and pose[key]
			local result
			if LEGS[key] and not riding then
				result = mp and ANIM.toJoint(joint, mp) or CFrame.identity
				local cw = mp and r.legW * combatW or 1
				if cw > 0.001 then
					scratchAngles[1], scratchAngles[2], scratchAngles[3] = cx, cy, cz
					result = result:Lerp(ANIM.toJoint(joint, scratchAngles), cw)
				end
			else
				local cw = combatW
				if riding and (LEGS[key] or key == "R" or not r.play and r.guardMode == "off") then cw = 0 end
				local combat = CFrame.identity
				if cw > 0.001 and (cx ~= 0 or cy ~= 0 or cz ~= 0) then
					scratchAngles[1], scratchAngles[2], scratchAngles[3] = cx * cw, cy * cw, cz * cw
					combat = ANIM.toJoint(joint, scratchAngles)
					local twist = TWIST[key] and shown[TWIST[key]]
					if twist and twist[1] ~= 0 then
						scratchAngles[1], scratchAngles[2], scratchAngles[3] = 0, twist[1] * cw, 0
						combat *= ANIM.toJoint(joint, scratchAngles)
					end
				end
				result = combat
				local mw = moveW * ((riding and key == "R") and 1 or upperMove)
				if mp and mw > 0 then
					scratchAngles[1], scratchAngles[2], scratchAngles[3] = mp[1] * mw, mp[2] * mw, mp[3] * mw
					result = ANIM.toJoint(joint, scratchAngles) * combat
				end
				if key == "R" then
					if yaw ~= 0 and cw > 0 then
						local move = mp and mw > 0 and ANIM.toJoint(joint, scratchAngles) or CFrame.identity
						scratchAngles[1], scratchAngles[2], scratchAngles[3] = 0, yaw * cw, 0
						result = move * ANIM.toJoint(joint, scratchAngles) * combat
					end
					local d = drop * moveW + (riding and 0 or cdrop * r.scale)
					local sx, sz = (weights.swayX or 0) * moveW, (weights.swayZ or 0) * moveW
					if d ~= 0 or sx ~= 0 or sz ~= 0 then result = ANIM.offset(joint, Vector3.new(sx, -d, sz)) * result end
				end
			end
			joint.Transform = LAYERS.apply(char, key, joint, result) -- [ElysiumFight]
		end

		if LOCO.skirt then LOCO.skirt(char, r.joints, dt) end -- a long gown shortens the steps

		-- two-handed weapons: the left hand finds the shaft --------------------------
		local p = r.play
		local wantIK = w and w.LeftHand and not riding and r.carryW < 0.5 and not relaxed and not LAYERS.casting(char)
			and not (p and ((p.move and p.move.lhFree) or p.clip.full)) and (weights.full or 0) < 0.5
		if p and p.clip.free and not p.bounce then wantIK = false end -- the technique gives this hand its own job
		r.ikW += ((wantIK and 1 or 0) - r.ikW) * (1 - math.exp(-14 * dt))
		if r.ikW > 0.02 and w and w.LeftHand and r.joints.LS and r.joints.LE then
			local shoulderT, elbowT = ANIM.leftArmIK(char, w.LeftHand)
			if shoulderT then
				local ls, le = r.joints.LS, r.joints.LE
				shoulderT, elbowT = ANIM.turnToward(r.ikS, shoulderT, dt), ANIM.turnToward(r.ikE, elbowT, dt)
				r.ikS, r.ikE = shoulderT, elbowT
				ls.Transform = ls.Transform:Lerp(shoulderT, r.ikW)
				le.Transform = le.Transform:Lerp(elbowT, r.ikW)
			end
		else
			r.ikS, r.ikE = nil, nil
		end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
		local src2 = p and p.move and p.move.src
		for _, name in ipairs({ "EquippedWeapon", "OffHandWeapon" }) do
			local grip = gripOf(char, name)
			local weld = grip and grip:FindFirstChild("GripWeld")
			if weld then
				local base = r.welds[weld]
				if not base then
					base = weld.C0
					r.welds[weld] = base
				end
				local left = weld.Part0 and weld.Part0.Name == "LeftHand" or weld.Part1 and weld.Part1.Name == "LeftHand"
				local elbow, wrist = r.joints[left and "LE" or "RE"], r.joints[left and "LW" or "RW"]
				local arm = char:FindFirstChild(left and "LeftUpperArm" or "RightUpperArm")
				if elbow and wrist and arm and w and not w.LeftHand and (left or name == "EquippedWeapon") then
					KIN.clearArm(elbow, wrist, base, left and -1 or 1, arm.Size, r, left and "clearL" or "clearR", dt, if p then 0 else 1 - (weights.full or 0)) -- (attacks and dashes keep clear by themselves)
				end
				local mine = (name == "OffHandWeapon") == (src2 == "L")
				local ang = mine and roll or 0
				-- a draw from the scabbard: the blade lies in it, and the left hand turns it out of the belt
				local carried = p and p.kind == "attack" and CLIPS.carried(p.clip, math.min(frameOf(p, t), p.clip.len), mine and "slip" or "sheath")
				if not carried and not mine and r.belt then
					carried = r.belt:Lerp(CFrame.identity, 1 - math.exp(-12 * dt)) -- cut off in the middle of it: back into the belt
					if carried.Position.Magnitude < 0.01 then carried = nil end
				end
				if not mine then r.belt = carried or nil end
				local stow = name == "EquippedWeapon" and not left and LOCO.stowed and weights.stowClass and weights.stow or 0
				local hand = stow > 0 and KIN.handOnChest(r.joints)
				if hand then -- both hands climb: the long weapon hangs on the back
					weld:SetAttribute("Roll", nil)
					weld.C0 = hand:Inverse() * LOCO.stowed(weights.stowClass, CFrame.identity, hand * base, stow)
				elseif carried or weld:GetAttribute("Roll") ~= ang then
					weld:SetAttribute("Roll", not carried and ang or nil)
					weld.C0 = base * CFrame.Angles(0, math.rad(ang), 0) * (carried or CFrame.identity)
				end
			end
		end

		if DEBUG.enabled then
			local frame = p and frameOf(p, t)
			DEBUG.step(char, w, p and p.kind == "attack" and p.clip or nil, frame, p and p.move)
		end
	end
end)

-- Find the characters to animate (players, dummies, armed NPCs) and keep
-- their weapon, moveset and combat stance up to date.
task.spawn(function()
	while true do
		for _, model in ipairs(workspace:GetChildren()) do
			if model:IsA("Model") and model:FindFirstChild("UpperTorso")
				and (model:GetAttribute("Weapon") or Players:GetPlayerFromCharacter(model)) then
				local r = getRig(model)
				refreshWeapon(r)
				-- anything that reads as fighting keeps the guard up
				local hum = model:FindFirstChildOfClass("Humanoid")
				local hurt = hum and r.lastHealth and hum.Health < r.lastHealth
				r.lastHealth = hum and hum.Health
				if hurt or (model:GetAttribute("CombatState") or "idle") ~= "idle" then markCombat(model) end
			end
		end
		task.wait(0.25)
	end
end)

---------------------------------------------------------------------------
-- Your own body's motion. Lunges, dashes and slides come from distance
-- curves (studs over frames), never from impulses: each frame the body is
-- given exactly the speed that covers that frame's share of the distance.
---------------------------------------------------------------------------
local slides = {} -- { dir, dist, frames, t0, last }
local dashMove = nil -- { kind, dir, def, t0, last, teleported }
local dashAttackUntil = 0
local fovKick

local function blinkFx(from, to)
	local mid = (from + to) / 2
	local len = (to - from).Magnitude
	if len < 0.5 then return end
	local color = ACFG.Hue.tide -- the arcane
	local beam = fxPart(Vector3.new(0.5, 0.5, len), CFrame.lookAt(mid, to), 0.35, color)
	TweenService:Create(beam, TweenInfo.new(0.3), { Transparency = 1, Size = Vector3.new(0.05, 0.05, len) }):Play()
	Debris:AddItem(beam, 0.32)
	shockwave(from, Vector3.yAxis, 6, color)
	shockwave(to, Vector3.yAxis, 6, color)
	flashLight(to + Vector3.new(0, 1, 0), color, 4)
end

-- How much of a step is left before the walker stands `Gap` from somebody in the way (AnimConfig.Step).
-- Great creatures are left to the ray: their root lies deep inside them.
local STEP, RUNOUT = ACFG.Step, ACFG.Step.RunOut
local bodyParams = OverlapParams.new()
bodyParams.FilterType = Enum.RaycastFilterType.Exclude
local function stopAtBodies(char, from, dir, dist, move)
	local gap = ACFG.stepGap(move, move and KIN.rigOf(char).body)
	bodyParams.FilterDescendantsInstances = { char }
	for _, part in ipairs(workspace:GetPartBoundsInRadius(from, gap + dist, bodyParams)) do
		local body = part.Name == "HumanoidRootPart" and part.Parent
		local hum = body and body:FindFirstChildOfClass("Humanoid")
		if hum and hum.Health > 0 and not body:HasTag("Creature") then
			local to = part.Position - from
			local ahead = to:Dot(dir)
			local beside = (Vector3.new(to.X, 0, to.Z) - dir * ahead).Magnitude
			if ahead > 0 and beside < STEP.Beside and math.abs(to.Y) < STEP.Height then
				dist = math.min(dist, math.max(0, ahead - math.sqrt(gap * gap - beside * beside)))
			end
		end
	end
	return dist
end

-- Whoever keeps walking during a blow doesn't walk into the other body either: what the feet carried past the gap since the last frame is taken back.
-- Only the walker's own steps count; an opponent who comes closer pushes nobody.
local function walkedInto(char, root, p)
	local was = p.stoodAt
	if not was then return end
	local walked = (root.Position - was) * Vector3.new(1, 0, 1)
	local far = walked.Magnitude
	if far < 1e-3 or far > 3 then return end
	local dir = walked / far
	local over = far - stopAtBodies(char, was, dir, far, p.move)
	if over < 1e-3 then return end
	root.CFrame -= dir * over
	local v = root.AssemblyLinearVelocity
	root.AssemblyLinearVelocity = v - dir * math.max(0, v:Dot(dir))
end

RunService.Heartbeat:Connect(function(dt)
	local char = player.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (root and hum) or dt <= 0 then return end
	local t = clock()
	local add = Vector3.zero -- studs to move this frame
	-- the lunge of the attack clip
	local r = rigs[char]
	local p = r and r.play
	OWN.aim(char, root, hum, r, p, t, dt)
	local striking = p and p.kind == "attack" and p.clip.marks and p.clip.marks.HitEnd and frameOf(p, t) < p.clip.marks.HitEnd + RUNOUT.Frames
	if striking then walkedInto(char, root, p) end
	if p and p.kind == "attack" and p.clip.move then
		local frame = math.min(frameOf(p, t), p.clip.len)
		local d = CLIPS.track(p.clip.move, frame) - CLIPS.track(p.clip.move, p.lastMove)
		p.lastMove = frame
		if math.abs(d) > 1e-4 then
			local look = root.CFrame.LookVector
			add += Vector3.new(look.X, 0, look.Z).Unit * d
		end
		if p.clip.side then
			local right, was = root.CFrame.RightVector, p.lastSide or 0
			p.lastSide = CLIPS.track(p.clip.side, frame)
			add += Vector3.new(right.X, 0, right.Z).Unit * (p.lastSide - was)
		end
		-- an attack out of a run does not stop dead: what is left of the speed runs out after the blow
		if p.move and p.move.kind == "sprint" and not p.clip.settle then -- (a style's own blow has the whole way in it)
			local from = p.clip.marks.HitEnd - 1
			local left = 1 - math.clamp((frame - from) / RUNOUT.Frames, 0, 1)
			local gone = math.max(p.ranOut or 0, (1 - left * left * left) * RUNOUT.Speed * RUNOUT.Frames / FPS / 3) -- (a clip set back by the server never walks backwards)
			local look = root.CFrame.LookVector
			add += Vector3.new(look.X, 0, look.Z).Unit * (gone - (p.ranOut or 0))
			p.ranOut = gone
		end
	end
	-- slides: block push, stagger, knockback
	for i = #slides, 1, -1 do
		local s = slides[i]
		local u = math.clamp((t - s.t0) * FPS / s.frames, 0, 1)
		local e = 1 - (1 - u) * (1 - u)
		add += s.dir * ((e - s.last) * s.dist)
		s.last = e
		if u >= 1 then table.remove(slides, i) end
	end
	-- dash
	local d = dashMove
	if d then
		local def = d.def
		local reach = d.reach or def.dist * (char:GetAttribute("DashMul") or 1) -- shorter on a wounded leg; the same to the end of this dash
		d.reach = reach
		local frame = (t - d.t0) * FPS
		local u = math.clamp(frame / def.frames, 0, 1)
		if def.teleportAt then
			-- blink-step: a very short teleport. Stand, vanish, arrive.
			if not d.teleported and frame >= def.teleportAt then
				d.teleported = true
				rayParams.FilterDescendantsInstances = { char }
				local hit = workspace:Raycast(root.Position, d.dir * (reach + 1.5), rayParams)
				local dist = hit and math.max(0, hit.Distance - 1.5) or reach
				local from = root.Position
				root.CFrame = root.CFrame + d.dir * dist
				blinkFx(from, root.Position)
			end
		else
			local s = CLIPS.track(ACFG.Dash.Curve, u)
			add += d.dir * ((s - d.last) * reach)
			d.last = s
		end
		if u >= 1 then
			dashMove = nil
			dashAttackUntil = t + ACFG.Input.DashAttackFrames / FPS
		end
	end
	-- the body is moved by exactly the studs the clips ask for this frame; a ray
	-- stops it short of walls and of other bodies
	local dist = add.Magnitude
	if dist > 1e-4 then
		local dir = add / dist
		rayParams.FilterDescendantsInstances = { char }
		local hit = workspace:Raycast(root.Position, dir * (dist + 1.3), rayParams)
		if hit then dist = math.min(dist, math.max(0, hit.Distance - 1.3)) end
		if not d then dist = stopAtBodies(char, root.Position, dir, dist, p and p.kind == "attack" and p.move) end
		if dist > 0 then root.CFrame += dir * dist end
	end
	if striking then p.stoodAt = root.Position end
end)

---------------------------------------------------------------------------
-- Camera feel
---------------------------------------------------------------------------
local sprintFov = 0
-- The tween moves a number, not the camera: a tween on the camera could start from the lens of the wide roaming view.
local eye = Instance.new("NumberValue")
eye.Value = BASE_FOV
eye.Changed:Connect(function(value) TRAVEL.setLens(value) end)
local function easeLens(from, to, info)
	eye.Value = from
	local tween = TweenService:Create(eye, info, { Value = to })
	tween:Play()
	return tween
end
fovKick = function() -- widens over a few frames, then settles: never in a single one
	local up = easeLens(TRAVEL.lens(), BASE_FOV + sprintFov + 7, TweenInfo.new(0.1, Enum.EasingStyle.Sine, Enum.EasingDirection.Out))
	up.Completed:Once(function(state)
		if state ~= Enum.PlaybackState.Completed then return end -- a sprint or the next kick took over
		easeLens(eye.Value, BASE_FOV + sprintFov, TweenInfo.new(0.4, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
	end)
end

---------------------------------------------------------------------------
-- Sprint: double-tap W, or Left Ctrl to toggle. Stops when you stop moving,
-- attack, block or get hit (the server clears it).
---------------------------------------------------------------------------
local sprinting = false
local lastW = 0
local stillSince = nil

local function setSprint(on)
	if on == sprinting then return end
	sprinting = on
	remote:FireServer("Sprint", on)
	sprintFov = on and 6 or 0
	easeLens(TRAVEL.lens(), BASE_FOV + sprintFov, TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut))
end

local function watchSprint(char)
	char:GetAttributeChangedSignal("Sprinting"):Connect(function()
		if char:GetAttribute("Sprinting") == false and sprinting then
			setSprint(false)
		end
	end)
end

-- No jumping out of an attack or a stun: jump-cancel is asked of the server.
local function watchJump(char)
	local hum = char:WaitForChild("Humanoid", 10)
	if not hum then return end
	local function update()
		local phase = char:GetAttribute("CombatPhase") or "idle"
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, phase == "idle" or phase == "dash")
	end
	char:GetAttributeChangedSignal("CombatPhase"):Connect(update)
	update()
end
player.CharacterAdded:Connect(function(char)
	sprinting = false
	sprintFov = 0
	slides, dashMove = {}, nil
	watchSprint(char)
	task.spawn(watchJump, char)
end)
if player.Character then
	watchSprint(player.Character)
	task.spawn(watchJump, player.Character)
end

RunService.Heartbeat:Connect(function()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not (sprinting and hum) then stillSince = nil return end
	if hum.MoveDirection.Magnitude < 0.1 then
		stillSince = stillSince or clock()
		if clock() - stillSince > 0.15 then setSprint(false) end
	else
		stillSince = nil
	end
end)

---------------------------------------------------------------------------
-- Events from the server
---------------------------------------------------------------------------
local function midpoint(a, b)
	local ra, rb = a:FindFirstChild("HumanoidRootPart"), b and b:FindFirstChild("HumanoidRootPart")
	if not ra then return nil end
	if not rb then return ra.Position, Vector3.yAxis end
	local dir = rb.Position - ra.Position
	local flat = Vector3.new(dir.X, 0, dir.Z)
	flat = flat.Magnitude > 0.1 and flat.Unit or Vector3.zAxis
	return ra.Position + flat * 1.2 + Vector3.new(0, 0.6, 0), flat
end

local function reactClip(r, name, seconds)
	local set = r.set
	local clip, rate = REACTIONS.clip(name, seconds, set and set.Guard or {})
	if not clip then return end
	local p = play(r, clip, { kind = "react", blend = 3, rate = rate })
	p.react = name
	return p
end

local handlers = {}

handlers.Swing = function(char, weaponName, _, index, _, _, info)
	if not (char and char.Parent and info) or info.creature then return end -- [ElysiumCreatures] creatures move by KeeperClient and CreatureClient
	local r = getRig(char)
	refreshWeapon(r)
	local set = MOVESETS.Sets[info.set] or r.set
	local move = set and MOVESETS.moveById(set, info.move)
	if not move then return end
	r.set = set
	if info.slot == "Light" then r.chain = index else r.chain = 0 end
	if char == player.Character then
		if info.slot == "Skill" then OWN.skillReady = clock() + ACFG.Input.SkillCooldown end
		if FIRST.heard("Swing", move.id, clock()) and FIRST.waits("SwingCancel", clock())
			and not (r.play and r.play.predicted and r.play.move == move) then return end -- shown, and already taken back: that word is on its way
	end
	local p = r.play
	if p and p.predicted and p.move == move then
		-- your own swing, already on screen: the server agrees
		p.predicted = nil
		if math.abs(p.rate - info.rate) > 0.01 then setRate(p, info.rate, clock()) end
	else
		startAttack(r, move, info.rate, false)
		r.play.theirs = true
	end
end

handlers.SwingCancel = function(char, why, shown)
	if char == player.Character then
		if shown then OWN.left = rigs[char] and rigs[char].play elseif FIRST.heard("SwingCancel", why or "", clock()) then return end
	end
	local r = char and rigs[char]
	local p = r and r.play
	if not (p and p.kind == "attack") then return end
	stopPlay(r, K.CancelBlend)
	r.chainExpires = clock() + ACFG.Input.ChainResetFrames / FPS
end

handlers.Charge = function(char, holding)
	local r = char and rigs[char]
	local p = r and r.play
	if not (p and p.kind == "attack" and p.clip.marks.ChargeAt) or char == player.Character then return end
	local t = clock()
	if holding then
		p.holdAt = p.clip.marks.ChargeAt
	elseif p.holdAt then
		p.t0 = t - p.holdAt / (FPS * p.rate)
		p.holdAt = nil
		p.lastMove = math.min(p.lastMove, frameOf(p, t))
	end
end

handlers.Guard = function(char, mode, shown)
	if not (char and char.Parent) then return end
	local heard = not shown and char == player.Character and FIRST.heard("Guard", mode or "", clock())
	if not shown and char == player.Character then FIRST.forget("SwingCancel") end -- (it would have come before this)
	if not shown and not heard and char == player.Character and mode == "off" then OWN.refused = true end -- a key still down raises nothing until the server does
	if heard then
		local r = rigs[char]
		if FIRST.waits("Guard", clock()) or not r or r.guardMode == mode or (mode == "parry" and r.guardMode == "block") or (mode == "whiff" and r.guardMode == "off") then return end
	end
	local r = getRig(char)
	markCombat(char)
	if mode == "parry" then
		r.guardMode, r.parryT0 = "parry", clock()
		if char == player.Character and not shown then -- the server's own: its clocks run from here
			OWN.pressed, OWN.parryReady = r.parryT0, r.parryT0 + (ACFG.Parry.ClipFrames + ACFG.Parry.CooldownFrames) / FPS
		end
		if r.set then play(r, MOVESETS.parryClip(r.set), { kind = "parry", blend = 2 }) end
	elseif mode == "block" then
		r.guardMode = "block"
		if r.play and r.play.kind ~= "react" then stopPlay(r, ACFG.Block.RaiseFrames) end
	elseif mode == "whiff" then
		r.guardMode = "whiff" -- the parry clip plays out to its end, also when it had settled into the block already: nothing can be done until then
		if not r.play and r.set and r.parryT0 then
			play(r, MOVESETS.parryClip(r.set), { kind = "parry", blend = 4, startFrame = (clock() - r.parryT0) * FPS })
		end
	else
		r.guardMode = "off"
		if r.play and r.play.kind == "parry" then stopPlay(r, K.BlendOut) end
	end
end

handlers.Parry = function(a, b)
	-- a parried b: flash, a crisp ring of steel, and b's weapon is thrown back
	local pos, dir = midpoint(a, b)
	if pos then
		flashLight(pos, ACFG.Hue.ink, 6)
		shockwave(pos, dir, 7, ACFG.Hue.ink)
		sparks(pos, dir, ACFG.Sparks.parry)
		playSound(ACFG.Sounds.Parry, a:FindFirstChild("HumanoidRootPart"))
	end
	local ra, rb = rigs[a], b and rigs[b]
	local t = clock()
	if a == player.Character then
		FIRST.forget("Guard")
		OWN.parryReady, OWN.pressed, OWN.refused = 0, nil, true -- (the key still held raises no second guard)
	end
	if ra then
		ra.guardMode = "off"
		if ra.play and ra.play.kind == "parry" then
			-- the deflection snaps through and the parrier is free at once
			stopPlay(ra, K.BlendOut)
		end
	end
	if rb and rb.play and rb.play.kind == "attack" then
		-- thrown back the way it came; he stands open until the server lets him go (React)
		local old = rb.play
		local early = old.bounce and ACFG.Recoil.Parry.Stop or 0 -- your own blade has sprung back already
		local bounce = RECOIL.start(old.clip, old.bounce and old.bounce.at or frameOf(old, t), rb.wdef, old.move, ACFG.Recoil.Parry.Tip)
		local p = play(rb, old.clip, { kind = "recoil", move = old.move, blend = 3, startFrame = early })
		p.bounce, p.total, p.letGo = bounce, early + ACFG.Recoil.Parry.Seconds * FPS, t -- (when he may act again is the server's to say)
	end
	if a == player.Character then
		showPopup("Parried", ACFG.Hue.ink)
	elseif b == player.Character then
		showPopup("Parried", ACFG.Hue.alarm)
	end
end

-- your own blow rang at the touch you saw: not a second time at the server's word
function OWN.rang(a, b)
	local at = b == player.Character and OWN.rung[a]
	OWN.rung[a] = nil
	return at and clock() - at < ACFG.Feel.HitStopWait
end

local function ringBlock(a, pos, dir, heavy)
	local off = a:FindFirstChild("OffHandWeapon")
	local wood = off and off:GetAttribute("OffHand") == "shield"
	sparks(pos, dir, wood and ACFG.Sparks.wood or ACFG.Sparks.metal)
	playSound(wood and ACFG.Sounds.HitWood or ACFG.Sounds.HitMetal, a:FindFirstChild("HumanoidRootPart"), heavy and 0.85 or 1)
end

local function ringHit(a, pos, dir, kind)
	sparks(pos, -dir, ACFG.Sparks.flesh)
	playSound(ACFG.Sounds.HitFlesh, a:FindFirstChild("HumanoidRootPart"), (kind == "light") and 1.15 or 0.9)
end

function OWN.touch(char, o, move)
	local pos, dir = midpoint(char, player.Character)
	if not pos or char:GetAttribute("CombatPhase") == "dash" then return end -- (somebody in a dash is most likely missed)
	OWN.rung[char] = clock()
	if o and o.guardMode ~= "off" then ringBlock(char, pos, dir, move.kind ~= "light") else ringHit(char, pos, dir, move.kind) end
end

handlers.Blocked = function(a, b, heavy, stop, touched)
	local pos, dir = midpoint(a, b)
	if pos and not OWN.rang(a, b) then
		ringBlock(a, pos, dir, heavy)
	end
	local rb = b and rigs[b]
	if rb then
		hitStop(rb, a, stop or ACFG.Feel.HitStop.block, clock(), touched)
		if rb.play and rb.play.kind == "attack" then rb.play.blocked = "sure" end
	end
end

handlers.Hit = function(a, b, _, _, finisher, info)
	info = info or {}
	local pos, dir = midpoint(a, b)
	if pos then
		if not OWN.rang(a, b) then ringHit(a, pos, dir, info.kind) end
		if info.kind == "heavy" or info.kind == "skill" or finisher then
			shockwave(pos, dir, 6, ACFG.Trail.Base)
		end
	end
	local t = clock()
	local rb = b and rigs[b]
	if rb and rb.play and rb.play.blocked == "guess" then unblock(rb, rb.play) end
	if rb and (info.stop or 0) > 0 then hitStop(rb, a, info.stop, t, info.frame) end
	-- one small kick on a heavy hit, given or taken; the camera never shakes
	if a == player.Character or b == player.Character then
		cameraKick(ACFG.Feel.CameraKick[info.kind or "light"] or 0, ACFG.Feel.CameraKickTime)
	end
end

handlers.React = function(char, name, seconds)
	if not (char and char.Parent) then return end
	if char == player.Character then FIRST.forget() FIRST.drop() OWN.pressed, OWN.early = nil, false end
	local r = getRig(char)
	markCombat(char)
	r.guardMode = "off"
	if name == "stagger" or name == "knockdown" or name == "getup" or name == "downed" or name == "death" then
		reactClip(r, name, seconds)
	elseif r.play and r.play.kind == "recoil" then
		r.play.total = math.max(r.play.total, (clock() - r.play.t0 + (seconds or 0)) * FPS) -- as long as the server holds him
	elseif r.play and r.play.kind ~= "attack" then
		-- flinch, parried, guard break: laid on top by ConditionClient
		stopPlay(r, K.CancelBlend)
	end
end

handlers.GuardBreak = function(a)
	playSound(ACFG.Sounds.GuardBreak, a and a:FindFirstChild("HumanoidRootPart"))
	if a == player.Character then showPopup("Guard broken", ACFG.Hue.alarm) end
end

handlers.Slide = function(vec, frames)
	-- you are pushed: a block's pushback, a stagger step, a finisher's knockback
	local dist = vec.Magnitude
	if dist > 0.01 then
		table.insert(slides, { dir = Vector3.new(vec.X, 0, vec.Z).Unit, dist = dist, frames = frames or 12, t0 = clock(), last = 0 })
	end
end

handlers.Dash = function(char, kind, dir, frames, fwd, side, shown)
	if not (char and char.Parent) then return end
	if not shown and char == player.Character then
		local heard = FIRST.heard("Dash", kind, clock())
		FIRST.forget("SwingCancel")
		if heard and dashMove then return end
	end
	local r = getRig(char)
	local def = ACFG.Dash.Kinds[kind]
	if not def then return end
	if r.play then stopPlay(r, K.CancelBlend) end
	r.guardMode = "off"
	LOCO.dash(r.loco, def.frames / FPS, kind, fwd, side)
	GHOSTS.dash(char, kind, def.teleportAt and (def.teleportAt + 1) / FPS)
	if kind == "blink" then playSound(ACFG.Sounds.Blink, char:FindFirstChild("HumanoidRootPart")) end
	if char == player.Character then
		dashMove = { kind = kind, dir = dir, def = def, t0 = clock(), last = 0 }
		fovKick()
	end
end

handlers.JumpOk = function()
	local hum = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if hum then
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
		hum:ChangeState(Enum.HumanoidStateType.Jumping)
	end
end

-- The server says no to what your screen has shown: it blends back, like any other cancel.
handlers.Refused = function(what)
	local char = player.Character
	local r = char and rigs[char]
	if not r then return end
	-- a blow that was left for nothing goes on where it is by now
	local function goOn()
		local p = OWN.left
		OWN.left = nil
		if p and FIRST.waits("SwingCancel", clock()) and not r.play and not dashMove and frameOf(p, clock()) < p.clip.len then
			startFade(r, K.CancelBlend)
			r.play = p
		end
		FIRST.forget("SwingCancel")
	end
	if what == "Guard" then
		OWN.refused = true
		if not FIRST.waits("Guard", clock()) then return end
		FIRST.forget("Guard")
		if r.guardMode ~= "off" then handlers.Guard(char, "off", true) end
		goOn()
	elseif what == "Feint" then
		goOn()
	elseif what == "Dodge" and dashMove and FIRST.waits("Dash", clock()) then
		FIRST.forget("Dash")
		dashMove = nil
		LOCO.dash(r.loco, 1 / FPS, nil, 0, 0)
		goOn()
	elseif what == "Swing" and r.play and r.play.predicted then
		FIRST.forget("Swing")
		stopPlay(r, K.CancelBlend)
	end
end

handlers.Box = function(_, from, to, radius) DEBUG.box(from, to, radius) end

handlers.Equip = function(char)
	local r = char and rigs[char]
	if r then refreshWeapon(r) end
end

handlers.Pushed = function(_, b)
	if b == player.Character then showPopup("Finisher", ACFG.Hue.ink) end
end

remote.OnClientEvent:Connect(function(event, a, b, ...)
	for _, who in ipairs({ a, b }) do
		if typeof(who) == "Instance" and rigs[who] and event ~= "Equip" and event ~= "Dash" then markCombat(who) end
	end
	local h = handlers[event]
	if h then h(a, b, ...) end
end)

---------------------------------------------------------------------------
-- Input. Your own swing starts on the press (the server confirms or, rarely,
-- calls it back), so the attacker never waits on the network.
---------------------------------------------------------------------------
-- what the server alone decides; the rest of your own state is known here before its word comes back
local YOURS = { idle = true, windup = true, active = true, recovery = true, parry = true, dash = true }
local function unheld(char) return YOURS[char:GetAttribute("CombatPhase") or "idle"] == true end
-- a late recovery can be left for a guard or a dash
local function leaves(r, char)
	local p = r.play
	if not p or p.letGo then return true end
	return p.kind == "attack" and not p.predicted and p.clip.marks.Cancel ~= nil and frameOf(p, clock()) >= p.clip.marks.Cancel
		and (char:GetAttribute("Resolve") or 100) >= ACFG.Input.CancelCost
end
-- the guard stands as a block: a click may lower it
local function lowers(r)
	return r.guardMode == "block" and ACFG.Input.StrikeFromGuard and not (OWN.pressed and (clock() - OWN.pressed) * FPS < ACFG.Parry.HoldToBlockFrame)
end

local function localMove(kind)
	local char = player.Character
	local r = char and rigs[char]
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (r and r.set and r.wdef and hum and root) then return nil end
	if char:GetAttribute("Lifted") then return nil end -- the wind has the body (MineBreath)
	if not unheld(char) or dashMove or (r.play and not r.play.letGo) or (r.guardMode ~= "off" and not lowers(r)) then return nil end
	local set = r.set
	local t = clock()
	local air = hum.FloorMaterial == Enum.Material.Air
	local slot, index = kind, 1
	if kind == "Light" then
		local v = root.AssemblyLinearVelocity
		if air and set.Air then
			slot = "Air"
		elseif t <= dashAttackUntil or (sprinting and Vector3.new(v.X, 0, v.Z).Magnitude >= ACFG.Input.SprintAttackSpeed) then
			slot = "Sprint"
		else
			if t > r.chainExpires then r.chain = 0 end
			index = r.chain % set.Chain + 1
		end
	elseif kind == "Heavy" then
		if air and set.Air then slot = "Air" end
		if (char:GetAttribute("Resolve") or 100) < (r.wdef.HeavyCost or 15) then return nil end
	elseif not set.Skill or t < OWN.skillReady + 0.1 then
		return nil -- not yet: the server says when
	end
	local move = MOVESETS.move(set, slot, index)
	if kind == "Skill" and move and (char:GetAttribute("Resolve") or 100) < (MOVESETS.attackOf(r.wdef, move).Cost or 0) then return nil end
	if kind == "Light" and move then -- the server lets the next light blow wait (HitboxData.wait): then it starts when the server says so
		local marks = MOVESETS.clip(r.weapon, r.wdef, set, move, MOVESETS.grade(char:GetAttribute("WeaponLevel"))).marks
		if BOXES.wait(r.lightLast, t, marks.HitStart / FPS, r.weapon, slot == "Light" and index or nil, set.Chain) > 0 then return nil end
	end
	return r, move, slot, index
end

-- Shows the blow if you are free. The server starts its own from the same press.
local function strike(kind)
	local r, move = localMove(kind)
	if not (r and move) then return false end
	if r.guardMode ~= "off" then
		FIRST.say("Guard", "off", clock())
		OWN.pressed = nil
	end
	FIRST.say("Swing", move.id, clock())
	startAttack(r, move, 1, true)
	return true
end

-- Where you look, flat; the opponent nearest to that line when one is within reach. Nil when something else owns the body.
local function aimOfBody(char, hum, r)
	local cam = workspace.CurrentCamera
	if not (cam and r and r.wdef) or hum.SeatPart or char:GetAttribute("Swim") or char:GetAttribute("Traverse") or char:GetAttribute("Parkour")
		or (PARKOUR and PARKOUR.Local.state) then return nil end
	local look = cam.CFrame.LookVector * Vector3.new(1, 0, 1)
	if look.Magnitude < 0.05 then return nil end
	look = look.Unit
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then return look, true end -- shift lock: the body looks there already
	local A, root = ACFG.Input.Aim, char:FindFirstChild("HumanoidRootPart")
	local best, least = look, math.cos(math.rad(A.Pull))
	for other in pairs(rigs) do
		local at = other ~= char and other:FindFirstChild("HumanoidRootPart")
		local to = at and root and (at.Position - root.Position) * Vector3.new(1, 0, 1)
		if to and to.Magnitude > 0.5 and to.Magnitude < (r.wdef.Reach or 3) + A.Reach and to.Unit:Dot(look) > least then
			best, least = to.Unit, to.Unit:Dot(look)
		end
	end
	return best, false
end

-- Each frame, before the body moves: a blow until just before its contact, and a guard as long as it is up, turn the body to where you look.
function OWN.aim(char, root, hum, r, p, t, dt)
	local marks = p and p.kind == "attack" and p.clip.marks
	local frame = marks and frameOf(p, t)
	local held = r ~= nil and not dashMove and (marks and frame < marks.HitEnd or r.guardMode ~= "off" and not marks) and unheld(char)
	local goal, locked
	if held then goal, locked = aimOfBody(char, hum, r) end
	if goal and not locked then
		if hum.AutoRotate then hum.AutoRotate, OWN.turned = false, hum end -- the walk doesn't turn the blow away
		if not marks or frame < marks.HitStart - ACFG.Input.Aim.Lock then
			root.CFrame *= CFrame.Angles(0, FIRST.turn(root.CFrame.LookVector, goal, dt, ACFG.Input.Aim.Rate), 0)
		end
	elseif OWN.turned then
		local free = not (char:GetAttribute("Traverse") or char:GetAttribute("Parkour") or PARKOUR and PARKOUR.Local.state)
		if OWN.turned ~= hum then OWN.turned = nil elseif free then OWN.turned, hum.AutoRotate = nil, true end -- (who holds the body now gives it back first)
	end
end

local function act(kind, hold)
	local char = player.Character
	local r = char and rigs[char]
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if kind == "Heavy" then heavyDown = hold == true end
	FIRST.drop()
	if r and OWN.down and not OWN.refused and r.guardMode == "off" and not (r.play and not r.play.letGo) then OWN.raise(char, r) end -- its turn came first
	OWN.early = false
	if not strike(kind) and r then -- kept, as the server keeps it
		local p = r.play
		local sure = p and p.kind == "attack" and p.clip.marks.HitStart and frameOf(p, clock()) >= p.clip.marks.HitStart * ACFG.Input.KeepFrom
		FIRST.keep({ action = kind, hold = hold, at = clock(), sure = sure == true or not p and r.guardMode == "off" and not dashMove and kind == "Light" and unheld(char) })
	end
	local aim = hum and aimOfBody(char, hum, r)
	remote:FireServer(kind, hold == true, hum ~= nil and hum.FloorMaterial == Enum.Material.Air, aim)
end

-- The guard at the press. Parry or only a block: the same clock as the server's, and the server's word settles it.
function OWN.raise(char, r)
	local t = clock()
	if not r.set or not unheld(char) or dashMove or r.guardMode ~= "off" or not leaves(r, char) then return end
	if r.play and not r.play.letGo then
		if not OWN.early then return end -- only a press made during this blow leaves it
		FIRST.say("SwingCancel", "guard", t)
		handlers.SwingCancel(char, "guard", true)
	end
	OWN.early = false
	local parry = t - OWN.downAt <= ACFG.Input.BufferFrames / FPS and t >= OWN.parryReady
	OWN.pressed = parry and t or nil
	if parry then OWN.parryReady = t + (ACFG.Parry.ClipFrames + ACFG.Parry.CooldownFrames) / FPS end
	FIRST.say("Guard", parry and "parry" or "block", t)
	handlers.Guard(char, parry and "parry" or "block", true)
end

local function guardDown()
	local char = player.Character
	local r = char and rigs[char]
	OWN.down, OWN.downAt, OWN.refused = true, clock(), false
	FIRST.drop()
	if r then
		markCombat(char)
		OWN.early = r.play ~= nil and r.play.kind == "attack"
		OWN.raise(char, r)
	end
	remote:FireServer("BlockStart")
end

local function guardUp()
	local char = player.Character
	local r = char and rigs[char]
	OWN.down, OWN.early = false, false
	if r and (r.guardMode == "parry" or r.guardMode == "block") then
		local t = clock()
		local mode = OWN.pressed and (t - OWN.pressed) * FPS < ACFG.Parry.HoldToBlockFrame and "whiff" or "off"
		FIRST.say("Guard", mode, t)
		handlers.Guard(char, mode, true)
	end
	OWN.pressed = nil
	remote:FireServer("BlockEnd")
end

-- A feint is a light blow taken back early: gone from your screen at the click.
local function feint()
	local char = player.Character
	local r = char and rigs[char]
	local p = r and r.play
	if p and p.kind == "attack" and p.move.kind == "light" and not p.holdAt and (char:GetAttribute("Resolve") or 100) >= ACFG.Input.FeintCost
		and frameOf(p, clock()) < p.clip.startup * ACFG.Input.FeintUntil - 1 - (p.theirs and (player:GetNetworkPing() + ACFG.Net.SimPing) * FPS or 0) then -- (a blow the server showed first is further along there)
		FIRST.drop()
		FIRST.say("SwingCancel", "feint", clock())
		handlers.SwingCancel(char, "feint", true)
	end
	remote:FireServer("Feint")
end

-- Each frame: what was pressed too early is shown the moment you are free, at the same time as the server does it.
function OWN.tick(t)
	local char = player.Character
	local r = char and rigs[char]
	if not r then return end
	if OWN.char ~= char then OWN.char, OWN.parryReady, OWN.dodgeReady, OWN.skillReady, OWN.rung = char, 0, 0, 0, {} FIRST.forget() FIRST.drop() end
	local allowed = player:GetNetworkPing() + ACFG.Net.SimPing + ACFG.Input.AnswerWithin
	if FIRST.late("Swing", t, allowed) then -- the server never started it
		FIRST.forget("Swing")
		if r.play and r.play.predicted then stopPlay(r, K.CancelBlend) end
	end
	if FIRST.late("Guard", t, allowed) then
		FIRST.forget("Guard")
		if r.guardMode ~= "off" then OWN.refused = true handlers.Guard(char, "off", true) end
	end
	local press = FIRST.press(t) -- the newest press goes first
	if press and strike(press.action) then FIRST.drop() end
	if OWN.down and not OWN.refused and r.guardMode == "off" then OWN.raise(char, r) end
end

local function doDodge()
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if not (hum and root) then return end
	local v = root.CFrame:VectorToObjectSpace(hum.MoveDirection)
	remote:FireServer("Dodge", -v.Z, v.X)
	FIRST.drop()
	-- shown at once, by the server's own rules (CombatServer.dodge); what it refuses it says
	local r, t = rigs[char], clock()
	if not r or t < OWN.dodgeReady or dashMove or not unheld(char) or r.guardMode == "whiff" or not leaves(r, char) or char:GetAttribute("Swim") or char:GetAttribute("Lifted") then return end
	local fwd, side = -v.Z, v.X
	local mag = math.sqrt(fwd * fwd + side * side)
	if mag < 0.1 then fwd, side = -1, 0 else fwd, side = fwd / mag, side / mag end
	local build = char:GetAttribute("Build")
	local kind = build == "STR" and "charge" or build == "MAG" and "blink" or fwd < -0.5 and "backflip" or sprinting and fwd > 0.5 and "slide" or "roll"
	local def = ACFG.Dash.Kinds[kind]
	local leaving = r.play and not r.play.letGo
	if (char:GetAttribute("Resolve") or 100) < def.cost + (leaving and ACFG.Input.CancelCost or 0) then return end
	if leaving then
		FIRST.say("SwingCancel", "dash", t)
		handlers.SwingCancel(char, "dash", true)
	end
	if r.guardMode ~= "off" then FIRST.say("Guard", "off", t) end
	local look, right = root.CFrame.LookVector, root.CFrame.RightVector
	local dir = Vector3.new(look.X * fwd + right.X * side, 0, look.Z * fwd + right.Z * side)
	OWN.dodgeReady, OWN.pressed = t + ACFG.Dash.Cooldown, nil
	FIRST.say("Dash", kind, t)
	handlers.Dash(char, kind, dir.Magnitude > 0.01 and dir.Unit or -look, def.frames, fwd, side, true)
end

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		act("Light")
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		feint()
	elseif input.KeyCode == Enum.KeyCode.R then
		act("Heavy", true)
	elseif input.KeyCode == Enum.KeyCode.T then
		act("Skill")
	elseif input.KeyCode == Enum.KeyCode.F then
		guardDown()
	elseif input.KeyCode == Enum.KeyCode.Q then
		doDodge()
	elseif input.KeyCode == Enum.KeyCode.F6 then
		DEBUG.enabled = player:GetAttribute("HitboxView") == true and not DEBUG.enabled
		if not DEBUG.enabled then DEBUG.clear() end
	elseif input.KeyCode == Enum.KeyCode.LeftControl then
		setSprint(not sprinting)
	elseif input.KeyCode == Enum.KeyCode.W then
		local t = clock()
		if t - lastW < 0.3 then setSprint(true) end
		lastW = t
	else
		local slot = ({ [Enum.KeyCode.One] = 1, [Enum.KeyCode.Two] = 2, [Enum.KeyCode.Three] = 3, [Enum.KeyCode.Four] = 4 })[input.KeyCode]
		local talking = require(game:GetService("ReplicatedStorage"):WaitForChild("ElysiumUI")).Overlay.Dialogue -- the numbers pick a reply
		if slot and not talking then remote:FireServer("Equip", WEAPONS.Order[slot]) end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.F then
		guardUp()
	elseif input.KeyCode == Enum.KeyCode.R then
		heavyDown = false
		remote:FireServer("HeavyRelease")
	end
end)

-- Jump-cancel: jumping late in a recovery drops the attack (the server decides).
-- JumpRequest covers keyboard, gamepad and the touch jump button.
local lastJumpCancel = 0
UserInputService.JumpRequest:Connect(function()
	local phase = player.Character and player.Character:GetAttribute("CombatPhase")
	if phase == "recovery" and clock() - lastJumpCancel > 0.25 then
		lastJumpCancel = clock()
		remote:FireServer("JumpCancel")
	end
end)

-- Touch and gamepad controls (ControlsClient) drive the same actions through
-- this BindableEvent: Fire("Light" | "Heavy" | "HeavyHold" | "HeavyRelease" |
-- "Skill" | "Feint" | "BlockStart" | "BlockEnd" | "Dodge" | "Sprint").
local actionHook = Instance.new("BindableEvent")
actionHook.Name = "CombatAction"
actionHook.Parent = script
actionHook.Event:Connect(function(action)
	if action == "Light" or action == "Skill" then
		act(action)
	elseif action == "Heavy" then
		act("Heavy", false)
	elseif action == "HeavyHold" then
		act("Heavy", true)
	elseif action == "HeavyRelease" then
		heavyDown = false
		remote:FireServer(action)
	elseif action == "Feint" then
		feint()
	elseif action == "BlockStart" then
		guardDown()
	elseif action == "BlockEnd" then
		guardUp()
	elseif action == "Dodge" then
		doDodge()
	elseif action == "Sprint" then
		setSprint(not sprinting)
	end
end)

-- Other client scripts and tests can read what a character is playing:
--   CombatClient.Peek:Invoke(character) -> { move, frame, kind, stance, guard }
local peek = Instance.new("BindableFunction")
peek.Name = "Peek"
peek.OnInvoke = function(char)
	local r = rigs[char]
	if not r then return nil end
	local p = r.play
	return { move = p and p.move and p.move.id, frame = p and frameOf(p, clock()), kind = p and p.kind,
		stance = r.stance, guard = r.guardMode, weapon = r.weapon, set = r.set and r.set.id }
end
peek.Parent = script
