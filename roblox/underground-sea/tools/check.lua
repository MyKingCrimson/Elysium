-- Elysium, the underground sea: can every way be walked? Edit mode, after the islands (changes nothing). One call answers for all islands that are there.
-- For every way of every island: is there ground under each step, at the height it was built, and is a body's width free above it?
--@BASE
local WAYS = {
@WAYS
}
local home = workspace:FindFirstChild("Below")
assert(home, "no island yet")
for _, isle in WAYS do
	local model = home:FindFirstChild("Below_" .. isle[1])
	if model then
		local only = RaycastParams.new()
		only.FilterType, only.FilterDescendantsInstances, only.RespectCanCollide, only.IgnoreWater = Enum.RaycastFilterType.Include, { model }, true, true
		local tris, parts, solid = 0, 0, 0
		for _, d in model:GetDescendants() do if d:IsA("BasePart") then parts += 1 if d.CanCollide then solid += 1 end end end
		for _, way in isle[2] do
			local steps, holes, off, shut, worst, text = 0, 0, 0, 0, 0, {}
			local function look(p, tell)
				steps += 1
				local hit = workspace:Raycast(p + Vector3.new(0, 4, 0), Vector3.new(0, -14, 0), only)
				if not hit then holes += 1 if #text < 5 then table.insert(text, ("no ground %d %d %d"):format(p.X, p.Y, p.Z)) end return end
				local d = math.abs(hit.Position.Y - p.Y)
				worst = math.max(worst, d)
				if d > 2.5 then off += 1 if #text < 5 then table.insert(text, ("ground %.1f away at %d %d %d"):format(hit.Position.Y - p.Y, p.X, p.Y, p.Z)) end end
			end
			local last
			for i = 2, #way do
				local v = Vector3.new(way[i][1], way[i][2], way[i][3])
				if last then
					local n = math.max(1, math.ceil((v - last).Magnitude / 4))
					for k = 1, n do
						local a, b = last:Lerp(v, (k - 1) / n), last:Lerp(v, k / n)
						look(b)
						local hit = workspace:Spherecast(a + Vector3.new(0, 4.2, 0), 1.1, b - a, only)
						if hit then shut += 1 if #text < 5 then table.insert(text, ("shut by %s at %d %d %d"):format(hit.Instance.Name, a.X, a.Y, a.Z)) end end
					end
				else look(v) end
				last = v
			end
			log(("%s, %s: %d steps, %d without ground, %d at another height (worst %.1f), %d shut%s"):format(isle[1], way[1], steps, holes, off, worst, shut, #text > 0 and " | " .. table.concat(text, "; ") or ""))
		end
		log(("%s: %d parts, %d solid"):format(isle[1], parts, solid))
	end
end
return done("Check")
