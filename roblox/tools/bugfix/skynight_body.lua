-- Night check: shooting stars over Auramvale's walls; counts streak frames drawn over the world.
local CENTER = _G.SKYCENTER or Vector3.new(-3780, 260, -1550)
local sky = plr.PlayerGui:WaitForChild("SkyBodies")
hum.WalkSpeed = 0
hrp.Anchored = true
cam.CameraType = Enum.CameraType.Scriptable
setClock(_G.NIGHTHOUR or 0.5, 0)
local flat = Vector3.new(1, 0, 0.3).Unit
if _G.NIGHTFLAT then flat = _G.NIGHTFLAT end
local function camAt(R) local p = CENTER - flat * R local y = groundY(p) return y and Vector3.new(p.X, y + 5.5, p.Z) end
local spot = camAt(_G.NIGHTR or 110)
hrp.CFrame = CFrame.new(spot - flat * 3)
local look = (flat + Vector3.new(0, 0.45, 0)).Unit
cam.CFrame = CFrame.lookAt(spot, spot + look)
task.wait(4)
refreshFilter()
local metFrames = {}
for _, f in ipairs(sky:GetDescendants()) do
	if f:IsA("Frame") and string.match(f.Name, "^Meteor%d+head$") then table.insert(metFrames, f) end
end
-- share of the view that is world, not sky
local blockedPts, pts = 0, 0
local vp = cam.ViewportSize
for x = 0.05, 0.95, 0.1 do for y = 0.05, 0.95, 0.1 do
	pts += 1
	if blocked(spot, cam:ViewportPointToRay(vp.X * x, vp.Y * y).Direction) then blockedPts += 1 end
end end
local seen, over, drawn, wasLive = 0, 0, 0, {}
local t0 = os.clock()
local secs = _G.NIGHTSECS or 45
while os.clock() - t0 < secs do
	RS.RenderStepped:Wait()
	for _, f in ipairs(metFrames) do
		local live = f.Visible and f.BackgroundTransparency < 0.8
		if live and not wasLive[f] then seen += 1 end
		wasLive[f] = live
		if live then
			drawn += 1
			local r = math.rad(f.Rotation)
			local half = f.AbsoluteSize.X / 2
			local c = f.AbsolutePosition + f.AbsoluteSize / 2
			-- the head end of the streak
			local hx, hy = c.X + math.cos(r) * half * 0.9, c.Y + math.sin(r) * half * 0.9
			if blocked(spot, cam:ViewportPointToRay(hx, hy).Direction) then over += 1 end
		end
	end
end
note(string.format("SKY NIGHT: %d%% of the view is roofs/walls/land; %d shooting stars in %ds, %d streak frames drawn, %d of them with the head over the world", math.floor(blockedPts / pts * 100), seen, secs, drawn, over))
