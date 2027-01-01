-- Purpose: puts imported things of daily life (Prop*: harbour_props.fbx, fishing_bay_props.fbx, auramvale_props.fbx, timber_props.fbx, astorre_props.fbx, hand_tools.fbx, pack_axholm_props.fbx, pack_lumengard_props.fbx) where it looks for them: MeshParts in
--   ReplicatedStorage.LifePropModels. Studio, EDIT mode, after the 3D Importer; safe to run again.
-- Dependencies: none. Report: ServerStorage.LifePropsReport.
local SIZES = {
	PropPole = Vector3.new(0.185, 0.185, 10.15), PropTub = Vector3.new(1.62, 2.835, 1.62), PropBarrel = Vector3.new(2.5, 1.958, 1.985),
	PropHaulNet = Vector3.new(4.458, 2.079, 6.3), PropHaulRope = Vector3.new(0.107, 0.124, 4), PropHaulCoil = Vector3.new(2.05, 0.212, 2.181),
	PropHaulPost = Vector3.new(0.594, 3.3, 0.566), PropHaulTrail = Vector3.new(3.007, 0.004, 4), PropHaulFish = Vector3.new(1.287, 0.34, 0.19),
	PropFlowerBasket = Vector3.new(1.256, 1.523, 1.166), PropEmptyBasket = Vector3.new(1.219, 1.523, 0.951), PropPosy = Vector3.new(0.911, 1.189, 0.628),
	PropSpearRibbon = Vector3.new(0.514, 1, 0.35),
	PropStool = Vector3.new(1.27, 1.41, 1.33),
	PropStreetBroom = Vector3.new(1.692, 6.983, 0.37), PropTray = Vector3.new(3.097, 0.6, 1.32), PropSlungCask = Vector3.new(1.775, 2.617, 2.24),
	PropClothRoll = Vector3.new(2, 0.528, 0.52), PropShutterPole = Vector3.new(0.211, 6.171, 0.37), PropSlate = Vector3.new(1.33, 1.43, 0.14),
	PropChalk = Vector3.new(0.097, 0.36, 0.095), PropWatchStaff = Vector3.new(0.86, 6.09, 0.192),
	PropCrossSaw = Vector3.new(5.75, 2.16, 0.25), PropBarkIron = Vector3.new(0.54, 5.21, 0.231), PropHookPole = Vector3.new(0.32, 5.319, 1.224),
	PropRaftPole = Vector3.new(0.207, 8.201, 0.38), PropMarkHammer = Vector3.new(0.49, 1.898, 0.8), PropCampLadle = Vector3.new(0.64, 2.25, 0.647),
	PropCampBowl = Vector3.new(1.2, 0.48, 1.209), PropBarkStrip = Vector3.new(0.832, 1.161, 0.469), PropLogMark = Vector3.new(0.457, 0.471, 0.024),
	PropCookPot = Vector3.new(2.135, 2.159, 2.107),
	PropScaleGrip = Vector3.new(1.4, 0.729, 0.139),
	PropScaleBeam = Vector3.new(2.565, 0.545, 0.21),
	PropScalePanW = Vector3.new(1.149, 1.08, 1.149),
	PropScalePanO = Vector3.new(1.149, 1.111, 1.149),
	PropScaleWeight = Vector3.new(0.326, 0.424, 0.33),
	PropShoulderPlate = Vector3.new(1.645, 1.825, 1.337),
	PropMeasureRibbon = Vector3.new(0.24, 1.001, 0.054),
	PropTicketBoard = Vector3.new(1.4, 1.52, 0.19),
	PropLiftTicket = Vector3.new(0.22, 0.4, 0.055),
	PropScrubBrush = Vector3.new(0.561, 4.732, 1.35),
	PropSudsPail = Vector3.new(1.512, 1.23, 1.48),
	PropHandBell = Vector3.new(0.992, 1.74, 1.008),
	PropClothRod = Vector3.new(2.32, 0.192, 0.192),
	PropClothPiece = Vector3.new(1.8, 0.46, 0.024),
	PropRingStaff = Vector3.new(1.155, 6.202, 0.284),
	PropSquareGlass = Vector3.new(1.24, 1.44, 0.911),
	PropHammer = Vector3.new(0.3, 1.72, 0.68), PropMallet = Vector3.new(0.491, 2.16, 0.72), PropBroom = Vector3.new(0.743, 5.194, 0.445), PropRake = Vector3.new(1.64, 5.66, 0.312),
	PropReading = Vector3.new(0.94, 0.15, 0.68), PropBowl = Vector3.new(0.786, 0.32, 0.786), PropTrowel = Vector3.new(0.5, 1.33, 0.186), PropCoin = Vector3.new(0.288, 0.288, 0.024),
	PropPail = Vector3.new(0.94, 1.201, 0.94), PropShopping = Vector3.new(1.179, 1.059, 0.92), PropCatch = Vector3.new(1.475, 0.515, 1.104), PropGrapes = Vector3.new(1.179, 1.059, 0.92),
	PropGlassPost = Vector3.new(1.5, 2.65, 1.115),
	PropWoodStick = Vector3.new(0.445, 4.292, 0.24), PropWoodRagsA = Vector3.new(1.931, 2.484, 0.144), PropWoodRagsB = Vector3.new(1.977, 2.566, 0.15), PropCrook = Vector3.new(0.737, 6.241, 0.163), PropSheaf = Vector3.new(1.432, 3.27, 1.44), PropBillets = Vector3.new(3.922, 0.731, 1.24),
	PropTurf = Vector3.new(1.863, 1.05, 1.301), PropCoalRake = Vector3.new(1.9, 4.916, 0.469), PropSmokePot = Vector3.new(0.77, 0.86, 1.435),
	-- Axholm (pack_axholm_props.fbx)
	PropSplitLog = Vector3.new(5.821, 3.452, 2.691), PropOar = Vector3.new(7, 3.149, 1.435), PropDrawknife = Vector3.new(1.39, 0.146, 0.584), PropKnitting = Vector3.new(1.248, 0.824, 0.368), PropSeedling = Vector3.new(0.576, 1.44, 0.576), PropPelt = Vector3.new(2.636, 1.371, 1.38), PropToyBoat = Vector3.new(1.154, 0.99, 0.524), PropSailCloth = Vector3.new(2.352, 2.67, 1.914), PropTarPaddle = Vector3.new(0.4, 4.6, 0.16), PropTarKettle = Vector3.new(2.35, 1.629, 2.159), PropAshStaff = Vector3.new(0.288, 5.26, 0.288), PropChalkBoard = Vector3.new(1.9, 1.2, 0.095),
	-- Lumengard (pack_lumengard_props.fbx)
	PropAshHook = Vector3.new(0.314, 5.550, 0.621), PropBellRope = Vector3.new(0.410, 6.015, 0.300), PropBlankets = Vector3.new(1.720, 1.155, 1.060), PropBricks = Vector3.new(2.500, 0.735, 0.800), PropEmberPot = Vector3.new(1.017, 1.864, 1.013), PropFishPole = Vector3.new(4.200, 1.414, 0.237), PropHay = Vector3.new(1.950, 0.775, 0.760), PropHourglass = Vector3.new(0.663, 0.980, 0.697), PropLimeHoe = Vector3.new(0.600, 3.509, 0.234), PropLongBrush = Vector3.new(0.231, 2.510, 0.231), PropLongChisel = Vector3.new(0.300, 2.440, 0.190), PropMortar = Vector3.new(0.904, 0.550, 0.904), PropPaintCup = Vector3.new(0.468, 0.350, 0.492), PropPestle = Vector3.new(0.195, 0.820, 0.190), PropPetition = Vector3.new(1.626, 0.465, 1.277), PropPlan = Vector3.new(1.696, 1.000, 0.163), PropReports = Vector3.new(1.037, 0.685, 0.801), PropSack = Vector3.new(1.059, 0.914, 2.932), PropStoneMallet = Vector3.new(0.668, 2.280, 0.668), PropWheel = Vector3.new(3.226, 3.250, 0.680), PropReservoir = Vector3.new(1.443, 2.900, 1.518), PropBlock = Vector3.new(2.639, 2.519, 2.133), PropNameSlab = Vector3.new(2.300, 3.468, 1.377), PropLimeTub = Vector3.new(2.575, 1.130, 1.751), PropAnvil = Vector3.new(1.802, 2.585, 1.400),
}

