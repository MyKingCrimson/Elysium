-- Dusk check: red giant low behind Auramvale's walls, half cut at the skyline.
local CENTER = _G.SKYCENTER or Vector3.new(-3780, 260, -1550)
local sky = plr.PlayerGui:WaitForChild("SkyBodies")
local red = sky:WaitForChild("RedGiant")
hum.WalkSpeed = 0
hrp.Anchored = true
cam.CameraType = Enum.CameraType.Scriptable
local hour = _G.SKYHOUR or 17.55
setClock(hour, 2)
-- find the disc from high up, where nothing is in front of it
local gy = groundY(CENTER) or CENTER.Y
local high = Vector3.new(CENTER.X, gy + 700, CENTER.Z)
hrp.CFrame = CFrame.new(high)
local dir
for yaw = 0, 345, 15 do
	cam.CFrame = CFrame.new(high) * CFrame.Angles(0, math.rad(yaw), 0) * CFrame.Angles(math.rad(-5), 0, 0)
	task.wait(0.15)
	if red.Visible and red.AbsoluteSize.X > 0 then
		local c = red.AbsolutePosition + red.AbsoluteSize / 2
		dir = cam:ViewportPointToRay(c.X, c.Y).Direction
		cam.CFrame = CFrame.lookAt(high, high + dir)
		task.wait(0.2)
		c = red.AbsolutePosition + red.AbsoluteSize / 2
		dir = cam:ViewportPointToRay(c.X, c.Y).Direction
		break
	end
end
if not dir then note("SKY DUSK: red giant not found at hour " .. hour) return end
local flat = (dir * Vector3.new(1, 0, 1)).Unit
-- walk back from the city until the disc's centre sits on the skyline
local lo, hi, spot = 60, 1400, nil
local function camAt(R)
	local p = CENTER - flat * R
	local y = groundY(p)
	if not y then return nil end
	return Vector3.new(p.X, y + 5.5, p.Z)
end
local nearC = camAt(lo)
hrp.CFrame = CFrame.new(nearC or CENTER)
task.wait(4)
refreshFilter()
for _ = 1, 12 do
	local mid = (lo + hi) / 2
	local p = camAt(mid)
	if not p then break end
	if blocked(p, dir) then lo = mid else hi = mid end
	spot = p
end
spot = camAt(lo + 0.3 * (hi - lo)) or spot
hrp.CFrame = CFrame.new(spot + Vector3.new(0, -2.5, 0) - flat * 3)
cam.CFrame = CFrame.lookAt(spot, spot + (dir * Vector3.new(1, 0.4, 1)).Unit + dir)
task.wait(3)
-- what the strips show
local box = red:FindFirstChild("Skyline")
local open, total, cut = 0, 0, {}
if box then
	for _, s in ipairs(box:GetChildren()) do
		if s:IsA("Frame") then
			total += 1
			if s.Visible then open += 1 table.insert(cut, string.format("%d", s.AbsoluteSize.Y)) end
		end
	end
end
local halo = red:FindFirstChildOfClass("Frame")
local lines = { string.format("SKY DUSK hour %.2f, sun Y %.3f, camera %.0f studs from city centre", hour, dir.Y, (spot - CENTER).Magnitude),
	string.format("strips open %d/%d, heights px: %s; halo transparency %.2f; centre ray blocked: %s", open, total, table.concat(cut, ","), halo and halo.BackgroundTransparency or -1, tostring(blocked(spot, dir))) }
table.insert(lines, "standing: " .. frames(5))
local side = flat:Cross(Vector3.yAxis)
local base = spot
local tt = 0
table.insert(lines, "moving 4 studs/s: " .. frames(5, function(dt) tt += dt cam.CFrame = CFrame.lookAt(base + side * math.sin(tt * 0.8) * 5, base + side * math.sin(tt * 0.8) * 5 + (dir * Vector3.new(1, 0.4, 1)).Unit + dir) end))
cam.CFrame = CFrame.lookAt(spot, spot + (dir * Vector3.new(1, 0.4, 1)).Unit + dir)
-- one full re-measure is about 9 + 8 strips x (4 rows + 2 x 2 halvings) = 73 rays on High
local t0 = os.clock()
for i = 1, 730 do
	local a = (i % 73) / 73 * math.pi * 2
	blocked(spot, (dir + Vector3.new(math.cos(a), math.sin(a), 0) * 0.04).Unit)
end
table.insert(lines, string.format("ray cost: %.2f ms per full disc measure (73 rays of 16000 studs, avg of 10)", (os.clock() - t0) * 100))
note(table.concat(lines, "\n"))
