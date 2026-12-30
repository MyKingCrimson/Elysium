-- The rule "too steep to stand" the way the game asks it: ShipClient.carry, DeckStand.slip, DeckStand.frame, on a storm cutter in a gale. Run with water.py; prints checks.
local SEA, SIMS, DK = require({ __mod = "Sea" }), require({ __mod = "ShipSim" }), require({ __mod = "ShipDeck" })
SEA.setClock(0, 1) SEA.setRough(1.4, 1.4, 0, 1)
local sea = { height = function(x, z, t) return (SEA.height(x, z, t)) end, ground = function() return -500 end }
local HULL, A, SPEED, X0, Z0, T0, EARLY = "StormCutter", 3.82, 26, -14848, 1792, 58, 12
local c, n = math.cos(A), math.sin(A)
task = task or { spawn = function(f) f() end }
local info: any = {}
MODS["Ships"], MODS["Ships.ShipClient"], MODS["Ships.ShipSim"] = function() return {} end, function() return { deck = function() return info end } end, function() return SIMS end
MODS["QualityService"] = MODS["QualityService"] or function() return {} end
RaycastParams = RaycastParams or { new = function() return {} end }
Enum = setmetatable({ RaycastFilterType = { Exclude = 1 } }, { __index = Enum })
local RS = game:GetService("ReplicatedStorage")
local rule = {}
RS.GetAttribute = function(_, k) return rule[k] end
local STAND = require({ __mod = "DeckStand" })
local wall = nil -- something solid from this far out to either side (ship space), or nothing
workspace = {}
local pose
workspace.Raycast = function(_, from, way)
	local x, _, z = SIMS.toShip(pose, from.X + way.X, from.Y + way.Y, from.Z + way.Z)
	return wall and math.abs(x) > wall and { Position = from } or nil
end
local function run(name, o)
	rule, wall = o.rule or {}, o.wall
	local s = SIMS.new(HULL, X0 - c * SPEED * EARLY, Z0 + n * SPEED * EARLY, A + math.pi * 1.5, T0 - EARLY)
	s.y = SEA.height(s.x, s.z, s.t)
	pose = s
	local root = { CFrame = CFrame.identity, AssemblyLinearVelocity = Vector3.zero }
	local char = { GetAttribute = function(_, k) return o.attributes and o.attributes[k] end, FindFirstChild = function() return root end }
	game:GetService("Players").LocalPlayer = { Character = char }
	local px, pz, floor = o.x or 1.5, o.z or -5.6, DK.floors(HULL)[1]
	local slid, most, far, jump, starts, was, held = 0, 0, 0, 0, 0, false, 0
	for i = 1, (EARLY + 13) * o.fps do
		local dt = 1 / o.fps
		for _ = 1, 120 / o.fps do SIMS.step(s, { sail = 1, rudder = 0, brace = false }, sea, { x = c, z = -n, strength = 0.5 }, 1 / 120) end
		if i > (EARLY - 2) * o.fps then
			info = { hull = HULL, pose = s, brace = o.brace == true, wet = 0, slope = DK.felt(HULL, s, sea) }
			local dx, dz = STAND.slip(char, o.free ~= false, DK.floors(HULL), dt)
			px, pz = px + dx, pz + dz
			local v = math.sqrt(dx * dx + dz * dz) / dt
			slid += v * dt most = math.max(most, v) far = math.max(far, math.abs(px))
			root.CFrame = CFrame.new(SIMS.toWorld(s, px, floor.y + 3, pz)) * CFrame.Angles(0, s.yaw + 0.4, 0)
			root.Position = root.CFrame.Position
			STAND.frame(char, root, 3, o.air ~= true, dt)
			local on = STAND.legs(char).sliding
			if on and not was then starts += 1 end
			was = on
			held = math.max(held, STAND.legs(char).steepFor)
		end
	end
	print(string.format("%-28s slid %5.1f studs in %d goes, fastest %4.1f, furthest out %.2f, ends at %.1f %.1f", name, slid, starts, most, far, px, pz))
	return slid, starts, most, far
end
local function check(ok, what) print(ok and "  ok   " or "  FAIL ", what) if not ok then FAILED = true end end
local free, goes, most, far = run("standing free", { fps = 60 })
check(goes > 0 and free > 2 and most <= 13.01, "slides, and never faster than the rule says")
check(far <= 7.73 - 0.9 + 0.01, "the rail catches")
local slow = run("the same at 30 fps", { fps = 30 })
check(math.abs(slow - free) < 0.35 * free, "about as far at half the pictures")
check(run("switched off", { fps = 60, rule = { DeckSlide = false } }) == 0, "the switch holds")
check(run("bracing", { fps = 60, brace = true }) == 0, "bracing holds")
check(run("at a post", { fps = 60, free = false }) == 0, "a post holds")
check(run("in the air", { fps = 60, air = true }) == 0, "nobody slides in a jump")
check(run("in a parkour move", { fps = 60, attributes = { Parkour = "vault" } }) == 0, "nor in a parkour move")
local _, _, _, out = run("a cabin in the way", { fps = 60, wall = 3.5, x = 1.5 })
check(out < 3.5, "a wall stops")
print(FAILED and "slip FAILED" or "slip ok")
