-- Elysium: Wounds installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[WoundsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellData', hunks = { { [=[
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "open", square = true, min = 1 })
			end
]=], [=[
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "bare", square = true, min = 1 }) -- fabric does not drip: runs show on bare skin only
			end
]=] }, { [=[
	Drawn = { Lift = 0.022, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false,
		DarkSkin = { Below = 0.5, Tint = Color3.fromRGB(150, 128, 124) } },
	-- InjurySheet1..8 (v2 to v5 drawings, Dec 17); 0 until the installer uploads them. Their normal and roughness
]=], [=[
	Drawn = { Lift = 0.022, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false,
		DarkSkin = { Below = 0.5, Tint = Color3.fromRGB(150, 128, 124) },
		-- every other skin mark is multiplied by this: keeps the ink marks grey-plum, never tan
		SkinTint = Color3.fromRGB(214, 204, 214) },
	-- InjurySheet1..8 (v2 to v5 drawings, Dec 17); 0 until the installer uploads them. Their normal and roughness
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellFX', hunks = { { [=[
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and (piece or garment) then
			tint = ((piece and piece.Color) or garment :: Color3):Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == nil and not piece then
			-- on dark skin a mark must darken it, never lighten it to pink: the drawing is multiplied down
			local skin = host.Color
			if 0.299 * skin.R + 0.587 * skin.G + 0.114 * skin.B < MEND.Drawn.DarkSkin.Below then tint = MEND.Drawn.DarkSkin.Tint end
		end
]=], [=[
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and piece then
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and garment then
			-- a tear in cloth shows the dark layer under it: the garment's own colour darkened, never lightened
			tint = garment:Lerp(MEND.Clothing.Shadow, MEND.Clothing.Darken)
		elseif def.tint == nil and not piece then
			-- skin marks are multiplied toward the house grey-plum; on dark skin further down, never lightened to pink
			local skin = host.Color
			tint = if 0.299 * skin.R + 0.587 * skin.G + 0.114 * skin.B < MEND.Drawn.DarkSkin.Below then MEND.Drawn.DarkSkin.Tint else MEND.Drawn.SkinTint
		end
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("WoundsInstallBackup") or Instance.new("Folder")
backup.Name = "WoundsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("WoundsInstallReport") or Instance.new("StringValue")
rv.Name = "WoundsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[WoundsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

