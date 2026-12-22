-- The casting arm in SpellFX (openSigil, cut out by run_check.py): the frame the seal hangs on, and the arm's rise and fall.
local fails = 0
local function check(ok, what) if not ok then fails += 1 print("FAIL " .. what) end end
local clock = 0
local os = { clock = function() return clock end }
local V = {}
V.__index = function(v, k) if k == "Magnitude" then return math.sqrt(v:Dot(v)) elseif k == "Unit" then return v / v.Magnitude end return V[k] end
local function vec(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V) end
V.__add = function(a, b) return vec(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
V.__sub = function(a, b) return vec(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
V.__mul = function(a, b) return vec(a.X * b, a.Y * b, a.Z * b) end
V.__div = function(a, b) return vec(a.X / b, a.Y / b, a.Z / b) end
function V.Dot(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
function V.Cross(a, b) return vec(a.Y * b.Z - a.Z * b.Y, a.Z * b.X - a.X * b.Z, a.X * b.Y - a.Y * b.X) end
local Vector3, Vector2 = { new = vec }, { new = function(x, y) return vec(x, y, 0) end }
local C = {}
C.__index = function(c, k) if k == "LookVector" then return c.Back * -1 end return C[k] end
local function matrix(p, x, y, z) return setmetatable({ Position = p, RightVector = x, UpVector = y, Back = z }, C) end
local function turn(c, v) return c.RightVector * v.X + c.UpVector * v.Y + c.Back * v.Z end
C.__mul = function(a, b)
	if getmetatable(b) == V then return a.Position + turn(a, b) end
	return matrix(a.Position + turn(a, b.Position), turn(a, b.RightVector), turn(a, b.UpVector), turn(a, b.Back))
end
local CFrame = { new = function(x, y, z) return matrix(if type(x) == "table" then x else vec(x, y, z), vec(1, 0, 0), vec(0, 1, 0), vec(0, 0, 1)) end, fromMatrix = matrix }
function CFrame.Angles(x, y, z)
	local cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
	local rx = matrix(vec(), vec(1, 0, 0), vec(0, cx, sx), vec(0, -sx, cx))
	local ry = matrix(vec(), vec(cy, 0, -sy), vec(0, 1, 0), vec(sy, 0, cy))
	return rx * ry * matrix(vec(), vec(cz, sz, 0), vec(-sz, cz, 0), vec(0, 0, 1))
end
local Color3 = { fromRGB = function() return {} end, new = function() return {} end }
local Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, v) return v end }) end })
--@DATA
local CFG = SpellData.Fx
local layers, seen, moves = {}, nil, {}
local Layers = { get = function(c) layers[c] = layers[c] or {} return layers[c] end, move = function(c, owner, add, drop)
	moves[c] = moves[c] or {}
	moves[c][owner] = add and { add = add, drop = drop } or nil
	for _, v in add or {} do for i = 1, 3 do assert(v[i] == v[i] and math.abs(v[i]) < 60, "odd angle") end end
end }
local active, charges, sigils = {}, {}, {}
local function level() return 3 end
local function fxFolder() return nil end
local function tooFar() return false end
local function rootOf(c) return c.root end
local function run(effect) table.insert(active, effect) end
local function finishEffect(effect) table.remove(active, table.find(active, effect)) effect.cleanup() end
local SigilFX = { new = function(_, options)
	seen = options
	local released, broken
	return { update = function() return options.at() ~= nil end, ended = function() return released, broken end, cleanup = function() end,
		release = function(now) released, broken = now, now end, crumble = function(now) broken = now end }
end }
--@ARM
local function body(broken, facing)
	local root = { CFrame = CFrame.new(3, 5, -2) * CFrame.Angles(0, facing, 0), Position = vec(3, 5, -2), AssemblyLinearVelocity = vec(), Parent = true, IsA = function() return true end }
	local kids = {}
	for side, sign in { Left = -1, Right = 1 } do
		-- shoulder turned as WeaponAnims.rotation turns it
		local pose = MendBody.caster(0.5, side == "Right")
		local a = pose[if side == "Left" then "LS" else "RS"]
		local shoulder = root.CFrame * CFrame.new(1.5 * sign, 0.6, 0) * CFrame.Angles(0, math.rad(a[2]), 0) * CFrame.Angles(math.rad(a[1]), 0, 0) * CFrame.Angles(0, 0, math.rad(a[3]))
		kids[side .. "UpperArm"] = { CFrame = shoulder * CFrame.new(0, -0.6, 0), Size = vec(1, 1.2, 1), Parent = true, IsA = root.IsA }
		kids[side .. "Hand"] = { CFrame = shoulder * CFrame.new(0, -1.85, 0), Size = vec(1, 0.3, 1), Parent = true, IsA = root.IsA }
	end
	return { root = root, Parent = true, GetAttribute = function(_, k) return k == "LimbBroken_LeftArm" and broken end, FindFirstChild = function(_, n) return kids[n] end, FindFirstChildOfClass = function() return { Sit = false, SeatPart = nil } end }
