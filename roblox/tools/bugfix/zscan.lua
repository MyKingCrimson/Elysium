-- Z-fight scan (edit mode): finds visible same-facing coplanar faces of block parts that overlap,
-- and exact duplicate parts. Results: _G.ZF (list of pairs), shown in a CoreGui label and printed.
local EPS, MINAREA = 0.03, 0.05
local t0 = os.clock()
local parts = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("Part") and d.Shape == Enum.PartType.Block and d.Transparency < 0.98 and d.Size.Magnitude > 0.05 then
		parts[#parts + 1] = d
	end
end
local function q(v, s) return math.floor(v / s + 0.5) end
local AX = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local planes = {} -- key -> list of {part, face rect}
local dupKey, dups, cnt = {}, {}, 0
for _, p in ipairs(parts) do
	local cf, sz = p.CFrame, p.Size
	local dk = string.format("%d,%d,%d|%d,%d,%d|%d,%d,%d", q(cf.X, .01), q(cf.Y, .01), q(cf.Z, .01), q(sz.X, .01), q(sz.Y, .01), q(sz.Z, .01), q(cf.LookVector.X, .01), q(cf.LookVector.Y, .01), q(cf.UpVector.Y, .01))
	if dupKey[dk] then dups[#dups + 1] = { dupKey[dk], p } else dupKey[dk] = p end
	for i = 1, 3 do
		local half = sz[({ "X", "Y", "Z" })[i]] / 2
		for _, sgn in ipairs({ 1, -1 }) do
			local n = cf:VectorToWorldSpace(AX[i] * sgn)
			local c = cf.Position + n * half
			local dist = c:Dot(n)
			local key = string.format("%d,%d,%d|%d", q(n.X, .02), q(n.Y, .02), q(n.Z, .02), q(dist, EPS * 2))
			local l = planes[key]
			if not l then l = {}; planes[key] = l end
			l[#l + 1] = { p = p, c = c, n = n, i = i }
		end
	end
	cnt += 1
	if cnt % 50000 == 0 then task.wait() end
end
local function faceAxes(e)
	local cf, sz = e.p.CFrame, e.p.Size
	local out = {}
	for j = 1, 3 do
		if j ~= e.i then
			out[#out + 1] = { cf:VectorToWorldSpace(AX[j]), sz[({ "X", "Y", "Z" })[j]] / 2 }
		end
	end
	return out
end
-- overlap of two coplanar rectangles: separating axis on the 4 in-plane edge axes
local function overlapArea(a, b)
	local A, B = faceAxes(a), faceAxes(b)
	local d = b.c - a.c
	if math.abs(d:Dot(a.n)) > EPS then return 0 end
	local minExt = math.huge
	for _, ax in ipairs({ A[1], A[2], B[1], B[2] }) do
		local u = ax[1]
		local ra = math.abs(A[1][1]:Dot(u)) * A[1][2] + math.abs(A[2][1]:Dot(u)) * A[2][2]
		local rb = math.abs(B[1][1]:Dot(u)) * B[1][2] + math.abs(B[2][1]:Dot(u)) * B[2][2]
		local sep = math.abs(d:Dot(u))
		local ov = ra + rb - sep
		if ov <= 0.01 then return 0 end
		minExt = math.min(minExt, ov, 2 * ra, 2 * rb)
	end
	return minExt * minExt
end
local pairsFound, seen, n = {}, {}, 0
for _, l in pairs(planes) do
	if #l > 1 and #l < 400 then
		for a = 1, #l - 1 do
			for b = a + 1, #l do
				local x, y = l[a], l[b]
				if x.p ~= y.p and (x.n:Dot(y.n) > 0.999) then
					local k = x.p:GetDebugId(0) .. y.p:GetDebugId(0)
					if not seen[k] then
						local ar = overlapArea(x, y)
						if ar >= MINAREA then
							seen[k] = true
							pairsFound[#pairsFound + 1] = { x.p, y.p, ar, x.c }
						end
					end
				end
			end
		end
	end
	n += 1
	if n % 20000 == 0 then task.wait() end
end
_G.ZF, _G.ZDUP = pairsFound, dups
local byModel = {}
for _, pr in ipairs(pairsFound) do
	local m = pr[1]:FindFirstAncestorWhichIsA("Model")
	local name = m and m:GetFullName() or pr[1].Parent:GetFullName()
	byModel[name] = (byModel[name] or 0) + 1
end
local list = {}
for k, v in pairs(byModel) do list[#list + 1] = { k, v } end
table.sort(list, function(a, b) return a[2] > b[2] end)
local lines = { string.format("ZSCAN parts=%d coplanar pairs=%d duplicates=%d in %.1fs", #parts, #pairsFound, #dups, os.clock() - t0) }
for i = 1, math.min(28, #list) do lines[#lines + 1] = list[i][2] .. "  " .. string.sub(list[i][1], 1, 110) end
local txt = table.concat(lines, "\n")
print(txt)
local g = game:GetService("CoreGui"):FindFirstChild("ZScanGui") or Instance.new("ScreenGui")
g.Name = "ZScanGui"; g.Parent = game:GetService("CoreGui")
local lb = g:FindFirstChild("L") or Instance.new("TextLabel")
lb.Name = "L"; lb.Size = UDim2.fromOffset(900, 560); lb.Position = UDim2.fromOffset(10, 10)
lb.BackgroundColor3 = Color3.new(0, 0, 0); lb.TextColor3 = Color3.new(1, 1, 1); lb.TextSize = 15
lb.Font = Enum.Font.Code; lb.TextXAlignment = Enum.TextXAlignment.Left; lb.TextYAlignment = Enum.TextYAlignment.Top
lb.Text = txt; lb.Parent = g
