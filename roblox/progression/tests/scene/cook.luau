-- the real pot, bowls, arm, ladle and camera, frozen at one moment: prints every part for scene.html
local NOW = 100 os = setmetatable({ clock = function() return NOW end }, { __index = os })
local tagged, players, stepped = {}, {}, signal()
workspace = Instance.new("Folder") local camps = Instance.new("Folder") camps.Name = "Camps" camps.Parent = workspace
function workspace.Raycast() return nil end
workspace.CurrentCamera = { CameraType = "Custom", FieldOfView = 70, CFrame = CFrame.new(0, 8, 14) }
local STOCK = { R = { { 0, -1, 0 }, { 0, -.2, 0 } }, W = { { 0, .2, 0 }, { 0, -.8, 0 } }, N = { { 0, .8, 0 }, { 0, -.5, 0 } }, RS = { { 1, .56, 0 }, { -.5, .39, 0 } }, RE = { { 0, -.33, 0 }, { 0, .26, 0 } }, RW = { { 0, -.5, 0 }, { 0, .125, 0 } }, RH = { { .5, -.2, 0 }, { 0, .42, 0 } }, RK = { { 0, -.4, 0 }, { 0, .38, 0 } }, RA = { { 0, -.55, 0 }, { 0, .1, 0 } } }
for _, k in ipairs({ "S", "E", "W", "H", "K", "A" }) do local a = STOCK["R" .. k] STOCK["L" .. k] = { { -a[1][1], a[1][2], a[1][3] }, { -a[2][1], a[2][2], a[2][3] } } end
local CHAIN = { { "R", "LowerTorso" }, { "W", "UpperTorso", "R" }, { "N", "Head", "W" }, { "RS", "RightUpperArm", "W" }, { "RE", "RightLowerArm", "RS" }, { "RW", "RightHand", "RE" }, { "LS", "LeftUpperArm", "W" }, { "LE", "LeftLowerArm", "LS" }, { "LW", "LeftHand", "LE" }, { "RH", "RightUpperLeg", "R" }, { "RK", "RightLowerLeg", "RH" }, { "RA", "RightFoot", "RK" }, { "LH", "LeftUpperLeg", "R" }, { "LK", "LeftLowerLeg", "LH" }, { "LA", "LeftFoot", "LK" } }
MODS.WeaponAnims = function() return { toJoint = function(joint, a)
	local x, y, z = math.rad(a[1]), math.rad(a[2]), math.rad(a[3])
	if joint == "RS" or joint == "LS" then local s = math.clamp(math.sin(x), 0, 1) return CFrame.Angles(0, y - z * s, 0) * CFrame.Angles(x, 0, 0) * CFrame.Angles(0, 0, z * (1 - s)) end
	return CFrame.Angles(x, y, z) end } end
local function find(_, n) return { __mod = n, WaitForChild = find, FindFirstChild = find } end
local STORE
game = { GetService = function(_, n) return n == "ServerStorage" and STORE or n == "TweenService" and TWEENS or n == "CollectionService" and { AddTag = function(_, x, t) tagged[t] = tagged[t] or {} table.insert(tagged[t], x) end, GetTagged = function(_, t) return tagged[t] or {} end, GetInstanceAddedSignal = signal, GetInstanceRemovedSignal = signal }
	or n == "Players" and { GetPlayerByUserId = function(_, id) return players[id] end } or n == "RunService" and { RenderStepped = stepped } or { WaitForChild = find, FindFirstChild = find } end }
STORE = campSet(CARVED)
local POSES, K = require({ __mod = "StancePoses" }), require({ __mod = "CookConfig" })
local people = {}
local function person(id, at, toward, hands)
	local c = Instance.new("Model") c.Name = "Man" .. id c:SetAttribute("Stance", "sit") c:SetAttribute("Hands", hands)
	local root = Instance.new("Part") root.Name = "HumanoidRootPart" root.CFrame = CFrame.lookAt(at, Vector3.new(toward.X, at.Y, toward.Z)) root.Parent = c
	for _, d in ipairs(CHAIN) do local p = Instance.new("Part") p.Name = d[2] p.CFrame = CFrame.new() p.Parent = c end
	local p = { UserId = id, Character = c, root = root } players[id] = p table.insert(people, p) return p
end
local function pose(dt)
	for _, p in ipairs(people) do
		local low, at = POSES.sink(p.Character, dt, 0), {}
		for _, d in ipairs(CHAIN) do
			local a, b = STOCK[d[1]][1], STOCK[d[1]][2]
			at[d[1]] = (d[3] and at[d[3]] or p.root.CFrame * CFrame.new(0, -low, 0)) * CFrame.new(a[1], a[2], a[3]) * POSES.apply(p.Character, d[1], d[1], CFrame.identity) * CFrame.new(-b[1], -b[2], -b[3])
			p.Character:FindFirstChild(d[2]).CFrame = at[d[1]]
		end
	end
