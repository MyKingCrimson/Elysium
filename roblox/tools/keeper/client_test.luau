-- Runs KeeperClient itself on stand-in bodies: poses, the three details, the sleeper, hits, hit-stop, distance, streaming, clean-up.
-- python3 run.py LUAU RIG.json client
local ANIM, LAYERS, KM = require({ __mod = "WeaponAnims" }), require({ __mod = "CharacterLayers" }), require({ __mod = "KeeperMotion" })
local T, level, sounds, live = 0, 3, 0, 0
os = { clock = function() return T end }
local function signal()
	local s = { fns = {} }
	function s:Connect(f)
		local c = {}
		s.fns[c] = f
		live += 1
		function c:Disconnect() if s.fns[c] then s.fns[c] = nil live -= 1 end end
		return c
	end
	function s:Fire(...) for _, f in table.clone(s.fns) do f(...) end end
	return s
end
local I = {}
local KIND = { BasePart = { Part = true, MeshPart = true } }
local function new(class, name, parent, props)
	local o = { ClassName = class, Name = name or class, kids = {}, attrs = {}, DescendantAdded = signal(), DescendantRemoving = signal() }
	setmetatable(o, { __index = function(t, k)
		if k == "Position" then return t.CFrame.Position end
		if k == "WorldCFrame" then return t.Parent.CFrame * t.rest end
		return I[k]
	end, __newindex = function(t, k, v) if k == "Parent" and v then I.put(t, v) else rawset(t, k, v) end end })
	for k, v in props or {} do o[k] = v end
	if parent then I.put(o, parent) end
	return o
end
function I.put(o, parent)
	rawset(o, "Parent", parent)
	table.insert(parent.kids, o)
	local a = parent
	while a do a.DescendantAdded:Fire(o) a = rawget(a, "Parent") end
end
function I.take(o) -- streamed out
	local a = rawget(o, "Parent")
	while a do a.DescendantRemoving:Fire(o) a = rawget(a, "Parent") end
	table.remove(o.Parent.kids, table.find(o.Parent.kids, o))
	o.Parent = nil
end
function I.Destroy(o) if rawget(o, "Parent") then I.take(o) end o.dead = true end
function I.IsA(o, c) return o.ClassName == c or KIND[c] ~= nil and KIND[c][o.ClassName] == true end
function I.FindFirstChild(o, n) for _, k in o.kids do if k.Name == n then return k end end return nil end
I.WaitForChild = I.FindFirstChild
function I.FindFirstAncestorOfClass(o, c) local a = rawget(o, "Parent") while a and a.ClassName ~= c do a = rawget(a, "Parent") end return a end
function I.FindFirstAncestorWhichIsA(o, c) local a = rawget(o, "Parent") while a and not a:IsA(c) do a = rawget(a, "Parent") end return a end
function I.IsDescendantOf(o, x) local a = rawget(o, "Parent") while a and a ~= x do a = rawget(a, "Parent") end return a == x end
function I.GetDescendants(o) local r = {} local function walk(x) for _, k in x.kids do table.insert(r, k) walk(k) end end walk(o) return r end
function I.GetAttribute(o, n) return o.attrs[n] end
function I.Play() sounds += 1 end

local world = new("Workspace")
world.CurrentCamera = { CFrame = CFrame.new(0, 5, 20) }
workspace = world
Instance = { new = function(c) return new(c) end }
Color3.new = function() return Color3.fromRGB(0, 0, 0) end
local tagged, added, removed, frame, remote = {}, signal(), signal(), signal(), signal()
local me = { Character = nil }
local services = {
	CollectionService = { GetTagged = function() return tagged end, GetInstanceAddedSignal = function() return added end, GetInstanceRemovedSignal = function() return removed end },
	Players = { GetPlayers = function() return { me } end },
	RunService = { PreAnimation = frame },
	ReplicatedStorage = { WaitForChild = function(_, n) return n == "CombatRemote" and { OnClientEvent = remote } or { __mod = n } end },
}
game = { GetService = function(_, n) return services[n] end }
task = { spawn = function(f, ...) f(...) end }
MODS.QualityService = function() return { GetLevel = function() return level end } end
CACHE.ElysiumTheme = { Color = { Tide = Color3.fromRGB(143, 176, 214) } }
MODS.AnimConfig = nil CACHE.AnimConfig = { Sounds = { SwingHeavy = { id = "x", volume = 1, speed = 1 } } }
CACHE.CreatureEyeLights = { new = function() return {} end, draw = function() end, drop = function() end } -- tested in tools/creatures

