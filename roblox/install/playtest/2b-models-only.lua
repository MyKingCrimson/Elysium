-- Elysium playtest, step 2b, short: only the grass models; the seven scripts must be carried over separately. Edit mode, no import needed.
-- GENERATED for the playtest file only: it stops in any file without "playtest" in its name. Has no script backup of its own.
if game:GetService("RunService"):IsRunning() then return "stopped, Play is running" end
if not string.find(string.lower(game.Name), "playtest", 1, true) then return "stopped, this file is not the playtest: " .. game.Name end
local RS, SS, IS = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("InsertService")
for _, n in { "GrassSystem", "GrassReactions", "GrassBiomes", "ElysiumTheme" } do
	local m = RS:FindFirstChild(n)
	if not (m and m:IsA("ModuleScript")) then return "stopped, nothing changed: ReplicatedStorage has no ModuleScript " .. n end
end
local MESHES = {
	Bramble = { "102093396980662", Vector3.new(4.6946, 2.0341, 4.4799) },
	MulleinFar = { "81691681259286", Vector3.new(2.0864, 3.6830, 2.2451) },
	Sward1 = { "129382688780563", Vector3.new(5.8892, 1.2530, 5.8555) },
	Clump3 = { "140005493590387", Vector3.new(2.2286, 1.5650, 2.6784) },
	Lawn1 = { "136727221643133", Vector3.new(5.2518, 0.6530, 5.1775) },
	Dandelion = { "137614282811112", Vector3.new(1.4717, 0.9300, 1.3016) },
	ParsleyFar = { "124997997211183", Vector3.new(2.0400, 3.1120, 1.6015) },
	Tuft2 = { "123456117895444", Vector3.new(2.3215, 1.5110, 2.7372) },
	Mullein = { "90399063474353", Vector3.new(2.0864, 3.6840, 2.2451) },
	BrambleFar = { "120164072951372", Vector3.new(4.7357, 2.0779, 4.4659) },
	DockFar = { "98952926353258", Vector3.new(3.0606, 2.7719, 2.2827) },
	Nettle = { "119883627871107", Vector3.new(2.8121, 2.2860, 2.6390) },
	Tuft1 = { "90884355649994", Vector3.new(2.5760, 1.5320, 3.2478) },
	NettleFar = { "138970280011614", Vector3.new(2.7922, 2.3340, 2.4365) },
	Horizon1 = { "128969709410272", Vector3.new(36.3860, 1.9210, 36.1079) },
	Clump1 = { "78540855065259", Vector3.new(2.5213, 1.4820, 2.6413) },
	Stand1 = { "73485285496799", Vector3.new(4.1044, 2.5460, 4.4074) },
	DandelionFar = { "105644729647610", Vector3.new(1.4717, 0.9300, 1.3016) },
	Broad1 = { "101872676819873", Vector3.new(11.1088, 1.5350, 11.2149) },
	BrackenFar = { "71309377927194", Vector3.new(3.7147, 2.0820, 3.7521) },
	Bracken = { "138349779382505", Vector3.new(3.5323, 2.0450, 3.5151) },
	Broad2 = { "102838039403694", Vector3.new(10.7681, 1.6260, 10.7028) },
	Horizon2 = { "93283047890035", Vector3.new(34.4901, 2.1270, 35.1307) },
	Thistle = { "96992991122825", Vector3.new(2.4277, 2.7800, 2.3371) },
	Sward2 = { "70649432757152", Vector3.new(6.0764, 1.2820, 5.9569) },
	Poppy = { "121966774714851", Vector3.new(1.6364, 1.8440, 1.2825) },
	Stand2 = { "94524717678290", Vector3.new(4.3112, 2.4330, 4.2367) },
	PoppyFar = { "75192906337092", Vector3.new(1.6223, 1.8440, 1.2455) },
	Parsley = { "123407654026457", Vector3.new(2.0400, 3.1120, 1.7124) },
	Clump2 = { "113031323286191", Vector3.new(2.4075, 1.5030, 2.3121) },
	Dock = { "108303158980692", Vector3.new(3.0606, 2.8370, 2.3750) },
	ThistleFar = { "81281256768041", Vector3.new(2.4034, 2.7800, 2.3371) },
	Lawn2 = { "121122224812537", Vector3.new(5.3015, 0.6330, 5.3180) },
}
-- 1. the models, by the ids that were uploaded for the look-test copy; nothing in the file changes until all are there
local folder, wrong, left = Instance.new("Folder"), {}, 0
folder.Name = "GrassMeadowParts"
for name, m in MESHES do
	left += 1
	task.spawn(function()
		local ok, p
		for _ = 1, 3 do
			ok, p = pcall(IS.CreateMeshPartAsync, IS, "rbxassetid://" .. m[1], Enum.CollisionFidelity.Box, Enum.RenderFidelity.Performance)
			if ok then break end
			task.wait(1)
		end
		if not ok then
			table.insert(wrong, name .. ": " .. tostring(p))
		elseif math.abs(p.MeshSize.X / p.MeshSize.Y - m[2].X / m[2].Y) > 0.03 * m[2].X / m[2].Y then
			table.insert(wrong, name .. ": another shape " .. tostring(p.MeshSize))
		else
			p.Name, p.Size, p.Color, p.Material = name, m[2], Color3.new(1, 1, 1), Enum.Material.Plaster
			p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
			p.Parent = folder
		end
		left -= 1
	end)
end
local t0 = os.clock()
while left > 0 and os.clock() - t0 < 60 do task.wait(0.1) end
if left > 0 or #wrong > 0 then
	folder:Destroy()
	return "stopped, nothing changed: " .. left .. " models did not answer; " .. table.concat(wrong, "; ")
end
local bak = SS:FindFirstChild("GrassLookBefore2b")
if not bak then
	bak = Instance.new("Folder")
	bak.Name = "GrassLookBefore2b"
	bak.Parent = SS
end
local old = RS:FindFirstChild("GrassMeadowParts")
if old then old:Destroy() end
folder.Parent = RS
local said = {}
for _, n in { "WorldTouch", "GrassMeadowMeshes", "GrassMeadow", "GrassRings", "GrassTouch", "GrassSystem", "GrassReactions" } do
	local m = RS:FindFirstChild(n)
	table.insert(said, n .. " " .. (m and #m.Source or "MISSING"))
end
-- 4. with the mist look in the file: its repaint must leave the blades alone
local look = "no mist look in this file"
for _, d in game:GetService("StarterPlayer"):GetDescendants() do
	if d:IsA("LocalScript") and d.Name == "MistAweExtra" then
		local a, b = string.find(d.Source, 'workspace:FindFirstChild("ClientGrass"), ', 1, true)
		if a then
			local c = d:Clone()
			c.Name, c.Disabled = "MistAweExtra_before", true
			if not bak:FindFirstChild(c.Name) then c.Parent = bak end
			d.Source = string.sub(d.Source, 1, a - 1) .. string.sub(d.Source, b + 1)
			look = "mist look: blades taken out of its repaint"
		else
			look = "mist look: nothing to change"
		end
	end
end
table.sort(said)
return "step 2b in: " .. #folder:GetChildren() .. " models, " .. table.concat(said, ", ") .. "; " .. look
