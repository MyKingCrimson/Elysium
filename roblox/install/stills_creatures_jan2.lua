-- Purpose: the camera places for the three new creature pictures of Jan 2. Changes nothing in the place; only for Play, twice with the same WHICH: first on the Server, then on the Client.
-- Dependencies: ServerStorage.SpawnCreature, CollectionService tag "Creature" with the attribute Kind, CreatureData. Needs the creature repair with the balls (4-23 again) for ElderRest.
-- Public: WHICH = "Drake" | "WolfHis" | "ElderRest" | "off"; AT = nil (where the player stands) or a Vector3 on open, level ground. Client: interface off, camera held; "off" gives both back.
-- Time: dusk, ClockTime 18.3, set the way you set it for the other stills. Wait 4 seconds after the Client part, so that the finest meshes show and the creature stands still.
local WHICH = "Drake"
local AT: Vector3? = nil

-- seen from the spot on the ground under the creature, its front is -Z, in studs. Tried on the models offline: nothing is cut off at 16:9 or wider.
local PLACES: { [string]: any } = {
	Drake = { eye = Vector3.new(82, 15, -50), look = Vector3.new(4, 18, 20), fov = 58, person = Vector3.new(24, 0, -40), free = 110 }, -- from the front, aside: whole head, all four tails behind him
	WolfHis = { eye = Vector3.new(2.5, 2.2, -15.5), look = Vector3.new(0, 3.7, 0), fov = 50, person = Vector3.new(7, 0, -30), free = 35 }, -- from the front at knee height. SHORT grass or a road: in tall grass its feet are hidden, as in m-WolfHis.png
	ElderRest = { eye = Vector3.new(-22, 8, -92), look = Vector3.new(0, 25, 0), fov = 50, person = Vector3.new(-6, 0, -52), free = 100 }, -- the whole stalks; nearer than 46 studs it would shell up
}

local RunService, Players, Tags = game:GetService("RunService"), game:GetService("Players"), game:GetService("CollectionService")
local place = PLACES[WHICH]
if RunService:IsServer() then
	if not place then return "nothing to do on the server" end
	local player = Players:GetPlayers()[1]
	local body = player and player.Character
	if not body then return "no player" end
	local hook = game:GetService("ServerStorage"):FindFirstChild("SpawnCreature")
	if not hook then return "no SpawnCreature" end
	local at = AT or body:GetPivot().Position
	local model = hook:Invoke(WHICH, at, { calm = true, facing = Vector3.new(0, 0, -1) })
	if not model then return WHICH .. " did not come" end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { model, body }
	local hit = workspace:Raycast(at + place.person + Vector3.new(0, 60, 0), Vector3.new(0, -200, 0), params)
	body:PivotTo(CFrame.new((if hit then hit.Position else at + place.person) + Vector3.new(0, 3.2, 0)) * CFrame.Angles(0, math.pi, 0)) -- looks at the creature
	return ("%s stands at %s; needs %d studs of open ground round it; now the Client part"):format(WHICH, tostring(model:GetPivot().Position), place.free)
end

local camera, gui = workspace.CurrentCamera, Players.LocalPlayer.PlayerGui
RunService:UnbindFromRenderStep("CreatureStill")
if not place then
	for _, one in gui:GetChildren() do
		if one:GetAttribute("StillOff") then one.Enabled = true one:SetAttribute("StillOff", nil) end
	end
	pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, true) end)
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Custom, 70
	return "camera and interface given back"
end
local model
for _, one in Tags:GetTagged("Creature") do
	if one:GetAttribute("Kind") == WHICH then model = one end -- the last one that came
end
local root = model and model.PrimaryPart
if not root then return WHICH .. " is not here" end
local kind = require(game:GetService("ReplicatedStorage").CreatureData).Kinds[WHICH]
local ground = root.CFrame * CFrame.new(0, -(kind.float + kind.root.Y / 2), 0)
local _, yaw = ground:ToEulerAnglesYXZ()
ground = CFrame.new(ground.Position) * CFrame.Angles(0, yaw, 0)
local view = CFrame.lookAt(ground * place.eye, ground * place.look)
for _, one in gui:GetChildren() do
	if one:IsA("ScreenGui") and one.Enabled then one.Enabled = false one:SetAttribute("StillOff", true) end
end
pcall(function() game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.All, false) end)
camera.CameraType = Enum.CameraType.Scriptable
RunService:BindToRenderStep("CreatureStill", Enum.RenderPriority.Last.Value, function()
	camera.CFrame, camera.FieldOfView = view, place.fov
end)
return WHICH .. ": camera stands"
