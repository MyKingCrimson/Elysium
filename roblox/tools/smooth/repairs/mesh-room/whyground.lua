-- Says why no painted ground or grass is drawn where you stand. Play, CLIENT. Only reads; takes 20 seconds (it looks twice).
local Players, Lighting, RS = game:GetService("Players"), game:GetService("Lighting"), game:GetService("ReplicatedStorage")
local Tags, Log = game:GetService("CollectionService"), game:GetService("LogService")
local player, camera = Players.LocalPlayer, workspace.CurrentCamera
local out, verdict = {}, {}
local function say(text, ...) table.insert(out, string.format(text, ...)) end
local function flat(a, b) return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude end

local character = player.Character
local root = character and character:FindFirstChild("HumanoidRootPart")
local human = character and character:FindFirstChildOfClass("Humanoid")
local here = if root then root.Position else camera.CFrame.Position
say("stand %.0f, %.0f, %.0f; camera %.0f studs away, type %s", here.X, here.Y, here.Z, (camera.CFrame.Position - here).Magnitude, camera.CameraType.Name)
say("character: %s, health %s, %s, anchored %s, paused by streaming %s, menu open %s", tostring(root ~= nil), human and string.format("%.0f", human.Health) or "-",
	human and human:GetState().Name or "-", tostring(root and root.Anchored), tostring(player.GameplayPaused), tostring(player:GetAttribute("MenuOpen")))
if root and root.Anchored then
	table.insert(verdict, "The character is ANCHORED. If this screen did that, the server never hears of the jump and keeps sending the land of the old place. Jump with jump_server.lua.")
end
if player.GameplayPaused then table.insert(verdict, "The engine has paused the player: the land here is still on its way.") end
if player:GetAttribute("MenuOpen") == true then table.insert(verdict, "A window or a talk is still open (for a new Ringbearer: the opening talk in the carriage).") end

-- switches and scripts
local function attr(where, name) return name .. "=" .. tostring(where:GetAttribute(name)) end
say("switches: %s, %s, %s, %s (nil = on), player %s", attr(Lighting, "MeadowGround"), attr(Lighting, "NewLook"), attr(Lighting, "MistAwe"), attr(workspace, "StillMesh"), attr(player, "Quality"))
if Lighting:GetAttribute("MeadowGround") == 0 then table.insert(verdict, "Painted ground is switched off (Lighting.MeadowGround = 0).") end
for _, name in { "GrassClient", "MeadowGround", "MistAweExtra", "LookSwitch" } do
	local s = player.PlayerScripts:FindFirstChild(name)
	if not s or not s.Enabled then
		say("script %s: %s", name, if s then "DISABLED" else "MISSING")
		table.insert(verdict, "Script " .. name .. " does not run.")
	end
end

-- which painted area
local map = require(RS:WaitForChild("MeadowMap"))
local inside, nearest, off = nil, "-", math.huge
for _, a in map.AREAS do
	local d = Vector2.new(here.X - a.x, here.Z - a.z).Magnitude - a.r
	if d < 0 then inside = a.name end
	if d < off then nearest, off = a.name, d end
end
say("painted area: %s (edge of %s %.0f studs %s)", inside or "NONE here", nearest, math.abs(off), if off < 0 then "outwards" else "away")

local ground = workspace:FindFirstChild("ElysiumMap") and workspace.ElysiumMap:FindFirstChild("Ground")
local function look()
	local r = { near = 0, mid = 0, far = 0, skin = 0, matt = 0, skins = 0, skinNear = math.huge, blades = 0, grass = 0 }
	for i, p in if ground then ground:GetDescendants() else {} do
		if i % 20000 == 0 then task.wait() end
		if not p:IsA("WedgePart") then continue end
		local d = flat(p.Position, here)
		if d < 1300 then r.far += 1 end
		if d < 600 then r.mid += 1 end
		if d < 150 then
			r.near += 1
			if p:GetAttribute("MeadowSkin") then r.skin += 1 end
			if p.Material == Enum.Material.Plaster then r.matt += 1 end
		end
	end
	local painted = workspace:FindFirstChild("ClientMeadowGround")
	for _, p in if painted then painted:GetChildren() else {} do
		r.skins += 1
		r.skinNear = math.min(r.skinNear, flat(p.Position, here))
	end
	local grass = workspace:FindFirstChild("ClientGrass")
	for i, p in if grass then grass:GetDescendants() else {} do
		if i % 20000 == 0 then task.wait() end
		if not p:IsA("BasePart") or p.Position.Y < -10000 then continue end -- spare parts are parked far below
		r.grass += 1
		if flat(p.Position, here) < 50 then r.blades += 1 end
	end
	return r
