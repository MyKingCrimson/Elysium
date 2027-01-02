-- Purpose: measures on the real engine what it costs to MOVE a crowd of pieces: each by itself as the ships did it, or joined to a few roots as they do it now. About a minute. The crowd grows until moving it brings the frame rate under 40, so the 60 fps ceiling hides nothing.
-- Dependencies: ReplicatedStorage.ShipSailors (the dressed hands). Run it on the CLIENT in Play, no ship about, camera still and level, Studio's window in front. It stops, and puts everything away, by itself.
-- Public: prints a table and returns it as text. Nothing is saved.
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local FIGURES, GROUPS, LIMBS, SETTLE, READ = 59, 4, 60, 1.5, 2.5 -- four full crews; LIMBS: how many move by themselves in one frame
local CROWD, MOST, UNDER = 1, 8, 40 -- how many times four crews; grows until the slowest way is under so many fps

local wardrobe = game:GetService("ReplicatedStorage"):FindFirstChild("ShipSailors")
local people = wardrobe and wardrobe:GetChildren() or {}
if #people == 0 then
	return "no dressed hands here yet: wait half a minute after the start and run it again"
end
local lens = workspace.CurrentCamera.CFrame
local look = lens.LookVector * Vector3.new(1, 0, 1)
local middle = CFrame.new(lens.Position + look.Unit * 110 - Vector3.new(0, 6, 0))

local function sum(way: string, humanoids: boolean): ({ number }, number)
	local folder = Instance.new("Folder")
	folder.Name = "MoveProbe"
	local roots, parts, rests, joints, turns = {}, {}, {}, {}, {}
	local function root(): BasePart
		local r = Instance.new("Part")
		r.Size, r.Transparency, r.Anchored, r.CanCollide, r.CanQuery, r.CanTouch, r.CFrame, r.Parent = Vector3.one * 0.05, 1, true, false, false, false, middle, folder
		table.insert(roots, r)
		return r
	end
	if way == "roots" or way == "C0" or way == "Transform" then
		for _ = 1, GROUPS * CROWD do root() end
	end
	for i = 1, FIGURES * CROWD do
		local model = people[i % #people + 1]:Clone() :: Model
		local at = CFrame.new((i % 30 - 15) * 4, 3, -(i // 30) * 6)
		if way == "figures" then root() end
		local to = roots[way == "figures" and i or i % (GROUPS * CROWD) + 1]
		for _, d in model:GetDescendants() do
			if d:IsA("Humanoid") and not humanoids then
				d:Destroy()
			elseif d:IsA("BasePart") then
				local rest = at * d.CFrame
				d.CanCollide, d.CanTouch, d.CanQuery, d.CFrame = false, false, false, middle * rest
				if to then
					local j = Instance.new("Motor6D")
					j.C0, j.Part0, j.Part1, j.Parent = rest, to, d, d
					d.Massless, d.Anchored = true, false
					table.insert(joints, j)
				else
					d.Anchored = true
				end
				table.insert(parts, d)
				table.insert(rests, rest)
			end
		end
		model.Parent = folder
	end
	folder.Parent = workspace
	local frames = table.create(#parts, middle)
	local t, next = 0, 0
	local function step(dt: number)
		t += dt
		if way == "nothing" then return end
		local cf = middle * CFrame.new(0, math.sin(t), 0) * CFrame.Angles(0.04 * math.sin(t * 1.3), 0, 0.05 * math.cos(t))
		if way == "each" then
			for i, rest in rests do frames[i] = cf * rest end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			return
		end
		for _, r in roots do r.CFrame = cf end
		if way == "C0" or way == "Transform" then
			for _ = 1, LIMBS * CROWD do
				next = next % #joints + 1
				local a = CFrame.Angles(0.1 * math.sin(t * 3), 0, 0)
				if way == "C0" then joints[next].C0 = rests[next] * a else (joints[next] :: any).Transform = a end
			end
		end
	end
	local out, n = { 0, 0, 0, 0 }, 0
	local ok, why = pcall(function()
		local from, began = os.clock(), nil :: number?
		while true do
			local dt = RunService.RenderStepped:Wait()
			local at = os.clock()
			step(dt)
			local spent = (os.clock() - at) * 1000
			if not began and os.clock() - from > SETTLE then began = os.clock() end
			if began then
				n += 1
				out[4] += spent
				out[2] += (Stats :: any).RenderCPUFrameTime
				out[3] += (Stats :: any).RenderGPUFrameTime
				if os.clock() - began > READ then
					out[1] = n / (os.clock() - began)
					break
				end
			end
		end
	end)
	folder:Destroy()
	if not ok then error(why) end
	out[2], out[3], out[4] = out[2] / n, out[3] / n, out[4] / n
	return out, #parts
end

local lines = {}
local function say(text: string)
	table.insert(lines, text)
	print("[MoveProbe] " .. text)
end
while true do
	local r, n = sum("each", true)
	say(("crowd x%d, %d pieces moved by themselves: %.1f fps"):format(CROWD, n, r[1]))
	if r[1] < UNDER or CROWD >= MOST then break end
	CROWD *= 2
end
local still: number? = nil
for _, m in {
	{ "nothing", true, "they stand still" },
	{ "each", true, "every piece moved by itself (as it was)" },
	{ "roots", true, "joined to 4 roots a crowd" },
	{ "figures", true, "joined, a root for each figure" },
	{ "C0", true, "4 roots, 60 limbs by C0 (as it is now)" },
	{ "Transform", true, "4 roots, 60 limbs by Transform" },
	{ "nothing", false, "they stand still, no Humanoids" },
	{ "each", false, "every piece by itself, no Humanoids" },
	{ "C0", false, "4 roots, 60 limbs by C0, no Humanoids" },
	{ "nothing", true, "they stand still, again" },
} :: { any } do
	local ok, r = pcall(sum, m[1], m[2])
	if not ok then
		say(m[3] .. ": " .. tostring(r))
		continue
	end
	local ms = 1000 / r[1]
	still = still or ms
	say(("%-42s %5.1f fps %6.2f ms a frame, %+6.2f ms against standing still; script %5.2f  render CPU %6.2f  GPU %6.2f ms"):format(m[3], r[1], ms, (ms - (still :: number)) / CROWD, r[4], r[2], r[3]))
end
say(("the ms against standing still are for ONE crowd of 59 figures; measured with %d"):format(CROWD))
return table.concat(lines, "\n")
