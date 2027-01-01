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
	Lead = 0.8, Behind = 0.8, Across = 0.35, -- studs ahead of its place a limb lands, and how far behind it is left before it goes: a long arm and a bent one; the share of both that is taken off on the way sideways
	Reach = 0.19, Slow = 0.3, Off = 0.34, -- seconds of one reach at full pace and at rest; how far it leaves the wall on the way
	Overlap = 0.6, -- on the way down the next pair lets go this far into the reach, or the feet are left up at the chest
	Slip = 0.2, Far = 0.7, -- a limb this far from its hold because it can't reach so far goes next; at rest one this far off is set right at once
	Late = 1.25, -- a limb left this far behind, as when the body turns back, goes at once
	Settle = 0.3, SettleAfter = 0.2, -- at rest a limb this far off its place is set right, once, this long after the last move
	Stagger = 0.5, -- at rest and on the way sideways one pair holds this far over its place and the other under it: nobody hangs with both hands level
	Edge = { Near = 70, Up = { 0.2, 0.25 }, Down = { 0.6, 0.45 }, Side = { 0, 0.3, -0.3, 0.6, -0.6 }, In = 0.14, Good = 0.2, Flat = 0.5, Sole = 0.34, Out = 0.3 }, -- a hand or foot goes to a real edge this near its place: looked for within these studs of the camera, this far up and down (hand, foot); how flat its top is; the ankle stands over and before it
	Out = 1.3, Ankle = 0.75, -- how much the knee of a high foot goes out to the side; the most an ankle bends (radians)
	Sway = 0.26, Close = 0.08, Toe = 8, -- studs the hips swing over the loaded foot, and go in to the wall; degrees the toes point up
	Deep = 3.2, Flat = 1.35, Skin = 0.08, Sole = 0.42, -- how deep a hold may lie; where it is taken to be when nothing is found; the palm and the ankle stand off it
	LadderEvery = 0.15, LadderDeep = 2.3, -- how often somebody in the air is looked at for a ladder, and how near it is
	Back = Vector3.new(0.08, 0.05, 0.74), BackTurn = 148, Top = 1.25, -- where the middle of a weapon lies on the back, its slant in degrees, and how high its grip may stand over the chest's middle
}
-- where the limbs like to be: right, up from the body's middle; arms first
local PLACE: { [string]: { number } } = { RH = { 0.75, 1.85 }, LH = { -0.75, 1.85 }, RF = { 0.62, -2.03 }, LF = { -0.62, -2.03 } }
local PARTNER = { RH = "LF", LF = "RH", LH = "RF", RF = "LH" }
local ORDER = { "RH", "LF", "LH", "RF" }

type Limb = { at: Vector3, from: Vector3, to: Vector3, t: number, n: Vector3, set: boolean, slip: number }
type Body = { w: number, limbs: { [string]: Limb }?, last: Vector3, v: Vector3, rest: number, hands: number, feet: number, n: Vector3, ladder: boolean, near: boolean, look: number, welds: { [any]: CFrame }, backs: { [any]: CFrame }, stow: number, pair: string? }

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
-- the nearest edge over or under a spot on the face
local function edge(at: Vector3, n: Vector3, hand: boolean): Vector3?
	local E = CFG.Edge
	local up, down = E.Up[if hand then 1 else 2], E.Down[if hand then 1 else 2]
	local best, most = nil :: Vector3?, math.huge
	for _, k in { -E.In, E.In } do -- the top of what sticks out here, or of what sticks out below it
		local hit = workspace:Raycast(at + n * k + Vector3.yAxis * up, Vector3.yAxis * -(up + down), params)
		if hit and hit.Normal.Y >= E.Flat then
			local off = math.abs(hit.Position.Y - at.Y)
			if off < most then best, most = hit.Position + n * math.max(0, -k), off end
		end
	end
	return best
