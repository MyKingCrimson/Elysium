--!strict
-- Purpose: how a body looks on a wall, on rock and on a ladder: every hand and foot keeps its own hold in the world until the body has gone on far enough, then it reaches for the next one on the real face.
-- Dependencies: Parkour (Local.state, attribute "Parkour" = "scale"), Locomotion (Stow, stowed, weights.stow: long weapons are on the back from the run up the wall on), WeaponAnims (armTo, legTo, toJoint), Players. Client only.
-- Public: ScalePose.plant(char, root, joints, dt, stow?, class?) for CombatClient, after its own pose; .on(char) -> boolean

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Parkour = require(ReplicatedStorage:WaitForChild("Parkour")) :: any
local Loco = require(ReplicatedStorage:WaitForChild("Locomotion")) :: any

local CFG = {
	Fade = 0.16, -- seconds from any other pose into this one and back
	Range = 130, -- studs from the camera
	Lead = 1.05, Behind = 0.95, -- studs ahead of its place a limb reaches, and how far behind it is left before it goes
	Reach = 0.19, Slow = 0.3, Off = 0.34, -- seconds of one reach at full pace and at rest; how far it leaves the wall on the way
	Overlap = 0.6, -- on the way down the next pair lets go this far into the reach, or the feet are left up at the chest
	Late = 1.1, -- a limb left this far behind, as when the body turns back, goes at once
	Settle = 0.3, SettleAfter = 0.25, -- at rest a limb this far off its place is set right, this long after the last move
	Deep = 3.2, Flat = 1.35, Skin = 0.08, Sole = 0.42, -- how deep a hold may lie; where it is taken to be when nothing is found; the palm and the ankle stand off it
	LadderEvery = 0.15, LadderDeep = 2.3, -- how often somebody in the air is looked at for a ladder, and how near it is
	Back = Vector3.new(0.08, 0.05, 0.74), BackTurn = 148, Top = 1.25, -- where the middle of a weapon lies on the back, its slant in degrees, and how high its grip may stand over the chest's middle
}
-- where the limbs like to be: right, up from the body's middle; arms first
local PLACE: { [string]: { number } } = { RH = { 0.7, 2.4 }, LH = { -0.7, 2.3 }, RF = { 0.55, -1.95 }, LF = { -0.55, -1.8 } }
local PARTNER = { RH = "LF", LF = "RH", LH = "RF", RF = "LH" }
local ORDER = { "RH", "LF", "LH", "RF" }

type Limb = { at: Vector3, from: Vector3, to: Vector3, t: number, n: Vector3 }
type Body = { w: number, limbs: { [string]: Limb }?, last: Vector3, v: Vector3, rest: number, hands: number, feet: number, n: Vector3, ladder: boolean, look: number, welds: { [any]: CFrame }, backs: { [any]: CFrame }, stow: number, pair: string? }

local ScalePose = {}
local bodies: { [Model]: Body } = {}
local looked: { [Model]: number } = setmetatable({}, { __mode = "k" }) :: any
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then return joint.C0, joint.C1 end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end
local function after(base: CFrame, joint: any): CFrame
	local c0, c1 = ends(joint)
	return base * c0 * joint.Transform * c1:Inverse()
end

-- somebody in the air right before a ladder (a TrussPart) climbs it: Roblox moves that body itself
local function ladder(char: Model, root: BasePart): boolean
	local human = char:FindFirstChildOfClass("Humanoid")
	if not human or human.Health <= 0 or human.SeatPart then return false end
	if char == (Players.LocalPlayer and Players.LocalPlayer.Character) then return human:GetState() == Enum.HumanoidStateType.Climbing end
	params.FilterDescendantsInstances = { char }
	for _, y in { 0, -2 } do
		local hit = workspace:Raycast(root.Position + Vector3.new(0, y, 0), root.CFrame.LookVector * CFG.LadderDeep, params)
		if hit and hit.Instance:IsA("TrussPart") then
			return workspace:Raycast(root.Position, Vector3.new(0, -3.3, 0), params) == nil
		end
	end
	return false
