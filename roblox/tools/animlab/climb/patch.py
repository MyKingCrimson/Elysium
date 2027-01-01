S='/tmp/w/climb/'
import sys
def sub(t,a,b,n=1):
    assert t.count(a)==n,(t.count(a),a[:80]);return t.replace(a,b)
PK=[("	AirDash = {\n		Charges = 1,", """	-- [WallScale] after the run up a wall the hands stay on it: a climb that lasts, on every face too steep to walk
	Scale = {
		Up = 7, Down = 8, Side = 5.5, Close = 8, -- studs per second: up, down, along the wall, in to it or off it
		StandOff = 1.55, Reach = 2.6, -- from the body's centre to the wall; how far the hands feel for it
		Steepest = 0.64, -- |normal.Y| of a face that is climbed: from 50 degrees up to one that leans 40 degrees over you
		Facing = 0.5, Least = 3, -- how squarely you face it (dot); how much of the chest must find something to hold
		Edge = 3.4, Stand = 0.5, -- a top this far over the body's centre is pulled over, and it may slope this much (normal.Y)
		Depths = { 0.9, 1.5, 2.2, 3 }, Lean = 1.1, LeanMost = 1.9, Lips = { 1.2, 2, 3, 4 }, -- studs behind the edge where a foothold is felt for; out from under a lip
		Catch = 90, -- studs/s lost per second when the hands catch a fall
		Time = 0.34, Lunge = 0.4, -- seconds of the pull over the top; of a jump upward on the wall
		Winded = 6, -- studs/s down the wall when the breath is gone
		Mantle = { After = 0.12, Slow = 7 }, -- walking into a low edge for this long steps or climbs onto it, slower than this
		-- a body that is wedged: after this long, this little moved, it is eased to the nearest place it fits
		Shut = 1.35, Ease = { After = 0.6, Push = 1.2, Still = 0.3, Time = 0.22, Far = { 0, 1.5, 3, 4.5, 6 }, Up = { 0.5, 2, 4, 6.5, 9 }, Floor = 30, Most = 16 },
	},
	AirDash = {
		Charges = 1,"""),
("climb = true, slide = true","climb = true, scale = true, slide = true")]
PC=[("local CFG = PARKOUR.Config\n","local CFG = PARKOUR.Config\nlocal SCALE = require(ReplicatedStorage:WaitForChild(\"WallScale\")) -- [WallScale] what can be held on to\nlocal SC = CFG.Scale\n"),
("local state = nil -- nil | \"wallrun\" | \"climb\" | \"slide\" | \"vault\"","local state = nil -- nil | \"wallrun\" | \"climb\" | \"scale\" | \"slide\" | \"vault\""),
("local wantJump\n","local wantJump\n") if False else ("local jumped, wantJump = false, 0","local climbTime = CFG.Climb.Time -- [WallScale] a jump on the wall is a shorter run up it\nlocal scaleVy, blockedFor = 0, 0 -- [WallScale] the fall the hands still have to stop; how long a low edge has been in the way\nlocal good, goodAt, still, stillFor, easing = nil, 0, nil, 0, nil -- [WallScale] last free place, and a wedged body's way out\nlocal jumped, wantJump = false, 0"),
("	if state == \"wallrun\" or state == \"climb\" or state == \"vault\" then holdRotation(false) end","	if state == \"wallrun\" or state == \"climb\" or state == \"scale\" or state == \"vault\" then holdRotation(false) end"),
("local function tryWalls()\n	local pos = root.Position\n","""-- [WallScale] on a ladder or in the water the Humanoid moves the body itself
local function elsewhere()
	local now = hum:GetState()
	return now == Enum.HumanoidStateType.Climbing or now == Enum.HumanoidStateType.Swimming
end

local function tryWalls()
	if elsewhere() then return false end
	local pos = root.Position
"""),
("	local dir, speed = unit(flat(root.AssemblyLinearVelocity))\n	if not PARKOUR.fastEnough","	if char:GetAttribute(\"Stance\") then return false end -- [WallScale] crouched, sitting or crawling already\n	local dir, speed = unit(flat(root.AssemblyLinearVelocity))\n	if not PARKOUR.fastEnough"),
# air mantle with the wider search
("local function tryVault(fromAir, missed)","""-- [WallScale] up onto what WallScale found: first up, then in, so the knees clear the edge
local function pullOver(to, points)
	local look = unit(flat(to - root.Position))
	if look.Magnitude == 0 then look = unit(flat(root.CFrame.LookVector)) end
	local length, from = 0, root.Position
	points = points or { to }
	for _, p in ipairs(points) do length += (p - from).Magnitude from = p end
	leave(false)
	state, t0 = "vault", clock()
	local time = points[2] and math.max(SC.Time, length / 16) or SC.Time
	vault = { from = root.Position, to = to, dir = look, speed = hum.WalkSpeed * 0.6, time = time, points = points[2] and points, length = length, late = true }
	holdRotation(true)
	show("vault", time + 0.08)
	return true
end

local function tryVault(fromAir, missed)"""),
("	-- climb: a wall straight ahead\n","	-- climb: a wall straight ahead\n	local rough -- [WallScale] a face the single feeler misses: tilted, rough, or beside the middle\n"),
("		if isWall(hit) and wallFree(hit.Instance, hit.Normal) and -hit.Normal:Dot(look) >= CFG.Climb.Facing and move:Dot(-hit.Normal) > 0.4 then\n			leave(false)\n			state, t0, climbed = \"climb\", clock(), true\n",
 "		if isWall(hit) and wallFree(hit.Instance, hit.Normal) and -hit.Normal:Dot(look) >= CFG.Climb.Facing and move:Dot(-hit.Normal) > 0.4 then\n			leave(false)\n			state, t0, climbed, climbTime = \"climb\", clock(), true, CFG.Climb.Time\n"),
("	-- wall run: a wall to one side, and you moving along it\n","""	-- [WallScale] the run up is spent, or the face is no smooth wall: hands on it
	if not (char and char:GetAttribute("Heavier")) then
		rough = SCALE.hold(ray, pos, look)
		if rough and wallFree(rough.part, rough.normal) and -rough.flat:Dot(look) >= SC.Facing and -rough.flat:Dot(move) > 0.4 then
			local up = vel.Y
			leave(false)
			wall = { normal = rough.flat, part = rough.part, hold = rough }
			holdRotation(true)
			if climbed or up < -20 then
				state, t0, scaleVy = "scale", clock(), math.min(up, 0)
				show("scale")
			else
				state, t0, climbed, climbTime = "climb", clock(), true, CFG.Climb.Time
				show("climb")
			end
			return true
		end
	end
	-- wall run: a wall to one side, and you moving along it
"""),
("	elseif state == \"climb\" then\n		local n, part = wall.normal, wall.part\n","""	elseif state == "scale" and hum.MoveDirection:Dot(-wall.normal) > 0.3 and not char:GetAttribute("Winded") then -- [WallScale] up the wall in one leap
		state, t0, climbTime = "climb", clock() - CFG.Climb.Time * 0.3, CFG.Climb.Time * 0.3 + SC.Lunge
		show("climb")
	elseif state == "climb" or state == "scale" then
		local n, part = wall.normal, wall.part
"""),
("		slideHeld = true\n		if not (root and hum) then return end\n","		slideHeld = true\n		if not (root and hum) then return end\n		if state == \"scale\" then -- [WallScale] let go\n			lastWall, lastWallAt, lastNormal = wall.part, clock(), wall.normal\n			leave(false)\n			clearShown()\n			slideHeld = false\n			return\n		end\n"),
("	local u = (now - t0) / C.Time\n	local hit = ray(root.Position, -wall.normal * (C.Reach + 0.6))\n	if tryVault(true) then return end\n	if u >= 1 or not isWall(hit) or hum.MoveDirection:Dot(-wall.normal) < 0.2 or not free() then\n","""	local u = (now - t0) / climbTime
	local hit = ray(root.Position, -wall.normal * (C.Reach + 0.6))
	if tryVault(true) then return end
	local pushing = hum.MoveDirection:Dot(-wall.normal) >= 0.2
	local held = free() and pushing and SCALE.hold(ray, root.Position, -wall.normal, C.Reach + 0.6) -- [WallScale]
	if held then
		local most = math.min(SC.Edge, 1 + C.Speed * (1 - u * u) * 0.3)
		local top = SCALE.over(ray, root.Position, -wall.normal, root.Size.Y / 2 + hum.HipHeight, u < 0.6 and most or SC.Edge)
		if top then pullOver(top.to) return end
		local lid = ray(root.Position, UP * 2.6)
		if u >= 0.8 or lid then -- the run is spent: climb on by hand
			wall.hold, wall.normal, wall.part = held, held.flat, held.part
			state, t0, scaleVy = "scale", now, 0
			show("scale")
			return
		end
		driveVector(UP * (C.Speed * (1 - u * u)) - held.flat * math.clamp((held.gap - C.StandOff) * 12, -6, 6))
		face(-held.flat)
		return
	end
	if u >= 1 or not isWall(hit) or not pushing or not free() then
"""),
("local function stepSlide(dt, now)\n","""-- [WallScale] hand over hand: toward the wall is up, away from it down, sideways along it; no key, and you hang there
local function stepScale(dt, now)
	local half = root.Size.Y / 2 + hum.HipHeight
	local pos, n = root.Position, wall.normal
	local move = flat(hum.MoveDirection)
	local held = SCALE.hold(ray, pos, -n, SC.Reach + 0.6 + (wall.lean or 0))
	local up, side = move:Dot(-n), move:Dot(n:Cross(UP))
	if math.abs(up) < 0.25 then up = 0 end
	if math.abs(side) < 0.25 then side = 0 end
	if not free() then leave(false) clearShown() return end
	if side ~= 0 then
		local way = n:Cross(UP) * (side > 0 and 1 or -1)
		local inner = SCALE.hold(ray, pos, way, 1.7)
		if inner then
			held = inner -- an inner corner: on to the next wall
		elseif not held then
			held = SCALE.hold(ray, pos - n * 2.2 + way * 0.6, -way, 3.4) -- an outer corner: round it
			if held then held.gap = SC.StandOff end
		end
	end
	if up > 0 then
		local top = SCALE.over(ray, pos, -n, half, SC.Edge)
		if top then pullOver(top.to) return end
		local lip = held and SCALE.around(ray, pos, held, half)
		if lip then
			if #lip == 3 then pullOver(lip[3], lip) else wall.lip = lip end
			if state ~= "scale" then return end
		end
	end
	if wall.lip then -- out from under the lip and up its face
		local to = wall.lip[1]
		local d = to - pos
		if d.Magnitude < 0.4 then table.remove(wall.lip, 1) if not wall.lip[1] then wall.lip = nil end end
		if up <= 0 or now - (wall.lipAt or now) > 1.5 then wall.lip = nil end
		wall.lipAt = wall.lip and (wall.lipAt or now) or nil
		if wall.lip then driveVector(unit(d) * SC.Up * 1.3) return end
	end
	if not held or (grounded() and up <= 0 and now - t0 > 0.15) then
		if not held and tryVault(true) then return end
		lastWall, lastWallAt = nil, 0
		leave(false)
		clearShown()
		return
	end
	local turn = 1 - math.exp(-12 * dt)
	wall.normal, wall.part, wall.hold = unit(n:Lerp(held.flat, turn)), held.part, held
	if char:GetAttribute("Winded") then up, side = -SC.Winded / SC.Down, 0 end
	scaleVy = math.min(0, scaleVy + SC.Catch * dt)
	-- a ledge the feelers pass by can still catch the shoulders: no way up for a moment, and the body leans out round it
	local risen = (pos.Y - (wall.y or pos.Y - 1)) / math.max(dt, 1 / 240)
	wall.y = pos.Y
	wall.lean = math.clamp((wall.lean or 0) + (up > 0 and now - t0 > 0.15 and risen < SC.Up * up * 0.35 and 9 or -3) * dt, 0, SC.LeanMost)
	driveVector(SCALE.step(held, up, side, SC.StandOff + wall.lean) + UP * scaleVy)
	face(-wall.normal)
end

-- [WallScale] a body that is wedged is eased to the nearest place it fits. Nobody stays stuck.
local probe, over
local function fits(p)
	if not probe then
		probe = Instance.new("Part")
		probe.Size = Vector3.new(1.7, 4.4, 1.7)
		probe.Anchored, probe.CanCollide, probe.CanQuery, probe.CanTouch, probe.Transparency = true, false, false, false, 1
		over = OverlapParams.new()
		over.FilterType = Enum.RaycastFilterType.Exclude
		over.RespectCanCollide = true
		over.MaxParts = 1
	end
	over.FilterDescendantsInstances = { char, probe }
	probe.CFrame = CFrame.new(p + UP * 0.2)
	probe.Parent = workspace
	local found = workspace:GetPartsInPart(probe, over)
	probe.Parent = nil
	return #found == 0
end
local function stepWedged(dt, now)
	local E = SC.Ease
	local pos = root.Position
	if easing then
		local u = math.min(1, (now - easing.at) / E.Time)
		root.AssemblyLinearVelocity = Vector3.zero
		root.CFrame = root.CFrame.Rotation + easing.from:Lerp(easing.to, u)
		if u >= 1 then easing = nil end
		return
	end
	if next(holders) or hum.SeatPart or root.Anchored or elsewhere() then stillFor = 0 return end
	local onGround = grounded()
	if onGround and now - goodAt > 0.3 and (not good or (good - pos).Magnitude > 2) and not SCALE.shut(ray, pos) then good, goodAt = pos, now end
	if not still or (pos - still).Magnitude > E.Still then still, stillFor = pos, 0 return end
	if (onGround or state == "scale") and (hum.MoveDirection.Magnitude < 0.5 or state == "scale" and hum.MoveDirection:Dot(-wall.normal) < 0.25) then stillFor = 0 return end
	stillFor += dt
	if stillFor < (onGround and E.Push or E.After) then return end
	stillFor = 0
	if onGround and not SCALE.shut(ray, pos) then return end
	local to = SCALE.free(fits, ray, pos, good)
	if to then
		leave(false)
		clearShown()
		easing = { from = pos, to = to, at = now }
	end
end

local function stepSlide(dt, now)
"""),
("	if vault.peak then\n","	if vault.points then -- [WallScale] round a lip: along the corners of the way\n		local left, a = vault.length * u2, vault.from\n		local p = vault.to\n		for _, b in ipairs(vault.points) do\n			local d = (b - a).Magnitude\n			if left <= d then p = a:Lerp(b, left / math.max(d, 1e-3)) break end\n			left -= d\n			a = b\n		end\n		driveVector((p - root.Position) / math.max(dt, 1 / 240))\n		face(vault.dir)\n		return\n	elseif vault.late then -- [WallScale] up first, then in\n		y = vault.from.Y + (vault.to.Y - vault.from.Y) * smooth(u2 / 0.7)\n	elseif vault.peak then\n"),
("	local target = Vector3.new(\n		vault.from.X + (vault.to.X - vault.from.X) * u2,\n		y,\n		vault.from.Z + (vault.to.Z - vault.from.Z) * u2)\n","	local ux = vault.late and smooth((u2 - 0.3) / 0.7) or u2 -- [WallScale]\n	local target = Vector3.new(\n		vault.from.X + (vault.to.X - vault.from.X) * ux,\n		y,\n		vault.from.Z + (vault.to.Z - vault.from.Z) * ux)\n"),
("			if tryVault(false) then return end\n		end\n","""			if tryVault(false) then return end
		elseif isGrounded and hum.MoveDirection.Magnitude > 0.5 and flat(vel).Magnitude < SC.Mantle.Slow and not char:GetAttribute("Stance") then
			-- [WallScale] walked into a low edge: step or climb onto it, no sprint needed
			blockedFor += dt
			if blockedFor > SC.Mantle.After and tryVault(false) then blockedFor = 0 return end
		end
		if not isGrounded or flat(vel).Magnitude >= SC.Mantle.Slow then blockedFor = 0 end
"""),
("	elseif state == \"climb\" then stepClimb(dt, now)\n","	elseif state == \"climb\" then stepClimb(dt, now)\n	elseif state == \"scale\" then stepScale(dt, now) -- [WallScale]\n"),
("	stepFree(dt, now)\n	if shown","	stepFree(dt, now)\n	stepWedged(dt, now) -- [WallScale]\n	if shown"),
]
if __name__=='__main__':
    t=open(S+'PK.lua').read()
    for a,b in PK: t=sub(t,a,b)
    open(S+'PK2.lua','w').write(t)
    t=open(S+'PC.lua').read()
    for a,b in PC: t=sub(t,a,b)
    open(S+'PC2.lua','w').write(t)
