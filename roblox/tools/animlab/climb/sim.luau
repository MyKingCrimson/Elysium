if not CFrame.lookAt then CFrame.lookAt = function(a, b)
	local z = (a - b).Unit local x = Vector3.yAxis:Cross(z).Unit
	return CFrame.fromMatrix(a, x, z:Cross(x), z)
end end
-- The real ParkourClient in a small world of real collision shapes. WORLD, STARTS, SRC_* are put in front by climb.py
local V3 = Vector3.new
local clockNow = 0
local GRID, CELL = {}, 8
for i, o in ipairs(WORLD) do
	local b = o.b
	for x = math.floor(b[1] / CELL), math.floor(b[4] / CELL) do for z = math.floor(b[3] / CELL), math.floor(b[6] / CELL) do
		local k = x * 100003 + z
		local c = GRID[k] if not c then c = {} GRID[k] = c end
		table.insert(c, o)
	end end
	o.Instance = { FindFirstAncestorOfClass = function() return nil end, n = o.n, never = o.never, Name = o.n, CanCollide = true, Transparency = o.see and 0 or 1, IsA = function(_, c) return c == "BasePart" end }
end
local stamp, mark = 0, {}
local function raycast(from, dir)
	local ox, oy, oz, dx, dy, dz = from.X, from.Y, from.Z, dir.X, dir.Y, dir.Z
	local best, bn, bo = 1, nil, nil
	stamp += 1
	local x0, x1 = math.floor(math.min(ox, ox + dx) / CELL), math.floor(math.max(ox, ox + dx) / CELL)
	local z0, z1 = math.floor(math.min(oz, oz + dz) / CELL), math.floor(math.max(oz, oz + dz) / CELL)
	for x = x0, x1 do for z = z0, z1 do
		for _, o in ipairs(GRID[x * 100003 + z] or {}) do
			if mark[o] ~= stamp then
				mark[o] = stamp
				local t0, t1, ni, p = -1, best, nil, o.p
				for i = 1, #p, 4 do
					local nd = p[i] * dx + p[i + 1] * dy + p[i + 2] * dz
					local h = p[i + 3] - (p[i] * ox + p[i + 1] * oy + p[i + 2] * oz)
					if math.abs(nd) < 1e-9 then if h < 0 then t1 = -2 break end
					else
						local t = h / nd
						if nd < 0 then if t > t0 then t0 = t ni = i end elseif t < t1 then t1 = t end
						if t0 > t1 then break end
					end
				end
				if t0 >= 0 and t0 <= t1 and t0 < best and ni then best, bn, bo = t0, V3(p[ni], p[ni + 1], p[ni + 2]), o end
			end
		end
	end end
	if not bn then return nil end
	return { Position = from + dir * best, Normal = bn, Instance = bo.Instance, Distance = best * dir.Magnitude }
end
-- push a ball out of the solids; returns the strongest up-facing push
local function ball(c, r, out)
	for _, o in ipairs(GRID[math.floor(c.X / CELL) * 100003 + math.floor(c.Z / CELL)] or {}) do
		local b = o.b
		if c.X > b[1] - r and c.X < b[4] + r and c.Y > b[2] - r and c.Y < b[5] + r and c.Z > b[3] - r and c.Z < b[6] + r then
			local p, deep, ni = o.p, -1e9, nil
			for i = 1, #p, 4 do
				local s = p[i] * c.X + p[i + 1] * c.Y + p[i + 2] * c.Z - p[i + 3]
				if s > deep then deep, ni = s, i if s > r then break end end
			end
			if deep < r and ni then
				local n = V3(p[ni], p[ni + 1], p[ni + 2])
				table.insert(out, n)
				c += n * math.min(r - deep, 0.5)
			end
		end
	end
	return c
end
---------------------------------------------------------------- the services the client asks for
local function signal() local s = { f = {} } function s:Connect(f) table.insert(s.f, f) return { Disconnect = function() end } end function s:Wait() end s.Once = s.Connect function s.fire(...) for _, f in ipairs(s.f) do f(...) end end return s end
local root = { Name = "HumanoidRootPart", Parent = true, Position = V3(0, 0, 0), AssemblyLinearVelocity = V3(0, 0, 0), Size = V3(2, 2, 1), Anchored = false, CFrame = CFrame.new(0, 0, 0) }
local rootMeta = {}
local rs = root
root = setmetatable({}, { __index = function(_, k)
	if k == "CFrame" then return rs.CFrame - rs.CFrame.Position + rs.Position end
	return rs[k] end, __newindex = function(_, k, v) if k == "CFrame" then rs.CFrame = v rs.Position = v.Position else rs[k] = v end end })
