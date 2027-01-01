-- builds every model of the camp and the kitchen with the real theme: a part without a size, a place, a colour or a material fails
workspace = Instance.new("Folder") workspace.Name = "Workspace"
local function find(_, n) return { __mod = n, WaitForChild = find, FindFirstChild = find } end
local STORE
game = { GetService = function(_, n) return n == "ServerStorage" and STORE or n == "TweenService" and TWEENS or n == "CollectionService" and { AddTag = function() end } or { WaitForChild = find, FindFirstChild = find } end }
STORE = campSet(CARVED)
local K, B = require({ __mod = "CookConfig" }), require({ __mod = "BodyConfig" })
local CAMP, MODELS = require({ __mod = "CampModels" }), require({ __mod = "CookModels" })
local seen = 0
local function look(what, x)
	assert(x, what .. ": nothing was built")
	if x.IsA and x:IsA("BasePart") then
		seen += 1
		for _, k in ipairs({ "Size", "CFrame", "Color", "Material" }) do if x[k] == nil then error(what .. ": " .. x.Name .. " has no " .. k) end end
	end
	for _, c in ipairs(x:GetChildren()) do look(what, c) end
end
local O = Vector3.new(0, 0, 0)
local camp = CAMP.fire(O, false) CAMP.post(camp, Vector3.new(5, 0, 0), O) CAMP.post(camp, Vector3.new(0, 0, 5), O, "Heart") look("camp", camp) look("truce", CAMP.fire(O, true)) look("banner", CAMP.banner(O, O))
local char = Instance.new("Model") local root = Instance.new("Part") root.Name, root.Size, root.CFrame, root.Color, root.Material = "UpperTorso", Vector3.new(2, 2, 1), CFrame.new(0, 3, 0), Color3.fromRGB(1, 1, 1), Enum.Material.Plastic root.Parent = char
look("lamp", (CAMP.lamp(char, root, B.Lamp)))
local dishes = 0
for id, dish in pairs(K.Dishes) do
	dishes += 1
	local m = MODELS.kitchen(camp, O, Vector3.new(0, 0, 4), dish, nil) look(id, m)
	for n = 1, 3 do MODELS.season(m, dish, n, 3) look(id .. " turn " .. n, m) end
	look(id .. " bowl", MODELS.bowl(char, root, dish)) MODELS.served(m) look(id .. " served", m)
	m = MODELS.kitchen(camp, O, Vector3.new(0, 0, 4), dish, nil) MODELS.burnt(m) look(id .. " burnt", m)
end
print("models: " .. dishes .. " dishes, " .. seen .. " parts looked at, all with size, place, colour and material")

-- a stance that somebody else draws: this module keeps its hands off it, but the cook's arm stays at the pot
MODS.WeaponAnims = function() return { toJoint = function(_, a) return CFrame.Angles(math.rad(a[1]), math.rad(a[2]), math.rad(a[3])) end } end
local P = require({ __mod = "StancePoses" })
local function body(stance, hands) local c = Instance.new("Model") c:SetAttribute("Stance", stance) if hands then c:SetAttribute("Hands", hands) end return c end
local function run(c, s) local sunk for _ = 1, math.ceil(s * 60) do sunk = P.sink(c, 1 / 60, 0) end return sunk end
local I = CFrame.identity
local function off(c, key) local f = P.apply(c, key, key, I) return (f.LookVector - I.LookVector).Magnitude + (f.RightVector - I.RightVector).Magnitude end -- 0: untouched
local function moved(c, key) return off(c, key) > 0.01 end
local c = body("crouch") assert(run(c, 1) > 0.7 and moved(c, "W"), "the stand-in crouch") assert(P.low(c) > 0.99, "its weight")
c = body("sit", "ladle") run(c, 1) local arm = off(c, "RS") assert(run(c, 1) > 1.5 and moved(c, "RH"), "the stand-in seat")
P.Drawn.crouch, P.Drawn.sit = true, true
c = body("crouch") assert(run(c, 0.2) < 1e-6 and not moved(c, "W") and P.low(c) > 0.95, "a drawn crouch: only its weight")
c:SetAttribute("Stance", "crawl") run(c, 0.02) assert(P.low(c) > 0.5 and off(c, "R") < 0.5, "from it into the crawl without a jump") run(c, 1) assert(P.low(c) < 0.01 and off(c, "R") > 1, "and then it crawls")
c = body("sit") assert(run(c, 1) < 1e-6 and not moved(c, "RS") and not moved(c, "RH"), "a drawn seat")
c = body("sit", "ladle") run(c, 2) assert(math.abs(off(c, "RS") - arm) < 0.02 and not moved(c, "RH"), "the arm at the pot, the legs of the clip")
c:SetAttribute("Hands", "bowl") run(c, 2) assert(moved(c, "LS"), "then the bowl") c:SetAttribute("Hands", nil) c:SetAttribute("Stance", nil) run(c, 2) assert(not moved(c, "LS") and P.low(c) == 0, "up again: nothing stays")
print("stances: stand-ins, drawn crouch and seat, the cook's arm: fine")

-- every fire: alive near by, only its lamp far away, and the quality counts at once
local added, removed, WAIT = signal(), signal(), nil
local flames = camp:FindFirstChild("Flames") flames.Position = Vector3.zero
local service = game.GetService
game.GetService = function(g, n) return n == "CollectionService" and { GetTagged = function(_, t) return t == "CampFlames" and { flames } or {} end, GetInstanceAddedSignal = function(_, t) return t == "CampFlames" and added or signal() end, GetInstanceRemovedSignal = function(_, t) return t == "CampFlames" and removed or signal() end } or service(g, n) end
workspace.CurrentCamera = { CFrame = CFrame.new(0, 5, 20) }
task = { spawn = function(f, ...) local c = coroutine.create(f) assert(coroutine.resume(c, ...)) if coroutine.status(c) ~= "dead" then WAIT = c end end, wait = function() coroutine.yield() end }
local function look() if WAIT then assert(coroutine.resume(WAIT)) end end
require({ __mod = "CookScene" }).watch()
local lamp, e = flames:FindFirstChild("PointLight"), function(n) return flames:FindFirstChild(n) end
assert(lamp.beats == 2 and e("Flame").Enabled and e("Smoke").Enabled, "near: alive") look() assert(lamp.beats == 2, "and not started twice")
workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 260) look() assert(lamp.beats == 2, "the slack") workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 300) look()
assert(lamp.beats == 0 and not e("Flame").Enabled and not e("Sparks").Enabled and not e("Smoke").Enabled and lamp.Brightness > 0, "far: only the lamp")
workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 260) look() assert(not e("Flame").Enabled, "not yet") workspace.CurrentCamera.CFrame = CFrame.new(0, 5, 20) look() assert(lamp.beats == 2 and e("Flame").Enabled, "back again")
local full = e("Flame").Rate LEVEL = 0 CHANGED() assert(lamp.beats == 0 and e("Flame").Enabled and e("Flame").Rate < full and not e("Smoke").Enabled, "graphics turned down: at once") LEVEL = 3 CHANGED() assert(e("Smoke").Enabled and e("Flame").Rate == full and lamp.beats == 2, "and up")
removed:Fire(flames) assert(lamp.beats == 0, "gone: nothing runs on") look() assert(coroutine.status(WAIT) == "dead", "and nobody looks any more")
print("fires: near, far, quality, gone: fine")