end
local function hold(root: BasePart, b: Body, right: Vector3, key: string, way: Vector3): (Vector3, Vector3)
	local p = PLACE[key]
	local from = root.Position + right * p[1] + Vector3.yAxis * p[2] + way
	local hand = key == "RH" or key == "LH"
	local off = if hand then CFG.Skin else CFG.Sole
	if b.near then
		local E = CFG.Edge
		local best, most = nil :: Vector3?, math.huge
		for _, x in E.Side do
			if math.abs(x) * 0.7 >= most then break end
			local face = workspace:Raycast(from + right * x, -b.n * CFG.Deep, params)
			local top = face and edge(face.Position, b.n, hand)
			if top then
				local far = math.abs(top.Y - from.Y) + math.abs(x) * 0.7
				if far < most then best, most = top, far end
				if far < E.Good then break end
			end
		end
		if best then return if hand then best + Vector3.yAxis * CFG.Skin else best + Vector3.yAxis * E.Sole + b.n * E.Out, b.n end
	end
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
		b = { w = 0, limbs = nil, last = root.Position, v = Vector3.zero, rest = 0, hands = 0, feet = 0, n = -root.CFrame.LookVector, ladder = want and not climbing(char), near = false, look = CFG.LadderEvery, welds = {}, backs = {}, stow = 0, pair = nil }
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

	local eye = workspace.CurrentCamera
	b.near = not b.ladder and eye ~= nil and (eye.CFrame.Position - root.Position).Magnitude < CFG.Edge.Near
	local limbs = b.limbs
	if not limbs then
		limbs = {}
		for key in PLACE do
			local at, n = hold(root, b, right, key, Vector3.yAxis * (if key == "RH" or key == "LF" then CFG.Stagger else -CFG.Stagger))
			limbs[key] = { at = at, from = at, to = at, t = 1, n = n, set = false, slip = 0 }
		end
		b.limbs = limbs
	end
	local limbs = limbs :: { [string]: Limb }

	-- A hand and the foot across from it go together; the other two hold the weight meanwhile.
	if want then
		local busy = false
		for _, key in ORDER do busy = busy or limbs[key].t < (if b.v.Y < -3 then CFG.Overlap else 1) end
		local function gapOf(key: string): Vector3
			local p = PLACE[key]
			local gap = root.Position + right * p[1] + Vector3.yAxis * p[2] - limbs[key].at
			return gap - b.n * gap:Dot(b.n)
		end
		local speed = math.clamp(pace / 6, 0, 1)
		local lead = if b.hands >= 0 then 1 else -1 -- the pair that is higher stays the higher one
		local function stagger(key: string): Vector3
			return Vector3.yAxis * (CFG.Stagger * lead * (if key == "RH" or key == "LF" then 1 else -1) * (if pace > 0.6 then 1 - math.abs(way.Y) else 1))
		end
		local part = 1 - CFG.Across * (1 - math.abs(way.Y))
		local flight = pace * (CFG.Slow + (CFG.Reach - CFG.Slow) * speed) -- what the body goes on during one reach
		local most, go = if busy then CFG.Late else 0, nil :: string?
		for _, key in ORDER do
			if limbs[key].t < 1 then continue end
			local gap = gapOf(key)
			local behind = -1
			if pace > 0.6 then
				local along = gap:Dot(way)
				behind = along + math.max(0, (gap - way * along).Magnitude - 0.6) - CFG.Behind * part
				-- the pairs take turns evenly: the one goes when the other has carried the body half of its way, or both would reach one right after the other
				local other = limbs[if key == "RH" or key == "LF" then "LH" else "RH"]
				if behind > 0 and behind < CFG.Late - CFG.Behind and other.t >= 1 and gapOf(if other == limbs.LH then "LH" else "RH"):Dot(way) < -flight / 2 - 0.1 then behind = -1 end
				if along > 0 and limbs[key].slip > CFG.Slip then behind = math.max(behind, limbs[key].slip) end
			elseif not limbs[key].set then
				local off = (gap + stagger(key)).Magnitude
				behind = if b.rest > CFG.SettleAfter or off > CFG.Far then off - CFG.Settle else -1 -- out of reach, as when the body stops in the middle of it: at once
			end
			if behind > most then most, go = behind, key end
		end
		if go then
			for _, key in { go, PARTNER[go] } do
				local l = limbs[key]
				if l.t < 1 then continue end
				local far = stagger(key)
				if pace > 0.6 then far += way * (CFG.Lead * part * (0.35 + 0.65 * speed) + flight) end
				l.from, l.t, l.set = l.at, 0, pace <= 0.6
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
		W = { 3 - 1.5 * breath, 12 * hands - 4 * side, 15 * hands - 3 * side },
		N = { if up < -0.2 then -26 else 14 + 12 * math.max(up, 0), -28 * side - 5 * hands, 0 },
		RS = { 25, 0, 20 }, RE = { 95, 0, 0 }, RW = { 24, 0, 0 }, LS = { 25, 0, -20 }, LE = { 95, 0, 0 }, LW = { 24, 0, 0 },
		RH = { 60, 0, 16 }, RK = { -70, 0, 0 }, RA = { 14, 0, 0 }, LH = { 60, 0, -16 }, LK = { -70, 0, 0 }, LA = { 14, 0, 0 },
	}
	for key, angles in pose do
		local joint = joints[key]
		if joint then joint.Transform = joint.Transform:Lerp(Anims.toJoint(joint, angles), w) end
	end
	if not joints.R or not joints.W then return end
	-- the hips swing over the foot that carries, the lower one, and go in to the wall
	joints.R.Transform = Anims.offset(joints.R, Vector3.new(-CFG.Sway * feet * w, 0, -CFG.Close * w)) * joints.R.Transform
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
				limbs[q .. "H"].slip = if w < 1 then 0 else ((after(after(chest, a), e) * (ends(tip)) * CFrame.new(0, -0.25, 0)).Position - limbs[q .. "H"].at).Magnitude
			end
		end
		a, e, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if a and e and tip then
			local own = (after(after(hips, a), e) * (ends(tip))).Position
			local x, y = Anims.legTo(char, isRight, own:Lerp(limbs[q .. "F"].at, w), hips, 0.6 + CFG.Out * math.clamp((height(q .. "F") + 2) / 0.9, 0, 1))
			if x then
				a.Transform, e.Transform = a.Transform:Lerp(x, math.min(1, w * 4)), e.Transform:Lerp(y, math.min(1, w * 4))
				-- the sole lies level on its hold, the toes to the wall, as far as an ankle bends
				local c0, c1 = ends(tip)
				local shin = after(after(hips, a), e) * c0
				limbs[q .. "F"].slip = if w < 1 then 0 else (shin.Position - limbs[q .. "F"].at).Magnitude
				local flat = root.CFrame.Rotation * CFrame.Angles(math.rad(CFG.Toe), if isRight then -0.2 else 0.2, 0) * c1
				local bend = shin.Rotation:Inverse() * flat.Rotation
				local axis, angle = bend:ToAxisAngle()
				tip.Transform = tip.Transform:Lerp(CFrame.fromAxisAngle(axis, math.clamp(angle, -CFG.Ankle, CFG.Ankle)), w)
			end
		end
	end

	carry(char, chest, joints, b, w, class)
end

return ScalePose
