"""python3 test_beast.py LUAU BASE   Runs BeastView on stand-in instances with the real movement and the creature base (BASE = the roblox folder that holds it): dressing, size, coat, alarm, fall, and what one animal costs."""
import pathlib, subprocess, sys, tempfile
H = pathlib.Path(__file__).resolve().parents[1]; B = pathlib.Path(sys.argv[2])
s = (B / "tools/animlab/shim.luau").read_text()
for n, p in dict(MotionMath=B / "src/shared/MotionMath.lua", BoneRig=B / "src/shared/BoneRig.lua", CreatureMeshes=B / "src/shared/CreatureMeshes.lua", BeastMotion=H / "shared/BeastMotion.lua", BirdMotion=H / "shared/BirdMotion.lua", DeerRig=H / "animals/DeerRig.lua", BoarRig=H / "animals/BoarRig.lua", WolfRig=H / "animals/WolfRig.lua", HareRig=H / "animals/HareRig.lua", GrouseRig=H / "animals/GrouseRig.lua", BearRig=H / "animals/BearRig.lua", BeastView=H / "client/BeastView.lua").items():
    s += f'\nMODS["{n}"]=function(script)\n{p.read_text().replace("export type", "type")}\nend\n'
t = (H / "animals/test_animals.py").read_text(); t = t[t.index("local M, meta"):t.index("local count = 0")]                     # the same stand-ins
s += "\n" + t + r'''
MODS.QualityService = function() return { GetLevel = function() return 2 end } end
MODS.CreatureEyeLights = function() return { new = function() return nil end, drop = function() end, draw = function() end } end
Content = { none = 0 }
local function signal() return { Connect = function() return { Disconnect = function() end } end } end
RaycastParams = { new = function() return {} end } Enum.RaycastFilterType = { Exclude = 1 }
CFrame.lookAlong = function(p, d) return CFrame.new(p) * CFrame.Angles(0, math.atan2(-d.X, -d.Z), 0) end
local plain = meta.__index
meta.__index = function(o, k) if k == "Position" then local own = rawget(o, "_") return own.Position or own.CFrame and own.CFrame.Position end return plain(o, k) end
function M.IsA(o, c) return o.ClassName == c or c == "BasePart" and (o.ClassName == "Part" or o.ClassName == "MeshPart") end
function M.FindFirstAncestorWhichIsA(o) local p = o.Parent while p and not M.IsA(p, "BasePart") do p = p.Parent end return p end
function M.WaitForChild(o, n) return M.FindFirstChild(o, n) or { __mod = n } end
function M.Clone(o) local c = new(o.ClassName, o.Name) for k, v in rawget(o, "_") do if k ~= "kids" and k ~= "attrs" and k ~= "Parent" then rawget(c, "_")[k] = v end end for k, v in o.attrs do c.attrs[k] = v end for _, k in o.kids do M.Clone(k).Parent = c end return c end
function M.ScaleTo(o, f) o.scaled = f end
local real = new
new = function(...) local o = real(...) local own = rawget(o, "_") own.DescendantAdded, own.DescendantRemoving, own.Destroying = signal(), signal(), signal() return o end
Instance.new = function(c) return new(c) end
local RS = game:GetService("ReplicatedStorage") local players = {} local P = game:GetService("Players") rawset(P, "GetPlayers", function() return players end)
for _, n in { "BoneRig", "MotionMath", "CreatureMeshes", "CreatureEyeLights", "QualityService" } do local m = new("ModuleScript", n, RS) rawset(m, "__mod", n) end
local hunting = new("Folder", "Hunting", RS) for _, n in { "BeastMotion", "BirdMotion", "DeerRig", "BoarRig", "WolfRig", "HareRig", "GrouseRig", "BearRig" } do rawset(new("ModuleScript", n, hunting), "__mod", n) end
local Rig = require({ __mod = "DeerRig" }).Parts
local creatures = new("Folder", "Creatures", RS)
local body = new("Model", "HuntDeer", creatures) body.attrs.Long, body.attrs.FarFrom, body.attrs.MidFrom = 4.2, 60, 60
for _, d in { "Near", "Far" } do local m = new("MeshPart", d, body) m.Color, m.attrs.Rest, m.attrs.Detail = "white", CFrame.new(0, 4, 0), d for n in Rig do new("Bone", n, m) end end
workspace.CurrentCamera = { CFrame = CFrame.new(0, 5, 30) }
function workspace:Raycast(from) return { Position = Vector3.new(from.X, 0, from.Z) } end
local function deer(id, f)
	local m = new("Model", "Deer", workspace) m.attrs.CreatureId = id
	local r = new("Part", "HumanoidRootPart", m) r.Size, r.AssemblyLinearVelocity = Vector3.new(1.7, 1.9, 4.2) * f, Vector3.zero
	m.PrimaryPart = r local b = new("Part", "Body", m) b.Color = "russet"
	local h = new("Humanoid", "Humanoid", m) h.HipHeight, h.Health = 2.015 * f, 60
	r.CFrame = CFrame.new(0, 2.015 * f + 0.95 * f, 0) return m
end
local V = require({ __mod = "BeastView" })
local hare, hs = deer("Hare", 1), {} assert(V.animate(hare, hs, 1 / 60) == false and hs.beast == false, "no body filed: the blocks stay")
local char = new("Model", "Me") local head = new("Part", "Head", char) head.Position = Vector3.new(0, 5, -30) players[1] = { Character = char }
local m, st = deer("Deer", 1.1), {}
local function go(t) for _ = 1, t * 60 do assert(V.animate(m, st, 1 / 60)) end end
go(1)
local skin = m:FindFirstChild("Skin") assert(skin and math.abs(skin.scaled - 1.1) < 1e-6 and skin:FindFirstChild("Near").Color == "russet")
assert(m:FindFirstChild("Body").LocalTransparencyModifier == 1 and skin:FindFirstChild("Near").LocalTransparencyModifier == nil)
local function at(n) return st.beast.at * st.beast.motion.rig.world[n].Position end
local function high(n) local w = st.beast.motion.rig.world[n].Position return w.Y * 1.1 end
m.attrs.Mood = "feed" go(3) local low = high("Head") m.attrs.Mood = "rise" go(0.5) local up = high("Head")
assert(low < 4 and up > 5.5, ("head %.1f feeding, %.1f alarmed"):format(low, up))
local hoof = skin:FindFirstChild("Near") local weld = hoof:FindFirstChild("ToRoot") assert(math.abs((m.PrimaryPart.CFrame * weld.C0).Position.Y - 4.4) < 0.4, "the skin stands on the ground")
local z = 0 m.attrs.Mood = nil for _ = 1, 120 do z -= 24 / 60 m.PrimaryPart.CFrame = CFrame.new(0, 3.26, z) m.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, -24) workspace.CurrentCamera.CFrame = CFrame.new(0, 5, z + 30) V.animate(m, st, 1 / 60) end
local t0 = os.clock() for _ = 1, 2000 do z -= 0.4 m.PrimaryPart.CFrame = CFrame.new(0, 3.26, z) workspace.CurrentCamera.CFrame = CFrame.new(0, 5, z + 30) V.animate(m, st, 1 / 60) end
local cost = (os.clock() - t0) / 2000 * 1000
m.attrs.Corpse = true m.PrimaryPart.AssemblyLinearVelocity = Vector3.zero m.PrimaryPart.CFrame = CFrame.new(0, 0.9, z) * CFrame.Angles(0, 0, math.pi / 2) go(4)
assert(high("Chest") < 1.3, ("it lies down, %.2f"):format(high("Chest"))) go(3)
local late, ls = deer("Deer", 1), {} late.attrs.Corpse = true late.PrimaryPart.CFrame = CFrame.new(0, 0.85, z) * CFrame.Angles(0, 0, math.pi / 2) V.animate(late, ls, 1 / 60) V.animate(late, ls, 1 / 60)
assert(ls.beast.motion.rig.world.Chest.Position.Y < 1.4, "one found dead lies at once")
-- a wolf fights: it crouches, springs when the server strikes, and the Moonmarked Wolf wears its body
local wolf = new("Model", "HuntWolf", creatures) wolf.attrs.Long, wolf.attrs.FarFrom, wolf.attrs.MidFrom = 3.78, 60, 60
local WolfRig = require({ __mod = "WolfRig" }).Parts
for _, d in { "Near", "Far" } do local p = new("MeshPart", d, wolf) p.Color, p.attrs.Rest, p.attrs.Detail = "white", CFrame.new(0, 2, 0), d for n in WolfRig do new("Bone", n, p) end end
local skills = new("Folder", "Skills", RS) rawset(new("ModuleScript", "SkillConfig", skills), "__mod", "SkillConfig")
MODS.SkillConfig = function() return { Creatures = { Wolf = { attack = { Windup = 0.45, Recovery = 0.5 } }, MoonmarkedWolf = { attack = { Windup = 0.45, Recovery = 0.45 } } } } end
local w, ws = deer("MoonmarkedWolf", 1.25), {} w.PrimaryPart.CFrame = CFrame.new(0, 4, 0) workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 20)
local function turn(t) for _ = 1, t * 60 do assert(V.animate(w, ws, 1 / 60)) end end
turn(1) assert(math.abs(ws.beast.size - 5.25 / 3.78) < 1e-6)
local function nose() return ws.beast.motion.rig.world.Head.Position.Z end
local stood = nose() w.attrs.CombatState = "windup" turn(0.3) local back = nose() turn(0.15) w.attrs.CombatState = "recovery" local there = nose()
assert(back > stood + 0.1 and there < stood - 1.2, ("head %.2f stands, %.2f draws back, %.2f strikes"):format(stood, back, there))
turn(0.9) w.attrs.CombatState = "idle" assert(math.abs(nose() - stood) < 0.8 and ws.beast.blow == nil) turn(5)
w.attrs.CombatState = "windup" turn(0.2) w.attrs.CombatState = "stunned" turn(0.1) assert(ws.beast.blow == nil, "a stunned wolf lets its blow go")
-- many animals, every gait and mood, uneven frames: nothing may ever come out broken
-- the grouse is moved by BirdMotion: it bursts off the ground, and lies on it when it is down
local bird = new("Model", "HuntGrouse", creatures) bird.attrs.Long, bird.attrs.FarFrom, bird.attrs.MidFrom = 1.7, 60, 60
for _, d in { "Near", "Far" } do local p = new("MeshPart", d, bird) p.Color, p.attrs.Rest, p.attrs.Detail = "white", CFrame.new(0, 1, 0), d for n in require({ __mod = "GrouseRig" }).Parts do new("Bone", n, p) end end
local g, gs = deer("Grouse", 1), {} g.PrimaryPart.Size = Vector3.new(0.55, 0.6, 0.8) g.PrimaryPart.CFrame = CFrame.new(0, 2.315, 0)
local function fly(t, v) for _ = 1, t * 60 do g.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, -v) assert(V.animate(g, gs, 1 / 60)) end end
fly(1, 0) assert(gs.beast.motion.up < 0.01) fly(0.8, 18) assert(gs.beast.motion.up > 2.5, "it is in the air") g.attrs.Corpse = true fly(2, 0) assert(gs.beast.motion.up == 0 and gs.beast.motion.lies > 1)
local B, BIRD = require({ __mod = "BeastMotion" }), require({ __mod = "BirdMotion" })
local rng = 1 local function r() rng = (rng * 16807) % 2147483647 return rng / 2147483647 end
for seed = 1, 240 do
	local kind = ({ "Deer", "Boar", "Wolf", "Hare", "Grouse", "Bear" })[seed % 6 + 1]
	local B = if kind == "Grouse" then BIRD else B
	local d, zz, mood, speed, yaw, dead, blow = B.new(require({ __mod = kind .. "Rig" }).Parts, kind, seed), 0, nil, 0, 0, nil, nil
	for i = 1, 400 do
		if i % 40 == 1 then mood, speed = ({ "feed", "rise", "listen" })[math.floor(r() * 4) + 1], r() < 0.4 and 0 or r() * 30 end
		if i == 340 then dead = 0 end
		local dt = 0.008 + r() * 0.09
		blow = if blow then (blow < 1.3 and blow + dt or nil) elseif r() < 0.03 then 0 else nil
		yaw += (r() - 0.5) * 0.3 zz -= speed * dt dead = dead and dead + dt
		local pose, lift = B.update(d, dt, { at = CFrame.new(0, 0, zz) * CFrame.Angles(0, yaw, 0), speed = speed, mood = not dead and mood or nil, since = i % 40 / 60, look = Vector3.new(r() * 60 - 30, 5, r() * 60 - 30), dead = dead, angry = blow ~= nil, warn = blow == nil and seed % 3 == 0, blow = blow, hit = 0.5, over = 1, hurt = r() < 0.1 and r() or nil, ground = function(w) return math.sin(w.X + w.Z) * 0.5 end })
		local sum = lift.Position.Magnitude for _, c in pose do sum += c.Position.Magnitude + c.LookVector.X end
		assert(sum == sum and sum < 200, ("broken: seed %d frame %d"):format(seed, i))
	end
end
print(("the living body: all pass; one near animal costs %.3f ms a frame here"):format(cost))
'''
with tempfile.TemporaryDirectory() as d: f = pathlib.Path(d) / "t.luau"; f.write_text(s); sys.exit(subprocess.run([sys.argv[1], str(f)]).returncode)