local attrs = {}
local hum = { Health = 100, WalkSpeed = 16, JumpPower = 50, JumpHeight = 7.2, HipHeight = 2, FloorMaterial = "Plastic", AutoRotate = true, MoveDirection = V3(0, 0, 0), SeatPart = nil }
function hum:GetStateEnabled() return true end
function hum:GetState() return 'Running' end
local jumpAsked = false
function hum:ChangeState(s) if s == "Jumping" then jumpAsked = true end end
hum.Died, hum.StateChanged = signal(), signal()
local char = { Parent = true, Destroying = signal(), AncestryChanged = signal() }
function char:GetAttribute(k) return attrs[k] end
function char:SetAttribute(k, v) attrs[k] = v end
function char:GetAttributeChangedSignal() return signal() end
function char:FindFirstChild() return nil end
function char:WaitForChild(n) return if n == "Humanoid" then hum elseif n == "HumanoidRootPart" then root else nil end
function char:FindFirstChildOfClass() return hum end
function char:GetDescendants() return {} end
function char:GetChildren() return {} end
char.DescendantAdded, char.ChildAdded = signal(), signal()
local player = { Character = char, CharacterAdded = signal(), GetAttribute = function() return nil end, GetAttributeChangedSignal = function() return signal() end, GetMouse = function() return {} end }
local heartbeat, jumpReq = signal(), signal()
local drives = {}
Instance = { new = function(c) local o = { ClassName = c, Enabled = false, Name = c, Destroy = function() end } if c == "LinearVelocity" then table.insert(drives, o) end return o end }
RaycastParams = { new = function() return {} end }
OverlapParams = { new = function() return {} end }
Enum = setmetatable({}, { __index = function(_, e) return setmetatable({}, { __index = function(_, k) if e == "RenderPriority" then return { Value = 200 } end return if e == "HumanoidStateType" or e == "Material" then k else e .. "." .. k end }) end })
Color3 = { fromRGB = function() return {} end }
NumberSequence = { new = function() return {} end } NumberSequenceKeypoint = NumberSequence ColorSequence = NumberSequence
workspace = setmetatable({ Gravity = 196.2, CurrentCamera = { FieldOfView = 70, CFrame = CFrame.new(0, 0, 0) }, GetAttribute = function() return nil end, GetPartsInPart = function(_, p) local o = {} for _, y in ipairs({ -1.35, 0, 1.35 }) do ball(p.CFrame.Position + Vector3.new(0, y, 0), 0.85, o) end return o end }, { __index = function() return nil end })
function workspace.Raycast(_, a, b) return raycast(a, b) end
local MODS = {}
local function module(name) return { __mod = name } end
local function child(name) return { __mod = name, WaitForChild = function(_, n) return child(n) end, FireServer = function() end, OnClientEvent = signal() } end
local STUB = setmetatable({}, { __index = function(_, k) return function() return nil end end })
function require(m)
	local n = m.__mod
	if MODS[n] ~= nil then return MODS[n] end
	return STUB
end
MODS.ElysiumTheme = { Color = {} }
MODS.ProgressionConfig = { Perks = { Move = { keep = 1, reach = 1, dashes = 1 } } }
game = { GetService = function(_, s)
	if s == "Players" then return { LocalPlayer = player } end
	if s == "RunService" then return { Heartbeat = heartbeat, BindToRenderStep = function() end, UnbindFromRenderStep = function() end, RenderStepped = signal(), PreSimulation = signal() } end
	if s == "UserInputService" then return { JumpRequest = jumpReq, InputBegan = signal(), InputEnded = signal(), IsKeyDown = function() return false end } end
	if s == "CollectionService" then return { HasTag = function(_, i, t) return t == "NoParkour" and i.never == true end } end
	return { WaitForChild = function(_, n) return child(n) end, FindFirstChild = function(_, n) return child(n) end }
end }
task = { spawn = function(f, ...) f(...) end, delay = function() end, wait = function() end, defer = function(f, ...) f(...) end }
os = { clock = function() return clockNow end }
MODS.Parkour = SRC_PARKOUR()
if SRC_SCALE then MODS.WallScale = SRC_SCALE() end
SRC_CLIENT()
player.CharacterAdded.fire(char)
---------------------------------------------------------------- the body
local RADIUS, DT = 1, 1 / 60
local BALLS = { -1.0, 0, 1.0, 1.9 } -- over the root's middle: torso and head; the legs do not collide
local function floorAt(p, reach)
	local best
	for _, o in ipairs({ { 0, 0 }, { .7, 0 }, { -.7, 0 }, { 0, .7 }, { 0, -.7 } }) do
		local h = raycast(p + V3(o[1], 0, o[2]), V3(0, -reach, 0))
		if h and h.Normal.Y > math.cos(math.rad(89)) and (not best or h.Position.Y > best.Position.Y) then best = h end
	end
	return best