end

local function climbing(char: Model): boolean
	if char == (Players.LocalPlayer and Players.LocalPlayer.Character) then return Parkour.Local.state == "scale" end
	return char:GetAttribute("Parkour") == "scale"
end

-- the hold for one limb, `way` studs on from its place
local function hold(root: BasePart, b: Body, right: Vector3, key: string, way: Vector3): (Vector3, Vector3)
	local p = PLACE[key]
	local from = root.Position + right * p[1] + Vector3.yAxis * p[2] + way
	local off = if key == "RH" or key == "LH" then CFG.Skin else CFG.Sole
	local hit = workspace:Raycast(from, -b.n * CFG.Deep, params)
	if hit and hit.Normal:Dot(b.n) > 0.2 then return hit.Position + hit.Normal * off, hit.Normal end
	return from - b.n * (CFG.Flat - off), b.n
end

-- a weapon flat on the back, its middle between the shoulders, the grip up at the right one; a shield hangs upright
local function onBack(model: any, isRight: boolean): CFrame
	local grip = model.PrimaryPart or model:FindFirstChild("Grip")
	local box, size = model:GetBoundingBox()
	local middle = if grip then grip.CFrame:PointToObjectSpace(box.Position) else Vector3.zero
	local shield = math.max(size.X, size.Z) > size.Y * 0.6
	local staff = size.Y / 2 - middle.Y > 1.9 -- much haft below the hand: its head goes up, or it drags over the rock
	local turn = if size.X < size.Z then CFrame.Angles(0, math.rad(90), 0) else CFrame.identity
	local slant = if shield then 0 elseif staff then CFG.BackTurn - 180 elseif isRight then CFG.BackTurn else -CFG.BackTurn
	local lie = CFrame.Angles(0, 0, math.rad(slant)) * turn
	local at = CFG.Back + Vector3.new(0, 0, (math.min(size.X, size.Z) - 0.15) / 2 + (if isRight then 0 else 0.16)) - lie:VectorToWorldSpace(middle)
	return CFrame.new(at.X, math.min(at.Y, CFG.Top), at.Z) * lie
end

-- both hands are needed: the weapon hangs on the back. Long ones have their own place there (Locomotion.Stow)
local function carry(char: Model, chest: CFrame, joints: { [string]: any }, b: Body, w: number, class: string?)
	local long = class and Loco.Stow[class]
	for _, name in { "EquippedWeapon", "OffHandWeapon" } do
		local model = char:FindFirstChild(name)
		local weld = model and model:FindFirstChild("GripWeld", true) :: any
		local hand = weld and weld.Part0
		if hand and hand.Parent == char and (hand.Name == "RightHand" or hand.Name == "LeftHand") then
			local q = if hand.Name == "RightHand" then "R" else "L"
			if joints[q .. "S"] and joints[q .. "E"] and joints[q .. "W"] then
				local base = b.welds[weld]
				if not base then base = weld.C0 b.welds[weld] = base end
				local at = after(after(after(chest, joints[q .. "S"]), joints[q .. "E"]), joints[q .. "W"])
				if long and q == "R" then
					weld.C0 = at:Inverse() * Loco.stowed(class, chest, at * base * weld.C1:Inverse(), math.max(w, b.stow)) * weld.C1
				else
					local back = b.backs[weld]
					if not back then back = onBack(model, q == "R") b.backs[weld] = back end
					weld.C0 = base:Lerp(at:Inverse() * chest * back * weld.C1, w)
				end
			end
		end
	end
end

local function forget(char: Model, b: Body)
	for weld, c0 in b.welds do
		if weld.Parent then weld.C0 = c0 end
	end
	bodies[char] = nil
end

function ScalePose.on(char: Model): boolean
	local b = bodies[char]
	return b ~= nil and b.w > 0
