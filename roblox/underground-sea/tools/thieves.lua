-- 13_lamp_thieves.lua: the stalk and the snuffer. Built by tools/thieves.py. Edit mode, after 12 and after the 27 models are imported; safe to run again.
-- 1 files the imported meshes in ReplicatedStorage.LampThiefMeshes 2 scripts 3 three anchored patches (CreatureStrikes.add, BelowServer, F2 rows in Below).
-- Undo: _G.ThiefUndo = true, then run again.
--@BASE
local AssetPicture = (_G.ThiefPictures or {}) -- StalkCup3Lit_Color = "rbxassetid://...": the one picture that comes with no mesh
local MESHES = {
@MESHES}
local SCRIPTS = {
@SCRIPTS}
local PATCHES = {
	{ "ServerScriptService.CreatureStrikes", "\nfunction CreatureStrikes.of(", [==[

-- [ElysiumThieves] a creature whose blows are worked out elsewhere: strikes = { start, touch } as `of` gives them (LampThiefService)
function CreatureStrikes.add(kind: string, strikes: any)
	made[kind] = strikes
end

function CreatureStrikes.of(]==] },
	{ "ServerScriptService.BelowServer", "\treturn { ok = false, msg = \"Unknown.\" }\nend\nPlayers.PlayerRemoving", [==[
	local thieves = ServerStorage:FindFirstChild("LampThiefAdmin") -- [ElysiumThieves]
	if thieves and type(op) == "string" and string.sub(op, 1, 6) == "thief:" then return thieves:Invoke(string.sub(op, 7), player) end
	return { ok = false, msg = "Unknown." }
end
Players.PlayerRemoving]==] },
	{ "ReplicatedStorage.Below", "button = \"Move\" },\n", [==[
button = "Move" },
		{ op = "thief:Stalk", title = "Stalk", text = "COMES FOR THE LAMP OF THE SHIP YOU STAND ON", button = "Call" }, -- [ElysiumThieves]
		{ op = "thief:Snuffer", title = "Snuffer", text = "THE SAME, ONLY ON A LONGSHIP OR A JAEGER", button = "Call" },
		{ op = "thief:next", title = "Lamp thief: go on", text = "ENDS ITS WAITING", button = "Next" },
		{ op = "thief:strike", title = "Lamp thief: strike", text = "WHOEVER STANDS IN ITS REACH", button = "Strike" },
		{ op = "thief:leave", title = "Lamp thief: send away", text = "THE LAMP COMES BACK", button = "Away" },
]==] },
	{ "ReplicatedStorage.Ships.ShipConfig", "-- Where new planks go on when the hull is mended at sea", [==[
-- [ElysiumThieves] What her stern lantern hangs from on the plain stand-in hulls, { aft, up } seen from the lantern: the lamp thieves climb and wind round it.
ShipConfig.LampPosts = {
	Jaeger = { { 6, -29 }, { 7, -18 }, { 8, -9 }, { 8, -3 }, { 6, 3 }, { 2.5, 5 }, { 0, 3 } }, WhiteOak = { { 0, -17 }, { 0, -0.9 } },
	Longship = { { 6, -22 }, { 7, -14 }, { 8, -6 }, { 8.5, -1 }, { 7, 3 }, { 3, 5 }, { 0, 3 } }, Coaster = { { 0, -4.6 }, { 0, -0.9 } },
} :: { [string]: { { number } } }

-- Where new planks go on when the hull is mended at sea]==] },
	{ "ReplicatedStorage.Ships.ShipView", "	-- the wheel, and a block where each great bow of the broadside stands\n", [==[
	-- [ElysiumThieves] the post of her stern lantern, and the lantern
	local lamp, post = ShipConfig.Lamps[hullId].stern, ShipConfig.LampPosts[hullId]
	for i = 2, #post do
		local a, b = Vector3.new(lamp.x, lamp.y + post[i - 1][2], lamp.z + post[i - 1][1]), Vector3.new(lamp.x, lamp.y + post[i][2], lamp.z + post[i][1])
		local beam = plain(Vector3.new(0.8, 0.8, (b - a).Magnitude + 0.5), dark, "LampPost")
		beam.Material, beam.CFrame, beam.Parent = Enum.Material.Wood, CFrame.lookAt((a + b) / 2, b, Vector3.xAxis), m
	end
	local iron, hook = Color3.fromHex(ShipConfig.Nails), post[#post][2]
	board("LampHook", iron, lamp.x - 0.1, lamp.x + 0.1, math.min(lamp.y + 0.9, lamp.y + hook), math.max(lamp.y + 0.9, lamp.y + hook), lamp.z - 0.1, lamp.z + 0.1, false)
	board("LampCap", iron, lamp.x - 0.8, lamp.x + 0.8, lamp.y + 0.8, lamp.y + 1.1, lamp.z - 0.8, lamp.z + 0.8, false)
	board("LampFoot", iron, lamp.x - 0.7, lamp.x + 0.7, lamp.y - 1.1, lamp.y - 0.8, lamp.z - 0.7, lamp.z + 0.7, false)
	board("Lamp", Color3.fromHex(ShipConfig.LampCast), lamp.x - 0.55, lamp.x + 0.55, lamp.y - 0.8, lamp.y + 0.8, lamp.z - 0.55, lamp.z + 0.55, false)
	-- the wheel, and a block where each great bow of the broadside stands
]==] },
}
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do node = node and (node == game and game:GetService(part) or node:FindFirstChild(part)) end
	return node
end
local function swap(from, to) -- all or nothing: every anchor is looked for before a letter is changed
	local plan = {}
	for _, p in PATCHES do
		local s = find(p[1])
		assert(s, "missing script " .. p[1])
		local src = s.Source:gsub("\r\n", "\n")
		local at = string.find(src, p[from], 1, true)
		local there = string.find(src, p[to], 1, true)
		if to == 3 and there or to == 2 and not at then
			log("nothing to change: " .. p[1])
		else
			assert(at, "anchor not found in " .. p[1])
			assert(not string.find(src, p[from], at + 1, true), "anchor twice in " .. p[1])
			table.insert(plan, { s, src:sub(1, at - 1) .. p[to] .. src:sub(at + #p[from]) })
		end
	end
	return plan
end
local function carryOut(plan)
	for _, p in plan do p[1].Source = p[2] log("changed " .. p[1].Name) end
end
if _G.ThiefUndo == true then
	_G.ThiefUndo = nil
	carryOut(swap(3, 2))
	for _, path in { "ReplicatedStorage.LampThieves", "ServerScriptService.LampThiefService", "ServerScriptService.LampThiefServer", "StarterPlayer.StarterPlayerScripts.LampThiefClient" } do
		local s = find(path)
		if s then s.Parent = nil log("out: " .. path) end
	end
	return done("Thieves") -- the meshes stay: they are uploaded, and nothing uses them
end
for _, need in { "ShipService", "MusterService", "CombatServer" } do assert(find("ServerScriptService." .. need), "not in this file: " .. need) end
local plan = swap(2, 3)

-- 1. the meshes
local store = RS:FindFirstChild("LampThiefMeshes") or Instance.new("Folder")
store.Name = "LampThiefMeshes"
local fresh = {}
for _, place in { workspace, ServerStorage } do
	for _, d in place:GetDescendants() do
		if d:IsA("MeshPart") and MESHES[d.Name] then
			assert(not fresh[d.Name], "imported twice: " .. d.Name)
			fresh[d.Name] = d
		end
	end
end
local missing = {}
for name, m in MESHES do
	local set = store:FindFirstChild(m.kind)
	if not fresh[name] and not (set and set:FindFirstChild(name)) then table.insert(missing, name) end
end
assert(#missing == 0, "not imported: " .. table.concat(missing, ", "))
assert(AssetPicture.StalkCup3Lit_Color or next(fresh) == nil, "_G.ThiefPictures = { StalkCup3Lit_Color = id } first")
store.Parent = RS
local function sides(v)
	local s = { v.X, v.Y, v.Z }
	table.sort(s)
	return s
end
for name, part in fresh do
	local m = MESHES[name]
	local want, have = sides(Vector3.new(m.size[1], m.size[2], m.size[3])), sides(part.Size)
	assert(math.abs(have[3] / want[3] - 1) < 0.05, string.format("%s has the wrong size: %.2f instead of %.2f", name, have[3], want[3]))
	local set = store:FindFirstChild(m.kind) or Instance.new("Folder")
	set.Name, set.Parent = m.kind, store
	for _, twin in { name, name .. "Lit" } do
		local old = set:FindFirstChild(twin)
		if old then old.Parent = nil end
	end
	-- a picture on the mesh itself: this client changes nothing on it, and some uploaded SurfaceAppearances come out plain white
	for _, look in part:GetChildren() do
		if look:IsA("SurfaceAppearance") then
			if part.TextureID == "" then part.TextureID = look.ColorMap end
			look.Parent = nil
		end
	end
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, m.detail == "Near"
	part.Material, part.Color, part.Reflectance = Enum.Material.SmoothPlastic, Color3.new(1, 1, 1), 0
	part.DoubleSided = m.piece == "Fins" or m.piece == "Bell"
	part:SetAttribute("Piece", m.piece)
	part:SetAttribute("Detail", m.detail)
	if part.TextureID == "" then log("no picture on " .. name) end
	if m.piece == "HolesLit" then
		part.Material, part.Color, part.CastShadow = Enum.Material.Neon, Color3.fromRGB(255, 170, 84), false
	elseif m.piece == "Cup3" then -- the breast plate exists twice: empty, and with a lamp in it
		part:SetAttribute("When", "dark")
		local lit = part:Clone()
		lit.Name, lit.TextureID, lit.CastShadow = name .. "Lit", AssetPicture.StalkCup3Lit_Color, false
		lit:SetAttribute("When", "lit")
		lit.Parent = set
	end
	part.Parent = set
end
local many = 0
for _ in fresh do many += 1 end
log(many .. " meshes filed")

-- 2. the scripts
local home = RS:FindFirstChild("LampThieves") or Instance.new("Folder")
home.Name, home.Parent = "LampThieves", RS
for _, n in SCRIPTS do
	local parent = n[1] == "" and home or find(n[1])
	local s = parent:FindFirstChild(n[2])
	if not s then
		s = Instance.new(n[3])
		s.Name, s.Parent = n[2], parent
	end
	s.Source = n[4]
end
log(#SCRIPTS .. " scripts")

-- 3. the patches
carryOut(plan)
return done("Thieves")