end
local cooldown = 0
local function step()
	clockNow += DT
	local v = rs.AssemblyLinearVelocity
	local f = floorAt(rs.Position, 3 + (hum.FloorMaterial ~= "Air" and 0.9 or 0.05))
	local isG = f ~= nil and v.Y < 8 and cooldown <= 0
	cooldown -= DT
	local was = hum.FloorMaterial ~= "Air"
	hum.FloorMaterial = isG and "Plastic" or "Air"
	heartbeat.fire(DT)
	v = rs.AssemblyLinearVelocity
	if jumpAsked and was then v = V3(v.X, 50, v.Z) jumpAsked = false cooldown = 0.15 hum.FloorMaterial = "Air" isG = false end
	jumpAsked = false
	local want = hum.MoveDirection * hum.WalkSpeed
	local d = drives[#drives]
	local vec = d and d.Enabled and string.find(tostring(d.VelocityConstraintMode), "Vector")
	if vec then v = d.VectorVelocity
	else
		local k = isG and 1 or 0.35
		v = V3(v.X + (want.X - v.X) * k, v.Y, v.Z + (want.Z - v.Z) * k)
		if d and d.Enabled then v = V3(d.PlaneVelocity.X, v.Y, d.PlaneVelocity.Y) end
		if isG then v = V3(v.X, math.clamp((f.Position.Y + 3 - rs.Position.Y) * 12, -20, 30), v.Z) else v -= V3(0, 196.2 * DT, 0) end
	end
	if hum.AutoRotate and hum.MoveDirection.Magnitude > .1 then rs.CFrame = CFrame.lookAt(V3(0, 0, 0), hum.MoveDirection) end
	local p = rs.Position + v * DT
	for _ = 1, 3 do
		local push = {}
		for _, y in ipairs(BALLS) do
			local c = p + V3(0, y, 0)
			local q = ball(c, RADIUS, push)
			p += q - c
		end
		if #push == 0 then break end
		for _, n in ipairs(push) do local into = v:Dot(n) if into < 0 then v -= n * into end end
	end
	rs.Position = p
	rs.AssemblyLinearVelocity = v
end
---------------------------------------------------------------- tries
local results = {}
for i, s in ipairs(STARTS) do
	rs.Position = V3(s[1], s[2] + 3, s[3]) rs.AssemblyLinearVelocity = V3(0, 0, 0)
	hum.MoveDirection = V3(0, 0, 0) hum.FloorMaterial = "Plastic"
	local dir = V3(s[4], 0, s[5])
	clockNow += 10
	for _ = 1, 10 do step() end
	hum.MoveDirection = dir
	hum.WalkSpeed = 16
	rs.CFrame = CFrame.lookAt(V3(0, 0, 0), dir)
	local held, lastJump, top, done, y0 = 0, -1, -1e9, nil, s[2]
	local seen, maxStep = {}, 0
	local n = math.floor((s[7] or 9) / DT)
	for k = 1, n do
		local g = hum.FloorMaterial ~= "Air"
		local flat = rs.AssemblyLinearVelocity flat = V3(flat.X, 0, flat.Z).Magnitude
		if g and clockNow - lastJump > 0.5 and (flat < 9 or k > 20 and raycast(rs.Position - V3(0, 1, 0), dir * 3.5)) then
			lastJump = clockNow jumpReq.fire() jumpAsked = true
		end
		-- a player turns square to what they climb
		if k % 10 == 1 then
			local a = raycast(rs.Position - V3(0, 1.2, 0), dir * 5) or raycast(rs.Position + V3(0, 1, 0), dir * 5)
			if a and math.abs(a.Normal.Y) < 0.9 then
				local fl = -V3(a.Normal.X, 0, a.Normal.Z).Unit
				if fl:Dot(dir) > 0.3 then dir = fl hum.MoveDirection = dir end
			end
		end
		local before = rs.Position
		step()
		maxStep = math.max(maxStep, (rs.Position - before).Magnitude)
		if TRACE then local L = rs.CFrame.LookVector print(string.format("TRACK {%.3f,%.3f,%.3f,%.4f,%.4f,%q,%s},", rs.Position.X, rs.Position.Y, rs.Position.Z, L.X, L.Z, tostring(MODS.Parkour.Local.state), tostring(hum.FloorMaterial ~= "Air"))) end
		local st = MODS.Parkour.Local.state if st then seen[st] = (seen[st] or 0) + 1 end
		top = math.max(top, rs.Position.Y - 3)
		if hum.FloorMaterial ~= "Air" and rs.Position.Y - 3 > s[6] - 0.6 then done = k * DT break end
		if TRACE and k % 6 == 0 then print(string.format("%.2f  %.1f %.1f %.1f  v %.1f  %s %s", k * DT, rs.Position.X, rs.Position.Y - 3, rs.Position.Z, rs.AssemblyLinearVelocity.Y, hum.FloorMaterial, tostring(st))) end
	end
	local off = rs.Position - V3(s[1], 0, s[3])
	local past = not done and V3(off.X, 0, off.Z).Magnitude > 13
	local why = ""
	if not done then
		for _, d in ipairs({ { "ahead", dir * 3 }, { "over", V3(0, 4, 0) }, { "under", V3(0, -3.4, 0) } }) do
			local h = raycast(rs.Position, d[2])
			if h then why ..= string.format(" %s %s %.1f n%.2f;", d[1], h.Instance.Name, h.Distance, h.Normal.Y) end
		end
		-- PROBE: the ceiling over each ring out from the wall
		for _, o in ipairs({ 0, 1, 2, 3, 4, 6 }) do
			local h = raycast(rs.Position - dir * o, V3(0, 6, 0))
			why ..= string.format(" +%d:%s", o, h and string.format("%.1f%s", h.Distance, h.Instance.Name:sub(1, 6)) or "-")
		end
		why = string.format("at %.1f %.1f %.1f", rs.Position.X, rs.Position.Y, rs.Position.Z) .. why
	end
	if not done and not past then
		-- now try to get away: every direction for 1.5 s, jumping
		local from, far = rs.Position, 0
		for a = 0, 7 do
			hum.MoveDirection = V3(math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4))
			for k = 1, 90 do
				if k % 40 == 1 then jumpReq.fire() jumpAsked = true end
				step()
				far = math.max(far, (rs.Position - from).Magnitude)
			end
			if far > 8 then break end
		end
		why = (far > 8 and "FREE " or string.format("STUCK%.1f ", far)) .. why
	end
	local q = {} for a, b in pairs(seen) do table.insert(q, a .. ":" .. math.floor(b / 60 * 100) / 100) end
	print(string.format("R\t%d\t%s\t%.1f\t%.1f\t%s\t%.2f\t%s", i, done and string.format("%.1f", done) or past and "past" or "no", top - y0, s[6] - y0, s[8] or "", maxStep, table.concat(q, " ") .. " " .. why))
