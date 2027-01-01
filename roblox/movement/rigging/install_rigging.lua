-- Elysium: installer of climbing a ship's shrouds, keeping a lookout, going over to a ship lashed alongside, legs on a rolling deck and wading.
-- Built by roblox/movement/rigging/build.py: do not edit. Runs in Edit mode, uploads nothing, can be run again.
--   MODE "check"    changes nothing: says for every place whether it fits, is already there, or doesn't fit
--   MODE "install"  only if every place fits; keeps a copy of each script first (ServerStorage.RiggingInstallBackup)
--   MODE "undo"     takes exactly these changes out again and leaves what others changed since
local MODE = "check"

local PATCHES, NEW, report = {}, {}, {}
table.insert(PATCHES, { path = "ReplicatedStorage.ControlsData", hunks = {
{ [=[
		{ text = "Climb onto the bar from a hang", kb = { K.Space }, pad = { K.ButtonA } },
	},
]=], [=[
		{ text = "Climb onto the bar from a hang", kb = { K.Space }, pad = { K.ButtonA } },
	},
	{ -- [ElysiumRigging]
		name = "On a ship's ropes",
		{ text = "Climb the shrouds, or the steps over a bulwark to a ship alongside", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Up and down; rest at the masthead to keep a lookout", kb = { K.W, K.S }, pad = { "Left stick" } },
		{ text = "Slide down the ropes; on deck, running at the rail: leap to a ship lashed alongside", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Let go", kb = { K.C }, pad = { K.ButtonB } },
	}, -- [ElysiumRigging] end
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Footwork", hunks = {
{ [=[
	ground: ((x: number, z: number, y: number) -> (number?, Vector3?))?, -- how much higher a body would stand there
	onFoot: ((side: number, x: number, z: number, y: number, kind: string, strength: number) -> ())?,
]=], [=[
	ground: ((x: number, z: number, y: number) -> (number?, Vector3?))?, -- how much higher a body would stand there
	tilts: boolean?, -- the ground itself moves (a deck): it is looked at anew every frame
	onFoot: ((side: number, x: number, z: number, y: number, kind: string, strength: number) -> ())?,
]=] },
{ [=[
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
		if not f.ground then ft.floorTo = f.y ft.floor = f.y end
]=], [=[
		ft.load += ((if ft.down then 1 else 0) - ft.load) * k
		if f.tilts then sample(ft, f, ft.x, ft.z) end
		if not f.ground then ft.floorTo = f.y ft.floor = f.y end
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Locomotion", hunks = {
{ [=[
local weightsOut = { move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
]=], [=[
local weightsOut = { move = 0, travel = 0, run = 0, air = 0, full = 0, carry = 0, phase = 0, land = 0 }

-- The body now lives in another space (it came aboard a ship, or left one): what it remembers of places is forgotten, its stride goes on.
function L.moved(st)
	FOOT.free(st.fw)
	st.fw.primed = false
	st.takeY = nil
end

-- st: state from L.new; root: HumanoidRootPart; grounded: bool.
-- opts: "none" | "one" | "two" (how busy the arms are; the old signature), or
]=] },
{ [=[
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     skirt = bool (a long stiff skirt: see L.skirt);
]=], [=[
--     onFoot = fn(side, x, z, y, "step" | "push" | "land" | "skid" | "slide", strength 0..1), world studs, y as a root height;
--     deck = a DeckLegs State, on a moving ship: balance, stagger, brace, slide; wade = WaterEdge.wade(depth), standing in water;
--     skirt = bool (a long stiff skirt: see L.skirt);
]=] },
{ [=[
	fr.ground, fr.onFoot = full_.ground, onFoot
	FOOT.weight(fw, dt, fr)
]=], [=[
	fr.ground, fr.onFoot = full_.ground, onFoot
	local deck = full_.deck -- a moving deck underfoot (DeckLegs): balance, brace, slide
	fr.tilts = deck ~= nil
	local wade = full_.wade -- water over the ground (WaterEdge.wade): { deep, lift }
	if wade and wade.deep <= 0 and wade.lift <= 0 then wade = nil end
	FOOT.weight(fw, dt, fr)
]=] },
{ [=[
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	local len = g.stride / cadMul * short
]=], [=[
	local short = lerp(1, SF.stride, sa * sa) * lerp(1, BP.stride, back) * lerp(0.5, 1, smooth(st.speed / LC.Gaits.walk.speed))
	if deck then short *= deck.short end
	if wade then
		-- in the shallows the feet come clear of the water; deeper they push through it in shorter steps
		short *= 1 - 0.24 * wade.deep
		g.lift += 0.62 * wade.lift * math.clamp(st.speed / 4, 0, 1)
	end
	local len = g.stride / cadMul * short
]=] },
{ [=[
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
]=], [=[
	swayZ += math.clamp((fw.shiftX * fr.bx + fw.shiftZ * fr.bz) / scale, -most, most) * free

	if deck then
		-- hips first, chest after them; the neck keeps the eyes on the horizon
		local on = (1 - st.air) * (1 - dw)
		add(pose, "R", deck.tiltF * 0.45, 0, -deck.tiltR * 0.45, on)
		add(pose, "W", deck.tiltF * 0.55, 0, -deck.tiltR * 0.55, on)
		swayX += deck.hipX / scale * on
		swayZ += deck.hipZ / scale * on
		sink += deck.sink * on
	end

	-- arms: opposite arm and leg, a beat behind them; elbows fold as the pace rises -------
	local sw = carry and carry.swing or NONE
]=] },
{ [=[
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	-- they are the last to hear of a start or a stop
]=], [=[
	add(pose, "LE", elbow + 8 * eR * wa, 0, 0, lArm)
	if deck then
		-- out to both sides for balance, the one over the high side higher; a catching step flings the other one up
		local out, hi, fl = deck.arms, deck.high, deck.fling
		add(pose, "RS", 10 * out - 8 * deck.crouch, 0, 38 * out + 26 * hi * out - 42 * math.min(0, fl) + 14 * math.max(0, fl), rArm)
		add(pose, "LS", 10 * out - 8 * deck.crouch, 0, -(38 * out - 26 * hi * out + 42 * math.max(0, fl) - 14 * math.min(0, fl)), lArm)
		add(pose, "RE", 26 * out + 30 * deck.crouch, 0, 0, rArm)
		add(pose, "LE", 26 * out + 30 * deck.crouch, 0, 0, lArm)
	end
	if wade then
		-- the body leans into the water and turns from the hips; the arms are kept out of it, bent, and row along
		local on = wade.deep * (1 - st.air) * (1 - dw)
		local row = 14 * aR * w
		add(pose, "R", -7 * on * w, 0, 0, 1)
		add(pose, "W", -5 * on * w, 8 * aR * on * w, 0, 1)
		add(pose, "RS", 24 * on + (armAmp * aR * 0.6 + row) * on, 0, 46 * on, rArm)
		add(pose, "LS", 24 * on - (armAmp * aR * 0.6 + row) * on, 0, -46 * on, lArm)
		add(pose, "RE", 22 * on, 0, 0, rArm)
		add(pose, "LE", 22 * on, 0, 0, lArm)
	end
	-- they are the last to hear of a start or a stop
]=] },
{ [=[
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and fw.R.step < 0 and fw.L.step < 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
]=], [=[
	local stepR, stepL = 0, 0
	if idle > 0.95 and not full_.guard and not (deck and deck.rough > 0.2) and fw.R.step < 0 and fw.L.step < 0 then
		if not st.nextGesture then st.nextGesture = st.time + lerp(ID.every[1], ID.every[2], math.random()) end
]=] },
{ [=[
			local half = lerp(0.48, 0.4, run) * sg
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=], [=[
			local half = lerp(0.48, 0.4, run) * sg
			if deck then half += deck.wide * 0.7 * sg end
			wish.x, wish.z, wish.up, wish.toe, wish.u, wish.ahead = half * cy + alongX * ahead, -half * sy + alongZ * ahead, up, toe, u, ahead
]=] },
{ [=[
			wish.homeUp = sg > 0 and stepR or stepL
		end
]=], [=[
			wish.homeUp = sg > 0 and stepR or stepL
			if deck then
				-- the foot on the side of the fall goes furthest; sliding, one leads down the deck and one trails
				local lead = (math.abs(deck.splitX) > 0.2 and (deck.splitX > 0 and 1 or -1) or 1) * sg
				wish.homeX += deck.wide * sg + deck.stepX * (deck.stepX * sg > 0 and 1 or 0.55) + deck.splitX * lead
				wish.homeZ += deck.stepZ + deck.splitZ * lead
				wish.x += deck.stepX * 0.6
				wish.z += deck.stepZ * 0.4
			end
		end
]=] },
{ [=[
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
		end
]=], [=[
			plant(pose, side, x, z, rise, tilt, pel, swayX, py, swayZ, own, spots and 0 or away, spots and 1 or ft.load)
			if deck then pose[side .. "A"][3] += math.deg(math.atan(deck.sideR)) * own * (1 - math.clamp(ft.up * 2, 0, 1)) end -- the sole lies on the slanting plank
		end
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Ships.ShipClient", hunks = {
{ [=[
local before = {} -- the pose my ship had in the last frame
]=], [=[
-- [ElysiumRigging] Climbing the shrouds and going over to a ship alongside: comes with the same installer, asked for in a thread of its own.
local aloft: any = nil
local function rigging(): any
	if aloft == nil then
		local m = ReplicatedStorage:FindFirstChild("Rigging")
		if m then
			aloft = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				aloft = ok and got or false
			end)
		end
	end
	return aloft or nil
end

local before = {} -- the pose my ship had in the last frame
]=] },
{ [=[
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
]=], [=[
	local rig = rigging() -- [ElysiumRigging]
	if rig then
		rig.aboard(ship, workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or at)
	end
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
]=] },
{ [=[
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if pin then -- at work]=], [=[
		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		local on, over, way = nil, nil, nil -- [ElysiumRigging] hands and feet on the ropes, or on the way over to her
		if rig then
			on, over, way = rig.move(ship, dt)
		end
		if on then
			pin = nil
			r.CFrame, r.AssemblyLinearVelocity = on, way or Vector3.zero
			local her = over and ships[over]
			local _, turned = on:ToOrientation()
			if her then -- across: her deck carries me from here on
				mine, before = over, table.clone(her.predict.pose)
				px, py, pz = ShipSim.toShip(before, on.X, on.Y, on.Z)
				remotes.Rider:FireServer(over, px, py, pz, turned - before.yaw)
				return
			end
			px, py, pz = ShipSim.toShip(pose, on.X, on.Y, on.Z)
			yaw = turned
		end -- [ElysiumRigging] end
		if pin then -- at work]=] },
{ [=[
		local stand = not pin and deckStand()
]=], [=[
		local stand = not pin and not on and deckStand()
]=] },
{ [=[
		if not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
]=], [=[
		if not (on and rig.busy()) and not ShipDeck.aboard(ship.hull, px, py - 3, pz) then
]=] },
{ [=[
		if now > riderAt then
]=], [=[
		if now > riderAt and not (rig and rig.busy() == "board") then
]=] },
{ [=[
			riders[userId] = nil
		else
			local k =]=], [=[
			riders[userId] = nil
		elseif (char :: Model):GetAttribute("Traverse") ~= "board" then -- [ElysiumRigging] (between two ships the body says itself where it is)
			local k =]=] },
{ [=[
			ship.view:clear(id == mine and sightFrom or nil, dt)
]=], [=[
			ship.view:clear(id == mine and (sightFrom or aloft and aloft.sight()) or nil, dt)
]=] },
{ [=[
function on.lashed(a: number, b: number)
	if a == mine]=], [=[
function on.unlashed(a: number, b: number?) -- [ElysiumRigging]
	for _, id in { a, b or a } do
		if ships[id] then
			ships[id].lashed = nil
		end
	end
end
function on.lashed(a: number, b: number)
	if ships[a] and ships[b] then
		ships[a].lashed, ships[b].lashed = b, a
	end
	if a == mine]=] },
{ [=[
function ShipClient.byId(id: number): any
	return ships[id]
end
]=], [=[
function ShipClient.byId(id: number): any
	return ships[id]
end
-- [ElysiumRigging] the ship under somebody's feet
function ShipClient.under(char: Model): number?
	local who = Players:GetPlayerFromCharacter(char)
	if who == player then
		return mine
	end
	local a = who and riders[who.UserId]
	return a and a.ship
end
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.Ships.ShipDeck", hunks = {
{ [=[
	return plank ~= nil and math.abs(x) <= h.beam / 2 + 4.5]=], [=[
	return (plank ~= nil or y >= h.deck + 1.5) and math.abs(x) <= h.beam / 2 + 4.5]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.TravelCam", hunks = {
{ [=[
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
local WAYS = { "C0", "Attachment", "Transform", "none" }
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
]=], [=[
-- default since 2026), so the ways to do it are tried in turn until the hips really follow; if none does, the view stays bare too.
-- Root: the whole figure goes aside for the picture alone and is back in its place before the next physics step, so speed, hits and
-- the server never see it (Dec 24 in Studio: today's joints obey neither an attachment nor a pose set this late in the frame)
local WAYS = { "C0", "Attachment", "Transform", "Root", "none" }
local rootAside, rootTrue, rootShown = nil :: BasePart?, CFrame.identity, CFrame.identity
local function rootBack()
	local r = rootAside
	if not r then return end
	rootAside = nil
	if not r.Parent then return end
	local at = r.CFrame
	r.CFrame = if at == rootShown then rootTrue else at + (rootTrue.Position - rootShown.Position) -- (moved by someone since: their word counts)
end
local hips, hipsOf, low = nil :: any, nil :: Model?, nil :: BasePart?
]=] },
{ [=[
	local still = by.Magnitude < 0.004
	if still and not hipsSet then return true end
]=], [=[
	local still = by.Magnitude < 0.004
	if WAYS[way] == "Root" then
		rootBack()
		if still then return true end
		local before = (low :: BasePart).Position
		rootAside, rootTrue = root, root.CFrame
		root.CFrame = rootTrue + by
		rootShown = root.CFrame
		if not wayKept and by.Magnitude > 0.03 then
			wayTried += 1
			if ((low :: BasePart).Position - before - by).Magnitude < by.Magnitude * 0.3 then wayWorked += 1 end
			if wayTried >= 6 then
				wayKept = wayWorked >= 4
				if not wayKept then
					rootBack()
					nextWay(char, root, way + 1)
					return false
				end
			end
		end
		return true
	end
	if still and not hipsSet then return true end
]=] },
{ [=[
	if not cam then return end
	place(dt, char, root, hum)
]=], [=[
	if not cam then return end
	rootBack() -- (normally long done)
	place(dt, char, root, hum)
]=] },
{ [=[
	end)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
]=], [=[
	end)
	RunService.PreSimulation:Connect(rootBack)
	-- sprint, gallop and landing read the lens between frames: they must find their own value, never ours
]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.TraverseData", hunks = {
{ [=[
Data.States = { swing = true, hang = true, perch = true, reel = true }]=], [=[
Data.States = { swing = true, hang = true, perch = true, reel = true, rig = "ship", board = "ship" } -- rig: on a ship's shrouds; board: over to the ship lashed alongside (Rigging)]=] },
{ [=[
	Attribute = "Traverse", -- on the character: swing, hang, perch, reel or nil.]=], [=[
	Attribute = "Traverse", -- on the character: swing, hang, perch, reel, rig, board or nil.]=] }
} })
table.insert(PATCHES, { path = "ReplicatedStorage.WeaponAnims", hunks = {
{ [=[
	local most = A.ArmTurnRate * dt
	return angle > most and from:Lerp(to, most / angle) or to
end

-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the
]=], [=[
	local most = A.ArmTurnRate * dt
	return angle > most and from:Lerp(to, most / angle) or to
end

-- Two-bone IK: the shoulder and elbow Transforms that put a hand on `target` (world), the elbow where the pose has it.
-- torsoCF: where the chest is, if that is known better than from the last picture.
function A.armTo(char, right, target, torsoCF)
	local torso = char:FindFirstChild("UpperTorso")
	local side = right and "Right" or "Left"
	local ua, la, hand = char:FindFirstChild(side .. "UpperArm"), char:FindFirstChild(side .. "LowerArm"), char:FindFirstChild(side .. "Hand")
	if not (torso and ua and la and hand) then return end
	local ls, le, lw = ua:FindFirstChild(side .. "Shoulder"), la:FindFirstChild(side .. "Elbow"), hand:FindFirstChild(side .. "Wrist")
	if not (ls and le and lw) then return end
	local _, sc0, sc1 = frames(ls)
	local _, ec0, ec1 = frames(le)
	local _, wc0 = frames(lw)
	local l1 = (ec0.Position - sc1.Position).Magnitude
	local l2 = (wc0.Position - ec1.Position).Magnitude + 0.25
	local bone = ec0.Position - sc1.Position
	-- the shoulder joint sits beside the arm, so a straight arm reaches a little less far than its bones add up to
	local reach = math.sqrt(bone.X ^ 2 + (Vector3.new(0, bone.Y, bone.Z).Magnitude + l2) ^ 2) - 0.01
	local tcf = torsoCF or torso.CFrame
	local s = (tcf * sc0).Position
	local toT = target - s
	if toT.Magnitude < 1e-3 then return end
	local dir = toT.Unit
	local d = math.clamp(toT.Magnitude, math.abs(l1 - l2) + 0.05, reach)
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	-- the elbow goes to the side where the pose has it: clips keep it clear of the body
	local pole = (tcf * sc0 * ls.Transform * sc1:Inverse() * ec0).Position - s
	local n = pole - dir * pole:Dot(dir)
	if n.Magnitude < 0.08 then
		pole = tcf:VectorToWorldSpace(Vector3.new(right and 0.6 or -0.6, -1, 0.2))
		n = pole - dir * pole:Dot(dir)
		if n.Magnitude < 1e-3 then n = right and tcf.RightVector or -tcf.RightVector end
	end
	n = n.Unit
	local elbow = s + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local handPos = s + dir * d
	-- the shoulder joint sits beside the arm, not on top of it: the hinge of the elbow (x) is the
	-- axis square to the forearm that puts the upper arm's own elbow end on that spot
	local u, f = (elbow - s).Unit, (handPos - elbow).Unit
	local side = u - f * u:Dot(f)
	local x = tcf.RightVector
	if side.Magnitude > 1e-3 then
		local want = math.clamp(bone.X / l1 / side.Magnitude, -1, 1)
		side = side.Unit
		local up = f:Cross(side)
		x = side * want - up * math.sqrt(1 - want * want) -- of the two ways, the one an elbow can bend
	end
	-- upper arm: x known, y from the bone
	local flat = Vector3.new(0, bone.Y, bone.Z)
	local across = u * l1 - x * bone.X
	local uaRot
	if across.Magnitude > 1e-3 and flat.Magnitude > 1e-3 then
		uaRot = CFrame.fromMatrix(Vector3.zero, x, -(across - x * across:Dot(x)).Unit)
	else
		uaRot = limbRotation(s, elbow, x)
	end
	local uaCF = CFrame.new(s - uaRot:VectorToWorldSpace(sc1.Position)) * uaRot
	local laRot = limbRotation(elbow, handPos, x)
	local laCF = CFrame.new(elbow - laRot:VectorToWorldSpace(ec1.Position)) * laRot
	local shoulderT = sc0:Inverse() * tcf:Inverse() * uaCF * sc1
	local elbowT = ec0:Inverse() * uaCF:Inverse() * laCF * ec1
	return shoulderT, elbowT, ls, le
end

-- The same for a leg: the hip and knee Transforms that put that ankle on `target` (world), knee forward. hipsCF: where the LowerTorso is
-- (default: last frame's). side: how far the knee points outward (0 = straight ahead).
function A.legTo(char, right, target, hipsCF, side)
	local name = right and "Right" or "Left"
	local hips, ul, ll, foot = char:FindFirstChild("LowerTorso"), char:FindFirstChild(name .. "UpperLeg"), char:FindFirstChild(name .. "LowerLeg"), char:FindFirstChild(name .. "Foot")
	if not (hips and ul and ll and foot) then return end
	local hj, kj, aj = ul:FindFirstChild(name .. "Hip"), ll:FindFirstChild(name .. "Knee"), foot:FindFirstChild(name .. "Ankle")
	if not (hj and kj and aj) then return end
	local _, hc0, hc1 = frames(hj)
	local _, kc0, kc1 = frames(kj)
	local _, ac0 = frames(aj)
	local thigh, shin = kc0.Position - hc1.Position, ac0.Position - kc1.Position
	local l1, l2 = thigh.Magnitude, shin.Magnitude
	local tcf = hipsCF or hips.CFrame
	local from = (tcf * hc0).Position
	local to = target - from
	if to.Magnitude < 1e-3 then return end
	local dir, d = to.Unit, math.clamp(to.Magnitude, math.abs(l1 - l2) + 0.05, l1 + l2 - 0.01)
	-- a foot at the height of the hips or above: the knee points up, or it would flip over when the foot passes straight ahead
	local high = math.max(0, dir:Dot(tcf.UpVector) + 0.3) * 2.4
	local ahead = tcf.LookVector + tcf.UpVector * (0.25 + high) + tcf.RightVector * ((right and 1 or -1) * (side or 0))
	local n = ahead - dir * ahead:Dot(dir)
	if n.Magnitude < 1e-3 then return end
	n = n.Unit
	local cosA = math.clamp((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d), -1, 1)
	local knee = from + dir * cosA * l1 + n * math.sqrt(1 - cosA * cosA) * l1
	local ankle = from + dir * d
	local x = dir:Cross(n) -- the hinge: the front of the leg looks where the knee points
	local uRot = limbRotation(from, knee, x)
	local uCF = CFrame.new(from - uRot:VectorToWorldSpace(hc1.Position)) * uRot
	local lRot = limbRotation(knee, ankle, x)
	local lCF = CFrame.new(knee - lRot:VectorToWorldSpace(kc1.Position)) * lRot
	return hc0:Inverse() * tcf:Inverse() * uCF * hc1, kc0:Inverse() * uCF:Inverse() * lCF * kc1, hj, kj
end

-- Two-bone IK: returns the LeftShoulder and LeftElbow Transforms that put the
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.AdminServer", hunks = {
{ [=[
handlers.TraverseCourse = function(player)
	local hook =]=], [=[
-- [ElysiumDeep] the two rules of the sea that can be switched: sliding down a steep deck (on = true or false), and the share of the speed that the deepest wading costs
handlers.SeaRule = function(_, which, value)
	local RS = game:GetService("ReplicatedStorage")
	if which == "slide" and type(value) == "boolean" then
		RS:SetAttribute("DeckSlide", value)
		return { ok = true, msg = if value then "A steep deck makes you slide." else "Nobody slides on a deck." }
	elseif which == "wade" and type(value) == "number" and value == value then
		RS:SetAttribute("WadeSlow", math.clamp(value, 0, 0.6))
		return { ok = true, msg = ("Deep water costs %d%% of the speed."):format(math.round(RS:GetAttribute("WadeSlow") * 100)) }
	end
	return { ok = false, msg = "Unknown rule." }
end -- [ElysiumDeep] end
handlers.TraverseCourse = function(player)
	local hook =]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.CombatServer", hunks = {
{ [=[
	if not f or f.state == "dead" then return end
	if f.state == "knockdown" and]=], [=[
	if not f or f.state == "dead" then return end
	if ALOFT[f.char:GetAttribute("Traverse")] and (action == "Light" or action == "Heavy" or action == "Skill" or action == "BlockStart" or action == "Dodge") then return end -- [ElysiumRigging] both hands are on the ropes
	if f.state == "knockdown" and]=] },
{ [=[
local function handle(player, action, arg, arg2)
	local f =]=], [=[
local ALOFT = { rig = true, board = true } -- [ElysiumRigging] TraverseService sets these when it has checked them
local function handle(player, action, arg, arg2)
	local f =]=] },
{ [=[
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
]=], [=[
	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("WadeMul"):Connect(function() updateSpeed(f) end) -- [ElysiumDeep] slower in deep water, set by DiveService
]=] },
{ [=[
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
]=], [=[
			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
		speed *= f.char:GetAttribute("WadeMul") or 1 -- [ElysiumDeep] deep water holds the legs
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.ShipService", hunks = {
{ [=[
	elseif op == "mend" then
		world:repair(ship.id, 1)
]=], [=[
	elseif op == "alongside" then -- [ElysiumRigging] a beaten ship lashed beside mine, to try boarding; again: she is let go
		if ship.lashed then
			world:unlash(ship.id)
			return { ok = true, msg = "The lines are cut." }
		end
		local id = type(args) == "table" and ShipConfig.Hulls[args.id] and args.id or ship.hull
		local x, _, z = ShipSim.toWorld(ship.state, (ShipConfig.hull(ship.hull).beam + ShipConfig.hull(id).beam) / 2 + 9, 0, 0)
		local other = ShipService.spawn(id, Vector3.new(x, 0, z), ship.state.yaw)
		ship.state.u = 0
		ship.lashed, other.lashed = other.id, ship.id
		task.delay(1, function() -- (when everybody near has heard of her)
			if ship.lashed == other.id then
				on.lashed(ship, other)
			end
		end)
		return { ok = true, msg = "She lies to starboard. Run at the rail and jump; over a high bulwark by the steps." }
	elseif op == "mend" then
		world:repair(ship.id, 1)
]=] }
} })
table.insert(PATCHES, { path = "ServerScriptService.TraverseService", hunks = {
{ [=[
local function onState(player: Player, state: any, part: any, point: any)
	local record = recordOf(player)
]=], [=[
-- [ElysiumRigging] Up the shrouds or over to another ship: only from the deck of a ship, near ropes that are climbed, or while she is lashed (ShipService knows both).
local function checkShip(player: Player, state: string): boolean
	local module = game:GetService("ServerScriptService"):FindFirstChild("ShipService")
	local ok, Ships = pcall(require :: any, module)
	if not ok or type(Ships) ~= "table" then return false end
	local id, at = Ships.riderAt(player)
	local ship = id and Ships.get(id)
	if not ship or not at or ship.damage.sinkingAt then return false end
	if state == "board" then return ship.lashed ~= nil end
	return (require(ReplicatedStorage:WaitForChild("RigClimb")) :: any).near(ship.hull, at)
end

local function onState(player: Player, state: any, part: any, point: any)
	local record = recordOf(player)
]=] },
{ [=[
		if held == "swing" or held == "hang" then at = checkPole(root, part) end
	else
]=], [=[
		if held == "swing" or held == "hang" then at = checkPole(root, part) end
	elseif Data.States[state] == "ship" then -- [ElysiumRigging]
		if checkShip(player, state) then at = root.Position else reason = "no ship" end
	else
]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.AdminClient", hunks = {
{ [=[
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl,]=], [=[
	-- [ElysiumDeep] rules of the sea, for everybody on this server until it closes
	row(tl, "Sliding on a steep deck", nil, "WITHOUT A HOLD YOU SLIP TO THE RAIL", {
		{ text = "On", width = 64, onClick = function() call("SeaRule", "slide", true) end },
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "slide", false) end },
	}, 33)
	row(tl, "Slower in deep water", nil, "WHAT WADING UP TO THE CHEST COSTS", {
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "wade", 0) end },
		{ text = "20%", width = 64, onClick = function() call("SeaRule", "wade", 0.2) end },
		{ text = "40%", width = 64, onClick = function() call("SeaRule", "wade", 0.4) end },
	}, 34)
	-- [ElysiumRigging] boarding, without a fight first
	row(tl, "Ship lashed alongside", nil, "STAND ON A SHIP; PRESS AGAIN TO CUT THE LINES", {
		{ text = "Same hull", width = 100, onClick = function() call("Ship", "alongside") end },
		{ text = "Longship", width = 100, onClick = function() call("Ship", "alongside", { id = "Longship" }) end },
	}, 35)
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl,]=] }
} })
table.insert(PATCHES, { path = "StarterPlayer.StarterPlayerScripts.CombatClient", hunks = {
{ [=[
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
]=], [=[
local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
-- [ElysiumRigging] the next two
local STAND = require(ReplicatedStorage:WaitForChild("DeckStand")) -- a ship's planks and the shallows: the walk belongs to the plank, not to the world
local RIGGING = require(ReplicatedStorage:WaitForChild("Rigging")) -- up the shrouds, over to a ship alongside
RIGGING.start()
]=] },
{ [=[
			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
]=], [=[
			-- [ElysiumRigging] on a deck the feet are placed in the ship's space
			local tall = standHeight(hum, root)
			local deck = near and STAND.frame(char, root, tall, grounded, dt) or nil
			if deck and (not r.deck or deck.fresh) or r.deck and not deck then LOCO.moved(r.loco) end -- the feet's old places belong to another space
			if deck and r.deck ~= deck then r.deckGround, r.deckFoot = STAND.ground(deck, r.ground), STAND.onFoot(deck, r.onFoot) end
			r.deck = deck
			opts.deck, opts.wade = deck and deck.legs, near and not deck and STAND.wade(char, root, tall) or nil
			if deck then opts.ground, opts.onFoot = r.deckGround, r.deckFoot end
			pose, drop, weights = LOCO.update(r.loco, dt, deck and deck.root or root, grounded, opts) -- [ElysiumRigging] end
]=] },
{ [=[
		end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
]=], [=[
		end

		-- [ElysiumRigging] on a rolling deck a free hand takes the rail or a rope
		if r.deck and root and not riding and hum and hum.Health > 0 and not char:GetAttribute("Traverse") then
			local still = not p and r.guardMode == "off" and relaxed and not LAYERS.casting(char)
			STAND.hands(char, root, r.joints, r.deck, still and not w, still and not (w and (w.LeftHand or w.OffHand)), dt)
		end -- [ElysiumRigging] end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
]=] },
{ [=[
			end
		end

		if DEBUG.enabled then
			local frame]=], [=[
			end
		end
		if root then RIGGING.plant(char, root, r.joints, dt) end -- [ElysiumRigging] last of all: hands and feet on the ropes

		if DEBUG.enabled then
			local frame]=] },
{ [=[
	if (char:GetAttribute("CombatPhase") or "idle") ~= "idle" or r.play or r.guardMode ~= "off" then return nil end
	local set = r.set
]=], [=[
	if (char:GetAttribute("CombatPhase") or "idle") ~= "idle" or r.play or r.guardMode ~= "off" then return nil end
	if RIGGING.busy() then return nil end -- [ElysiumRigging] both hands are on the ropes
	local set = r.set
]=] }
} })
table.insert(NEW, { path = "ReplicatedStorage.DeckLegs", source = [=[
--!strict
-- Purpose: how a body stands, walks, braces and slides on a deck that moves. Pure maths, no instances; everything in ship space
--   (planks: x to starboard, z aft), so feet stay on their plank however the ship sails.
-- Dependencies: none. CombatClient fills `Deck` from ShipClient.deck; Locomotion poses from `State`; DeckStand.slip asks `slide` for ShipClient.carry.
-- Public: DeckLegs.new() -> State; .step(s, dt, deck) -> State; .ground(s) -> (x, z, y) -> (number, Vector3);
--   .grab(s, right, shoulder, rest, holds, speed, dt) -> (Vector3?, number); .slide(s, slopeX, slopeZ, wantX, wantZ, free, x, z, floor, dt) -> (dx, dz); .CFG

local DeckLegs = {}

DeckLegs.CFG = {
	Gravity = 70, -- studs/s2 a body is judged by: Roblox's own 196 would hardly notice a wave (looks only)
	Feel = 14, -- how closely the push of the deck is followed (per second)
	LeanRate = 7.5, LeanDamp = 0.5, LeanMost = 0.3, -- the body finds its balance: radians/s, 1 = no swing past it, radians at most
	DragRate = 13, DragDamp = 0.5, Drag = 1.1, DragMost = 0.4, -- first the hips are left behind: studs per share of gravity
	Rough = 1.4, RoughOut = 0.55, -- how quickly a rough sea is noticed, and forgotten (per second)
	Wide = 0.27, Sink = 0.1, Short = 0.18, Arms = 0.8, -- in a rough sea: each foot further out, lower hips (studs), shorter strides, arms out
	Heel = 0.1, HeelFull = 0.42, HeelWide = 0.42, HeelSink = 0.42, HeelShort = 0.42, -- from this slope on the legs stand for it, and how: feet apart, hips low, short quick steps
	Uphill = 0.35, -- share of the slope the body leans against while walking up or down it
	Stagger = 0.105, StaggerAgain = 1.5, StaggerTime = 0.62, StaggerFar = 0.72, -- out of balance by this (radians) costs a catching step: seconds until the next, seconds it lasts, studs
	BraceIn = 11, BraceOut = 5, BraceWide = 0.36, BraceSink = 0.6, BraceLean = 13,
	HoldNear = 1.86, HoldRough = 0.3, HoldIn = 9, HoldOut = 7, -- a hand finds a rail or rope this near when the sea is this rough
	HoldLean = 9, HoldHip = 0.16, -- degrees and studs the body goes out to its hold
	HoldMoving = 5, -- studs/s: faster than this nobody holds on, except while bracing or sliding
	-- the rule: too steep to stand (switch: ReplicatedStorage attribute DeckSlide, see DeckStand.slip)
	SlideFrom = math.rad(22), SlideTo = math.rad(12), SlideAfter = 0.4, -- radians of felt slope, and how long it has to last
	SlidePull = 34, SlideMost = 13, SlideSteer = 0.45, SlideGrip = 30, -- studs/s2, studs/s, share of the player's own speed that still steers, how fast it stops
	SlideEdge = 0.1, -- studs from the rail at which it catches you
	TiltMost = 17, TiltSlide = 24, -- degrees the body leans at most, on its feet and sliding
	SlideSink = 0.5, SlideLean = 0.12, SlideSplit = 0.62, SlideIn = 9, SlideOut = 5,
}
local C = DeckLegs.CFG

export type Floor = { x0: number, x1: number, z0: number, z1: number, y: number }
-- Something to hold on to, a line from a to b in ship space: a rail, a shroud, a mast.
export type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
export type Deck = {
	x: number, z: number, yaw: number, -- the body on its planks; yaw against the ship's
	upX: number, upZ: number, -- the world's up seen from the ship: how much higher the deck gets per stud to starboard, and aft
	feltX: number, feltZ: number, -- the same as it is felt (without the bank of a whirlpool's wall)
	vx: number, vz: number, -- studs/s over the planks, by the player's own legs
	liftX: number, liftY: number, liftZ: number, -- speed of the plank underfoot in the world, turned to the ship's heading
	brace: boolean, grounded: boolean,
}
export type State = {
	x: number, z: number, upX: number, upZ: number, slidX: number, slidZ: number, -- slid: studs carried off by sliding, no steps were made for them
	lastX: number, lastY: number, lastZ: number, seen: boolean,
	pushX: number, pushY: number, pushZ: number, -- acceleration of the plank in shares of gravity, softened
	leanX: number, leanZ: number, leanVX: number, leanVZ: number, -- ship space, radians the body leans to starboard and aft
	dragX: number, dragZ: number, dragVX: number, dragVZ: number,
	rough: number, brace: number, uphill: number,
	stag: number, stagX: number, stagZ: number, stagPow: number, rest: number,
	steepFor: number, sliding: boolean, caught: number, slide: number, slideVX: number, slideVZ: number, slopeX: number, slopeZ: number,
	holdR: number, holdL: number, spotR: Vector3?, spotL: Vector3?,
	-- what Locomotion reads, in body space (right, back), studs and degrees
	tiltF: number, tiltR: number, hipX: number, hipZ: number, stepX: number, stepZ: number, wide: number, sink: number, short: number,
	arms: number, fling: number, high: number, splitX: number, splitZ: number, crouch: number,
	sideR: number, -- how much higher the deck is per stud to the body's right
}

function DeckLegs.new(): State
	return {
		x = 0, z = 0, upX = 0, upZ = 0, slidX = 0, slidZ = 0, lastX = 0, lastY = 0, lastZ = 0, seen = false,
		pushX = 0, pushY = 0, pushZ = 0, leanX = 0, leanZ = 0, leanVX = 0, leanVZ = 0, dragX = 0, dragZ = 0, dragVX = 0, dragVZ = 0,
		rough = 0, brace = 0, uphill = 0, stag = 0, stagX = 0, stagZ = 0, stagPow = 0, rest = 0,
		steepFor = 0, sliding = false, caught = 0, slide = 0, slideVX = 0, slideVZ = 0, slopeX = 0, slopeZ = 0, holdR = 0, holdL = 0, spotR = nil, spotL = nil,
		tiltF = 0, tiltR = 0, hipX = 0, hipZ = 0, stepX = 0, stepZ = 0, wide = 0, sink = 0, short = 1,
		arms = 0, fling = 0, high = 0, splitX = 0, splitZ = 0, crouch = 0, sideR = 0,
	}
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function toward(at: number, to: number, rate: number, dt: number): number
	return at + (to - at) * (1 - math.exp(-rate * dt))
end
local function short(x: number, z: number, most: number): (number, number)
	local m = math.sqrt(x * x + z * z)
	if m <= most then return x, z end
	return x * most / m, z * most / m
end

function DeckLegs.step(s: State, dt: number, d: Deck): State
	dt = math.clamp(dt, 1e-3, 0.1)
	s.x, s.z, s.upX, s.upZ = d.x, d.z, d.upX, d.upZ
	-- the push of the plank underfoot
	if not s.seen then
		s.seen, s.lastX, s.lastY, s.lastZ = true, d.liftX, d.liftY, d.liftZ
	end
	local function push(at: number, now: number, last: number): number
		return toward(at, math.clamp((now - last) / dt / C.Gravity, -0.6, 0.6), C.Feel, dt)
	end
	s.pushX, s.pushY, s.pushZ = push(s.pushX, d.liftX, s.lastX), push(s.pushY, d.liftY, s.lastY), push(s.pushZ, d.liftZ, s.lastZ)
	s.lastX, s.lastY, s.lastZ = d.liftX, d.liftY, d.liftZ

	-- where a balanced body would lean: into the push, and with the deck where the deck itself stands square to the pull
	local wantX, wantZ = short(s.pushX - (d.upX - d.feltX), s.pushZ - (d.upZ - d.feltZ), C.LeanMost + math.abs(d.upX - d.feltX) + math.abs(d.upZ - d.feltZ))
	local offX, offZ = wantX - s.leanX, wantZ - s.leanZ
	local steps = math.clamp(math.ceil(dt * 120), 1, 12)
	local h = dt / steps
	local lw, dw = C.LeanRate * (1 + 0.8 * s.brace), C.DragRate
	local dragToX, dragToZ = short(-s.pushX * C.Drag, -s.pushZ * C.Drag, C.DragMost)
	for _ = 1, steps do
		s.leanVX += (lw * lw * (wantX - s.leanX) - 2 * C.LeanDamp * lw * s.leanVX) * h
		s.leanVZ += (lw * lw * (wantZ - s.leanZ) - 2 * C.LeanDamp * lw * s.leanVZ) * h
		s.leanX += s.leanVX * h
		s.leanZ += s.leanVZ * h
		s.dragVX += (dw * dw * (dragToX - s.dragX) - 2 * C.DragDamp * dw * s.dragVX) * h
		s.dragVZ += (dw * dw * (dragToZ - s.dragZ) - 2 * C.DragDamp * dw * s.dragVZ) * h
		s.dragX += s.dragVX * h
		s.dragZ += s.dragVZ * h
	end
	local out = math.sqrt(offX * offX + offZ * offZ)
	local steep = math.sqrt(d.feltX * d.feltX + d.feltZ * d.feltZ)
	local wild = math.clamp(math.sqrt(s.pushX * s.pushX + s.pushZ * s.pushZ) * 3 + math.abs(s.pushY) * 1.2 + math.max(0, steep - 0.05) * 2.4, 0, 1)
	s.rough = toward(s.rough, wild, if wild > s.rough then C.Rough * 3 else C.RoughOut, dt)
	s.brace = toward(s.brace, if d.brace then 1 else 0, if d.brace then C.BraceIn else C.BraceOut, dt)
	s.slide = toward(s.slide, if s.sliding then 1 else 0, if s.sliding then C.SlideIn else C.SlideOut, dt)
	s.caught = math.max(0, s.caught - dt / 0.8)

	-- too far out of balance: a foot has to catch it. The body falls the way the deck drops from under it
	s.rest = math.max(0, s.rest - dt)
	if d.grounded and s.rest <= 0 and out > C.Stagger * (1 + 1.6 * s.brace) and not s.sliding and s.holdR + s.holdL < 0.5 then
		s.stagX, s.stagZ = -offX / out, -offZ / out
		s.stagPow = math.clamp(out / C.Stagger - 0.45, 0.5, 1.25)
		s.stag, s.rest = 1, C.StaggerAgain
	end
	s.stag = math.max(0, s.stag - dt / C.StaggerTime)
	local u = 1 - s.stag
	local step = if s.stag > 0 then smooth(u / 0.22) * (1 - smooth((u - 0.5) / 0.5)) * s.stagPow else 0

	-- into body space ---------------------------------------------------------
	local c, sn = math.cos(d.yaw), math.sin(d.yaw)
	local function own(x: number, z: number): (number, number) -- right, back
		return x * c - z * sn, x * sn + z * c
	end
	local leanR, leanB = own(s.leanX, s.leanZ)
	local upR, upB = own(d.feltX, d.feltZ)
	local dragR, dragB = own(s.dragX, s.dragZ)
	local stagR, stagB = own(s.stagX, s.stagZ)
	local pace = math.sqrt(d.vx * d.vx + d.vz * d.vz)
	local moving = smooth((pace - 1) / 5)
	-- walking up a slope the body leans into it, down a slope it holds back
	s.uphill = toward(s.uphill, moving, 6, dt)
	local slide, brace = s.slide, s.brace * (1 - s.slide)
	local lean = C.Uphill * s.uphill + C.SlideLean * slide * 2 + 0.25 * (1 - moving)
	local deg = math.deg
	s.tiltR = deg(leanR + upR * lean) + stagR * step * 9
	s.tiltF = deg(leanB + upB * lean) + stagB * step * 9 - C.BraceLean * brace
	local most = C.TiltMost
	local hold = (s.holdR - s.holdL) * (1 - slide)
	s.tiltR += C.HoldLean * hold
	s.tiltR, s.tiltF = short(s.tiltR, s.tiltF, most + (C.TiltSlide - most) * slide)
	s.hipX = dragR + stagR * step * 0.34 + upR * 0.22
	s.hipZ = dragB + stagB * step * 0.34 + upB * 0.22
	s.hipX += C.HoldHip * hold
	s.stepX, s.stepZ = stagR * step * C.StaggerFar, stagB * step * C.StaggerFar
	s.sideR = select(1, own(d.upX, d.upZ))
	local calm = s.rough * (1 - 0.35 * moving)
	local heel = smooth((steep - C.Heel) / (C.HeelFull - C.Heel))
	s.wide = math.max(C.Wide * calm, C.HeelWide * heel, C.BraceWide * brace) * (1 - slide)
	s.sink = math.max(C.Sink * calm, C.HeelSink * heel, C.BraceSink * brace, C.SlideSink * slide) + 0.16 * step + 0.4 * math.max(0, s.pushY) + 0.3 * smooth(s.caught * 1.6) * smooth((1 - s.caught) * 6)
	s.short = 1 - math.max(C.Short * calm, C.HeelShort * heel)
	s.crouch = brace
	s.arms = math.clamp(math.max(C.Arms * smooth(calm * 1.35), heel) + 0.5 * math.min(1, out / 0.12), 0, 1) * (1 - brace) * (1 - 0.35 * moving)
	s.fling = step * (if stagR >= 0 then 1 else -1)
	s.high = math.clamp(upR * 3.2, -1, 1) -- the arm on the high side goes out and up, the other one hangs low
	-- sliding: one foot leads down the deck, the other trails above it
	local slope = math.max(steep, 0.05)
	s.splitX, s.splitZ = -upR / slope * C.SlideSplit * slide, -upB / slope * C.SlideSplit * slide
	return s
end

-- For Locomotion's feet: how much higher a body would stand on the plank at (x, z), and which way the plank faces.
-- `stand` is the height of a standing root over its floor.
function DeckLegs.ground(s: State, stand: number): (x: number, z: number, y: number) -> (number?, Vector3?)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local px, pz = x + s.slidX - s.x, z + s.slidZ - s.z
		return px * s.upX + pz * s.upZ + stand - y, Vector3.new(-s.upX, 1, -s.upZ).Unit
	end
end

-- One hand looks for something to hold on to, keeps the spot while the body moves, and lets go when it is out of reach. All in ship space.
-- shoulder: where that arm begins; rest: where the hand would like to be. Returns the spot and how much of the arm belongs to it, 0 to 1.
function DeckLegs.grab(s: State, right: boolean, shoulder: Vector3, rest: Vector3, holds: { Hold }, speed: number, dt: number): (Vector3?, number)
	local at, w = if right then s.spotR else s.spotL, if right then s.holdR else s.holdL
	local wants = s.brace > 0.3 or s.caught > 0.1 or speed < C.HoldMoving and s.rough > (if w > 0.5 then C.HoldRough * 0.4 else C.HoldRough)
	local far = if at then (at - shoulder).Magnitude else 0
	if at and w < 0.05 then at = nil end
	if wants and not at then
		local near = math.huge
		for _, k in holds do
			local a, b = Vector3.new(k.ax, k.ay, k.az), Vector3.new(k.bx, k.by, k.bz)
			local way = b - a
			local spot = a + way * math.clamp((rest - a):Dot(way) / math.max(way:Dot(way), 1e-3), 0, 1)
			local off = (spot - rest).Magnitude
			far = (spot - shoulder).Magnitude
			if far < C.HoldNear and off < near then at, near = spot, off end
		end
		if at then far = (at - shoulder).Magnitude end
	end
	local on = wants and at ~= nil and far < C.HoldNear + 0.12
	w = toward(w, if on then 1 else 0, if on then C.HoldIn else C.HoldOut, dt)
	if right then s.spotR, s.holdR = at, w else s.spotL, s.holdL = at, w end
	return at, w
end

-- The rule: too steep for too long, and whoever has no hold slides down the deck; the rail catches them. Studs in ship space for this frame.
-- slope: as felt (how much higher per stud to starboard, aft). want: the player's own speed over the planks. free: not bracing, not at a post, on the deck.
function DeckLegs.slide(s: State, slopeX: number, slopeZ: number, wantX: number, wantZ: number, free: boolean, x: number, z: number, floor: Floor, dt: number): (number, number)
	local steep = math.sqrt(slopeX * slopeX + slopeZ * slopeZ)
	local held = not free or s.brace > 0.5 or s.holdR + s.holdL > 0.8
	s.steepFor = if steep > math.sin(C.SlideFrom) and not held then s.steepFor + dt else 0
	if s.steepFor > C.SlideAfter then s.sliding = true end
	local atRail = x < floor.x0 + C.SlideEdge + 0.05 and slopeX > 0.05 or x > floor.x1 - C.SlideEdge - 0.05 and slopeX < -0.05
	if s.sliding and (steep < math.sin(C.SlideTo) or held or atRail) then
		if atRail and s.slideVX * s.slideVX + s.slideVZ * s.slideVZ > 9 then s.caught = 1 end
		s.sliding, s.steepFor = false, -C.SlideAfter
		if atRail then s.slideVX, s.slideVZ = 0, 0 end
	end
	if s.sliding then
		s.slideVX -= slopeX / steep * C.SlidePull * steep * dt
		s.slideVZ -= slopeZ / steep * C.SlidePull * steep * dt
		s.slideVX, s.slideVZ = short(s.slideVX, s.slideVZ, C.SlideMost)
	else
		local v = math.sqrt(s.slideVX * s.slideVX + s.slideVZ * s.slideVZ)
		local k = if v > 0 then math.max(0, v - C.SlideGrip * dt) / v else 0
		s.slideVX, s.slideVZ = s.slideVX * k, s.slideVZ * k
	end
	local dx, dz = s.slideVX * dt, s.slideVZ * dt
	if s.sliding then -- the legs have lost most of their say
		dx -= wantX * (1 - C.SlideSteer) * dt
		dz -= wantZ * (1 - C.SlideSteer) * dt
	end
	local nx = math.clamp(x + dx, math.min(x, floor.x0 + C.SlideEdge), math.max(x, floor.x1 - C.SlideEdge))
	local nz = math.clamp(z + dz, math.min(z, floor.z0 + C.SlideEdge), math.max(z, floor.z1 - C.SlideEdge))
	dx, dz = nx - x, nz - z
	s.slidX += dx
	s.slidZ += dz
	return dx, dz
end

return DeckLegs
]=] })
table.insert(NEW, { path = "ReplicatedStorage.DeckStand", source = [=[
--!strict
-- Purpose: where a character stands when that is not plain ground: on a ship's planks, or in water over its feet. Gives CombatClient what Locomotion needs for it. Client only, looks only.
-- Dependencies: DeckLegs, WaterEdge, WeaponAnims, CharacterLayers; ReplicatedStorage.Ships (ShipClient, ShipSim) and Sea + SeaClock when they are in the place. Without them everything here answers nil.
-- Public: DeckStand.legs(char) -> DeckLegs.State; .slip(char, free, floors, dt) -> dx, dz (ShipClient.carry adds it to my place on the planks); .frame(char, root, stand, grounded, dt) -> Stand?;
--   .ground(stand, fn) / .onFoot(stand, fn): the same functions in the space of the planks; .hands(char, root, joints, stand, freeR, freeL, dt); .wade(char, root, stand); .rail(hull, side, z) -> Vector3?; .HOLDS
--
-- A foot that stands still on a deck moves through the world with the ship. So the walk is worked out in ship space, where the plank stands still too.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeckLegs = require(ReplicatedStorage:WaitForChild("DeckLegs")) :: any
local WaterEdge = require(ReplicatedStorage:WaitForChild("WaterEdge")) :: any
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Layers = require(ReplicatedStorage:WaitForChild("CharacterLayers")) :: any

local DeckStand = {}

local CFG = {
	BodyWide = 0.9, BodyLong = 1.1, -- studs from the middle of a body to the rail that catches it, and to a cabin wall or mast in the way
	SlidesBy = 5, -- studs/s somebody else moves over the planks beyond their own walking: they are sliding
	Shoulder = Vector3.new(1, 0.56, 0), -- where an arm begins, from the middle of the chest
	Rest = Vector3.new(1.25, -0.1, -1.1), -- where a hand looks for a hold
}

type Hold = { ax: number, ay: number, az: number, bx: number, by: number, bz: number }
-- What hands find along each hull, in ship space: its rail as a line from point to point, and its shrouds. A hull without a list offers nothing.
DeckStand.HOLDS = {} :: { [string]: { Hold } }
local RAILS: { [string]: { { number } } } = {}
local INSET: { [string]: number } = {} -- studs from a bulwark's outer edge to its inner side, where that is a wall and no rail
local function both(hull: string, rail: { { number } }, shrouds: { { number } })
	local list: { Hold } = {}
	for _, side in { -1, 1 } do
		for i = 1, #rail - 1 do
			local p, q = rail[i], rail[i + 1]
			table.insert(list, { ax = side * p[2], ay = p[3], az = p[1], bx = side * q[2], by = q[3], bz = q[1] })
		end
		for _, r in shrouds do
			table.insert(list, { ax = side * r[1], ay = r[2], az = r[3], bx = side * r[4], by = r[5], bz = r[6] })
		end
	end
	DeckStand.HOLDS[hull], RAILS[hull] = list, rail
end
-- Measured on the models (tools/animlab/holds.py): the rail as { z, x, top }, each shroud from its foot to a place 8 studs higher.
both("Skiff", { { -9.6, 1.52, 3.83 }, { -7.4, 2.21, 3.41 }, { -5.2, 2.77, 3.13 }, { -3.0, 3.15, 2.96 }, { -0.8, 3.32, 2.90 }, { 1.4, 3.31, 2.91 }, { 3.6, 3.19, 2.96 }, { 5.8, 2.94, 3.06 }, { 8.0, 2.57, 3.20 }, { 10.2, 2.13, 3.39 } },
	{  })
both("Coaster", { { -16.6, 2.66, 7.08 }, { -12.8, 4.08, 5.87 }, { -9.0, 5.12, 5.04 }, { -5.2, 5.79, 4.57 }, { -1.4, 6.08, 4.39 }, { 2.4, 6.06, 4.41 }, { 6.2, 5.85, 4.55 }, { 10.0, 5.44, 4.81 }, { 13.8, 4.87, 5.19 }, { 17.6, 4.21, 5.70 } },
	{ { 6.06, 4.32, -4.59, 4.21, 12.32, -4.32 }, { 6.25, 4.21, -2.16, 4.34, 12.21, -2.75 } })
both("BellTender", { { -19.5, 4.55, 5.74 }, { -15.0, 6.74, 5.07 }, { -10.6, 7.98, 4.61 }, { -6.1, 8.56, 4.35 }, { -1.7, 8.73, 4.26 }, { 2.8, 8.71, 4.25 }, { 7.3, 8.54, 4.28 }, { 11.7, 8.19, 4.32 }, { 16.2, 7.66, 4.38 }, { 20.7, 6.96, 4.47 } },
	{ { 8.03, 4.48, -11.34, 5.12, 12.48, -11.83 }, { 8.51, 4.28, -8.64, 5.43, 12.28, -10.20 } })
both("StormCutter", { { -28.7, 2.08, 8.29 }, { -22.1, 4.11, 7.20 }, { -15.6, 5.82, 6.46 }, { -9.0, 7.07, 6.04 }, { -2.4, 7.72, 5.88 }, { 4.1, 7.73, 5.90 }, { 10.7, 7.41, 6.09 }, { 17.2, 6.83, 6.43 }, { 23.8, 6.06, 6.95 }, { 30.4, 5.21, 7.62 } },
	{ { 7.65, 5.73, -5.94, 6.60, 13.73, -5.65 }, { 7.84, 5.69, -3.65, 6.77, 13.69, -3.70 }, { 7.95, 5.67, -1.35, 6.86, 13.67, -1.76 } })
both("Cog", { { -33.3, 9.82, 16.89 }, { -25.7, 11.93, 14.97 }, { -18.1, 13.46, 13.67 }, { -10.4, 14.39, 12.92 }, { -2.8, 14.73, 12.63 }, { 4.8, 14.70, 12.70 }, { 12.4, 14.27, 13.16 }, { 20.0, 13.16, 14.03 }, { 27.6, 11.18, 15.31 }, { 35.2, 8.08, 16.99 } },
	{ { 14.94, 12.42, -1.35, 13.11, 20.42, -1.23 }, { 14.94, 12.43, 1.62, 13.11, 20.43, 1.36 }, { 14.91, 12.49, 4.59, 13.08, 20.49, 3.94 }, { 14.81, 12.62, 7.56, 12.99, 20.62, 6.52 }, { 14.63, 12.81, 10.53, 12.83, 20.81, 9.10 } })
both("Longship", { { -44.8, 3.49, 9.40 }, { -34.5, 5.96, 7.49 }, { -24.3, 7.81, 6.55 }, { -14.0, 8.97, 6.20 }, { -3.8, 9.44, 6.14 }, { 6.4, 9.38, 6.14 }, { 16.7, 8.74, 6.24 }, { 26.9, 7.39, 6.66 }, { 37.1, 5.38, 7.71 }, { 47.4, 2.77, 9.73 } },
	{ { 9.68, 5.94, 2.70, 8.32, 13.94, 2.53 }, { 9.63, 5.94, 5.40, 8.28, 13.94, 4.82 }, { 9.55, 5.95, 8.10, 8.20, 13.95, 7.11 } })
-- A bulwark higher than a hand reaches: its rail is for whoever stands on it; from the deck the hands go to its inner side. from, to: how far aft and forward the low deck runs.
local function wall(hull: string, rail: { { number } }, deck: number, inset: number, from: number, to: number)
	both(hull, rail, {})
	local list: { Hold } = {}
	for _, h in DeckStand.HOLDS[hull] do
		if h.az < to and h.bz > from then
			local side = math.sign(h.ax)
			table.insert(list, { ax = h.ax - side * inset, ay = deck + 3.3, az = h.az, bx = h.bx - side * inset, by = deck + 3.3, bz = h.bz })
		end
	end
	DeckStand.HOLDS[hull], INSET[hull] = list, inset
end
both("Lifter", { { -37.7, 18.39, 9.14 }, { -31.2, 19.60, 8.40 }, { -24.8, 20.49, 7.83 }, { -18.3, 21.13, 7.42 }, { -11.9, 21.52, 7.17 }, { -5.4, 21.70, 7.04 }, { 1.1, 21.73, 7.02 }, { 7.5, 21.67, 7.07 }, { 13.9, 21.46, 7.20 }, { 20.4, 21.03, 7.41 }, { 26.9, 20.32, 7.69 }, { 33.3, 19.29, 8.05 } }, {}) -- the outer side of her two hulls
wall("WhiteOak", { { -58.5, 8.37, 26.22 }, { -48.4, 11.41, 23.18 }, { -38.4, 13.91, 20.86 }, { -28.4, 15.82, 19.20 }, { -18.4, 17.13, 18.16 }, { -8.4, 17.81, 17.65 }, { 1.6, 17.94, 17.55 }, { 11.7, 17.74, 17.78 }, { 21.7, 17.06, 18.34 }, { 31.7, 15.81, 19.25 }, { 41.7, 13.93, 20.49 }, { 51.7, 11.41, 22.08 }, { 61.7, 8.12, 24.01 } }, 11.8, 1.6, -31, 34)
wall("Ironside", { { -65.5, 1.60, 17.13 }, { -54.3, 7.26, 16.59 }, { -43.0, 10.52, 16.19 }, { -31.9, 12.62, 15.89 }, { -20.6, 13.89, 15.71 }, { -9.4, 14.48, 15.62 }, { 1.8, 14.60, 15.60 }, { 13.0, 14.22, 15.67 }, { 24.3, 13.26, 15.82 }, { 35.5, 11.82, 16.06 }, { 46.7, 10.07, 16.40 }, { 58.0, 8.22, 16.83 }, { 69.1, 6.43, 17.36 } }, 9.95, 1.0, -46, 39)
wall("Jaeger", { { -70.2, 8.44, 29.47 }, { -58.2, 11.72, 26.24 }, { -46.1, 14.45, 23.78 }, { -34.1, 16.59, 22.02 }, { -22.1, 18.07, 20.93 }, { -10.1, 18.83, 20.39 }, { 1.9, 18.98, 20.28 }, { 14.0, 18.79, 20.44 }, { 26.0, 18.24, 20.86 }, { 38.0, 17.36, 21.51 }, { 50.1, 16.22, 22.42 }, { 62.1, 14.86, 23.57 }, { 74.1, 13.37, 24.97 } }, 13.6, 1.1, -46.8, 39)
both("Bulwark", { { -122.7, 23.07, 48.78 }, { -101.7, 36.71, 48.52 }, { -80.7, 40.99, 48.33 }, { -59.7, 42.33, 48.19 }, { -38.7, 42.64, 48.10 }, { -17.6, 42.69, 48.06 }, { 3.4, 42.69, 48.05 }, { 24.5, 42.62, 48.08 }, { 45.5, 42.38, 48.15 }, { 66.5, 41.94, 48.27 }, { 87.5, 41.26, 48.43 }, { 108.5, 40.33, 48.64 }, { 129.6, 39.16, 48.89 } }, {})
wall("Deepmaw", { { -114.7, 10.38, 44.41 }, { -95.0, 14.64, 38.31 }, { -75.4, 18.40, 33.92 }, { -55.8, 21.53, 31.03 }, { -36.1, 23.84, 29.38 }, { -16.5, 25.15, 28.71 }, { 3.2, 25.45, 28.61 }, { 22.8, 25.11, 29.10 }, { 42.5, 24.14, 30.33 }, { 62.1, 22.56, 32.31 }, { 81.8, 20.50, 35.02 }, { 101.4, 18.08, 38.48 }, { 121.0, 15.47, 42.68 } }, 19.9, 1.25, -78, 52)

export type Stand = {
	root: { CFrame: CFrame, AssemblyLinearVelocity: Vector3 }, -- the body in the space of the planks
	legs: any, pose: any, hull: string, floor: number, tall: number, y: number, fresh: boolean, pace: number,
	grounded: boolean, wantX: number, wantZ: number, feltX: number, feltZ: number,
}
type Seen = { legs: any, stand: Stand?, x: number, y: number, z: number, last: { [string]: number }, hull: string }
local seen: { [Model]: Seen } = setmetatable({}, { __mode = "k" }) :: any

-- ships and sea come later than this module, or never
local found: { [string]: any } = {}
local function lazy(name: string, folder: string?): any
	if found[name] == nil then
		local at: Instance? = if folder then ReplicatedStorage:FindFirstChild(folder) else ReplicatedStorage
		local mod = at and at:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			found[name] = false
			task.spawn(function() -- (whoever asks first may have to wait for what it needs; a frame never does)
				local ok, res = pcall(require, mod)
				found[name] = ok and res or false
			end)
		end
	end
	return found[name] or nil
end

local function of(char: Model): Seen
	local s = seen[char]
	if not s then
		s = { legs = DeckLegs.new(), stand = nil, x = 0, y = 0, z = 0, last = {}, hull = "" }
		seen[char] = s
	end
	return s
end

function DeckStand.legs(char: Model): any
	return of(char).legs
end

-- Once per frame, before Locomotion. `fresh` = the body has only just come aboard: whatever it remembers of the ground belongs to another space.
function DeckStand.frame(char: Model, root: BasePart, tall: number, grounded: boolean, dt: number): Stand?
	local Ship, Sim = lazy("ShipClient", "Ships"), lazy("ShipSim", "Ships")
	local deck = Ship and Sim and Ship.deck and char:GetAttribute("SeaSwim") == nil and Ship.deck(char) or nil
	local s = of(char)
	if not deck then
		if s.stand then
			seen[char] = nil
		end
		return nil
	end
	local pose, at = deck.pose, root.Position
	local x, y, z = Sim.toShip(pose, at.X, at.Y - tall, at.Z)
	local stand = s.stand
	local fresh = not stand or s.hull ~= deck.hull
	if fresh or not stand then
		stand = { root = { CFrame = CFrame.identity, AssemblyLinearVelocity = Vector3.zero }, legs = s.legs, pose = pose, hull = deck.hull, floor = y, tall = tall, y = y, fresh = true, pace = 0, grounded = false, wantX = 0, wantZ = 0, feltX = 0, feltZ = 0 }
		s.stand, s.hull, s.x, s.y, s.z = stand, deck.hull, x, y, z
		s.legs.seen = false
		s.legs.slidX, s.legs.slidZ = 0, 0
		table.clear(s.last)
	end
	assert(stand)
	stand.fresh, stand.pose, stand.tall, stand.y = fresh, pose, tall, at.Y
	if grounded then
		stand.floor = y
	end
	local legs = s.legs
	local c, n = math.cos(pose.yaw), math.sin(pose.yaw)
	local vel = root.AssemblyLinearVelocity
	local wx, wz = vel.X * c - vel.Z * n, vel.X * n + vel.Z * c -- their own walking, over the planks
	-- somebody else's slide is seen, not told: they move and do not walk
	if char ~= Players.LocalPlayer.Character and not fresh then
		local mx, mz = x - s.x, z - s.z
		local dx, dz = mx - wx * dt, mz - wz * dt
		local by = math.sqrt(dx * dx + dz * dz) / dt
		legs.sliding = grounded and math.abs(deck.slope) > DeckLegs.CFG.SlideTo and by > CFG.SlidesBy and by < DeckLegs.CFG.SlideMost * 2
		if legs.sliding then
			legs.slidX += dx
			legs.slidZ += dz
		end
	end
	s.x, s.y, s.z = x, y, z
	-- the plank underfoot: how it lies, and how it moved since the last frame
	local ox, oy, oz = Sim.toWorld(pose, x, stand.floor, z)
	local _, ax = Sim.toWorld(pose, x + 1, stand.floor, z)
	local _, az = Sim.toWorld(pose, x, stand.floor, z + 1)
	local lx, ly, lz = 0, 0, 0
	if s.last.yaw then
		local px, py, pz = Sim.toWorld(s.last, x, stand.floor, z)
		lx, ly, lz = (ox - px) / dt, (oy - py) / dt, (oz - pz) / dt
	end
	for k, v in pose do
		if type(v) == "number" then
			s.last[k] = v
		end
	end
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z) - pose.yaw
	stand.pace = math.sqrt(wx * wx + wz * wz)
	stand.grounded, stand.wantX, stand.wantZ, stand.feltX, stand.feltZ = grounded, wx, wz, -math.sin(deck.slope), az - oy
	DeckLegs.step(legs, dt, { x = x, z = z, yaw = yaw, upX = ax - oy, upZ = az - oy, feltX = stand.feltX, feltZ = stand.feltZ, vx = wx, vz = wz,
		liftX = lx * c - lz * n, liftY = ly, liftZ = lx * n + lz * c, brace = deck.brace == true, grounded = grounded })
	local up = if grounded then 0 else at.Y - oy - tall
	stand.root.CFrame = CFrame.new(x - legs.slidX, stand.floor + tall + up, z - legs.slidZ) * CFrame.Angles(0, yaw, 0)
	stand.root.AssemblyLinearVelocity = Vector3.new(wx, if grounded then 0 else vel.Y, wz)
	return stand
end

-- fn(x, z, y) -> height a body would stand higher there, and the ground's normal, all in the world (CombatClient's own feeler). The same for the planks.
function DeckStand.ground(s: Stand, fn: (number, number, number) -> (number?, Vector3?)): (number, number, number) -> (number?, Vector3?)
	local plane = DeckLegs.ground(s.legs, s.tall)
	return function(x: number, z: number, y: number): (number?, Vector3?)
		local Sim = lazy("ShipSim", "Ships")
		local wx, _, wz = Sim.toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		local h, normal = fn(wx, wz, s.y)
		if not h or not normal then
			return plane(x, z, y - s.floor)
		end
		local c, n = math.cos(s.pose.yaw), math.sin(s.pose.yaw)
		return h, Vector3.new(normal.X * c - normal.Z * n, normal.Y, normal.X * n + normal.Z * c)
	end
end

function DeckStand.onFoot(s: Stand, fn: (number, number, number, number, string, number) -> ()): (number, number, number, number, string, number) -> ()
	return function(side: number, x: number, z: number, y: number, kind: string, strength: number)
		local wx, wy, wz = lazy("ShipSim", "Ships").toWorld(s.pose, x + s.legs.slidX, s.floor, z + s.legs.slidZ)
		fn(side, wx, wz, wy + s.tall, kind, strength)
	end
end

local function after(base: CFrame, joint: any): CFrame
	local c0, c1
	if joint:IsA("Motor6D") then
		c0, c1 = joint.C0, joint.C1
	else
		c0, c1 = joint.Attachment0.CFrame, joint.Attachment1.CFrame
	end
	return base * c0 * joint.Transform * c1:Inverse()
end

-- how far out the rail stands at z
local function railAt(hull: string, z: number): number
	local rail = RAILS[hull]
	if not rail then
		return math.huge
	end
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if z <= q[1] or i == #rail - 1 then
			return p[2] + (q[2] - p[2]) * math.clamp((z - p[1]) / (q[1] - p[1]), 0, 1) - (INSET[hull] or 0)
		end
	end
	return math.huge
end

-- The top of the rail at z, in ship space; nil where nobody has measured it. side: 1 starboard, -1 port.
function DeckStand.rail(hull: string, side: number, z: number): Vector3?
	local rail = RAILS[hull]
	if not rail or z < rail[1][1] or z > rail[#rail][1] then
		return nil
	end
	for i = 1, #rail - 1 do
		local p, q = rail[i], rail[i + 1]
		if z <= q[1] then
			local u = (z - p[1]) / (q[1] - p[1])
			return Vector3.new(side * (p[2] + (q[2] - p[2]) * u), p[3] + (q[3] - p[3]) * u, z)
		end
	end
	return nil
end

local bumps = RaycastParams.new()
bumps.FilterType, bumps.RespectCanCollide = Enum.RaycastFilterType.Exclude, true
local edge: DeckLegs.Floor = { x0 = 0, x1 = 0, z0 = 0, z1 = 0, y = 0 }

-- My own slide down a steep deck, in ship space, for this frame. free: not at a wheel, a post or a repair. floors: ShipDeck.floors of the hull.
-- ReplicatedStorage attribute DeckSlide = false switches the rule off for everybody.
function DeckStand.slip(char: Model, free: boolean, floors: { DeckLegs.Floor }, dt: number): (number, number)
	local s = seen[char]
	local stand = s and s.stand
	if not s or not stand then
		return 0, 0
	end
	local legs = s.legs
	local under: DeckLegs.Floor? = nil
	for _, f in floors do
		if s.x >= f.x0 - 1 and s.x <= f.x1 + 1 and s.z >= f.z0 - 1 and s.z <= f.z1 + 1 and math.abs(f.y - stand.floor) < 2 then
			under = f
			break
		end
	end
	free = free and under ~= nil and stand.grounded and char:GetAttribute("Parkour") == nil and ReplicatedStorage:GetAttribute("DeckSlide") ~= false
	if not free and not legs.sliding and legs.slideVX == 0 and legs.slideVZ == 0 then
		legs.steepFor = 0
		return 0, 0
	end
	if legs.sliding then -- a cabin or a mast in the way stops me as the rail does
		local at, way = stand.root.CFrame, Vector3.new(legs.slideVX, 0, legs.slideVZ)
		local root = char:FindFirstChild("HumanoidRootPart") :: BasePart?
		local Sim = lazy("ShipSim", "Ships")
		if root and Sim and way.Magnitude > 1 then
			local to = Vector3.new(s.x, at.Position.Y, s.z) + way.Unit * CFG.BodyLong
			local target = Vector3.new(Sim.toWorld(stand.pose, to.X, to.Y, to.Z))
			local from = Vector3.new(Sim.toWorld(stand.pose, s.x, to.Y, s.z))
			bumps.FilterDescendantsInstances = { char }
			if workspace:Raycast(from, target - from, bumps) then
				legs.caught = if way.Magnitude > 3 then 1 else legs.caught
				legs.sliding, legs.steepFor, legs.slideVX, legs.slideVZ = false, -DeckLegs.CFG.SlideAfter, 0, 0
				return 0, 0
			end
		end
	end
	local f = under or floors[1]
	local rail = railAt(stand.hull, s.z) - CFG.BodyWide
	edge.x0, edge.x1, edge.z0, edge.z1, edge.y = math.max(f.x0, -rail), math.min(f.x1, rail), f.z0, f.z1, f.y
	return DeckLegs.slide(legs, stand.feltX, stand.feltZ, stand.wantX, stand.wantZ, free, s.x, s.z, edge, dt)
end

-- After every joint has its pose: a free hand near a rail or a shroud takes it.
function DeckStand.hands(char: Model, root: BasePart, joints: { [string]: any }, s: Stand, freeR: boolean, freeL: boolean, dt: number)
	local holds = DeckStand.HOLDS[s.hull]
	local Sim = lazy("ShipSim", "Ships")
	if not holds or not (joints.R and joints.W) then
		return
	end
	local layer = Layers.peek(char)
	local busy = layer and layer.work and layer.work.weight or 0 -- a post on the ship has its own work for them (ShipHands)
	local chest = after(after(root.CFrame, joints.R), joints.W)
	for _, right in { true, false } do
		local free, sg = if right then freeR else freeL, if right then 1 else -1
		local shoulder, elbow = joints[if right then "RS" else "LS"], joints[if right then "RE" else "LE"]
		if not (shoulder and elbow) then
			continue
		end
		local function place(v: Vector3): Vector3
			local p = chest * Vector3.new(v.X * sg, v.Y, v.Z)
			return Vector3.new(Sim.toShip(s.pose, p.X, p.Y, p.Z))
		end
		-- (a hand that is needed elsewhere lets go softly: for it every hold is out of reach)
		local reach = if free and busy < 0.5 then place(CFG.Shoulder) else Vector3.new(0, 1e4, 0)
		local spot, w = DeckLegs.grab(s.legs, right, reach, place(CFG.Rest), holds, s.pace, dt)
		w *= 1 - busy
		if spot and w > 0.01 then
			local up, low = Anims.armTo(char, right, Vector3.new(Sim.toWorld(s.pose, spot.X, spot.Y, spot.Z)), chest)
			if up then
				shoulder.Transform = shoulder.Transform:Lerp(up, w)
				elbow.Transform = elbow.Transform:Lerp(low, w)
			end
		end
	end
end

-- Standing in the sea: how deep, and what that does to the walk. Nil on dry land, while swimming, or in a place without the sea.
function DeckStand.wade(char: Model, root: BasePart, tall: number): any
	local Sea, Clock = lazy("Sea"), lazy("SeaClock")
	local p = root.Position
	if not Sea or not Clock or char:GetAttribute("SeaSwim") ~= nil or not Sea.covers(p.X, p.Z) then
		return nil
	end
	local depth = Sea.height(p.X, p.Z, Clock.now()) - (p.Y - tall)
	return if depth > 0.1 then WaterEdge.wade(depth) else nil -- (looks only; the slower walk comes from the server)
end

return DeckStand
]=] })
table.insert(NEW, { path = "ReplicatedStorage.RigClimb", source = [=[
--!strict
-- Purpose: how a body climbs a ship's shrouds: up the steps inside a high bulwark, swings round the ropes from there or from the deck, goes up rung by rung, keeps a lookout at the masthead, slides down the ropes. Pure maths, no instances; everything in ship space.
-- Dependencies: none. Whoever moves the body places the root by `Shape`, poses it and plants hands and feet with WeaponAnims.armTo / legTo.
-- Public: RigClimb.ladder(fore, aft, top, more?) -> Ladder; .rungs(ladder) -> { { Vector3 } } (both ends of each); .new(ladder, from, yaw, way?) -> State; .step(s, dt, ask) -> Shape; .show(ladder, at, v, slide, look) -> Shape; .ladders(hullId) -> { Ladder }; .near(hullId, at) -> boolean (the server's check); .CFG

local RigClimb = {}

RigClimb.CFG = {
	Rung = 1.35, -- studs between two ratlines
	Up = 7, UpFast = 8.8, Down = 7, Gain = 5, -- studs/s along the ropes, and how quickly the body gets there (per second)
	Slide = 30, SlidePull = 34, SlideBrake = 62, -- studs/s, studs/s2: letting go, and catching oneself before the rail
	SwingSeconds = 0.66, OffSeconds = 0.56, -- round the shrouds from the deck, and back
	First = 2.7, Last = 5.4, -- the body's middle over the foot of a bulwark's steps, and under the top of the ropes at the highest place
	Out = 1.5, OutSlide = 1.62, Lift = 0.22, -- studs from the ropes to the middle of the body, and how much taller it stands than its rungs
	Beside = 2.4, -- studs from the rope one swung in by to the middle of the body: wide ropes are climbed along that side and lead to their middle by themselves
	Hand = 0.62, Foot = 0.42, -- half the width between the hands and between the feet, where the ropes leave room
	WallHalf = 0.45, WallOver = 0.6, WallIn = 0.3, -- steps inside a bulwark: half their width, how far the body's middle comes over the rail, seconds from the deck onto them
	Slack = 14, -- studs the server allows between a climber and the ropes
	Turn = math.rad(82), -- how far the lookout opens away from the ropes
}
local C = RigClimb.CFG

export type Ladder = { foot: Vector3, top: Vector3, long: number, half: number, up: Vector3, along: Vector3, out: Vector3, right: Vector3, side: number, entry: number, gate: number, lift: number, first: number, last: number, wall: Ladder?, taper: number, middle: boolean, rung: number, strung: boolean, beside: number }
export type State = {
	ladder: Ladder, main: Ladder, enter: CFrame?, mode: string, t: number, s: number, v: number, from: Vector3, yaw: number, way: Vector3,
	look: number, slide: number, sway: number, swayV: number, brake: number, aft: number, done: boolean, down: boolean?,
}
-- over: stop on top of the bulwark (mode "top", done) instead of going round to the ropes;
-- climb: -1..1; fast; slide: let go and glide down; look: keep a lookout (only at rest); roll: how far the ropes lean out over the water (radians, + away from the ship)
export type Ask = { climb: number, fast: boolean?, slide: boolean?, look: boolean?, off: boolean?, roll: number?, over: boolean? }
export type Shape = {
	root: CFrame, pose: { [string]: { number } }, handR: Vector3, handL: Vector3, footR: Vector3, footL: Vector3,
	onHandR: number, onHandL: number, onFootR: number, onFootL: number, done: boolean, mode: string,
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end
local function mix(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- What else there is to know about a set of ropes, besides where they are.
-- cap: highest place of the body's middle, where a yard or a platform is in the way; wall: the inside of a bulwark too high to step over, its foot on the deck and its upper edge { x, y, x, y } (starboard);
-- entry: 1 = round the last rope, from aft of it, -1 = round the first, from ahead of it; through: round the first rope from aft of it, in between the ropes, where something stands beside them;
-- lift: studs the body goes higher over the rail; middle: the slide keeps away from the last rope; strung: the model has every ratline, one each Rung of height; above: rungs the climb begins higher, where something stands at the foot; beside: for CFG.Beside, where something stands close to that side of the ropes
export type More = { cap: number?, wall: { number }?, entry: number?, through: boolean?, lift: number?, middle: boolean?, strung: boolean?, above: number?, beside: number? }

-- fore, aft: where the first and the last rope of the set are made fast; top: where they meet
function RigClimb.ladder(fore: Vector3, aft: Vector3, top: Vector3, more: More?): Ladder
	local m: More = more or {}
	local cap, wall = m.cap, m.wall
	local foot = (fore + aft) * 0.5
	local up = (top - foot).Unit
	local along = aft - fore
	along = (along - up * along:Dot(up)).Unit
	local side, e = if foot.X < 0 then -1 else 1, m.entry or 1
	local out = up:Cross(along)
	if out.X * side < 0 then out = -out end
	local long = (top - foot).Magnitude
	local most = math.min(long - C.Last, cap or math.huge)
	local half = (aft - fore).Magnitude * 0.5
	local rung = if m.strung then C.Rung * long / (top.Y - fore.Y) else C.Rung
	local low = (2 + (m.above or 0)) * rung
	local l: Ladder = { foot = foot, top = top, long = long, half = half, up = up, along = along, out = out, right = up:Cross(out), side = side, entry = e, gate = if m.through then -half else half * e, lift = m.lift or 0, middle = m.middle == true, rung = rung, strung = m.strung == true, beside = m.beside or C.Beside,
		first = low, last = low + math.floor((most - low) / rung) * rung, wall = nil, taper = 1 }
	if wall then
		local z = (foot + along * l.gate).Z + 1.6 * e
		local low, high = Vector3.new(side * wall[1], wall[2], z), Vector3.new(side * wall[3], wall[4], z)
		local rise = (high - low).Magnitude
		local way = (high - low).Unit
		local inboard = way:Cross(Vector3.zAxis)
		if inboard.X * side > 0 then inboard = -inboard end
		l.wall = { foot = low, top = high, long = rise, half = C.WallHalf, up = way, along = Vector3.zAxis, out = inboard, right = way:Cross(inboard), side = side, entry = e, gate = 0, lift = 0, middle = false, rung = C.Rung, strung = false, beside = 0,
			first = C.First, last = math.max(rise + C.WallOver, C.First + 0.2), wall = nil, taper = 0 }
	end
	return l
end

-- way: studs/s the body still has over the deck when it takes hold
function RigClimb.new(l: Ladder, from: Vector3, yaw: number, way: Vector3?): State
	local on = l.wall or l
	return { ladder = on, main = l, enter = if l.wall then CFrame.new(from) * CFrame.Angles(0, yaw, 0) else nil, mode = if l.wall then "wall" else "on", t = 0, s = on.first, v = 0, from = from, yaw = yaw,
		way = way or Vector3.zero, look = 0, slide = 0, sway = 0, swayV = 0, brake = 0, aft = 0, done = false }
end

-- a place on the ropes: s studs up, x to the climber's right, out from them
local function spot(l: Ladder, right: Vector3, s: number, x: number, out: number): Vector3
	return l.foot + l.up * s + right * x + l.out * out
end
local function room(l: Ladder, s: number): number
	return l.half * (1 - l.taper * s / l.long)
end

-- how far beside the middle of the ropes the body keeps, along the ship
local function beside(l: Ladder, s: number): number
	return if l.taper == 0 then 0 else math.sign(l.gate) * math.max(0, room(l, s) - l.beside)
end

-- One hand or foot on its rungs. low: how high over the body's middle it lets go. off: half a cycle for the other diagonal. Returns its height along the ropes and how far it is off them.
local function limb(s: number, rung: number, low: number, off: number): (number, number)
	local cycle = 2 * rung
	local q = s / cycle + off
	local k, p = math.floor(q), q % 1
	local base = (k - off) * cycle + low -- the rung it leaves; on it for the second half of the last cycle
	if p < 0.5 then
		return base + cycle * smooth(p * 2), math.sin(math.pi * p * 2)
	end
	return base + cycle, 0
end

local POSE = { "R", "W", "N", "RS", "RE", "RW", "LS", "LE", "LW", "RH", "RK", "RA", "LH", "LK", "LA" }

local function climbing(s: State, ask: Ask): Shape
	local l = s.ladder
	local right = l.right -- facing the ropes from outside, or a bulwark from inside
	local q = s.s / (2 * l.rung)
	local wave = math.sin(q * 2 * math.pi) -- +: the right hand and left foot are carrying
	local on = 1 - s.slide
	local look = s.look
	local moving = math.clamp(math.abs(s.v) / 6, 0, 1) * on
	local up = s.s + C.Lift + 0.13 * math.sin(q * 4 * math.pi + 0.6) * on -- each pull is a push of the legs, then a short glide
	local half = room(l, s.s)
	local aft = s.aft * half * 0.5 * -l.side -- sliding: between the middle rope and the last
	local out = mix(C.Out, C.OutSlide + 0.3 * s.brake, s.slide) + s.sway + 0.12 * math.abs(math.cos(q * 2 * math.pi)) * moving + 0.15 * look
	local open = l.side * look -- the lookout opens towards the bow: to the right on starboard, to the left on port
	local x = aft + 0.13 * wave * on * (1 - look) + 0.85 * open
	local middle = spot(l, right, up - 0.25 * s.brake * s.slide, x, out) + l.along * beside(l, up)
	-- the body: back a little away from the ropes, hips and shoulders against each other
	local back = -l.out
	local face = CFrame.fromMatrix(middle, right, l.up, -back)
	local lean = mix(0.06 + 0.04 * moving, 0.2 + 0.22 * s.brake, s.slide)
	local root = face * CFrame.Angles(lean, 0, -0.16 * open) * CFrame.Angles(0, -open * C.Turn, 0) * CFrame.Angles(0, 0, -0.07 * wave * moving)
	local pose: { [string]: { number } } = {}
	for _, k in POSE do pose[k] = { 0, 0, 0 } end
	pose.R = { 0, 7 * wave * moving, 0 }
	pose.W = { mix(-8, -14 - 8 * s.brake, s.slide) - 4 * look, -13 * wave * moving - 8 * open, 5 * wave * moving }
	pose.N = { mix(if s.v < -1 then -16 else 20 * (1 - look), -24, s.slide) - 6 * look, 20 * l.side * s.slide - 14 * open, 0 }
	pose.RS, pose.LS = { 50, 0, 30 }, { 50, 0, -30 }
	pose.RE, pose.LE = { 70, 0, 0 }, { 70, 0, 0 }
	pose.RH, pose.LH, pose.RK, pose.LK = { 50, 0, 8 }, { 50, 0, -8 }, { -70, 0, 0 }, { -70, 0, 0 }
	pose.RA, pose.LA = { -8, 0, 0 }, { -8, 0, 0 }
	local free, hold = if l.side > 0 then "R" else "L", if l.side > 0 then "L" else "R"
	if look > 0 then -- one hand over the eyes, the leg on that side hangs free
		local function to(k: string, a: number, b: number, c: number)
			local p = pose[k]
			pose[k] = { mix(p[1], a, look), mix(p[2], b, look), mix(p[3], c, look) }
		end
		to(free .. "S", 70, 0, 62 * l.side)
		to(free .. "E", 122, 0, 0)
		to(free .. "H", 14, 0, 12 * l.side)
		to(free .. "K", -38, 0, 0)
		to(free .. "A", -26, 0, 0)
		to(hold .. "S", 40, 0, -60 * l.side)
	end
	-- hands and feet
	local hR, oR = limb(s.s, l.rung, l.rung, 0)
	local hL, oL = limb(s.s, l.rung, l.rung, 0.5)
	local fL, pL = limb(s.s, l.rung, -2 * l.rung, 0)
	local fR, pR = limb(s.s, l.rung, -2 * l.rung, 0.5)
	local function grip(h: number, off: number, sg: number, wide: number, glide: number): Vector3
		local s1 = mix(h, s.s + glide, s.slide)
		if l.taper == 0 then s1 = math.min(s1, l.long + 0.12) end -- (over a bulwark there is nothing to hold but its edge)
		local w = mix(math.min(wide, math.max(room(l, s1), 0.12)), math.clamp(room(l, s1) * 0.5, 0.14, 1.2), s.slide)
		return spot(l, right, s1, sg * w + (s.aft * room(l, s1) * 0.5 * -l.side), (0.12 + 0.34 * off) * on + 0.1 * s.slide) + l.along * beside(l, s1)
	end
	local brow = (root * CFrame.new(0.72 * l.side, 1.72, -0.78)).Position -- the edge of the hand over the eyes
	local handR, handL = grip(hR, oR, 1, C.Hand, 2.5 + 0.5 * s.brake), grip(hL, oL, -1, C.Hand, 1.95 + 0.5 * s.brake)
	if free == "R" then handR = handR:Lerp(brow, look) else handL = handL:Lerp(brow, look) end
	return {
		root = root, pose = pose, handR = handR, handL = handL,
		-- (an ankle stands over the rung and a little outside it)
		footR = grip(fR, pR, 1, C.Foot, -2.95) + l.up * 0.34 + l.out * 0.34, footL = grip(fL, pL, -1, C.Foot, -2.6) + l.up * 0.34 + l.out * 0.34,
		onHandR = 1, onHandL = 1,
		onFootR = if free == "R" then 1 - look else 1, onFootL = if free == "L" then 1 - look else 1, done = false, mode = s.mode,
	}
end

-- Round the last rope from the deck to the outside, one foot on the rail; u from 0 (on the deck) to 1 (on the rungs).
local function round(s: State, u: number, ask: Ask, deckY: number): Shape
	local l = s.ladder
	local to = climbing(s, ask)
	local e = l.entry
	local rope = l.foot + l.along * l.gate -- the last rope (or the first), made fast to the rail
	local rail = rope.Y
	local p, q = s.from, to.root.Position
	-- three places the body goes through: beside the rope on the deck, on the rail past the rope, on the rungs
	local over = Vector3.new(rope.X + l.side * 0.55, rail + 2.75 + l.lift, rope.Z + 1.15 * e)
	local k = smooth(u)
	local a, b = p:Lerp(over, k), over:Lerp(q, k)
	local at = a:Lerp(b, k) + Vector3.new(0, 0.55 * math.sin(math.pi * k) * (1 - k), 0)
	if s.mode == "on" then at += s.way * (s.t * math.exp(-9 * s.t) * (1 - k)) end
	-- it turns about the rope: from where it looked, past the open sea, to face the ropes
	local endYaw = math.atan2(-to.root.LookVector.X, -to.root.LookVector.Z)
	local sg = l.side * e
	local turn = (endYaw - s.yaw) * sg % (2 * math.pi) * sg -- always towards the rope it holds
	if math.abs(turn) > 1.85 * math.pi then turn -= 2 * math.pi * sg end
	local flat = CFrame.new(at) * CFrame.Angles(0, s.yaw + turn * smooth((u - 0.12) / 0.8), 0) * CFrame.Angles(-0.3 * math.sin(math.pi * u), 0, sg * 0.34 * math.sin(math.pi * u))
	local late = smooth((u - 0.72) / 0.28)
	local pose: { [string]: { number } } = {}
	local swing = math.sin(math.pi * u)
	local near, far = if sg > 0 then "L" else "R", if sg > 0 then "R" else "L"
	pose.R, pose.W, pose.N = { 0, 0, 0 }, { -10 * swing, 18 * sg * swing, 0 }, { 6, 24 * sg * swing, 0 }
	pose[near .. "S"], pose[near .. "E"], pose[near .. "W"] = { 95, 0, -20 * sg }, { 18, 0, 0 }, { 0, 0, 0 }
	pose[far .. "S"], pose[far .. "E"], pose[far .. "W"] = { 20 + 70 * u, 0, 34 * sg * swing }, { 30, 0, 0 }, { 0, 0, 0 }
	pose[near .. "H"], pose[near .. "K"], pose[near .. "A"] = { 60 * swing, 0, 0 }, { -50 * swing - 8, 0, 0 }, { 0, 0, 0 }
	pose[far .. "H"], pose[far .. "K"], pose[far .. "A"] = { -26 * math.sin(math.pi * math.min(1, u * 1.3)) + 45 * late, 0, 12 * sg * swing }, { -30 - 30 * late, 0, 0 }, { -18, 0, 0 }
	for _, key in POSE do
		local x, y = pose[key], to.pose[key]
		pose[key] = { mix(x[1], y[1], late), mix(x[2], y[2], late), mix(x[3], y[3], late) }
	end
	local hold = rope + (l.top - rope).Unit * 3.6 -- the hand it swings from
	local step = Vector3.new(rope.X, rail + 0.42, rope.Z + 0.75 * e)
	local grab, stand = smooth((u - 0.06) / 0.16), smooth((u - 0.16) / 0.16)
	local nearHand, farHand = (to :: any)["hand" .. near], (to :: any)["hand" .. far]
	local leave = smooth((u - 0.64) / 0.34) -- this foot goes from the rail to its rung round the outside
	local shape: any = {
		root = flat:Lerp(to.root, late), pose = pose, done = false, mode = s.mode,
		["hand" .. near] = hold:Lerp(nearHand, smooth((u - 0.74) / 0.26)), ["onHand" .. near] = grab,
		["hand" .. far] = farHand, ["onHand" .. far] = smooth((u - 0.6) / 0.24),
		["foot" .. near] = step:Lerp((to :: any)["foot" .. near], leave) + l.out * (0.9 * math.sin(math.pi * leave)), ["onFoot" .. near] = stand,
		["foot" .. far] = (to :: any)["foot" .. far], ["onFoot" .. far] = smooth((u - 0.7) / 0.26),
	}
	return shape
end

-- The steps inside a high bulwark, before the ropes and after them.
local function wall(s: State, dt: number, ask: Ask): Shape
	local l = s.ladder
	local go = math.clamp(ask.climb, -1, 1)
	if s.down then go = -1 end
	s.v += (go * (if go > 0 then C.Up else C.Down) - s.v) * (1 - math.exp(-C.Gain * 1.6 * dt))
	s.s = math.clamp(s.s + s.v * dt, l.first, l.last)
	local shape = climbing(s, ask)
	if s.enter then
		local k = smooth(s.t / C.WallIn)
		shape.root = s.enter:Lerp(shape.root, k)
		shape.onHandR, shape.onHandL, shape.onFootR, shape.onFootL = k, k, k, k
		if k >= 1 then s.enter = nil end
	end
	if s.s >= l.last and not s.down and s.t > C.WallIn then
		if ask.over then
			s.mode, shape.mode, shape.done = "top", "top", true
			return shape
		end
		local at = shape.root
		s.mode, s.t, s.ladder, s.s, s.v = "on", 0, s.main, s.main.first, 0
		s.from, s.yaw, s.way = at.Position, math.atan2(-at.LookVector.X, -at.LookVector.Z), Vector3.new(0, math.max(at.LookVector.Y, 0), 0)
	elseif s.s <= l.first and go <= 0 and s.t > C.WallIn then
		shape.done = true
	end
	return shape
end

function RigClimb.step(s: State, dt: number, ask: Ask): Shape
	local l = s.ladder
	s.t += dt
	local deckY = s.from.Y - 3
	if s.mode == "wall" then return wall(s, dt, ask) end
	-- the ship leans: ropes that hang out over the water let the body swing away from them, and back against them
	local want = math.clamp((ask.roll or 0) * 0.9, -0.22, 0.42)
	s.swayV += ((want - s.sway) * 46 - s.swayV * 7) * dt
	s.sway += s.swayV * dt
	if s.mode == "on" then
		local u = s.t / (C.SwingSeconds)
		if u < 1 then return round(s, u, ask, deckY) end
		s.mode, s.t = "climb", 0
	elseif s.mode == "off" then
		local u = 1 - s.t / (C.OffSeconds)
		local shape = round(s, math.max(u, 0), ask, deckY)
		shape.done = u <= 0
		if shape.done and s.main.wall then -- down the steps inside the bulwark
			shape.done = false
			s.mode, s.t, s.ladder, s.enter = "wall", 0, s.main.wall, shape.root
			s.s, s.v, s.down = s.ladder.last, -2, true
		end
		return shape
	end
	local rest = math.abs(s.v) < 0.4 and s.slide < 0.05
	if ask.slide and s.mode == "climb" and s.s > l.first + 6 then s.mode = "slide" end
	if s.mode == "slide" then
		local left = s.s - l.first
		local most = math.sqrt(2 * C.SlideBrake * math.max(left, 0)) -- what can still be caught before the rail
		local fall = math.min(-s.v + C.SlidePull * smooth(s.slide * 1.6) * dt, C.Slide, most)
		s.brake += ((if fall >= most - 0.01 then 1 else 0) - s.brake) * (1 - math.exp(-16 * dt))
		s.v = -fall
		s.s = math.max(l.first, s.s + s.v * dt)
		if left < 0.05 then s.mode, s.v = "climb", 0 end
	else
		s.brake += -s.brake * (1 - math.exp(-7 * dt))
		local go = math.clamp(ask.climb, -1, 1)
		local speed = if go > 0 then (if ask.fast then C.UpFast else C.Up) else C.Down
		if math.abs(go) > 0.05 and s.look < 0.4 then
			s.v += (go * speed - s.v) * (1 - math.exp(-C.Gain * dt))
		else -- finish the step: come to rest where every hand and foot is on its rung
			local ahead = s.s + s.v * 0.16
			local goal = math.clamp(math.round(ahead / l.rung) * l.rung, l.first, l.last)
			local w = 9
			s.v += ((goal - s.s) * w * w - 2 * w * s.v) * dt
		end
		s.s += s.v * dt
		if s.s >= l.last then s.s, s.v = l.last, math.min(s.v, 0) end
		if s.s <= l.first then s.s, s.v = l.first, math.max(s.v, 0) end
		if ask.off and rest and s.s <= l.first + 0.1 then s.mode, s.t = "off", 0 end
	end
	local gliding = if s.mode == "slide" then 1 else 0
	s.slide += (gliding - s.slide) * (1 - math.exp(-(if gliding == 1 then 11 else 9) * dt))
	s.aft += ((if l.middle then 0 else gliding) - s.aft) * (1 - math.exp(-8 * dt))
	s.look += ((if ask.look and rest and s.mode == "climb" then 1 else 0) - s.look) * (1 - math.exp(-6 * dt))
	return climbing(s, ask)
end

-- Somebody else on the ropes, known only by where they are: the same shape for the same place. at: studs along the ropes to the middle of the body.
function RigClimb.show(l: Ladder, at: number, v: number, slide: number, look: number): Shape
	local s = RigClimb.new(l, Vector3.zero, 0)
	s.ladder, s.mode, s.s, s.v, s.slide, s.aft, s.look = l, "climb", math.clamp(at - C.Lift, l.first, l.last), v, slide, if l.middle then 0 else slide, look
	return climbing(s, { climb = 0 })
end

-- Measured on the models (tools/animlab/holds.py, clear_climb.py), starboard side: the foot of the first and the last rope of a set, where they meet; how high the way is free;
-- the inside of the bulwark where the climb begins. Coaster and bell tender are too small, lifter and ironside have no shrouds.
type Set = More & { at: { number } }
local SETS: { [string]: { Set } } = {
	StormCutter = { { at = { 7.65, 5.73, -5.94, 7.95, 5.67, -1.35, 0.81, 58.05, -4.03 } } },
	Longship = { { at = { 9.68, 5.94, 2.70, 9.55, 5.95, 8.10, 0.81, 58.05, 1.62 }, wall = { 9.75, 2.16, 8.85, 5.95 } } },
	Cog = { { at = { 14.94, 12.42, -1.35, 14.63, 12.81, 10.53, 0.81, 74.25, -0.42 }, wall = { 14.75, 8.64, 13.65, 12.81 }, middle = true, beside = 3.6 } },
	WhiteOak = { { at = { 17.41, 17.97, -15.60, 17.78, 17.70, -9.88, 0.78, 78.00, -15.98 }, cap = 54, wall = { 17.1, 11.8, 15.6, 18.0 }, entry = -1, lift = 1.4 } }, -- (spare timber lies inside the other ropes)
	Jaeger = { -- between two of her ribs
		{ at = { 18.83, 20.43, 13.26, 18.62, 20.59, 18.98, 0.78, 85.80, 11.31 }, cap = 54, wall = { 18.3, 13.6, 16.6, 20.5 }, lift = 2.2, above = 1, through = true, middle = true },
		{ at = { 15.80, 22.66, -39.00, 16.73, 21.93, -33.28, 0.78, 78.00, -38.10 }, cap = 44, wall = { 15.9, 13.6, 13.9, 22.6 }, lift = 0.5, through = true, middle = true },
	},
	-- her ropes stand on the walk behind the battlements, clear of them
	Bulwark = { { at = { 31.0, 44.1, 7.75, 31.0, 44.1, 31.0, 0.93, 107.88, 3.41 }, cap = 58, middle = true, strung = true }, { at = { 31.0, 44.1, -66.65, 31.0, 44.1, -43.4, 0.93, 138.63, -70.99 }, cap = 90, middle = true, strung = true, beside = 4.5 } },
	Deepmaw = { { at = { 21.33, 31.19, -57.20, 22.95, 30.0, -43.68, 0.78, 101.40, -57.90 }, strung = true, cap = 62, wall = { 22.7, 19.9, 20.5, 29.9 } } },
}
local made: { [string]: { Ladder } } = {}

-- Every set of shrouds of a hull that leads to a mast worth climbing, both sides; empty for the small ones.
function RigClimb.ladders(hull: string): { Ladder }
	local list = made[hull]
	if not list then
		list = {}
		for _, set in SETS[hull] or {} do
			local r = set.at
			for _, x in { 1, -1 } do
				table.insert(list, RigClimb.ladder(Vector3.new(x * r[1], r[2], r[3]), Vector3.new(x * r[4], r[5], r[6]), Vector3.new(x * r[7], r[8], r[9]), set))
			end
		end
		made[hull] = list
	end
	return list
end

-- Is this place of a ship (ship space) near enough to ropes that are climbed?
function RigClimb.near(hull: string, at: Vector3): boolean
	for _, l in RigClimb.ladders(hull) do
		local d = at - l.foot
		if (d - l.up * math.clamp(d:Dot(l.up), 0, l.long)).Magnitude < C.Slack then return true end
	end
	return false
end

-- Both ends of every rung feet and hands use, for whoever draws them.
function RigClimb.rungs(l: Ladder): { { Vector3 } }
	local list = {}
	local top = if l.taper == 0 then l.long - 0.2 else l.last + 3 * l.rung
	for i = 1, math.floor(top / l.rung) do
		local at, w = l.foot + l.up * (i * l.rung), math.max(room(l, i * l.rung), 0.15)
		table.insert(list, { at - l.along * w, at + l.along * w })
	end
	return list
end

return RigClimb
]=] })
table.insert(NEW, { path = "ReplicatedStorage.BoardLeap", source = [=[
--!strict
-- Purpose: boarding a ship lashed alongside: a foot on the own rail, the leap, and either landing on her deck in a run or catching her rail and hauling over it. Pure maths, no instances.
-- Dependencies: WaterEdge (the haul over the rail is the same one as out of the water). Whoever moves the body places the root by `Shape` and plants hands and feet with WeaponAnims.armTo / legTo.
-- Public: BoardLeap.reach(gap, rise, high) -> "land" | "top" | "catch" | nil; .new(from, gap, rise, stand, high?) -> State; .step(s, dt, live, run) -> Shape; .CFG

local WaterEdge = require(script.Parent:WaitForChild("WaterEdge"))

local BoardLeap = {}

BoardLeap.CFG = {
	Clear = 13, Far = 26, -- studs between the two sides: up to the first the feet reach her deck, up to the second (ShipConfig.Combat.BoardRange) the hands reach her rail
	Rise = 1.6, RiseFar = 6, -- how much higher her rail may stand than the own one for either
	Low = 14, LowFar = 8, -- and how much lower: a leap down, and hands on a rail far below
	High = 4.5, HighMost = 14, -- studs from her deck to the top of her rail: over the first the feet land on the rail and step down from there, over the second nobody jumps
	Spring = 6, -- studs/s upwards a leap has at least, also one that goes down
	StepSeconds = 0.22, -- onto the own rail
	Speed = 25, Least = 0.5, Most = 1.02, -- studs/s over the water, and the shortest and longest time in the air
	Fall = 46, -- studs/s2: how heavy the body is in the air
	Over = 3.4, -- studs behind her rail where the feet come down
	Hang = 0.26, HangUp = -2.95, HangBack = 1.45, -- caught: seconds until the haul begins, and where the body hangs from the rail
	Drop = 64, -- studs/s2: down from her rail
	Run = 17, -- studs/s it goes on with
}
local C = BoardLeap.CFG

-- What moves while the body is in the air. All in the space the body moves in (the world, or either ship's own).
-- rail: the point of the own rail it leaves from; lip: the point of her rail straight ahead; into: level, from the own ship to her; deck: the height of her deck behind the lip
export type Live = { rail: Vector3, lip: Vector3, into: Vector3, deck: number }
export type State = { mode: string, t: number, kind: string, from: Vector3, long: number, gap: number, stand: number, start: Vector3?, last: Vector3?, speed: Vector3, climb: any, lead: number }
export type Shape = {
	root: CFrame, pose: { [string]: { number } }, speed: number, done: boolean, mode: string,
	handR: Vector3, handL: Vector3, hands: number, footR: Vector3, footL: Vector3, onFootR: number, onFootL: number,
}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

function BoardLeap.reach(gap: number, rise: number, high: number): string?
	if high > C.HighMost then return nil end
	if gap <= C.Clear and rise <= C.Rise and rise >= -C.Low then return if high > C.High then "top" else "land" end
	if gap <= C.Far and rise <= C.RiseFar and rise >= -C.LowFar then return "catch" end
	return nil
end

-- high: her rail over her deck
function BoardLeap.new(from: Vector3, gap: number, rise: number, stand: number, high: number?): State
	local kind = BoardLeap.reach(gap, rise, high or 0) or "catch"
	local down = math.max(0, -(if kind == "land" then rise - (high or 0) else rise))
	local fall = (C.Spring + math.sqrt(C.Spring * C.Spring + 2 * C.Fall * down)) / C.Fall -- a leap down takes as long as the fall
	local long = math.clamp(math.max((gap + 1) / C.Speed, if down > 1 then fall else 0), C.Least, C.Most)
	return { mode = "step", t = 0, kind = kind, from = from, long = long, gap = gap, stand = stand, start = nil, last = nil, speed = Vector3.zero, climb = nil, lead = 0 }
end

local NAMES = { "W", "N", "RS", "RSz", "RE", "LS", "LSz", "LE", "RH", "RK", "RA", "LH", "LK", "LA", "lean" }
local KEY: { [string]: { number } } = {
	--        W,   N,  RS, RSz, RE,  LS, LSz, LE,  RH,  RK,  RA,  LH,  LK,  LA, lean
	run = { -8, 6, -42, 6, 70, 48, -6, 80, 52, -78, 0, -22, -34, -20, 14 },
	push = { -4, 10, 88, 16, 62, -48, -16, 48, 76, -84, 6, -30, -8, -38, 17 }, -- the left foot leaves the rail, the right knee is up
	fly = { -8, 8, 52, 46, 30, -20, -58, 34, 62, -40, 4, -24, -48, -34, 8 }, -- one long stride over the water
	land = { -16, 2, 10, 44, 44, 38, -36, 52, 46, -20, 10, 6, -70, -20, 3 }, -- the right foot reaches for the deck
	reach = { 6, 26, 158, 14, 14, 152, -14, 18, 34, -56, -12, 6, -52, -26, -4 }, -- both hands go for the rail
	hang = { 10, 30, 172, 8, 8, 172, -8, 8, 62, -76, -16, 42, -62, -22, 2 }, -- the legs come through against her side
	over = { -4, 4, -45, 12, 75, 55, -12, 80, -6, -22, 0, 62, -88, -10, 25 }, -- the end of WaterEdge.climb
	low = { 6, 28, 168, 8, 12, 168, -8, 12, 14, -36, -28, 2, -36, -28, 4 },
}
local function mix(a: { number }, b: { number }, w: number): { number }
	local o = table.create(#a)
	for i = 1, #a do o[i] = a[i] + (b[i] - a[i]) * w end
	return o
end
local function shape(v: { number }): ({ [string]: { number } }, number)
	local n: { [string]: number } = {}
	for i, name in NAMES do n[name] = v[i] end
	return {
		R = { 0, 0, 0 }, W = { n.W, 0, 0 }, N = { n.N, 0, 0 }, RS = { n.RS, 0, n.RSz }, RE = { n.RE, 0, 0 }, RW = { 0, 0, 0 }, LS = { n.LS, 0, n.LSz }, LE = { n.LE, 0, 0 }, LW = { 0, 0, 0 },
		RH = { n.RH, 0, 4 }, RK = { n.RK, 0, 0 }, RA = { n.RA, 0, 0 }, LH = { n.LH, 0, -4 }, LK = { n.LK, 0, 0 }, LA = { n.LA, 0, 0 },
	}, math.rad(n.lean)
end

function BoardLeap.step(s: State, dt: number, live: Live, run: number): Shape
	s.t += dt
	local into = live.into
	local yaw = math.atan2(-into.X, -into.Z)
	local across = Vector3.new(-into.Z, 0, into.X)
	local palm = function(sg: number): Vector3 return live.lip + across * (0.72 * sg) + into * 0.2 + Vector3.new(0, 0.12, 0) end
	local out: Shape = { root = CFrame.identity, pose = {}, speed = 0, done = false, mode = s.mode, handR = palm(1), handL = palm(-1), hands = 0,
		footR = live.lip, footL = live.rail + Vector3.new(0, 0.42, 0) - across * 0.3, onFootR = 0, onFootL = 0 }
	local at, v = Vector3.zero, KEY.run
	if s.mode == "step" then -- the last stride goes up onto the rail
		local u = s.t / C.StepSeconds
		local top = live.rail + Vector3.new(0, s.stand - 0.25, 0) + into * 0.55
		local k = math.min(u, 1)
		at = s.from:Lerp(top, k) + Vector3.new(0, (top.Y - s.from.Y) * (smooth(k) - k) * 0.7, 0)
		v = mix(KEY.run, KEY.push, smooth(u))
		out.onFootL = smooth(u / 0.45)
		if u >= 1 then s.mode, s.t, s.start = "air", 0, at end
	elseif s.mode == "air" then
		local from = s.start :: Vector3
		local T = s.long
		local u = math.min(1, s.t / T)
		local goal = if s.kind == "land" then Vector3.new(live.lip.X, live.deck + s.stand, live.lip.Z) + into * C.Over
			elseif s.kind == "top" then live.lip + Vector3.new(0, s.stand - 0.25, 0) + into * 0.15
			else live.lip + Vector3.new(0, C.HangUp, 0) - into * C.HangBack
		at = from:Lerp(goal, u) + Vector3.new(0, 0.5 * C.Fall * T * T * u * (1 - u), 0)
		if s.kind ~= "catch" then
			v = mix(mix(KEY.push, KEY.fly, smooth(u / 0.4)), KEY.land, smooth((u - 0.5) / 0.42))
		else
			v = mix(mix(KEY.push, KEY.fly, smooth(u / 0.34)), KEY.reach, smooth((u - 0.36) / 0.4))
			out.hands = smooth((u - 0.6) / 0.4)
		end
		out.onFootL = 1 - smooth(s.t / 0.07)
		if u >= 1 then
			s.t = 0
			s.speed = if s.last then (at - s.last) / math.max(dt, 1 / 1000) else Vector3.zero
			if s.kind == "land" then
				out.done, out.speed = true, C.Run * run
			elseif s.kind == "top" then -- one foot on her bulwark, and on
				s.mode, s.lead, s.start, s.last = "drop", C.Run * math.max(run, 0.45) * 0.75, at, nil
			else
				s.mode = "hang"
			end
		end
	elseif s.mode == "hang" then -- the weight comes into the arms: down and in towards her side, and back
		local u = s.t / C.Hang
		local give = s.t * math.exp(-15 * s.t)
		local inward = math.min(s.speed:Dot(into), 22)
		at = live.lip + Vector3.new(0, C.HangUp, 0) - into * C.HangBack + into * (inward * give * 0.8) + Vector3.new(0, math.max(s.speed.Y, -22) * give, 0)
		v = mix(mix(KEY.reach, KEY.hang, smooth(u / 0.4)), KEY.low, smooth((u - 0.45) / 0.55))
		out.hands = 1
		if u >= 1 then
			s.mode, s.t = "haul", 0
			s.lead = math.rad(v[#v])
			s.climb = WaterEdge.climb(at, live.lip, yaw, s.stand, s.lead)
		end
	elseif s.mode == "drop" then
		local high = live.lip.Y - live.deck
		local T = math.sqrt(2 * math.max(high, 0.1) / C.Drop)
		local u = math.min(1, s.t / T)
		s.start = (s.start :: Vector3) + into * (s.lead * dt)
		local off = if s.kind == "top" then 0.25 * (1 - u) else 0 -- (the foot on the bulwark was a little bent)
		at = (s.start :: Vector3) + Vector3.new(0, live.lip.Y + s.stand - off - (s.start :: Vector3).Y - high * u * u, 0)
		v = if s.kind == "top" then mix(KEY.land, KEY.fly, 0.8 * math.sin(math.pi * u)) else mix(KEY.over, KEY.land, smooth(u))
		if s.kind == "top" then out.footR, out.onFootR = live.lip + into * 0.1 + Vector3.new(0, 0.42, 0), 1 - smooth(s.t / 0.12) end
		out.speed, out.done = s.lead, u >= 1
	else
		s.climb.lip, s.climb.yaw = live.lip, yaw
		local w = WaterEdge.step(s.climb, dt, run)
		local k = 1 - smooth(s.t / 0.16)
		local low = shape(KEY.low)
		for name, q in w.pose do
			local p = low[name]
			q[1], q[2], q[3] = q[1] + (p[1] - q[1]) * k, q[2] + (p[2] - q[2]) * k, q[3] + (p[3] - q[3]) * k
		end
		local clear = smooth((s.climb.t / WaterEdge.seconds(s.climb) - 0.35) / 0.25) * (1 - smooth((s.climb.t / WaterEdge.seconds(s.climb) - 0.86) / 0.14))
		local LH, LK = w.pose.LH, w.pose.LK -- the leg that comes after is drawn up beside the body: a rail is no floor
		LH[1], LH[3], LK[1] = LH[1] + (22 - LH[1]) * clear, LH[3] - 34 * clear, LK[1] + (-118 - LK[1]) * clear
		out.root, out.pose, out.speed = w.root, w.pose, w.speed
		-- the first foot over stands on the rail itself; from there it is a step down to her deck
		out.footR = live.lip + into * 0.1 + across * 0.35 + Vector3.new(0, 0.42, 0)
		local u = s.t / WaterEdge.seconds(s.climb)
		out.onFootR = smooth((u - 0.2) / 0.3) * (1 - smooth((u - 0.6) / 0.24))
		if w.done then -- over: a step down from the rail to her planks
			s.mode, s.t, s.lead, s.start, s.last = "drop", 0, w.speed, w.root.Position, nil
		end
		out.handR, out.handL, out.hands = w.handR, w.handL, if s.mode == "haul" and s.t < 0.3 then 1 else w.hands
		return out
	end
	s.last = at
	local pose, lean = shape(v)
	out.pose = pose
	out.root = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-lean, 0, 0)
	return out
end

return BoardLeap
]=] })
table.insert(NEW, { path = "ReplicatedStorage.Rigging", source = [=[
--!strict
-- Purpose: your own body up a ship's shrouds, on lookout, down the ropes again, and over to a ship lashed alongside; and how everybody else doing it is shown.
-- Dependencies: RigClimb, BoardLeap (how it looks), DeckStand (rails), WeaponAnims, TraverseLocal + TraverseData (who owns the body, the one remote); Ships.ShipClient and Ships.ShipSim, looked up later: without ships nothing here ever starts.
-- Public: Rigging.start(); .aboard(ship?, lens) and .move(ship, dt) -> (CFrame?, shipId?, velocity?) for ShipClient.carry; .sight() -> Vector3? for its sails; .plant(char, root, joints, dt) for CombatClient; .busy() -> boolean

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ContextActionService = game:GetService("ContextActionService")

local RigClimb = require(ReplicatedStorage:WaitForChild("RigClimb"))
local BoardLeap = require(ReplicatedStorage:WaitForChild("BoardLeap"))
local DeckStand = require(ReplicatedStorage:WaitForChild("DeckStand"))
local Anims = require(ReplicatedStorage:WaitForChild("WeaponAnims")) :: any
local Data = require(ReplicatedStorage:WaitForChild("TraverseData"))
local Local = require(ReplicatedStorage:WaitForChild("TraverseLocal"))

local CFG = {
	Near = 4.2, -- studs along the deck from the place where the climb begins that offer it
	Beside = 1.7, Before = 1.5, -- that place: inboard of the rope one swings round, or of the steps inside a bulwark
	OfferEvery = 0.12, -- seconds between two looks at what is near
	FastAfter = 0.7, -- seconds of climbing without a stop until the body goes hand over hand as fast as it can
	LookAfter = 0.5, -- seconds of rest at the masthead before the lookout begins
	Jump = 0.22, -- one press counts once
	RailFrom = 6, -- studs before the own rail from which a jump becomes a leap
	RailPace = 4, -- studs/s towards the rail it takes
	Aside = { 0, 1.5, -1.5, 3, -3, 4.5, -4.5 }, -- places along her rail that are tried, nearest first, until one has room behind it
	Room = 5, Body = 1.1, -- studs free behind her rail, and half a body's width
	RailHigh = 2.4, -- over the deck, on hulls nobody has measured
	RailUp = 4.2, -- a rail this far above the feet is a wall: over it one goes by the steps
	BodyUp = 2.6, -- the middle of a body that crosses a rail, over the rail
	MainMast = 5, -- studs between the top of the shrouds and the mast that breaks (ShipConfig mast.z): these ropes come down with it
	Soft = 0.16, -- share of a limb's length over which it stretches softly
	Cross = 0.15, -- seconds from one way of moving into the next
	SightAft = 30, -- the sails this far aft of a climber and everything before them turn see-through for the climber
	RungFrom = 70, RungTo = 90, RungsAFrame = 8, -- studs from the camera at which the rungs the models leave out are drawn, and no longer; how many a frame
	RungWide = 0.13, StepWide = 0.3, RungColor = Color3.fromRGB(92, 76, 55), StepColor = Color3.fromRGB(74, 56, 40), -- tarred rope, oiled wood: the models' own colours
	Fade = 0.2, -- seconds from the walk into the climb and back
	OthersFrom = 2.4, OthersTo = 4.5, -- how near its ropes somebody else's body must be to be shown on them
	ShowRange = 220, -- studs from the camera
	DropKey = Enum.KeyCode.C, DropPad = Enum.KeyCode.ButtonB,
}
local DROP = "RiggingLetGo"

local Rigging = {}

type Act = {
	kind: string, state: any, ship: number, hull: string, shape: any, tilt: CFrame, since: number, up: number, rest: number, leave: boolean, slide: boolean,
	to: any?, z: number, z2: number, side: number, side2: number, into: Vector3, tall: number, over: boolean, char: Model, board: boolean, turn: CFrame, cross: number,
}
type Shown = { w: number, shape: any, tilt: CFrame, on: boolean, act: Act?, last: number, v: number, slide: number, look: number, still: number, kind: string?, cross: number, was: { [string]: CFrame } }

local act: Act? = nil
local shown: { [Model]: Shown } = setmetatable({}, { __mode = "k" }) :: any
local prompt: ProximityPrompt? = nil
local spot: BasePart? = nil
local offered: any = nil -- the ropes the prompt speaks of
local offersBoard, lookAt = false, 0
local jumpedAt = 0
local rays = RaycastParams.new()
rays.FilterType, rays.RespectCanCollide = Enum.RaycastFilterType.Exclude, true

local found: { [string]: any } = {}
local function ships(name: string): any
	if found[name] == nil then
		local folder = ReplicatedStorage:FindFirstChild("Ships")
		local mod = folder and folder:FindFirstChild(name)
		if mod and mod:IsA("ModuleScript") then
			found[name] = false
			task.spawn(function() -- (a frame never waits for it)
				local ok, res = pcall(require, mod)
				found[name] = ok and res or false
			end)
		end
	end
	return found[name] or nil
end

-- the ship as a CFrame, from her own maths, so that nobody hangs beside the ropes that are drawn
local function frameOf(pose: any): CFrame
	local Sim = ships("ShipSim")
	local o = Vector3.new(Sim.toWorld(pose, 0, 0, 0))
	local function axis(x: number, y: number, z: number): Vector3
		return Vector3.new(Sim.toWorld(pose, x, y, z)) - o
	end
	return CFrame.fromMatrix(o, axis(1, 0, 0), axis(0, 1, 0), axis(0, 0, 1))
end

local function yawOf(v: Vector3): number
	return math.atan2(-v.X, -v.Z)
end

-- The root stands upright and turns; how the body leans goes into the hips. So the camera stays calm, and others are drawn the same way.
local function split(root: CFrame): (CFrame, CFrame)
	local look = root.LookVector
	if math.abs(look.Y) > 0.98 then
		look = root.UpVector * -math.sign(look.Y)
	end
	local level = CFrame.new(root.Position) * CFrame.Angles(0, yawOf(look), 0)
	return level, level:Inverse() * root
end

-- The highest deck at a place that lies under `below`; nil where she has none.
local function deckAt(hull: string, x: number, z: number, below: number): number?
	local Deck = ships("ShipDeck")
	local best: number? = nil
	for _, f in if Deck then Deck.floors(hull) else {} do
		if x > f.x0 - 1 and x < f.x1 + 1 and z > f.z0 + 1 and z < f.z1 - 1 and f.y < below and (best == nil or f.y > best) then
			best = f.y
		end
	end
	return best
end

local function railOf(hull: string, side: number, z: number, y: number): Vector3
	local at = DeckStand.rail(hull, side, z)
	if at then
		return at
	end
	local Config = ships("ShipConfig")
	return Vector3.new(side * (if Config then Config.hull(hull).beam / 2 else 8), (deckAt(hull, 0, z, y + 3) or 0) + CFG.RailHigh, z)
end

---------------------------------------------------------------------- beginning and ending

local function hold(human: Humanoid, on: boolean)
	human.AutoRotate = not on
	human:ChangeState(if on then Enum.HumanoidStateType.Physics else Enum.HumanoidStateType.Freefall)
end

local function finish(velocity: Vector3?)
	local a = act
	if not a then
		return
	end
	act = nil
	ContextActionService:UnbindAction(DROP)
	local human = a.char:FindFirstChildOfClass("Humanoid")
	if human then
		hold(human, false)
	end
	Local.send(nil)
	Local.release(velocity)
end

local function letGo(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	local a = act
	if state ~= Enum.UserInputState.Begin or not a or a.kind ~= "rig" then
		return Enum.ContextActionResult.Pass
	end
	if a.state.mode == "climb" and a.state.s <= a.state.ladder.first + 1 then
		a.leave = true
	elseif a.state.mode ~= "on" and a.state.mode ~= "off" then
		finish(Vector3.zero)
	end
	return Enum.ContextActionResult.Sink
end

local function begin(kind: string, state: any, ship: any, char: Model, human: Humanoid, tall: number): Act?
	if not Local.take(kind) then
		return nil
	end
	local a: Act = {
		kind = kind, state = state, ship = ship.id, hull = ship.hull, shape = nil, tilt = CFrame.identity, since = os.clock(), up = 0, rest = 0, leave = false, slide = false,
		to = nil, z = 0, z2 = 0, side = 1, side2 = 1, into = Vector3.xAxis, tall = tall, over = false, char = char, board = false, turn = CFrame.identity, cross = 1,
	}
	act = a
	hold(human, true)
	Local.send(kind)
	return a
end

local function climbOn(ladder: any, board: boolean)
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local char, root, human = Local.body()
	if act or not ship or not char or not root or not human or not Local.able(human) or Client.atHelm() then
		return
	end
	local cf = frameOf(ship.predict.pose)
	local from = cf:Inverse() * root.CFrame
	local tall = human.HipHeight + root.Size.Y / 2
	local a = begin("rig", RigClimb.new(ladder, from.Position, yawOf(from.LookVector), cf:VectorToObjectSpace(root.AssemblyLinearVelocity) * Vector3.new(1, 0, 1)), ship, char, human, tall)
	if a then
		a.board = board
		ContextActionService:BindAction(DROP, letGo, true, CFG.DropKey, CFG.DropPad)
		ContextActionService:SetTitle(DROP, "Let go")
	end
end

-- her rail, the way over and her planks, seen from the ship the leap began on
local function live(a: Act, mine: CFrame, hers: CFrame, x: number): any
	local inside = railOf(a.to.hull, a.side2, a.z2, 0)
	local lip = mine:Inverse() * (hers * inside)
	local rail = railOf(a.hull, a.side, a.z, 0)
	local way = (lip - rail) * Vector3.new(1, 0, 1)
	-- the plank under the body, or the first one behind her rail
	local under = hers:Inverse() * (mine * Vector3.new(x, lip.Y, a.z))
	local px = a.side2 * math.min(a.side2 * under.X, a.side2 * inside.X - BoardLeap.CFG.Over)
	local planks = Vector3.new(px, deckAt(a.to.hull, px, a.z2, inside.Y + 1) or inside.Y - CFG.RailHigh, a.z2)
	return { rail = rail, lip = lip, into = if way.Magnitude > 0.5 then way.Unit else a.into, deck = (mine:Inverse() * (hers * planks)).Y }
end

type Plan = { to: any, side: number, side2: number, z: number, z2: number, into: Vector3, gap: number, rise: number, high: number }

-- The way over to the ship lashed to mine from a place beside my rail: the nearest one that is free on both sides; nil where there is none.
local function way(ship: any, at: Vector3, side: number, char: Model): Plan?
	local Client = ships("ShipClient")
	local other = ship.lashed and Client.byId(ship.lashed)
	if not other or other.sinkingAt or not ships("ShipDeck") then
		return nil
	end
	local mine, hers = frameOf(ship.predict.pose), frameOf(other.predict.pose)
	if mine:PointToObjectSpace(hers.Position).X * side <= 0 then
		return nil
	end
	local side2 = if hers:PointToObjectSpace(mine.Position).X > 0 then 1 else -1
	rays.FilterDescendantsInstances = { char }
	local up = Vector3.new(0, CFG.BodyUp, 0)
	for _, aside in CFG.Aside do
		local rail = railOf(ship.hull, side, at.Z + aside, at.Y)
		local z2 = hers:PointToObjectSpace(mine * rail).Z
		local lip = railOf(other.hull, side2, z2, 0)
		local to = mine:PointToObjectSpace(hers * lip)
		local gap, deck = (to - rail) * Vector3.new(1, 0, 1), deckAt(other.hull, lip.X - side2 * BoardLeap.CFG.Over, z2, lip.Y + 1)
		local high = if deck then lip.Y - deck else math.huge
		if gap.X * side > 0 and BoardLeap.reach(gap.Magnitude, to.Y - rail.Y, high) then
			local from = mine * (Vector3.new(at.X, rail.Y, rail.Z) + up)
			if not workspace:Spherecast(from, CFG.Body, mine * (rail + up + Vector3.new(side * 1.5, 0, 0)) - from, rays)
				and not workspace:Spherecast(hers * (lip + up), CFG.Body, hers:VectorToWorldSpace(Vector3.new(-side2 * CFG.Room, 0, 0)), rays) then
				return { to = other, side = side, side2 = side2, z = rail.Z, z2 = z2, into = gap.Unit, gap = gap.Magnitude, rise = to.Y - rail.Y, high = high }
			end
		end
	end
	return nil
end

local function over(a: Act, p: Plan, at: Vector3)
	a.kind, a.state = "board", BoardLeap.new(at, p.gap, p.rise, a.tall, p.high)
	a.to, a.side, a.side2, a.z, a.z2, a.into = p.to, p.side, p.side2, p.z, p.z2, p.into
end

-- A jump towards the rail beside a ship that is lashed to mine. True: it has become a leap.
local function leap(): boolean
	local Client = ships("ShipClient")
	local ship = Client and Client.ship()
	local char, root, human = Local.body()
	if act or not ship or not ship.lashed or not char or not root or not human or human.FloorMaterial == Enum.Material.Air or not Local.able(human) or Client.atHelm() then
		return false
	end
	local mine = frameOf(ship.predict.pose)
	local at, v = mine:PointToObjectSpace(root.Position), mine:VectorToObjectSpace(root.AssemblyLinearVelocity)
	local side = if v.X > 0 then 1 else -1
	local tall = human.HipHeight + root.Size.Y / 2
	local rail = railOf(ship.hull, side, at.Z, at.Y - tall)
	if v.X * side < CFG.RailPace or (rail.X - at.X) * side > CFG.RailFrom or rail.Y - (at.Y - tall) > CFG.RailUp then
		return false
	end
	local p = way(ship, at, side, char)
	local a = p and begin("board", nil, ship, char, human, tall)
	if not a then
		return false
	end
	over(a, p :: Plan, at)
	return true
end

---------------------------------------------------------------------- one frame, from ShipClient.carry

function Rigging.busy(): boolean
	return act ~= nil
end

-- True while the mast these ropes lead to lies over the side.
function Rigging.fallen(ship: any, ladder: any): boolean
	local Config = ships("ShipConfig")
	local mast = Config and Config.hull(ship.hull).mast
	return ship.view ~= nil and ship.view.mast ~= nil and mast ~= nil and math.abs(ladder.top.Z - mast.z) < CFG.MainMast
end

-- For ShipView.clear: everything before this place turns see-through, as it does for the captain; nil when I am not aloft.
function Rigging.sight(): Vector3?
	local a = act
	if not a or a.kind ~= "rig" or not a.shape then
		return nil
	end
	local at = a.shape.root.Position
	return Vector3.new(0, at.Y, at.Z + CFG.SightAft)
end

-- ship: the one I stand on. -> where my root is now, and at the end of a leap: the ship I am on, and how fast I run on (world).
function Rigging.move(ship: any, dt: number): (CFrame?, number?, Vector3?)
	local a = act
	if not a then
		return nil, nil, nil
	end
	if a.char ~= Players.LocalPlayer.Character or ship.id ~= a.ship or ship.sinkingAt then
		finish(nil)
		return nil, nil, nil
	end
	local mine = frameOf(ship.predict.pose)
	local s: any
	if a.kind == "rig" then
		local st = a.state
		if Rigging.fallen(ship, st.main) and st.mode ~= "wall" then -- the ropes come down with the mast
			finish(Vector3.zero)
			return nil, nil, nil
		end
		local go = Local.moveInput()
		if a.slide or a.leave then
			go = 0
		end
		a.up = if go > 0.5 then a.up + dt else 0
		local ladder = st.ladder
		local atTop, atFoot = st.s >= ladder.last - 0.1, st.s <= ladder.first + 0.1
		a.rest = if atTop and math.abs(go) < 0.2 then a.rest + dt else 0
		if st.mode == "climb" and a.slide and atFoot then
			a.slide, a.leave = false, true -- down is where they wanted to be
		end
		-- the ropes hang free on the side the ship leans to
		local lean = -math.asin(math.clamp(mine.RightVector.Y, -1, 1)) * ladder.side
		if a.board and st.mode == "wall" then
			go = 1
		end
		s = RigClimb.step(st, dt, { over = a.board, climb = go, fast = a.up > CFG.FastAfter, slide = a.slide, look = a.rest > CFG.LookAfter, off = a.leave or atFoot and go < -0.3, roll = lean })
		if s.mode == "top" then -- on top of the bulwark: over to her, or, if she has torn loose, on to the ropes
			local p = way(ship, s.root.Position, ladder.side, a.char)
			a.board, st.mode, s.done = false, "wall", false
			if p then
				over(a, p, s.root.Position)
				ContextActionService:UnbindAction(DROP)
				Local.send("board")
				a.turn, a.cross = s.root, 0
			end
		end
	else
		local hers = frameOf(a.to.predict.pose)
		local st = a.state
		local x = if a.shape then a.shape.root.Position.X else st.from.X
		local go = Local.body()
		local human = go and go:FindFirstChildOfClass("Humanoid")
		local way = mine:VectorToWorldSpace(a.into)
		s = BoardLeap.step(st, dt, live(a, mine, hers, x), if human then math.clamp(human.MoveDirection:Dot(way), 0, 1) else 0)
	end
	a.shape = s
	if a.cross < 1 then -- (the body turns from the bulwark's steps to her)
		a.cross = math.min(1, a.cross + dt / CFG.Cross)
		s.root = s.root * CFrame.identity:Lerp(s.root.Rotation:Inverse() * a.turn.Rotation, 1 - a.cross)
	end
	local level, tilt = split(mine * s.root)
	a.tilt = tilt
	if s.done then
		local v = level.LookVector * (s.speed or 0)
		local to = a.to and a.to.id
		finish(v)
		return level, to, v
	end
	return level, nil, nil
end

---------------------------------------------------------------------- what is seen

local function ends(joint: any): (CFrame, CFrame)
	if joint:IsA("Motor6D") then
		return joint.C0, joint.C1
	end
	return joint.Attachment0.CFrame, joint.Attachment1.CFrame
end
local function after(base: CFrame, joint: any): CFrame
	local c0, c1 = ends(joint)
	return base * c0 * joint.Transform * c1:Inverse()
end

-- A limb nearly straight bends and stretches very fast for a little way: so the last tenth of its length is given out softer and softer.
local function soft(base: CFrame, up: any, low: any, tip: any, more: number, target: Vector3): Vector3
	local c0, c1 = ends(up)
	local m0, m1 = ends(low)
	local t0 = ends(tip)
	local from = (base * c0).Position
	local most = (m0.Position - c1.Position).Magnitude + (t0.Position - m1.Position).Magnitude + more
	local way = target - from
	local far, free = way.Magnitude / most, 1 - CFG.Soft
	if far <= free then
		return target
	end
	return from + way.Unit * (most * (free + CFG.Soft * (1 - math.exp(-(far - free) / CFG.Soft))))
end

-- the whole body as the shape has it, over whatever else it was about to do; cf: the ship the shape is on
local function wear(char: Model, root: BasePart, joints: { [string]: any }, s: any, tilt: CFrame, w: number, cf: CFrame?)
	for key, angles in s.pose do
		local joint = joints[key]
		if joint then
			local want = Anims.toJoint(joint, angles)
			if key == "R" then
				local c0 = ends(joint)
				want = c0:Inverse() * tilt * c0 * want
			end
			joint.Transform = joint.Transform:Lerp(want, w)
		end
	end
	if not cf or not joints.R or not joints.W then
		return
	end
	local hips = after(root.CFrame, joints.R)
	local chest = after(hips, joints.W)
	-- A limb on its way to a hold goes there as a hand does, through the air: where the pose has it, then nearer and nearer to the hold. (Turning the joints
	-- over instead takes them the short way round, and that changes sides in the middle.)
	for _, right in { true, false } do
		local q = if right then "R" else "L"
		local hand, foot = (s["onHand" .. q] or s.hands) * w, s["onFoot" .. q] * w
		local up, low, tip = joints[q .. "S"], joints[q .. "E"], joints[q .. "W"]
		if hand > 0.01 and up and low and tip then
			local own = (after(after(chest, up), low) * ends(tip) * CFrame.new(0, -0.25, 0)).Position
			local x, y = Anims.armTo(char, right, soft(chest, up, low, tip, 0.25, own:Lerp(cf * s["hand" .. q], hand)), chest)
			if x then
				local k = math.min(1, hand * 4)
				up.Transform, low.Transform = up.Transform:Lerp(x, k), low.Transform:Lerp(y, k)
			end
		end
		up, low, tip = joints[q .. "H"], joints[q .. "K"], joints[q .. "A"]
		if foot > 0.01 and up and low and tip then
			local own = (after(after(hips, up), low) * ends(tip)).Position
			local x, y = Anims.legTo(char, right, soft(hips, up, low, tip, 0, own:Lerp(cf * s["foot" .. q], foot)), hips, if s.onHandR then 0.55 else 0.1)
			if x then
				local k = math.min(1, foot * 4)
				up.Transform, low.Transform = up.Transform:Lerp(x, k), low.Transform:Lerp(y, k)
			end
		end
	end
end

-- Somebody else: their place on the ship says how far up they are, and that says where every hand and foot is.
local function other(char: Model, root: BasePart, kind: string, o: Shown, dt: number): (any, CFrame?)
	local Client = ships("ShipClient")
	local deck = Client and ships("ShipSim") and Client.deck(char)
	if not deck then
		return nil, nil
	end
	local cf = frameOf(deck.pose)
	local at = cf:PointToObjectSpace(root.Position)
	if kind == "rig" then
		local best: any, far = nil, CFG.OthersTo
		for _, l in RigClimb.ladders(deck.hull) do
			local d = at - l.foot
			local off = (d - l.up * d:Dot(l.up)).Magnitude
			if off < far and d:Dot(l.up) > 0 then
				best, far = l, off
			end
			local w = l.wall -- the steps inside her bulwark
			if w then
				d = at - w.foot
				off = (d - w.up * d:Dot(w.up)).Magnitude
				if off < far and d:Dot(w.up) < w.last + 1 then
					best, far = w, off
				end
			end
		end
		if not best then
			return nil, nil
		end
		local up = (at - best.foot):Dot(best.up)
		local v = if o.on then (up - o.last) / math.max(dt, 1 / 240) else 0
		o.v += (v - o.v) * (1 - math.exp(-10 * dt))
		o.last = up
		o.still = if math.abs(o.v) < 0.8 then o.still + dt else 0
		o.slide += ((if o.v < -RigClimb.CFG.Down * 1.25 then 1 else 0) - o.slide) * (1 - math.exp(-9 * dt))
		o.look += ((if up > best.last - 0.5 and o.still > CFG.LookAfter then 1 else 0) - o.look) * (1 - math.exp(-6 * dt))
		local s = RigClimb.show(best, up, o.v, o.slide, o.look)
		local _, tilt = split(s.root)
		o.tilt = tilt
		return s, cf
	end
	-- a leap: they have told where they are, the rest is the same for everybody
	local a = o.act
	if not a then
		local id = Client.under and Client.under(char)
		local ship = id and Client.byId(id)
		local to = ship and ship.lashed and Client.byId(ship.lashed)
		if not ship or not to then
			return nil, nil
		end
		local p = way(ship, at, if cf:PointToObjectSpace(frameOf(to.predict.pose).Position).X > 0 then 1 else -1, char)
		if not p then
			return nil, nil
		end
		a = { kind = "board", state = nil, ship = ship.id, hull = ship.hull, shape = nil, tilt = CFrame.identity, since = 0, up = 0, rest = 0, leave = false, slide = false,
			to = to, z = at.Z, z2 = 0, side = 1, side2 = 1, into = p.into, tall = 3, over = false, char = char, board = false, turn = CFrame.identity, cross = 1 }
		over(a :: Act, p, at)
		o.act = a
	end
	local b = a :: Act
	if b.over then
		return nil, nil
	end
	local s = BoardLeap.step(b.state, dt, live(b, cf, frameOf(b.to.predict.pose), at.X), 1)
	b.over = s.done
	local _, tilt = split(s.root)
	o.tilt = tilt
	return s, nil -- (their hands are not laid on the rail: the body arrives a little late)
end

-- Once a frame, for every character near the camera, after all its joints have their pose.
function Rigging.plant(char: Model, root: BasePart, joints: { [string]: any }, dt: number)
	local a = act
	local own = a ~= nil and a.char == char and a.shape ~= nil
	local kind = if own then (a :: Act).kind else char:GetAttribute(Data.Net.Attribute)
	local mine = char == Players.LocalPlayer.Character
	local want = own or not mine and (kind == "rig" or kind == "board")
	local o = shown[char]
	if not want and not o then
		return
	end
	if not o then
		o = { w = 0, shape = nil, tilt = CFrame.identity, on = false, act = nil, last = 0, v = 0, slide = 0, look = 0, still = 0, kind = nil, cross = 1, was = {} }
		shown[char] = o
	end
	local now = if own and (a :: Act).shape.mode == "wall" then "wall" else kind
	if want and o.kind ~= now then -- from one into the next: the pose goes over, it does not jump
		o.cross, o.act = if o.kind then 0 else 1, if kind == "board" then o.act else nil
		o.kind = now
	end
	local cf: CFrame? = nil
	if own then
		local Client = ships("ShipClient")
		local ship = Client.byId((a :: Act).ship)
		o.shape, o.tilt, o.on = (a :: Act).shape, (a :: Act).tilt, true
		cf = ship and frameOf(ship.predict.pose)
	elseif want then
		local lens = workspace.CurrentCamera
		local s: any = nil
		if lens and (lens.CFrame.Position - root.Position).Magnitude < CFG.ShowRange then
			s, cf = other(char, root, kind :: string, o, dt)
		end
		o.on = s ~= nil
		o.shape = s or o.shape
	else
		if o.on then
			o.cross = 0 -- (the hands let go; the arms follow softly)
		end
		o.on, o.kind = false, nil
	end
	o.w = math.clamp(o.w + (if o.on then dt else -dt) / CFG.Fade, 0, 1)
	if o.w <= 0 then
		if not want then
			shown[char] = nil
		end
		return
	end
	if o.shape then
		wear(char, root, joints, o.shape, o.tilt, o.w, if o.on then cf else nil)
		if o.cross < 1 then
			o.cross = math.min(1, o.cross + dt / CFG.Cross)
			for key, joint in joints do
				local was = o.was[key]
				if was then
					joint.Transform = was:Lerp(joint.Transform, o.cross * o.cross * (3 - 2 * o.cross))
				end
			end
		end
		for key, joint in joints do
			o.was[key] = joint.Transform
		end
	end
end

---------------------------------------------------------------------- the rungs the models leave out

type Strung = { ship: number, part: Part, ladder: any, rungs: { { Vector3 } }, made: number, wide: number, color: Color3 }
local strung: { [string]: Strung } = {} -- the ropes near the camera, on my ship and on the one lashed to her
local hung = {} -- (reused every frame)

local function rope(s: Strung)
	s.made += 1
	local ends = s.rungs[s.made]
	local beam = Instance.new("Beam")
	beam.Color, beam.Transparency, beam.LightInfluence = ColorSequence.new(s.color), NumberSequence.new(0), 1
	beam.Width0, beam.Width1, beam.Segments, beam.FaceCamera = s.wide, s.wide, 1, true
	for n, at in ends do
		local a = Instance.new("Attachment")
		a.Position = at
		a.Parent = s.part
		if n == 1 then beam.Attachment0 = a else beam.Attachment1 = a end
	end
	beam.Parent = s.part
end

local function string(ship: any, lens: Vector3)
	if ship.sinkingAt then
		return
	end
	local cf = frameOf(ship.predict.pose)
	local eye = cf:PointToObjectSpace(lens)
	for n, l in RigClimb.ladders(ship.hull) do
		local d = eye - l.foot
		local far = (d - l.up * math.clamp(d:Dot(l.up), 0, l.last)).Magnitude
		for k, on in { if l.strung then false else l, l.wall or false } do
			local key = ship.id .. "/" .. n .. "/" .. k
			local s = strung[key]
			if on and far < (if s then CFG.RungTo else CFG.RungFrom) and not (k == 1 and Rigging.fallen(ship, l)) then
				if not s then
					local part = Instance.new("Part")
					part.Name, part.Size, part.Transparency = "Ratlines", Vector3.one * 0.2, 1
					part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
					part.CFrame = cf
					part.Parent = workspace
					s = { ship = ship.id, part = part, ladder = on, rungs = RigClimb.rungs(on), made = 0, wide = if k == 1 then CFG.RungWide else CFG.StepWide, color = if k == 1 then CFG.RungColor else CFG.StepColor }
					strung[key] = s
				end
				for _ = 1, math.min(CFG.RungsAFrame, #s.rungs - s.made) do
					rope(s)
				end
				s.part.CFrame = cf
				hung[key] = true
			end
		end
	end
end

---------------------------------------------------------------------- what is offered

-- Where one stands to begin: beside the rope one swings round, or before the steps inside a bulwark.
local function beside(l: any): Vector3
	if l.wall then
		return l.wall.foot + l.wall.out * CFG.Before
	end
	return l.foot + l.along * l.gate + Vector3.new(-CFG.Beside * l.side, 0, 1.6 * l.entry)
end

local function offer(ship: any, cf: CFrame)
	local char, root = Local.body()
	local best: any, board = nil, false
	if root and char and not act and not ships("ShipClient").atHelm() and Local.owner == nil then
		local at = cf:PointToObjectSpace(root.Position)
		local far = CFG.Near
		for _, l in RigClimb.ladders(ship.hull) do
			local d = at - beside(l)
			local off = (d * Vector3.new(1, 0, 1)).Magnitude
			if off < far and math.abs(d.Y) < 6 then
				best, far = l, off
			end
		end
		if best and best.wall then -- the steps of the side she lies at lead over to her
			board = ship.lashed ~= nil and way(ship, best.wall.top + Vector3.new(0, CFG.BodyUp, 0), best.side, char) ~= nil
			if not board and Rigging.fallen(ship, best) then
				best = nil
			end
		elseif best and Rigging.fallen(ship, best) then
			best = nil
		end
	end
	offered, offersBoard = best, board
	local p = prompt :: ProximityPrompt
	local words = if board then "Board her" else "Climb"
	if best and p.ActionText ~= words then
		p.ActionText, p.ObjectText = words, if board then "Bulwark" else "Shrouds"
	end
end

-- Once a frame: the ship I stand on, or nil. lens: where the camera is.
function Rigging.aboard(ship: any, lens: Vector3)
	local part = spot
	if not part or not (ships("ShipSim") and ships("ShipDeck") and ships("ShipConfig") and ships("ShipClient")) then
		return
	end
	table.clear(hung)
	if ship then
		string(ship, lens)
		local other = ship.lashed and ships("ShipClient").byId(ship.lashed)
		if other then
			string(other, lens)
		end
		local now = os.clock()
		local cf = frameOf(ship.predict.pose)
		if now > lookAt then
			lookAt = now + CFG.OfferEvery
			offer(ship, cf)
		end
		if offered and not act then
			local l = offered.wall or offered
			part.CFrame = CFrame.new(cf * (l.foot + l.along * l.gate + l.up * 2.2))
		end
	else
		offered = nil
	end
	local parent = if offered and not act then workspace else nil
	if part.Parent ~= parent then
		part.Parent = parent
	end
	for key, s in strung do
		if not hung[key] then
			s.part:Destroy()
			strung[key] = nil
		end
	end
end

local started = false
function Rigging.start()
	if started then
		return
	end
	started = true
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = "ShroudFoot", Vector3.one * 0.4, 1
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	local p = Instance.new("ProximityPrompt")
	p.ActionText, p.ObjectText, p.HoldDuration = "Climb", "Shrouds", 0
	p.KeyboardKeyCode, p.GamepadKeyCode = Enum.KeyCode.E, Enum.KeyCode.ButtonX
	p.RequiresLineOfSight, p.MaxActivationDistance = false, 9
	p.Parent = part
	spot, prompt = part, p
	p.Triggered:Connect(function()
		if offered then
			climbOn(offered, offersBoard)
		end
	end)
	Local.onJump(function()
		local now = os.clock()
		if now - jumpedAt < CFG.Jump then
			return
		end
		jumpedAt = now
		local a = act
		if a then
			if a.kind == "rig" and a.state.mode == "climb" then
				a.slide = true
			end
		else
			leap()
		end
	end)
	Local.onRefuse(function()
		finish(Vector3.zero)
	end)
end

return Rigging
]=] })
local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local BACKUP = "RiggingInstallBackup"
local function log(line) table.insert(report, line) print("[Rigging] " .. line) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
-- how often a piece is in a script: 0, 1 or 2 (more than once)
local function times(src, piece)
	local at = string.find(src, piece, 1, true)
	if not at then return 0 end
	return string.find(src, piece, at + 1, true) and 2 or 1, at
end

assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
assert(not RunService:IsRunning(), "Stop the play test first: this changes the place itself")
local back = MODE == "undo"
local planned, wrong, there, todo = {}, 0, 0, 0
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	if not (s and s:IsA("LuaSourceContainer")) then
		wrong += 1
		log("MISSING script " .. p.path)
		continue
	end
	local src, done = string.gsub(s.Source, "\r\n", "\n"), 0
	for i = 1, #p.hunks do
		local h = p.hunks[back and #p.hunks + 1 - i or i]
		local from, to = h[back and 2 or 1], h[back and 1 or 2]
		local n, at = times(src, from)
		if #to > #from and string.find(to, from, 1, true) and times(src, to) == 1 then -- (the new lines stand around the old ones)
			there += 1
		elseif n == 1 then
			src = string.sub(src, 1, at - 1) .. to .. string.sub(src, at + #from)
			done += 1
		elseif n == 0 and times(src, to) == 1 then
			there += 1
		else
			wrong += 1
			log(("DOES NOT FIT: %s, place %d (found %d times): %s"):format(p.path, i, n, string.sub(from, 1, 160)))
		end
	end
	todo += done
	if done > 0 then table.insert(planned, { script = s, source = src, path = p.path, places = done }) end
end
for _, n in ipairs(NEW) do
	if not find(string.match(n.path, "^(.*)%.[^%.]+$")) then
		wrong += 1
		log("MISSING place for " .. n.path)
	end
end
log(("%s: %d places to change in %d scripts, %d already done, %d don't fit, %d modules of its own"):format(MODE, todo, #planned, there, wrong, #NEW))
if MODE == "check" or wrong > 0 then
	log(wrong > 0 and "STOPPED, nothing was changed" or "everything fits, nothing was changed")
	return table.concat(report, "\n")
end

local backup = ServerStorage:FindFirstChild(BACKUP)
if not back then
	if not backup then
		backup = Instance.new("Folder")
		backup.Name = BACKUP
		backup.Parent = ServerStorage
	end
	for _, p in ipairs(planned) do
		if not backup:FindFirstChild(p.path) then
			local copy = p.script:Clone()
			copy.Name = p.path
			if copy:IsA("BaseScript") then copy.Disabled = true end
			copy.Parent = backup
		end
	end
	for _, n in ipairs(NEW) do
		local parentPath, name = string.match(n.path, "^(.*)%.([^%.]+)$")
		local parent = find(parentPath)
		local s = parent:FindFirstChild(name)
		if not s then
			s = Instance.new("ModuleScript")
			s.Name = name
			s.Parent = parent
		end
		s.Source = n.source
	end
end
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("%s: %d places (%d characters)"):format(p.path, p.places, #p.source))
end
if back then -- its own modules last: nobody asks for them any more
	for i = #NEW, 1, -1 do
		local s = find(NEW[i].path)
		if s then s:Destroy() end
	end
end
-- read again what was written
for _, p in ipairs(planned) do assert(p.script.Source == p.source, "not written whole: " .. p.path) end
for _, n in ipairs(NEW) do
	local s = find(n.path)
	assert(back and not s or not back and s and s.Source == n.source, "not written whole: " .. n.path)
end
log(back and "taken out again" or "installed and read back; play it before you save")
return table.concat(report, "\n")