end
local function tell(when, r)
	say("%s: real land %d / %d / %d facets within 150 / 600 / 1300 studs; of the near ones %d painted, %d in the matt look; %d painted pieces in all, nearest %s studs; grass %d within 50 studs, %d in all",
		when, r.near, r.mid, r.far, r.skin, r.matt, r.skins, if r.skins > 0 then string.format("%.0f", r.skinNear) else "-", r.blades, r.grass)
end
local first = look()
tell("now", first)
task.wait(20)
local last = look()
tell("20 s later", last)
local grass = workspace:FindFirstChild("ClientGrass")
if grass then
	local list = {}
	for name, v in grass:GetAttributes() do table.insert(list, name .. "=" .. tostring(v)) end
	table.sort(list)
	say("grass says: %s", table.concat(list, ", "))
else
	table.insert(verdict, "No ClientGrass folder: the grass never started. Look for a red line of GrassSystem.")
end

-- what the grass's own rays meet
local params = RaycastParams.new()
params.RespectCanCollide, params.IgnoreWater = true, true
params.FilterType = Enum.RaycastFilterType.Exclude
params.FilterDescendantsInstances = { character or camera, grass or camera }
local function marked(p)
	while p and p ~= workspace do
		if p:GetAttribute("NoGrass") or Tags:HasTag(p, "NoGrass") then return true end
		p = p.Parent
	end
	return false
end
local count, grows = {}, 0
for dx = -48, 48, 12 do
	for dz = -48, 48, 12 do
		local hit = workspace:Raycast(Vector3.new(here.X + dx, here.Y + 120, here.Z + dz), Vector3.new(0, -600, 0), params)
		local why = "nothing below (land not here yet)"
		if hit then
			local p = hit.Instance
			local kind = p:GetAttribute("Ground")
			if hit.Normal.Y < 0.72 then why = "too steep"
			elseif p:IsA("BasePart") and p.Transparency > 0.5 then why = "unseen part " .. p:GetFullName()
			elseif marked(p) then why = "marked NoGrass"
			elseif not (ground and p:IsDescendantOf(ground)) then why = "not ground: " .. p:GetFullName()
			elseif kind == "Bed" or kind == "Rock" or kind == "Snow" then why = "kind " .. kind
			else
				why = "grass may grow"
				grows += 1
			end
		end
		count[why] = (count[why] or 0) + 1
	end
end
local rows = {}
for why, n in count do table.insert(rows, { n, why }) end
table.sort(rows, function(a, b) return a[1] > b[1] end)
for i = 1, math.min(#rows, 6) do say("ray: %d of 81 %s", rows[i][1], rows[i][2]) end

-- what the console said about it
local seen, order = {}, {}
for _, e in Log:GetLogHistory() do
	local m = string.sub(e.message, 1, 160)
	if (e.messageType == Enum.MessageType.MessageError or e.messageType == Enum.MessageType.MessageWarning)
		and (string.find(m, "Meadow") or string.find(m, "Grass") or string.find(m, "Editable") or string.find(m, "StillMesh") or string.find(m, "Arrivals") or string.find(m, "MistAwe") or string.find(m, "SeaField")) then
		if not seen[m] then table.insert(order, m) end
		seen[m] = (seen[m] or 0) + 1
	end
end
for _, m in order do say("console %d x %s", seen[m], m) end

-- the answer
if last.near == 0 then
	table.insert(verdict, "NO REAL LAND within 150 studs. What you see is the engine's smooth stand-in for land it has not sent yet; nothing can be painted or grow on it.")
elseif last.far > first.far * 1.05 + 20 then
	table.insert(verdict, "Land was still arriving during these 20 seconds: too early to judge.")
end
if last.near > 0 and last.matt == 0 then table.insert(verdict, "The matt look has not reached this land either: whatever tells scripts about new land (Arrivals) or the look itself is stuck.") end
if not inside then table.insert(verdict, "This spot lies outside every painted area: no painted ground belongs here, only grass.")
elseif last.near > 0 and last.skin == 0 then table.insert(verdict, "Painted ground is missing although its land is here: see the console lines, then the script MeadowGround.") end
if grows > 20 and last.blades == 0 then table.insert(verdict, "Grass is missing although it may grow here: the fault is in GrassSystem.")
elseif grows <= 20 and last.near > 0 then table.insert(verdict, "Hardly any ground for grass within 48 studs: see the ray lines.") end
if #verdict == 0 then table.insert(verdict, "Nothing wrong: painted ground and grass are both here.") end
return "ANSWER\n- " .. table.concat(verdict, "\n- ") .. "\n\nDETAILS\n" .. table.concat(out, "\n")
