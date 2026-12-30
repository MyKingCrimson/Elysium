"""Dash copies from a pool, with caps (DashGhosts), instead of cloning whole bodies in CombatClient.
Installer: python3 roblox/loot/build_install.py --set ghosts"""
NAME = 'Ghosts'
OUT = 'install_ghosts.lua'
NEW = [('ReplicatedStorage.DashGhosts', 'ModuleScript', 'roblox/src/shared/DashGhosts.lua')]
COMBAT = [
('''local afterimages, fovKick
''',
'''local fovKick
'''),
('''---------------------------------------------------------------------------
-- Dash effects
---------------------------------------------------------------------------
local ghostFolder = Instance.new("Folder")
ghostFolder.Name = "DashGhosts"
ghostFolder.Parent = workspace

-- A fading copy of the body left behind along the dash.
local function ghost(char, color, transparency)
	local fade = {}
	for _, part in ipairs(char:GetDescendants()) do
		if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part.Transparency < 0.9 then
			local g = part:Clone()
			for _, c in ipairs(g:GetChildren()) do
				if not (c:IsA("SpecialMesh") or c:IsA("DataModelMesh")) then c:Destroy() end
			end
			g.Anchored = true
			g.CanCollide, g.CanQuery, g.CanTouch = false, false, false
			g.CastShadow = false
			g.Material = color and Enum.Material.Neon or Enum.Material.SmoothPlastic
			g.Color = color or ACFG.Hue.fog
			g.Transparency = transparency or 0.45
			if g:IsA("MeshPart") then g.TextureID = "" end
			g.CFrame = part.CFrame
			g.Parent = ghostFolder
			table.insert(fade, g)
		end
	end
	local info = TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, g in ipairs(fade) do
		TweenService:Create(g, info, { Transparency = 1 }):Play()
	end
	task.delay(0.35, function()
		for _, g in ipairs(fade) do g:Destroy() end
	end)
end

afterimages = function(char, kind)
	if kind == "blink" then
		-- a trail at the start and at the end of the step
		local def = ACFG.Dash.Kinds.blink
		local color = ACFG.Hue.tide
		ghost(char, color, 0.3)
		playSound(ACFG.Sounds.Blink, char:FindFirstChild("HumanoidRootPart"))
		task.delay((def.teleportAt + 1) / FPS, function()
			if char.Parent then ghost(char, color, 0.3) end
		end)
		return
	end
	for i = 0, (kind == "charge" and 1 or 2) do
		task.delay(i * 0.06, function()
			if char.Parent then ghost(char) end
		end)
	end
end

''',
'''---------------------------------------------------------------------------
-- Camera feel
---------------------------------------------------------------------------
'''),
('''	afterimages(char, kind)
''',
'''	GHOSTS.dash(char, kind, def.teleportAt and (def.teleportAt + 1) / FPS)
	if kind == "blink" then playSound(ACFG.Sounds.Blink, char:FindFirstChild("HumanoidRootPart")) end
'''),
('''local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
''',
'''local DEBUG = require(ReplicatedStorage:WaitForChild("WeaponDebug"))
local GHOSTS = require(ReplicatedStorage:WaitForChild("DashGhosts"))
'''),
]
PATCHES = [('StarterPlayer.StarterPlayerScripts.CombatClient', COMBAT)]