local solve = {}
local function keeper(x, z)
	local b = Body.new(nil)
	b.root.CFrame = CFrame.new(x, 3, z)
	b:solve()
	local rig = new("Model", "Sleeper")
	local root = new("Part", "HumanoidRootPart", rig, { CFrame = b.root.CFrame, AssemblyLinearVelocity = Vector3.zero })
	for _, key in Body.ORDER do
		local def = ANIM.Joints[key]
		local part = new("MeshPart", def[1], rig, { CFrame = b.parts[key].CFrame })
		new("Motor6D", def[2], part, { C0 = b.joints[key].C0, C1 = b.joints[key].C1, Transform = CFrame.identity })
	end
	local m = new("Model", "FieldKeeper", rig)
	m.attrs.MidFrom, m.attrs.FarFrom = 45, 90
	for _, detail in { "Near", "Mid", "Far" } do
		for _, kind in { "Body", "Head" } do
			local mesh = new("MeshPart", "FieldKeeper_" .. kind .. (detail == "Near" and "" or detail), m, { Color = Color3.fromRGB(200, 200, 200), Transparency = detail == "Near" and 0 or 1, CFrame = root.CFrame })
			mesh.attrs.Detail = detail
			for name, part in require({ __mod = "KeeperRig" }).Parts do
				local own = (part.eye or part.light or part.open) ~= nil
				if own == (kind == "Head") or name == "Head" then new("Bone", name, mesh, { Transform = CFrame.identity }) end
			end
		end
	end
	table.insert(solve, function() -- the parts follow the joints, as Roblox does after the scripts
		for _, key in Body.ORDER do b.joints[key].Transform = rig:FindFirstChild(ANIM.Joints[key][1]):FindFirstChild(ANIM.Joints[key][2]).Transform end
		b:solve()
		for _, key in Body.ORDER do rig:FindFirstChild(ANIM.Joints[key][1]).CFrame = b.parts[key].CFrame end
	end)
	rig.attrs.KeeperState = "still"
	I.put(rig, world)
	table.insert(tagged, m)
	return rig, m, root
end
local function run(seconds)
	for _ = 1, math.floor(seconds * 60 + 0.5) do T += 1 / 60 frame:Fire(1 / 60) for _, f in solve do f() end end
end
local function motor(m, name, detail) return m:FindFirstChild("FieldKeeper_Body" .. (detail or "")):FindFirstChild(name) end
local function moved(m, name, seconds, detail) -- how many of the frames changed this piece
	local n, was = 0, motor(m, name, detail).Transform
	for _ = 1, seconds * 60 do run(1 / 60) local now = motor(m, name, detail).Transform if now ~= was then n += 1 was = now end end
	return n
end

local rig, m, root = keeper(0, 0)
MODS.KeeperClient(nil)
local base = live
me.Character = new("Model", "Me", world) new("Part", "Head", me.Character, { CFrame = CFrame.new(2, 5, -8) })
run(1)
assert(moved(m, "Neck", 1) > 50, "close by: every frame")
-- the swallow
local most, under = 0, 0
for _ = 1, 900 do
	run(1 / 60)
	local r, u = motor(m, "Swell5Right").Transform, motor(m, "Swell5Under").Transform
	most, under = math.max(most, math.abs(r.X)), math.max(under, u.Position.Magnitude)
end
assert(most > 0.1 and under > 0.2, "swell")
-- the sleeper: posed here only while CombatClient does not
local neck = rig:FindFirstChild("Head"):FindFirstChild("Neck")
local shoulder = rig:FindFirstChild("RightUpperArm"):FindFirstChild("RightShoulder")
assert(shoulder.Transform ~= CFrame.identity, "sleeper posed by this script")
local s = LAYERS.peek(rig)
local held = LAYERS.apply(rig, "RS", shoulder, CFrame.identity)
assert(held ~= CFrame.identity and s.puppet.seen == T)
shoulder.Transform = CFrame.identity run(0.1)
assert(shoulder.Transform == CFrame.identity, "CombatClient drives it: hands off")
-- walking while it fights gives the legs back
rig.attrs.KeeperState = "fighting" root.AssemblyLinearVelocity = Vector3.new(0, 0, -8) run(1)
assert(s.puppet.legs < 0.01) root.AssemblyLinearVelocity = Vector3.zero run(1) assert(s.puppet.legs > 0.99)
-- every attack: the arm on screen is where the server counts it
local function tip(side)
	local at, up = root.CFrame, nil
	local parts = require({ __mod = "KeeperRig" }).Parts
	local chain, name = {}, "Arm" .. side .. "7"
	while name do table.insert(chain, 1, name) name = parts[name].parent end
	for _, n in chain do
		at = at * CFrame.new(up and parts[n].pivot - parts[up].pivot or parts[n].pivot) * motor(m, n).Transform
		up = n
	end
	return at.Position
end
local probe = KM.new(require({ __mod = "KeeperRig" }).Parts)
for _, id in { "Lash", "Sweep", "Embrace" } do
	local move, off = KM.Moves[id], 0
	remote:Fire("Swing", rig, "KeeperTendrils", "Light", 1, 0, 0, { creature = id, rate = 1 })
	local t0, before = T, sounds
	while (T - t0) * 60 < move.hit[2] - 0.5 do
		run(1 / 60)
		local at = (T - t0) * 60
		if at >= move.hit[1] then
			local line = KM.reach(probe, id, at)[1]
			local d = math.min((tip("Right") - root.CFrame * line[7]).Magnitude, (tip("Left") - root.CFrame * line[7]).Magnitude)
			off = math.max(off, d)
		end
	end
	assert(sounds == before + 1, "one swing sound") print(string.format("%s: tip on screen within %.2f studs of the server's", id, off)) assert(off < 0.8) -- half a frame of the fastest tip
	run(3)