end
local MODELS, CAMP, SCENE = require({ __mod = "CookModels" }), require({ __mod = "CampModels" }), require({ __mod = "CookScene" })
local dish = K.Dishes[DISH]
local fire = CAMP.fire(Vector3.new(0, 0, 0), false)
local S = K.Scene.Seat
local cook = person(1, Vector3.new(0, 3, S), Vector3.zero, END and "bowl" or "ladle")
for i, turned in ipairs(CAMPED and { 75, 150 } or { 88, 142, 206 }) do local a = math.rad(turned) person(i + 1, Vector3.new(math.sin(a) * (S + 0.7), 3, math.cos(a) * (S + 0.7)), Vector3.zero, END and "bowl" or nil) end
local kitchen = MODELS.kitchen(fire, Vector3.zero, cook.root.CFrame.Position, dish, cook)
SCENE.watch() SCENE.look(Vector3.zero, cook.root.CFrame.Position, {})
local function go(t) while t > 0 do NOW += 1 / 60 t -= 1 / 60 pose(1 / 60) stepped:Fire(1 / 60) end end
go(2)
for i = 1, GOOD do MODELS.season(kitchen, dish, i, K.Ways[dish.way].turns) kitchen:SetAttribute("Turn", i) go(i == GOOD and LAST or 1.5) end
if END then SCENE.pull(K.View.Pull) MODELS.served(kitchen) go(1) for _, p in ipairs(people) do MODELS.bowl(p.Character, p.Character:FindFirstChild("UpperTorso"), dish) end end
if CAMPED then -- the whole camp: a post with a pelt, one with a heart, two banners
	CAMP.post(fire, Vector3.new(-1, 0, -5.6), Vector3.zero, "Pelt") CAMP.post(fire, Vector3.new(3.4, 0, 5), Vector3.zero, "Heart")
	for i, x in ipairs({ 5.6, 9 }) do local b = CAMP.banner(Vector3.new(x, 0, i == 1 and -6.6 or 2.6), Vector3.new(-9, 0, 2)) b.Parent = fire if i == 2 then for _, p in ipairs(b.kids) do if p.Name:find("Cloth") then p.Color = require({ __mod = "ElysiumTheme" }).Color.Tide end end end end
end
local function n(x) return ("%.4f"):format(x) end
local function dump(m, who)
	for _, p in ipairs(m.kids) do
		if p.Class == "Model" then dump(p, p.Name) elseif p:IsA("BasePart") and p.Name ~= "HumanoidRootPart" then
			local s, c, r = p.Size or Vector3.zero, p.CFrame.Position, p.CFrame.r local o = { n(s.X), n(s.Y), n(s.Z), n(c.X), n(c.Y), n(c.Z) } for i = 1, 9 do table.insert(o, n(r[i])) end
			local k = p.Color or Color3.new() table.insert(o, n(k.R)) table.insert(o, n(k.G)) table.insert(o, n(k.B))
			print(("PART\t%s\t%s\t%s\t%s\t%s"):format(who, p.Name, p:FindFirstChild("SpecialMesh") and "Egg" or p.Shape or "Block", p.Material or "", table.concat(o, ",")))
		end
	end
end
dump(fire, "fire") for _, p in ipairs(people) do dump(p.Character, p.Character.Name) end
local function list(l) local o = {} for _, k in ipairs(l) do table.insert(o, type(k) == "table" and "[" .. n(k[1]) .. "," .. n(k[2]) .. "]" or n(k)) end return "[" .. table.concat(o, ",") .. "]" end
local function emits(m) for _, p in ipairs(m.kids) do emits(p) if p.Class == "ParticleEmitter" then local b = p.parent local at, s, a, z = b.CFrame.Position, b.Size, p.Color[1], p.Color[2]
	print("EMIT\t" .. ('{"name":"%s","rate":%s,"life":%s,"speed":%s,"spread":%s,"size":%s,"clear":%s,"from":%s,"to":%s,"glow":%s,"at":%s,"box":%s}'):format(p.Name, n(p.Rate), list(p.Lifetime), list(p.Speed), n(p.SpreadAngle.X), list(p.Size), list(p.Transparency), list({ a.R, a.G, a.B }), list({ z.R, z.G, z.B }), n(p.LightEmission or 0), list({ at.X, at.Y, at.Z }), list({ s.X, s.Y, s.Z }))) end end end
emits(fire) for _, p in ipairs(people) do emits(p.Character) end
local c = workspace.CurrentCamera print("CAM\t" .. table.concat({ n(c.CFrame.Position.X), n(c.CFrame.Position.Y), n(c.CFrame.Position.Z), n(c.CFrame.LookVector.X), n(c.CFrame.LookVector.Y), n(c.CFrame.LookVector.Z), n(c.FieldOfView) }, ","))
local g = kitchen:GetAttribute("Goal") print("GOAL\t" .. n(g.X) .. "," .. n(g.Y) .. "," .. n(g.Z))