end

---------------------------------------------------------------- pockets: bodies dropped into tight places
if POCKETS then
	local rnd = Random and Random.new(7) or nil
	math.randomseed(7)
	local x, z, r, yl = POCKETS[1], POCKETS[2], POCKETS[3], POCKETS[4]
	local n, stuck, tries = 0, 0, 0
	while n < 40 and tries < 60000 do
		tries += 1
		local p = V3(x + (math.random() * 2 - 1) * r, 0, z + (math.random() * 2 - 1) * r)
		local top = raycast(V3(p.X, yl + 260, p.Z), V3(0, -400, 0))
		local y = (top and top.Position.Y or yl) - math.random() * 25 + 3
		p = V3(p.X, y, p.Z)
		if y > yl and #workspace:GetPartsInPart({ CFrame = CFrame.new(p) }) == 0 and raycast(p, V3(0, -12, 0)) then
			local shut = 0
			for a = 0, 7 do
				local d = V3(math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4)) * 2.6
				if raycast(p, d) then shut += 1 end
			end
			if shut >= 7 then
				n += 1
				rs.Position = p rs.AssemblyLinearVelocity = V3(0, 0, 0) hum.MoveDirection = V3(0, 0, 0) hum.FloorMaterial = "Air"
				for _ = 1, 60 do step() end
				local from, far = rs.Position, 0
				for a = 0, 7 do
					local dir = V3(math.cos(a * math.pi / 4), 0, math.sin(a * math.pi / 4))
					hum.MoveDirection = dir
					for k = 1, 150 do
						if k % 45 == 1 and hum.FloorMaterial ~= "Air" then jumpReq.fire() jumpAsked = true end
						step()
						far = math.max(far, (rs.Position - from).Magnitude)
					end
					if far > 9 then break end
				end
				if far <= 9 then stuck += 1 print(string.format("POCKET stuck %.1f at %.1f %.1f %.1f", far, from.X, from.Y, from.Z)) end
			end
		end
	end
	print(string.format("POCKETS %d stuck of %d tight places (%d tries)", stuck, n, tries))
end