end
-- a blow that lands stops the striking arm for its frames, then it goes on where it was
do
	remote:Fire("Swing", rig, "", "", 1, 0, 0, { creature = "Embrace", rate = 1 }) run(75 / 60)
	local function step() local p0 = tip("Right") run(1 / 60) return (tip("Right") - p0).Magnitude end
	local before = step()
	remote:Fire("Hit", me.Character, rig, "Torso", "Heavy", false, { stop = 6 })
	run(1 / 60) local still = 0
	for _ = 1, 4 do still = math.max(still, step()) end
	run(2 / 60) local after = step()
	print(string.format("hit-stop: %.2f studs a frame before, %.2f during, %.2f after", before, still, after))
	assert(still < 0.1 and before > 0.3) run(3)
end
-- cut short, struck, unknown move, unknown body
remote:Fire("Swing", rig, "", "", 1, 0, 0, { creature = "Lash", rate = 1 }) run(0.4) remote:Fire("SwingCancel", rig, "hit") remote:Fire("React", rig, "stagger", 0.5) run(1)
remote:Fire("Swing", rig, "", "", 1, 0, 0, { creature = "Nonsense" }) remote:Fire("Swing", me.Character, "", "", 1) remote:Fire("Dash", rig) run(0.1)
-- rates: lower quality, far, out of view, very far
level = 0 local slow = moved(m, "Neck", 2) level = 3
local far, fm = keeper(0, -80) added:Fire(fm)
local gone, gm = keeper(0, -200) added:Fire(gm)
local behind, bm = keeper(0, 60) added:Fire(bm)
local a, b, c = moved(fm, "Neck", 2, "Far"), moved(gm, "Neck", 1), moved(bm, "Neck", 1)
print(string.format("updates a second: near on Lowest %d, at 100 studs %d, at 220 studs %d, behind the camera %d", slow / 2, a / 2, b, c))
assert(slow / 2 <= 31 and a / 2 <= 21 and a / 2 >= 15 and b == 0 and c == 0)
-- only the set for the distance shows and moves; both meshes of it share the head
local function shows(m) local r = {} for _, d in { "", "Mid", "Far" } do if m:FindFirstChild("FieldKeeper_Body" .. d).Transparency < 1 then table.insert(r, d) end end return table.concat(r, "+") end
assert(shows(m) == "" and m:FindFirstChild("FieldKeeper_Body").Transparency == 0 and shows(fm) == "Far" and moved(fm, "Neck", 1) == 0, "one set shows")
assert(motor(m, "Head").Transform == m:FindFirstChild("FieldKeeper_Head"):FindFirstChild("Head").Transform, "the head in both meshes")
root.CFrame = CFrame.new(0, 3, -30) run(0.2) assert(shows(m) == "Mid") -- 50 studs from the camera
root.CFrame = CFrame.new(0, 3, -22) run(0.2) assert(shows(m) == "Mid", "no flicker at the border")
root.CFrame = CFrame.new(0, 3, 0) run(0.2) assert(shows(m) == "" and m:FindFirstChild("FieldKeeper_HeadMid").Transparency == 1)
-- a mesh streams out and comes back: the next one stands in
local mesh = fm:FindFirstChild("FieldKeeper_BodyFar") mesh:take() for _, k in mesh.kids do fm.DescendantRemoving:Fire(k) end run(0.5) assert(fm:FindFirstChild("FieldKeeper_BodyMid").Transparency == 0)
I.put(mesh, fm) for _, k in mesh.kids do fm.DescendantAdded:Fire(k) end run(0.5) assert(shows(fm) == "Far" and moved(fm, "Neck", 1, "Far") > 10)
-- letting go: dark, the lights in its eyes one by one, then gone
rig.attrs.KeeperState = "letting_go" run(7.7)
local skin, head = m:FindFirstChild("FieldKeeper_Body"), m:FindFirstChild("FieldKeeper_Head")
local function lights() local n = 0 for k = 1, 5 do if head:FindFirstChild("Light" .. k).Transform.Position.Magnitude > 1e-3 then n += 1 end end return n end
local rim = root:FindFirstChild("KeeperRim")
assert(skin.Color.r > 5 and skin.Color.r < 40 and rim and rim:FindFirstChild("PointLight").Brightness > 4 and rim.CFrame.Z > 9, "dark with a rim of light behind it")
run(0.4) assert(lights() > 0 and lights() < 5, "the lights go out one by one")
run(KM.ReleaseSeconds - 8)
assert(skin.Transparency == 1 and head.Transparency == 1 and lights() == 0 and root:FindFirstChild("KeeperRim") == nil and rim.dead, "gone, and the light behind it")
rig.attrs.KeeperState = "still" run(1) assert(head.Transparency == 0, "back")
-- everything is given back
for _, pair in { { rig, m }, { far, fm }, { gone, gm }, { behind, bm } } do removed:Fire(pair[2]) assert(LAYERS.peek(pair[1]).puppet == nil) end
assert(live == base - 2, "connections left: " .. live - base + 2)
print("client: all pass")
