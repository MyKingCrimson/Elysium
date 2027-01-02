-- A still camera that rides on a ship's deck, for pictures of her crew. Play, CLIENT command bar; run it again with OFF to get the normal camera back.
-- By day: F2, time 12. Shut every window first. Bulwark and Deepmaw have open decks; the Ironside's gun deck lies under a roof and stays dark, so hers is taken on the quarterdeck.
local HULL = "Bulwark" -- "Bulwark", "Deepmaw", "Ironside", or "OFF"
local VIEWS = { -- where the camera stands and what it looks at, in studs on the ship (+X starboard, +Z aft)
	Bulwark = { Vector3.new(-6, 43, 40), Vector3.new(3, 32, 0) }, -- main deck forward: a hauler, one who scrubs, one at the rail, one at the bow
	Deepmaw = { Vector3.new(5, 34, -72), Vector3.new(0, 21, -30) }, -- from the bow aft: hauler, two who scrub, the carpenter, the rail
	Ironside = { Vector3.new(7, 33, 62), Vector3.new(-7, 29, 44) }, -- quarterdeck: officer and lookout
}
local NAME = "ElysiumDeckCamera"
local Run, lens = game:GetService("RunService"), workspace.CurrentCamera
pcall(function() Run:UnbindFromRenderStep(NAME) end)
lens.CameraType, lens.FieldOfView = Enum.CameraType.Custom, 70
if HULL ~= "OFF" then
	local source = game:GetService("ReplicatedStorage").ShipMeshes[HULL]
	local part, rest, best = nil, nil, math.huge
	for _, ship in workspace:WaitForChild("ClientShips"):GetChildren() do -- the nearest ship of this kind
		for _, p in source:GetDescendants() do
			local d = p:IsA("MeshPart") and not p.Name:find("^Sail") and not p.Name:find("^Oar") and not p.Name:find("^Mast") and ship:FindFirstChild(p.Name, true)
			if d and d:IsA("MeshPart") and d.MeshId == p.MeshId then
				local far = (d.Position - lens.CFrame.Position).Magnitude
				if far < best then part, rest, best = d, p.CFrame, far end
				break
			end
		end
	end
	assert(part, "no " .. HULL .. " in sight: F2, Ships, and stand on her deck")
	local at = CFrame.lookAt(VIEWS[HULL][1], VIEWS[HULL][2])
	Run:BindToRenderStep(NAME, Enum.RenderPriority.Last.Value + 10, function()
		lens.CameraType = Enum.CameraType.Scriptable
		lens.CFrame = part.CFrame * rest:Inverse() * at
	end)
	print("camera on the deck of the " .. HULL .. ", " .. math.round(best) .. " studs away")
end
