--!strict
-- Purpose: shows her blessing over the whole screen: her coils slide past in the dark, eyes open between them, her head comes down to the swimmer and gives the light.
-- Dependencies: GoddessStage (where everything is), GoddessPose (her own movement), CharacterPreview (copy of the swimmer), QualityService; models in ReplicatedStorage.SeaGoddess, filed by install_goddess_body.lua.
-- Public: ready() -> are her models here; play(seconds) -> shown?, stop().
--   It is a picture of its own (ViewportFrames), so no sea floor, weather or fog of the place can stand in her way and nothing in the place has to change.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Stage = require((script.Parent :: any):WaitForChild("GoddessStage")) :: any
local Pose = require((script.Parent :: any):WaitForChild("GoddessPose")) :: any
local Preview = require(ReplicatedStorage:WaitForChild("CharacterPreview")) :: any
local Quality = require(ReplicatedStorage:WaitForChild("QualityService")) :: any

local CFG = {
	Layer = 11, -- over the player's own bars, under the words of the sea
	Scale = 0.25, -- studs in the picture for one stud of the scene
	Water = Color3.fromHex("#04090B"),
	Ambient = Color3.fromHex("#3F555B"),
	Sun = Color3.fromHex("#B4D3D8"),
	SunFrom = Vector3.new(-0.25, 0.86, -0.42),
	Given = Color3.fromHex("#E4F8F9"), -- the light she gives
	Hers = Color3.fromHex("#E6F4F6"), -- her own paleness, as the light reaches her
	Haze = { Near = 520, Deep = 900, Bend = 1.25 }, -- the water swallows what is far
	Veil = { Color = Color3.fromHex("#1D3A3E"), Flat = 0.12 }, -- thin water between her and what lies behind her
	Halo = { -- the pale light in the water behind her head: across, down, radius in screen heights, strength
		Color = Color3.fromHex("#86AEB2"),
		At = { { 0.56, 0.3, 0.95, 0.5 }, { 0.66, 0.45, 0.42, 0.42 } },
	},
	Light = { { 36, 0.6 }, { 15, 0.85 }, { 7, 1 } }, -- the light she gives, soft pictures on each other: studs across, strength
	Lit = Color3.fromHex("#93B4B8"), -- how that light fills the shadows on the swimmer
	In = 1.1, Out = 1.3, Dark = 0.7, -- seconds: her picture comes, goes, and the dark before it
	Motes = 46,
	Parts = { "Goddess", "CoilL", "CoilM", "CoilS", "Eye" },
}

type Joint = { bone: Bone, rest: CFrame, turn: CFrame }
type Body = { mesh: MeshPart, skin: SurfaceAppearance?, joints: { Joint } }

local Scene = {}
local running: (() -> ())? = nil

local V3 = function(v: any): Vector3
	return Vector3.new(v.x, v.y, v.z)
end

function Scene.ready(): boolean
	local folder = ReplicatedStorage:FindFirstChild("SeaGoddess")
	if not (folder and folder:GetAttribute("Glow")) then
		return false
	end
	for _, name in CFG.Parts do
		if not folder:FindFirstChild(name) then
			return false
		end
	end
	return true
end

---------------------------------------------------------------------- models

-- A copy of a model with its bones in the order of `names`. rest: where a bone lies in the model, turn: how it is turned there.
local function body(name: string, names: { string }, world: Instance): Body
	local mesh = ((ReplicatedStorage :: any).SeaGoddess:FindFirstChild(name) :: MeshPart):Clone()
	mesh.Anchored, mesh.CastShadow = true, false
	local seat = mesh:GetAttribute("Rest") :: CFrame
	local bones: { [string]: Bone } = {}
	for _, d in mesh:GetDescendants() do
		if d:IsA("Bone") then
			bones[d.Name] = d
		end
	end
	local joints = {}
	for i, n in names do
		local bone = bones[n]
		local rest, up = bone.CFrame, bone.Parent
		while up ~= mesh do
			if up and up:IsA("Bone") then
				rest = up.CFrame * rest
			end
			up = up and up.Parent
		end
		rest = seat * rest
		joints[i] = { bone = bone, rest = rest, turn = rest.Rotation }
	end
	mesh.Parent = world
	return { mesh = mesh, skin = mesh:FindFirstChildOfClass("SurfaceAppearance"), joints = joints }
end

local function haze(far: number): number
	return math.exp(-((math.max(far - CFG.Haze.Near, 0) / CFG.Haze.Deep) ^ CFG.Haze.Bend))