end

function ScalePose.plant(char: Model, root: BasePart, joints: { [string]: any }, dt: number, stow: number?, class: string?)
	local b = bodies[char]
	local want = climbing(char)
	local stow = if class and Loco.Stow[class] then stow or 0 else 0
	if not want then
		if not b and stow <= 0 and root.AssemblyLinearVelocity.Magnitude > 30 then return end
		if b and b.ladder then
			b.look -= dt
			if b.look <= 0 then b.look, b.ladder = CFG.LadderEvery, ladder(char, root) end
			want = b.ladder
		elseif not b then
			local now = os.clock()
			if now >= (looked[char] or 0) then
				looked[char] = now + CFG.LadderEvery
				want = ladder(char, root)
			end
		end
	end
	if not b then
		if not want and stow <= 0 then return end
		local lens = workspace.CurrentCamera
		if not lens or (lens.CFrame.Position - root.Position).Magnitude > CFG.Range then return end
		b = { w = 0, limbs = nil, last = root.Position, v = Vector3.zero, rest = 0, hands = 0, feet = 0, n = -root.CFrame.LookVector, ladder = want and not climbing(char), look = CFG.LadderEvery, welds = {}, backs = {}, stow = 0, pair = nil }
		bodies[char] = b
		char.Destroying:Once(function() bodies[char] = nil end)
	end
	local b = b :: Body
	b.w = math.clamp(b.w + (if want then dt else -dt) / CFG.Fade, 0, 1)
	b.stow = math.max(stow, b.stow - dt / Loco.StowSeconds)
	if b.w <= 0 and not want then
		if b.stow <= 0 or not joints.R or not joints.W then
			forget(char, b)
		else -- the run up the wall: the legs and arms are Locomotion's, only a long weapon is on its way to the back
			b.limbs, b.last, b.n = nil, root.Position, -root.CFrame.LookVector
			carry(char, after(after(root.CFrame, joints.R), joints.W), joints, b, 0, class)
		end
		return
	end
	dt = math.max(dt, 1 / 1000)
	params.FilterDescendantsInstances = { char }

	-- which way the body goes
	local v = (root.Position - b.last) / dt
	b.last = root.Position
	if v.Magnitude > 60 then v = Vector3.zero b.limbs = nil end
	b.v = b.v:Lerp(v, 1 - math.exp(-14 * dt))
	b.n = -root.CFrame.LookVector
	local right = root.CFrame.RightVector
	local pace = b.v.Magnitude
	b.rest = if pace > 0.6 then 0 else b.rest + dt
	local way = if pace > 0.6 then b.v.Unit else Vector3.zero

	local limbs = b.limbs
	if not limbs then
		limbs = {}
		for key in PLACE do
			local at, n = hold(root, b, right, key, Vector3.zero)
			limbs[key] = { at = at, from = at, to = at, t = 1, n = n }
		end
		b.limbs = limbs
	end
	local limbs = limbs :: { [string]: Limb }

	-- A hand and the foot across from it go together; the other two hold the weight meanwhile.
	if want then
		local busy = false
		for _, key in ORDER do busy = busy or limbs[key].t < (if b.v.Y < -3 then CFG.Overlap else 1) end
		local most, go = if busy then CFG.Late else 0, nil :: string?
		for _, key in ORDER do
			local p = PLACE[key]
			local place = root.Position + right * p[1] + Vector3.yAxis * p[2]
			local gap = place - limbs[key].at
			gap -= b.n * gap:Dot(b.n)
			if limbs[key].t < 1 then continue end
			local behind = if pace > 0.6 then gap:Dot(way) + math.max(0, (gap - way * gap:Dot(way)).Magnitude - 0.5) - CFG.Behind * 0.55
				elseif b.rest > CFG.SettleAfter then gap.Magnitude - CFG.Settle else -1
			if behind > most then most, go = behind, key end
		end
		if go then
			local speed = math.clamp(pace / 6, 0, 1)
			for _, key in { go, PARTNER[go] } do
				local l = limbs[key]
				if l.t < 1 then continue end
				local far = way * (CFG.Lead * (0.35 + 0.65 * speed) + pace * CFG.Reach * 0.5)
				l.from, l.t = l.at, 0
				l.to, l.n = hold(root, b, right, key, far)
			end
		end
	end
	local seconds = CFG.Slow + (CFG.Reach - CFG.Slow) * math.clamp(pace / 6, 0, 1)
	for _, l in limbs do
		if l.t < 1 then
			l.t = math.min(1, l.t + dt / seconds)
			l.at = l.from:Lerp(l.to, smooth(l.t)) + b.n * (CFG.Off * math.sin(math.pi * l.t))
		end
	end

	-- the trunk follows the hands: the shoulder of the higher hand goes up and in, the hips swing over the standing foot
	local function height(key: string): number return limbs[key].at.Y - root.Position.Y end
	local soft = 1 - math.exp(-9 * dt)
	b.hands += (math.clamp((height("RH") - height("LH")) / 1.6, -1, 1) - b.hands) * soft
	b.feet += (math.clamp((height("RF") - height("LF")) / 1.2, -1, 1) - b.feet) * soft
	local hands, feet = b.hands, b.feet
	local up = math.clamp(b.v.Y / 6, -1, 1)
	local side = math.clamp(b.v:Dot(right) / 5, -1, 1)
	local breath = math.sin(os.clock() * 2.1) * math.clamp(b.rest * 2, 0, 1)
	local w = smooth(b.w)
	local pose: { [string]: { number } } = {
		R = { -5 + 1.2 * breath, -5 * feet - 6 * side, 5 * feet - 5 * side },
		W = { -5 - 1.5 * breath, 11 * hands - 4 * side, -6 * hands - 3 * side },
		N = { if up < -0.2 then -26 else 14 + 12 * math.max(up, 0), -28 * side - 5 * hands, 0 },
		RS = { 25, 0, 20 }, RE = { 95, 0, 0 }, RW = { 24, 0, 0 }, LS = { 25, 0, -20 }, LE = { 95, 0, 0 }, LW = { 24, 0, 0 },
		RH = { 60, 0, 16 }, RK = { -70, 0, 0 }, RA = { 14, 0, 0 }, LH = { 60, 0, -16 }, LK = { -70, 0, 0 }, LA = { 14, 0, 0 },
	}
	for key, angles in pose do
		local joint = joints[key]
		if joint then joint.Transform = joint.Transform:Lerp(Anims.toJoint(joint, angles), w) end
	end
	if not joints.R or not joints.W then return end
	local hips = after(root.CFrame, joints.R)
	local chest = after(hips, joints.W)
	for _, isRight in { true, false } do
		local q = if isRight then "R" else "L"
		local a, e, tip = joints[q .. "S"], joints[q .. "E"], joints[q .. "W"]
		if a and e and tip then
			local own = (after(after(chest, a), e) * (ends(tip)) * CFrame.new(0, -0.25, 0)).Position
			local x, y = Anims.armTo(char, isRight, own:Lerp(limbs[q .. "H"].at, w), chest)
			if x then
				a.Transform, e.Transform = a.Transform:Lerp(x, math.min(1, w * 4)), e.Transform:Lerp(y, math.min(1, w * 4))
			end
		end
		a, e, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if a and e and tip then
			local own = (after(after(hips, a), e) * (ends(tip))).Position
			local x, y = Anims.legTo(char, isRight, own:Lerp(limbs[q .. "F"].at, w), hips, 0.6)
			if x then
				a.Transform, e.Transform = a.Transform:Lerp(x, math.min(1, w * 4)), e.Transform:Lerp(y, math.min(1, w * 4))
			end
		end
	end

	carry(char, chest, joints, b, w, class)
end

return ScalePose
