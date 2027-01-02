if not CFrame.lookAt then CFrame.lookAt = function(a, b)
	local z = (a - b).Unit local x = Vector3.yAxis:Cross(z).Unit
	return CFrame.fromMatrix(a, x, z:Cross(x), z)
end end
-- A body on the track the real ParkourClient made (TRACK), posed by Locomotion and ScalePose on the real shapes (ray: RAY). Prints frames and the jumps of hands and feet.
local weapon = ARGS[1] ~= "none" and ARGS[1] or nil
Parkour_ = { Local = { state = nil } }
MODS.Parkour = function() return Parkour_ end
local b = Body.new(weapon)
b.char.Destroying = { Once = function() end }
b.char.GetAttribute = function() return nil end
b.char.FindFirstChildOfClass = function() return { Health = 100, GetState = function() return "Freefall" end } end
game = { GetService = function(_, s) if s == "Players" then return { LocalPlayer = { Character = b.char } } end return { WaitForChild = function(_, n) return { __mod = n } end } end }
workspace = { CurrentCamera = { CFrame = CFrame.new(TRACK[1][1], TRACK[1][2], TRACK[1][3]) }, Raycast = function(_, a, d) return RAY(a, d) end }
RaycastParams = { new = function() return {} end }
Enum = setmetatable({}, { __index = function(_, e) return setmetatable({}, { __index = function(_, k) return k end }) end })
local clockNow = 0
os = { clock = function() return clockNow end }
local POSE = MODS.ScalePose()
if b.grip then -- the weld of the weapon, as the server makes it
	local KIN = require({ __mod = "Kinematics" })
	local weld = { Name = "GripWeld", Part0 = b.parts.RW, C0 = KIN.shown(b.wdef, 1), C1 = CFrame.identity, Parent = true }
	b.parts.RW.Parent = b.char
	b.char.kids.EquippedWeapon.PrimaryPart = { CFrame = CFrame.identity }
	b.char.kids.EquippedWeapon.GetBoundingBox = function() return CFrame.new(BOX[1], BOX[2], BOX[3]), Vector3.new(BOX[4], BOX[5], BOX[6]) end
	b.char.kids.EquippedWeapon.FindFirstChild = function(_, n) return n == "GripWeld" and weld or nil end
	local solve = b.solve
	b.solve = function(self) solve(self) self.grip.CFrame = self.parts.RW.CFrame * weld.C0 end
end
local gaps = {}
local out, last, worst, lastP = {}, {}, {}, nil
local o = TRACK[1]
local P0 = Vector3.new(o[1], o[2] - 3, o[3])
b.root.IsA = function() return true end
for f, k in ipairs(TRACK) do
	clockNow = f / 60
	local p = Vector3.new(k[1], k[2], k[3])
	local v = lastP and (p - lastP) * 60 or Vector3.zero
	lastP = p
	b.root.CFrame = CFrame.lookAt(p, p + Vector3.new(k[4], 0, k[5]))
	b.root.Position = p
	b.root.AssemblyLinearVelocity = v
	Parkour_.Local.state = if k[6] ~= "nil" then k[6] else nil
	b.grounded = k[7]
	local pose, drop, w = require({ __mod = "Locomotion" }).update(b.loco, 1 / 60, b.root, k[7], { armed = "none", parkour = Parkour_.Local.state, hold = b.wdef and b.wdef.Carry })
	for key, j in b.joints do
		local a = pose[key] or { 0, 0, 0 }
		j.Transform = require({ __mod = "WeaponAnims" }).toJoint(j, a)
	end
	b:solve()
	workspace.CurrentCamera.CFrame = CFrame.new(p.X, p.Y, p.Z)
	POSE.plant(b.char, b.root, b.joints, 1 / 60, w.stow, b.wdef and b.wdef.Carry)
	b:solve()
	local held = k[6] == "scale" and POSE.probe and POSE.probe(b.char)
	if held then -- how far the hands and feet that should hold are from their holds
		for key, l in held do
			if l.t < 1 then continue end
			local right, hand = key:sub(1, 1) == "R", key:sub(2) == "H"
			local part = b.parts[key:sub(1, 1) .. (hand and "W" or "A")]
			local j = b.joints[key:sub(1, 1) .. (hand and "W" or "A")]
			local at = part.CFrame * j.C1 * (hand and CFrame.new(0, -0.25, 0) or CFrame.identity)
			local d = (at.Position - l.at).Magnitude
			local g = gaps[key] or { 0, 0, 0, 0 } gaps[key] = g
			if ARGS[2] then print(string.format("D %d %s %.2f h %.2f x %.2f z %.2f", f, key, d, l.at.Y - b.root.Position.Y, l.at.X - b.root.Position.X, l.at.Z - b.root.Position.Z)) end
			g[1] += 1 g[2] += d if d > 0.15 then g[3] += 1 end if d > g[4] then g[4] = d end
		end
	end
	if k[6] == "scale" then
		for _, q in { "RW", "LW", "RA", "LA", "W" } do
			local at = b.parts[q].CFrame.Position
			if last[q] then local d = (at - last[q]).Magnitude if d > (worst[q] and worst[q][1] or 0) then worst[q] = { d, f } end end
			last[q] = at
		end
	else last = {} end
	local keep = {}
	for q, part in b.parts do keep[q] = part.CFrame part.CFrame = part.CFrame - P0 end
	if b.grip then local g = b.grip.CFrame b.grip.CFrame = g - P0 table.insert(out, b:record()) b.grip.CFrame = g else table.insert(out, b:record()) end
	for q, part in b.parts do part.CFrame = keep[q] end
end
for q, d in worst do print(string.format("W %s %.2f studs in one frame at %d", q, d[1], d[2])) end
for q, g in gaps do print(string.format("W %s off its hold: mean %.2f, over 0.15 in %d%%, worst %.2f", q, g[2] / g[1], 100 * g[3] / g[1], g[4])) end
print("J" .. "[" .. table.concat(out, ",") .. "]")
