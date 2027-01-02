-- Elysium: Ringbearers — weapon debug visualiser (client)
-- ModuleScript in ReplicatedStorage, named "WeaponDebug". CombatClient calls
-- it every frame while it is switched on (F6).
--
-- For every armed character it draws, on the real weapon in the real hand:
--   the striking length          white line along the blade
--   the edge direction           green arrow from the blade while the edge leads the
--                                motion within AnimConfig.Audit.EdgeTolerance, red when it does not
--   the tip path                 dots where the point has been (yellow during
--                                active frames, grey otherwise); for a thrust
--                                the dots turn red when the point strays from its path
-- and prints the worst error of each attack once it ends.
-- D.box(from, to, radius): the box the SERVER swept in this frame, red, for a third of a second. The server sends it only to
-- players with the attribute HitboxView (F2, Tools), whether F6 is on or not.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))

local D = { enabled = false }

local folder
local state = setmetatable({}, { __mode = "k" }) -- [char] = { blade, arrow, lastTip, worst, move }

local function part(color, shape)
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "WeaponDebug"
		folder.Parent = workspace
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = color
	if shape then p.Shape = shape end
	p.Parent = folder
	return p
end

local function line(p, a, b, thick)
	local len = (b - a).Magnitude
	if len < 1e-3 then return end
	p.Size = Vector3.new(thick, thick, len)
	p.CFrame = CFrame.lookAt((a + b) / 2, b)
end

local GREEN, RED, WHITE = Color3.fromRGB(70, 255, 110), Color3.fromRGB(255, 60, 60), Color3.fromRGB(240, 240, 240)
local YELLOW, GREY = Color3.fromRGB(255, 220, 70), Color3.fromRGB(150, 150, 160)

local function angle(a, b)
	if a.Magnitude < 1e-4 or b.Magnitude < 1e-4 then return 0 end
	return math.deg(math.acos(math.clamp(a.Unit:Dot(b.Unit), -1, 1)))
end

-- char: character; wdef: WeaponData entry; clip, frame, move: the attack playing (or nil)
function D.step(char, wdef, clip, frame, move)
	local s = state[char]
	local model = char:FindFirstChild((move and move.src == "L") and "OffHandWeapon" or "EquippedWeapon")
	local grip = model and (model.PrimaryPart or model:FindFirstChild("Grip"))
	if not (grip and wdef) then
		if s then
			s.blade:Destroy()
			s.arrow:Destroy()
			state[char] = nil
		end
		return
	end
	if not s then
		s = { blade = part(WHITE), arrow = part(GREEN), worst = 0 }
		state[char] = s
	end
	local cf = grip.CFrame
	local reach = wdef.Reach or 3
	local butt = move and move.src == "Butt"
	local tip = cf.Position + cf.UpVector * (butt and -(wdef.Butt or 1) or reach)
	local base = cf.Position + cf.UpVector * (butt and 0 or move and move.src == "Both" and -(wdef.Butt or 1) or reach * (wdef.StrikeFrom or 0.2))
	local edge = cf:VectorToWorldSpace(wdef.Edge or Vector3.new(0, 0, -1))
	if wdef.StrikeSide and not butt and not (move and move.src) then base, tip = base + edge * wdef.StrikeSide[1], tip + edge * wdef.StrikeSide[2] end
	line(s.blade, base, tip, 0.04)

	local active = clip and frame and frame >= clip.marks.HitStart and frame <= clip.marks.HitEnd
	local vel = s.lastTip and (tip - s.lastTip) or Vector3.zero
	-- the body's own travel is not part of the cut
	local root = char:FindFirstChild("HumanoidRootPart")
	if root and s.lastRoot then vel -= (root.Position - s.lastRoot) end
	local err = 0
	local kind = clip and clip.type or "slash"
	if vel.Magnitude > 0.03 then
		if kind == "thrust" then
			err = angle(butt and -cf.UpVector or cf.UpVector, vel)
		elseif wdef.EdgeMode ~= "blunt" and wdef.EdgeMode ~= "point" and not butt then
			-- only the motion across the blade counts
			local across = vel - cf.UpVector * vel:Dot(cf.UpVector)
			err = angle(edge, across)
			if wdef.EdgeMode == "double" and err > 90 then err = 180 - err end
		end
	end
	local tol = kind == "thrust" and CFG.Audit.ThrustTolerance or CFG.Audit.EdgeTolerance
	local ok = err <= tol
	local mid = base:Lerp(tip, 0.6)
	s.arrow.Color = ok and GREEN or RED
	line(s.arrow, mid, mid + edge * 1.1, 0.07)
	s.arrow.Transparency = (wdef.EdgeMode == "blunt" or wdef.EdgeMode == "point") and 1 or 0

	if s.lastTip and (tip - s.lastTip).Magnitude > 0.05 then
		local dot = part(active and (ok and YELLOW or RED) or GREY, Enum.PartType.Ball)
		local size = active and 0.16 or 0.08
		dot.Size = Vector3.new(size, size, size)
		dot.CFrame = CFrame.new(tip)
		dot.Transparency = active and 0 or 0.5
		Debris:AddItem(dot, active and 2.5 or 0.8)
	end
	if active then
		s.worst = math.max(s.worst, err)
		s.move = move and move.id
		s.kind = kind
	elseif s.move then
		print(("[WeaponDebug] %s %s: worst %s error %.0f deg (limit %d)"):format(char.Name, s.move,
			s.kind == "thrust" and "point" or "edge", s.worst, s.kind == "thrust" and CFG.Audit.ThrustTolerance or CFG.Audit.EdgeTolerance))
		s.move, s.worst = nil, 0
	end
	s.lastTip = tip
	s.lastRoot = root and root.Position
end

local RED_BOX = Color3.fromRGB(230, 45, 40)
function D.box(from, to, radius)
	local wide = math.max(radius, 0.05) * 2
	local rod = part(RED_BOX, Enum.PartType.Cylinder)
	rod.Size = Vector3.new(math.max((to - from).Magnitude, 0.05), wide, wide)
	rod.CFrame = CFrame.lookAt((from + to) / 2, to) * CFrame.Angles(0, math.pi / 2, 0)
	rod.Transparency = 0.45
	Debris:AddItem(rod, 0.33)
end

function D.clear()
	if folder then folder:Destroy() end
	folder = nil
	table.clear(state)
end

return D
