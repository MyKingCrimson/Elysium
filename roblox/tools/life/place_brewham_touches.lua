-- Purpose: three touches to Brewham's things: a step behind the baker's counter, the tavern's lantern out in front of the bench so it
--   lights the faces, and beer foam of many small bubbles. Studio, EDIT mode; safe to run again.
-- Dependencies: Workspace.ElysiumMap.RemakeVillages.Brewham.LivedIn (the map's own parts). Report: the output.
local GROUND = 159.4
local BAKER = CFrame.new(-6621.7, GROUND, -3027.3) * CFrame.Angles(0, math.rad(146), 0) -- LifeMaps brewham stall_2
local LANTERN = Vector3.new(-6532.5, 164.65, -3061.8) -- 2.9 in front of the drinkers, its foot 5.2 over the ground
local ALE_TOP, RIM, PADDLE = 161.5, 1.58, 0.85
local WOOD, WOOD_LIGHT, WOOD_DARK = Color3.fromRGB(122, 84, 56), Color3.fromRGB(138, 97, 64), Color3.fromRGB(62, 43, 31)
local FOAM = { Color3.fromRGB(243, 232, 204), Color3.fromRGB(236, 220, 184), Color3.fromRGB(226, 205, 162) }

local map = workspace.ElysiumMap
local lived = map.RemakeVillages.Brewham.LivedIn
local function still(p: BasePart)
	p.Anchored, p.CanTouch, p.CanQuery, p.CanCollide, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
end
local function fresh(name: string): Folder
	local old = map:FindFirstChild(name)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = name
	return folder
end

local step = fresh("BrewhamBakerStep")
local function board(name: string, at: Vector3, size: Vector3, color: Color3)
	local p = Instance.new("Part")
	p.Name, p.Size, p.CFrame, p.Color, p.Material = name, size, BAKER * CFrame.new(at), color, Enum.Material.WoodPlanks
	still(p)
	p.Parent = step
end
board("Inside", Vector3.new(0, 0.19, 0), Vector3.new(3.2, 0.38, 1.6), WOOD_DARK)
for i = 0, 1 do
	board("Top", Vector3.new(0, 0.44, -0.46 + i * 0.92), Vector3.new(3.5, 0.12, 0.88), if i == 0 then WOOD_LIGHT else WOOD)
end
step.Parent = map

-- the lantern: the bracket turned from the wall to the bench, everything that hangs on it goes along
local lantern = lived.TavernLantern
local shift = LANTERN - lantern.Position
if shift.Magnitude > 0.01 then
	for _, p in ipairs(lived:GetChildren()) do
		if p.Name == "LanternCap" and (p.Position - lantern.Position).Magnitude < 1.5 then
			p.Position += shift
		end
	end
	lantern.Position = LANTERN
end
local post, arm
for _, p in ipairs(lived:GetChildren()) do
	if p.Name == "TavernPost" then
		if p.Size.Y > 3 then post = p else arm = p end
	end
end
local from = Vector3.new(post.Position.X, 165.28, post.Position.Z)
local to = Vector3.new(LANTERN.X, 165.28, LANTERN.Z)
arm.Size = Vector3.new(0.24, 0.24, (to - from).Magnitude + 0.3)
arm.CFrame = CFrame.lookAt((from + to) / 2, to)

-- foam: a wreath along the staves, denser in some places, and a loose ring where the paddle goes round
local vats = {}
for _, p in ipairs(lived:GetChildren()) do
	if p.Name == "VatAle" then
		table.insert(vats, p.Position)
	elseif p.Name == "VatFoam" then
		p:Destroy()
	end
end
local foam, n = fresh("BrewhamFoam"), 0
local rng = Random.new(7)
local function bubble(c: Vector3, turn: number, r: number, size: number)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Name, p.Size, p.Color, p.Material = "Foam", Vector3.one * size, FOAM[rng:NextInteger(1, 3)], Enum.Material.SmoothPlastic
	p.Position = Vector3.new(c.X + math.cos(turn) * r, ALE_TOP - size * 0.12, c.Z + math.sin(turn) * r)
	still(p)
	p.Parent = foam
	n += 1
end
for _, c in ipairs(vats) do
	for i = 1, 34 do
		local turn = i / 34 * 2 * math.pi + rng:NextNumber(-0.06, 0.06)
		local thick = math.max(0, math.sin(turn * 3 + c.X)) -- three thicker drifts
		bubble(c, turn, RIM - rng:NextNumber(0, 0.06) , rng:NextNumber(0.16, 0.26) + 0.08 * thick)
		if thick > 0.5 then
			bubble(c, turn, RIM - rng:NextNumber(0.2, 0.32), rng:NextNumber(0.12, 0.22))
		end
	end
	for _ = 1, 14 do
		bubble(c, rng:NextNumber(0, 2 * math.pi), PADDLE + rng:NextNumber(-0.16, 0.16), rng:NextNumber(0.08, 0.16))
	end
end
foam.Parent = map
print(string.format("[ElysiumLore] baker's step, lantern in front of the bench, %d bubbles in %d vats", n, #vats))