end
local function tint(b: Body, color: Color3)
	if b.skin then
		b.skin.Color = color
	end
	b.mesh.Color = color
end

-- bones that hang on nothing but the root: each is put where the stage says
local function lay(b: Body, coil: any)
	local seat = b.mesh:GetAttribute("Rest") :: CFrame
	local middle = V3(coil.places[#coil.places // 2]) * CFG.Scale
	b.mesh.CFrame = CFrame.new(middle) * seat
	for i, j in b.joints do
		local up, aim = V3(coil.ups[i]), V3(coil.aims[i])
		local place = CFrame.fromMatrix(V3(coil.places[i]) * CFG.Scale - middle, up:Cross(aim), up, aim)
		j.bone.Transform = j.rest:Inverse() * place * j.turn
	end
end

---------------------------------------------------------------------- her own movement

local function decode(text: string): { number }
	local value: { [number]: number } = {}
	for i = 1, 64 do
		value[string.byte("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/", i)] = i - 1
	end
	local out = table.create(#text * 3 // 4)
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local n = value[a] * 262144 + value[b] * 4096 + (value[c] or 0) * 64 + (value[d] or 0)
		table.insert(out, n // 65536)
		table.insert(out, n // 256 % 256)
		table.insert(out, n % 256)
	end
	return out
end

local function joints(): { string }
	local names = table.create(#Pose.Joints)
	for i, j in Pose.Joints do
		names[i] = j[1]
	end
	return names
end

-- turns of every joint at every key, already as each bone counts them
local function keys(b: Body): { { Vector3 } }
	local steps, out = decode(Pose.Steps), table.create(Pose.Keys)
	local n = 0
	for k = 1, Pose.Keys do
		local row = table.create(#b.joints)
		for i, j in b.joints do
			local def = Pose.Joints[i]
			local s = def[5] / 127
			local turn = Vector3.new(def[2] + (steps[n + 1] - 128) * s, def[3] + (steps[n + 2] - 128) * s, def[4] + (steps[n + 3] - 128) * s)
			row[i] = j.turn:VectorToObjectSpace(turn)
			n += 3
		end
		out[k] = row
	end
	return out
end

local function swim(b: Body, table_: { { Vector3 } }, t: number): CFrame
	local x = math.clamp(t / Pose.Step, 0, Pose.Keys - 1.001)
	local i = math.floor(x)
	local f = x - i
	local f2, f3 = f * f, f * f * f
	-- a soft line through four keys
	local wa, wb, wc, wd = (-f + 2 * f2 - f3) / 2, (2 - 5 * f2 + 3 * f3) / 2, (f + 4 * f2 - 3 * f3) / 2, (f3 - f2) / 2
	local ia, ib, ic, id = math.max(i, 1), i + 1, i + 2, math.min(i + 3, Pose.Keys)
	local A, B, C, D = table_[ia], table_[ib], table_[ic], table_[id]
	for n, j in b.joints do
		local turn = A[n] * wa + B[n] * wb + C[n] * wc + D[n] * wd
		local angle = turn.Magnitude
		j.bone.Transform = if angle > 1e-5 then CFrame.fromAxisAngle(turn / angle, angle) else CFrame.identity
	end
	local at = Pose.At
	local p = V3(at[ia] * wa + at[ib] * wb + at[ic] * wc + at[id] * wd) * CFG.Scale
	local r = Pose.Place
	return CFrame.new(p.X, p.Y, p.Z, r[1], r[2], r[3], r[4], r[5], r[6], r[7], r[8], r[9])
end

---------------------------------------------------------------------- the picture

local function window(parent: Instance, z: number): (ViewportFrame, WorldModel, Camera)
	local v = Instance.new("ViewportFrame")
	v.Size, v.BackgroundTransparency, v.ZIndex = UDim2.fromScale(1, 1), 1, z
	v.Ambient, v.LightColor, v.LightDirection = CFG.Ambient, CFG.Sun, -CFG.SunFrom.Unit
	v.ImageTransparency = 1
	local world = Instance.new("WorldModel")
	world.Parent = v
	local eye = Instance.new("Camera")
	eye.FieldOfView, eye.CFrame = Stage.Tilt, CFrame.lookAt(Vector3.zero, Vector3.zAxis)
	eye.Parent = v
	v.CurrentCamera = eye
	v.Parent = parent
	return v, world, eye
end

local function round(parent: Instance, color: Color3, size: UDim2, z: number): Frame
	local f = Instance.new("Frame")
	f.AnchorPoint, f.Position, f.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), size
	f.BackgroundColor3, f.BorderSizePixel, f.ZIndex = color, 0, z
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.5, 0)
	c.Parent = f
	f.Parent = parent
	return f
end

-- a soft round light, sizes in screen heights
local function soft(parent: Instance, color: Color3, z: number): ImageLabel
	local i = Instance.new("ImageLabel")
	i.Image = (ReplicatedStorage :: any).SeaGoddess:GetAttribute("Glow")
	i.ImageColor3, i.ImageTransparency, i.BackgroundTransparency, i.ZIndex = color, 1, 1, z
	i.AnchorPoint, i.SizeConstraint = Vector2.new(0.5, 0.5), Enum.SizeConstraint.RelativeYY
	i.Parent = parent
	return i
end

local HALF = math.tan(math.rad(Stage.Tilt / 2))
-- where a place of the scene falls on the screen: across and down, 0 to 1
local function seen(p: Vector3, wide: number): UDim2
	return UDim2.fromScale(0.5 - p.X / p.Z / HALF / wide / 2, 0.5 - p.Y / p.Z / HALF / 2)
end

local function swimmer(world: Instance): Model?
	local character = Players.LocalPlayer.Character
	local copy: Model? = character and Preview.cloneCharacter(character)
	if not copy then
		return nil
	end
	local human = copy:FindFirstChildOfClass("Humanoid")
	if human then
		human.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		human.EvaluateStateMachine = false
	end
	for _, d in copy:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	copy.Parent = world
	return copy
end

function Scene.stop()
	if running then
		running()
	end
end

function Scene.play(seconds: number): boolean
	if not Scene.ready() then
		return false
	end
	Scene.stop()
	local plain = Quality.GetLevel() == 0

	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "SeaBlessing", CFG.Layer, true, false
	local water = Instance.new("Frame")
	water.Size, water.BackgroundColor3, water.BorderSizePixel, water.BackgroundTransparency = UDim2.fromScale(1, 1), CFG.Water, 0, 1
	water.Parent = gui

	-- three pictures behind each other, so pale water can lie between them
	local far, farWorld = window(water, 2)
	local veil = Instance.new("Frame")
	veil.Size, veil.BackgroundColor3, veil.BorderSizePixel, veil.BackgroundTransparency, veil.ZIndex = UDim2.fromScale(1, 1), CFG.Veil.Color, 0, 1, 3
	veil.Parent = water
	local halo: { ImageLabel } = {}
	for i, h in CFG.Halo.At do
		halo[i] = soft(water, CFG.Halo.Color, 3)
		halo[i].Position, halo[i].Size = UDim2.fromScale(h[1], h[2]), UDim2.fromScale(2 * h[3], 2 * h[3])
	end
	local mid, midWorld = window(water, 4) -- she, and the coils no farther off than she is
	local near, nearWorld = window(water, 8) -- the swimmer, in front of the light
	local her = body("Goddess", joints(), midWorld)
	local seat = her.mesh:GetAttribute("Rest") :: CFrame
	local moves = keys(her)
	local names = {}
	for i = 1, 24 do
		names[i] = "c" .. i - 1
	end
	local coils: { Body } = {}
	for i, coil in Stage.coils(0) do
		coils[i] = body("Coil" .. coil.mesh, names, if coil.near then midWorld else farWorld)
		local mid = V3(coil.places[12])
		tint(coils[i], Color3.new():Lerp(Color3.new(1, 1, 1), haze(mid.Magnitude)))
	end
	local eyes: { MeshPart } = {}
	local eyeSeat = ((ReplicatedStorage :: any).SeaGoddess.Eye:GetAttribute("Rest") :: CFrame).Position
	for i, look in Stage.eyes(0) do
		local mesh = ((ReplicatedStorage :: any).SeaGoddess.Eye :: MeshPart):Clone()
		mesh.Anchored, mesh.CastShadow = true, false
		mesh.Size *= look.size
		eyes[i] = mesh
	end
	local you = swimmer(nearWorld)

	local glow: { ImageLabel } = {}
	for i in CFG.Light do
		glow[i] = soft(water, CFG.Given, 7)
	end
	local motes: { { frame: Frame, at: Vector3, drift: number } } = {}
	local chance = Random.new(8)
	for i = 1, plain and 0 or CFG.Motes do
		local z = 60 + chance:NextNumber() ^ 1.6 * 500
		local size = 0.0016 + 0.0028 * chance:NextNumber()
		local f = round(water, CFG.Sun, UDim2.fromScale(size, size), 5)
		f.SizeConstraint = Enum.SizeConstraint.RelativeYY
		f.BackgroundTransparency = 1
		motes[i] = { frame = f, at = Vector3.new(chance:NextNumber(-1, 1) * z * HALF * 1.8, chance:NextNumber(-1, 1) * z * HALF, z), drift = chance:NextNumber(0.1, 0.9) }
	end
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local began = os.clock()
	local beat: RBXScriptConnection
	local function finish()
		beat:Disconnect()
		gui:Destroy()
		running = nil
	end
	running = finish

	local function draw()
		local past = os.clock() - began
		if past >= seconds then
			finish()
			return
		end
		local t = past * Stage.Seconds / seconds
		local left = seconds - past
		-- first the dark, then she; at the end she goes and the dark lifts
		water.BackgroundTransparency = 1 - math.clamp(past / CFG.Dark, 0, 1) * math.clamp(left / CFG.Dark, 0, 1)
		local shown = math.clamp((past - CFG.Dark) / CFG.In, 0, 1) * math.clamp((left - CFG.Dark) / CFG.Out, 0, 1)
		far.ImageTransparency, mid.ImageTransparency, near.ImageTransparency = 1 - shown, 1 - shown, 1 - shown
		veil.BackgroundTransparency = 1 - CFG.Veil.Flat * shown
		if shown <= 0 then
			return
		end
		local screen = water.AbsoluteSize
		local wide = screen.X / math.max(screen.Y, 1)

		for i, coil in Stage.coils(t) do
			lay(coils[i], coil)
		end
		for i, look in Stage.eyes(t) do
			local mesh = eyes[i]
			if look.open < 0.01 then
				mesh.Parent = nil
				continue
			end
			local back = V3(look.back)
			local right = Vector3.yAxis:Cross(back).Unit
			mesh.CFrame = CFrame.fromMatrix(V3(look.at) * CFG.Scale, right, back:Cross(right), back) * CFrame.Angles(0, look.yaw, 0) * CFrame.Angles(look.pitch, 0, 0) * CFrame.new(eyeSeat * look.size)
			mesh.Parent = if look.near then midWorld else farWorld
		end
		local place = swim(her, moves, t)
		her.mesh.CFrame = place * seat
		local mouth = (place * her.joints[1].rest.Position) / CFG.Scale
		tint(her, Color3.new():Lerp(CFG.Hers, haze(mouth.Magnitude)))
		local at, strength = Stage.light(t, vector.create(mouth.X, mouth.Y, mouth.Z))
		local light = V3(at)
		for i, l in CFG.Light do
			local size = l[1] / light.Z / HALF / 2
			glow[i].Position, glow[i].Size = seen(light, wide), UDim2.fromScale(size, size)
			glow[i].ImageTransparency = 1 - l[2] * strength * shown
		end
		-- her light in the water grows as her head comes near and dies as she leaves
		local present = Stage.key(t, { 0.2, 0.25, 4.6, 1, 11.6, 1, 13.6, 0.2 }) * shown
		for i, h in CFG.Halo.At do
			halo[i].ImageTransparency = 1 - h[4] * present
		end
		if you then
			local p, yaw, pitch = Stage.swimmer(t)
			you:PivotTo(CFrame.new(V3(p)) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(-pitch, 0, 0)) -- a character looks along -z, the film's along +z
			local close = strength * math.clamp(1.15 - (light - V3(p)).Magnitude / 420, 0, 1)
			near.LightColor = CFG.Sun:Lerp(CFG.Given, close)
			-- it hangs behind the swimmer; shone from there it would leave the side we see dark, so it shines from this side
			local lamp = light * ((p.z - 10) / light.Z)
			near.LightDirection = (-CFG.SunFrom.Unit):Lerp((V3(p) - lamp).Unit, close)
			near.Ambient = CFG.Ambient:Lerp(CFG.Lit, close)
		end
		for _, m in motes do
			m.frame.Position = seen(m.at + Vector3.new(0, m.drift * t * m.at.Z * 0.003, 0), wide)
			m.frame.BackgroundTransparency = 1 - 0.3 * m.drift * shown
		end
	end
	beat = RunService.PreRender:Connect(draw)
	draw()
	return true
end

return Scene
