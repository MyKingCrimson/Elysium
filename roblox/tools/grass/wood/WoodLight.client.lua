--!strict
-- Purpose: sun falling through the crowns of a planted wood: a pale beam and a warm patch on the floor at its foot.
-- Every part in ElysiumMap.<wood>.Light holds a Beam and a SpotLight without shadows. They turn with the real sun, fade out before
-- dusk and are off for a player who is far away. Local to this player; ten lamps at most are looked at, twice a second.
local Lighting = game:GetService("Lighting")
local WOODS = { "OldWarWoodStretch" }
local REACH, HIGH, LAMP = 300, 44, 21 -- studs: seen from, length of the beam, height of the lamp along it
local POWER = 2.6
local map = workspace:WaitForChild("ElysiumMap")

local function day(): number -- 0 at night, 1 in the full of the day
	local t = Lighting.ClockTime
	return math.clamp(math.min((t - 6.8) / 1.4, (17.8 - t) / 1.2), 0, 1)
end

while true do
	task.wait(0.5)
	local cam = workspace.CurrentCamera
	local share, sun = day(), Lighting:GetSunDirection()
	local flat = Vector3.new(sun.X, 0, sun.Z)
	if flat.Magnitude < 0.55 then flat = (if flat.Magnitude > 0.01 then flat.Unit else Vector3.xAxis) * 0.55 end -- a beam stands never quite upright
	local dir = Vector3.new(flat.X, math.max(sun.Y, 0.5), flat.Z).Unit
	for _, name in WOODS do
		local wood = map:FindFirstChild(name)
		local light = wood and wood:FindFirstChild("Light")
		if not light or not cam then continue end
		for _, p in light:GetChildren() do
			local beam, lamp = p:FindFirstChildOfClass("Beam"), p:FindFirstChildOfClass("SpotLight")
			if not (p:IsA("BasePart") and beam and lamp and beam.Attachment0 and beam.Attachment1) then continue end
			local on = share > 0 and (p.Position - cam.CFrame.Position).Magnitude < REACH
			if beam.Enabled ~= on then beam.Enabled, lamp.Enabled = on, on end
			if not on then continue end
			local foot = p:GetAttribute("Foot") :: Vector3
			p.CFrame = CFrame.lookAt(foot + dir * LAMP, foot)
			beam.Attachment0.WorldPosition, beam.Attachment1.WorldPosition = foot + dir * HIGH, foot
			lamp.Brightness, beam.Brightness = POWER * share, share
		end
	end
end