end
for _, facing in { 0, 1, 2.5, -1.7 } do
	for _, broken in { false, true } do
		local char = body(broken, facing)
		openSigil(char, 0.9, "Mend")
		local at, face = seen.at(), char.root.CFrame
		check(math.abs(seen.reach - 2) < 0.01 and math.abs(seen.wide - 1.414) < 0.01, "arm measured")
		for _, pair in { { at.RightVector, at.UpVector, at.Back }, { at.UpVector, at.Back, at.RightVector } } do
			check((pair[1]:Cross(pair[2]) - pair[3]).Magnitude < 1e-6, "a true right-handed frame")
		end
		local look = at.LookVector
		check(look:Dot(face.LookVector) > 0.7, "the arm points ahead")
		check(seen.out == (if broken then 1 else -1), "the outer side")
		local aside = look:Dot(face.RightVector) * seen.out
		check(aside > 0.1 and aside < 0.6, "and off to its own side, clear of the face " .. aside)
		check(look.Y > 0.3 and look.Y < 0.65, "and up " .. look.Y)
		check(at.UpVector.Y > 0.7, "the seal stands upright")
	end
end
local ARM = CFG.Sigil.Arm
local function play(char, effect, seconds) local most = 0 for _ = 1, math.ceil(seconds * 60) do clock += 1 / 60 effect.update(clock) most = math.max(most, layers[char] and layers[char].castW or 0) end return most end
active = {}
local char = body(false, 0)
local first = openSigil(char, 0.9, "Mend")
play(char, active[1], 0.5)
check(layers[char].castW == 1 and layers[char].cast.LS ~= nil and layers[char].cast.RS == nil, "the left arm is up")
first.release(clock)
play(char, active[1], 0.7)
check(layers[char].castW > 0.99, "it stays up while the seal goes")
check(next(moves[char]) ~= nil, "the free arm and the hips move with it")
charges[char], sigils[char] = nil, nil
local second = openSigil(char, 0.9, "Mend") -- cast again at once: the newest has the arm
play(char, active[1], 0.1)
check(layers[char].castW > 0.99, "the older cast lets go of it")
finishEffect(active[1])
check(layers[char].cast ~= nil, "and does not clear the newer one's pose")
play(char, active[1], 0.1)
second.crumble(clock)
play(char, active[1], ARM.Drop + 0.02)
check(layers[char].castW == 0, "a broken cast drops the arm")
finishEffect(active[1])
check(layers[char].cast == nil and layers[char].castW == 0 and next(moves[char]) == nil, "nothing left on the body")
local late = openSigil(char, 0, "Mend") -- seen only from its release
late.release(clock)
play(char, active[1], 1 / 60)
check(layers[char].castW < 0.6, "a late cast raises the arm, it does not snap up")
play(char, active[1], 0.3)
check(layers[char].castW > 0.99, "and reaches it")
play(char, active[1], 1.6)
check(layers[char].castW < 0.01, "the body is back at rest")
local friend = body(false, 0)
moveHealed(friend, clock)
local heal = active[#active]
play(friend, heal, 0.5)
check(math.abs(moves[friend][heal].add.W[1]) > 5, "the healed player breathes in")
check(play(friend, heal, 1.5) ~= nil and heal.update(clock) == false, "and it ends")
print(if fails == 0 then "arm check: 0 failures" else fails .. " failures")