local RS, report = game:GetService("ReplicatedStorage"), {}
local folder = RS:FindFirstChild("LifePropModels") or Instance.new("Folder")
folder.Name, folder.Parent = "LifePropModels", RS

local imported = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("MeshPart") and SIZES[d.Name] then
		imported[d.Name] = d
	end
end
for name, size in pairs(SIZES) do
	local p = imported[name]
	if p then
		local holder = p.Parent
		local old = folder:FindFirstChild(name)
		if old then
			old:Destroy()
		end
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, false, true
		p.CollisionFidelity = Enum.CollisionFidelity.Box
		p.CFrame, p.Parent = CFrame.identity, folder
		if holder:IsA("Model") and #holder:GetChildren() == 0 then
			holder:Destroy()
		end
	end
	local now = folder:FindFirstChild(name)
	if not now then
		table.insert(report, name .. " is not in the place: import its FBX first")
	else
		local off = (now.Size - size).Magnitude
		local painted = now:FindFirstChildOfClass("SurfaceAppearance") or now.TextureID ~= ""
		table.insert(report, name .. (if off < 0.05 then " in place" else " WRONG SIZE " .. tostring(now.Size)) .. (if painted then "" else ", NO TEXTURE"))
	end
end
table.sort(report)
local out = game:GetService("ServerStorage"):FindFirstChild("LifePropsReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "LifePropsReport", table.concat(report, "\n"), game:GetService("ServerStorage")
print("[ElysiumLore] things of daily life:\n" .. out.Value)
