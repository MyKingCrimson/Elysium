--!native
--!optimize 2
-- Temporary tool of the debug pass: finds and parts flickering layers, same rules as roblox/tools/smooth/layers_fix.py.
local APART, MOST, NEAR, AREA, WIDTH, COLOUR, CELL, ANGLE = 0.06, 0.3, 0.045, 0.25, 0.12, 0.04, 24, 0.99995
local BOX = { Vector3.new(-.5,-.5,-.5), Vector3.new(.5,-.5,-.5), Vector3.new(.5,.5,-.5), Vector3.new(-.5,.5,-.5), Vector3.new(-.5,-.5,.5), Vector3.new(.5,-.5,.5), Vector3.new(.5,.5,.5), Vector3.new(-.5,.5,.5) }
local BF = { {2,3,7,6}, {1,5,8,4}, {4,8,7,3}, {1,2,6,5}, {5,6,7,8}, {1,4,3,2} }
local WEDGE = { Vector3.new(-.5,-.5,-.5), Vector3.new(.5,-.5,-.5), Vector3.new(.5,-.5,.5), Vector3.new(-.5,-.5,.5), Vector3.new(-.5,.5,.5), Vector3.new(.5,.5,.5) }
local WF = { {1,2,3,4}, {4,3,6,5}, {1,5,6,2}, {2,6,3}, {1,4,5} }
local M = { log = {}, state = "idle" }
local floor, abs, max, min, round = math.floor, math.abs, math.max, math.min, math.round
local last = os.clock()
local function breathe() if os.clock() - last > 0.2 then task.wait() last = os.clock() end end
local P, S, CF, K, CO, MA, TR, VOL, HELD, GROUND, V = {}, {}, {}, {}, {}, {}, {}, {}, {}, {}, {}
local function verts(i) -- corners now
	local src, out, s, cf = if K[i] == 0 then BOX else WEDGE, {}, S[i], CF[i]
	for k, v in src do out[k] = cf * (v * s) end
	return out
end
local function face(i, f) -- corners, outward normal
	local v, list = V[i], (if K[i] == 0 then BF else WF)[f]
	local a, b, c = v[list[1]], v[list[2]], v[list[3]]
	local n = (b - a):Cross(c - a)
	if n.Magnitude < 1e-6 then return nil, nil end
	n = n.Unit
	if n:Dot(a - CF[i].Position) < 0 and K[i] == 0 then n = -n end
	if K[i] == 1 then
		local mid = (v[1]+v[2]+v[3]+v[4]+v[5]+v[6]) / 6
		if n:Dot(a - mid) < 0 then n = -n end
	end
	return list, n
end
local function cells(i, f, visit)
	local list, n = face(i, f)
	if not list or n.Y <= -0.7 then return end
	local v = V[i]
	local lo, hi = v[list[1]], v[list[1]]
	for k = 2, #list do lo, hi = lo:Min(v[list[k]]), hi:Max(v[list[k]]) end
	local nq = (round(n.X * 12) + 12) * 625 + (round(n.Y * 12) + 12) * 25 + round(n.Z * 12) + 12
	local base = n:Dot(v[list[1]])
	for cx = floor(lo.X / CELL), floor(hi.X / CELL) do
		for cy = floor(lo.Y / CELL), floor(hi.Y / CELL) do
			for cz = floor(lo.Z / CELL), floor(hi.Z / CELL) do
				local d = base - n:Dot(Vector3.new(cx + .5, cy + .5, cz + .5) * CELL)
				if abs(d) < CELL * 0.87 then visit((((cx + 2048) * 4096 + cy + 1024) * 4096 + cz + 2048) * 15625 + nq, d) end
			end
		end
	end
end
local function clip(a, b)
	local ar = 0
	for i = 1, #b do local p, q = b[if i == 1 then #b else i - 1], b[i] ar += p.X * q.Y - q.X * p.Y end
	if ar < 0 then local r = {} for i = #b, 1, -1 do table.insert(r, b[i]) end b = r end
	local out = a
	for i = 1, #b do
		local p, q = b[if i == 1 then #b else i - 1], b[i]
		if abs(p.X - q.X) + abs(p.Y - q.Y) < 1e-6 then continue end
		local src, side = out, {}
		out = {}
		for k, v in src do side[k] = (q.X - p.X) * (v.Y - p.Y) - (q.Y - p.Y) * (v.X - p.X) end
		for k = 1, #src do
			local j = if k == 1 then #src else k - 1
			if (side[j] >= 0) ~= (side[k] >= 0) then table.insert(out, src[j]:Lerp(src[k], side[j] / (side[j] - side[k]))) end
			if side[k] >= 0 then table.insert(out, src[k]) end
		end
		if #out < 3 then return nil, 0 end
	end
	ar = 0
	for i = 1, #out do local p, q = out[if i == 1 then #out else i - 1], out[i] ar += p.X * q.Y - q.X * p.Y end
	return out, abs(ar) / 2
end
local function judge(a, fa, b, fb, best)
	local la, n = face(a, fa)
	local lb, nb = face(b, fb)
	if not la or not lb or n:Dot(nb) <= ANGLE then return end
	local seen = MA[a] ~= MA[b] or abs(CO[a].R - CO[b].R) + abs(CO[a].G - CO[b].G) + abs(CO[a].B - CO[b].B) > COLOUR or abs(TR[a] - TR[b]) > 0.02 or TR[a] > 0.02
	if not seen then return end
	local va, vb = V[a], V[b]
	local o = va[la[1]]
	local u = n:Cross(if abs(n.Y) < .9 then Vector3.yAxis else Vector3.xAxis).Unit
	local w = n:Cross(u)
	local qa, qb = {}, {}
	for k, i in la do local d = va[i] - o qa[k] = Vector3.new(d:Dot(u), d:Dot(w), 0) end
	for k, i in lb do local d = vb[i] - o qb[k] = Vector3.new(d:Dot(u), d:Dot(w), 0) end
	local poly, ar = clip(qa, qb)
	if not poly or ar < AREA then return end
	-- thinnest width over the polygon's own edges
	local thin = math.huge
	for i = 1, #poly do
		local p, q = poly[if i == 1 then #poly else i - 1], poly[i]
		local e = q - p
		if e.Magnitude > 1e-3 then
			e = e.Unit
			local most = 0
			for _, r in poly do most = max(most, abs((r.X - p.X) * e.Y - (r.Y - p.Y) * e.X)) end
			thin = min(thin, most)
		end
	end
	if thin < WIDTH then return end
	local off, least = 0, math.huge
	for _, r in poly do local d = (o + u * r.X + w * r.Y - vb[lb[1]]):Dot(nb) off += d least = min(least, abs(d)) end
	if least > NEAR then return end
	local key = a .. "," .. b .. "," .. round(n.X * 10) .. "," .. round(n.Y * 10) .. "," .. round(n.Z * 10)
	if not best[key] or best[key][3] < ar then best[key] = { a, b, ar, least, n, off / #poly } end
end
local function scan(focus)
	local marked = nil
	if focus then
		marked = {}
		for i in focus do for f = 1, if K[i] == 0 then 6 else 5 do cells(i, f, function(k) marked[k] = true end) end breathe() end
	end
	local best = {}
	for _, slab in M.slabs do
		local bucket = {}
		for _, i in slab do
			for f = 1, if K[i] == 0 then 6 else 5 do
				cells(i, f, function(k, d)
					if marked and not marked[k] then return end
					local b = bucket[k]
					if not b then b = {} bucket[k] = b end
					b[#b + 1] = { d, i, f }
				end)
			end
			breathe()
		end
		local done = {}
		for _, b in bucket do
			if #b > 1 then
				table.sort(b, function(x, y) return x[1] < y[1] end)
				for i = 1, #b - 1 do
					for j = i + 1, min(#b, i + 400) do
						local x, y = b[i], b[j]
						if y[1] - x[1] > NEAR + 0.2 then break end
						if x[2] ~= y[2] and (not focus or focus[x[2]] or focus[y[2]]) then
							if x[2] > y[2] then x, y = y, x end
							local id = (x[2] * 8 + x[3]) * 16777216 + y[2] * 8 + y[3]
							if not done[id] then done[id] = true judge(x[2], x[3], y[2], y[3], best) end
						end
					end
				end
				breathe()
			end
		end
	end
	local rows = {}
	for _, r in best do rows[#rows + 1] = r end
	return rows
end
function M.load(roots)
	for _, root in roots do
		for k, d in root:GetDescendants() do
			if k % 2000 == 0 then breathe() end
			local kind = if d:IsA("Part") and (d :: Part).Shape == Enum.PartType.Block then 0 elseif d:IsA("SpawnLocation") then 0 elseif d:IsA("WedgePart") then 1 else nil
			if kind and d.Transparency < 0.98 and not d:FindFirstChildWhichIsA("DataModelMesh") then
				local i = #P + 1
				P[i], S[i], CF[i], K[i], CO[i], MA[i], TR[i] = d, d.Size, d.CFrame, kind, d.Color, d.Material, d.Transparency
				VOL[i], HELD[i] = d.Size.X * d.Size.Y * d.Size.Z, not d.Anchored
				GROUND[i] = d:FindFirstAncestor("Ground") ~= nil
				V[i] = verts(i)
			end
		end
	end
	-- slabs of 1,200 studs (a whole number of cells) so that memory stays small; pairs over an edge are found in either
	local slabs = {}
	for i = 1, #P do
		local lo, hi = math.huge, -math.huge
		for _, v in V[i] do lo, hi = min(lo, v.X), max(hi, v.X) end
		for s = floor(lo / 1200), floor(hi / 1200) do slabs[s] = slabs[s] or {} table.insert(slabs[s], i) end
		if i % 5000 == 0 then breathe() end
	end
	M.slabs = slabs
	return #P
end
function M.run(rounds)
	local s0, c0 = table.clone(S), table.clone(CF)
	local rows, touched = {}, nil
	for turn = 0, rounds do
		M.state = "round " .. turn
		local new = scan(touched)
		if touched then for _, r in rows do if not (touched[r[1]] or touched[r[2]]) then table.insert(new, r) end end end
		rows = new
		table.insert(M.log, turn .. ": " .. #rows .. " pairs")
		if turn == rounds or #rows == 0 then break end
		table.sort(rows, function(x, y) return x[3] > y[3] end)
		local push = {}
		for _, r in rows do
			local a, b, n, off = r[1], r[2], r[5], r[6]
			local up, low = b, a
			if off > 0.002 or (off >= -0.002 and VOL[a] <= VOL[b]) then up, low = a, b end
			for _, c in { { up, 1, low }, { low, -1, up } } do
				local part = c[1]
				if HELD[part] or (GROUND[part] and (abs(n.Y) < 0.7 or not GROUND[c[3]])) then continue end
				local want = (APART - abs(off)) * c[2]
				local key = part .. "|" .. round(n.X * 100) .. "," .. round(n.Y * 100) .. "," .. round(n.Z * 100)
				if not push[key] or abs(want) > abs(push[key][2]) then push[key] = { part, want, n } end
				break
			end
		end
		touched = {}
		local any = false
		for _, p in push do
			local i, d, n = p[1], p[2], p[3]
			local to = CF[i].Position + n * d
			local moved = to - c0[i].Position
			if max(abs(moved.X), abs(moved.Y), abs(moved.Z)) > MOST then continue end
			any, touched[i] = true, true
			local l = CF[i]:VectorToObjectSpace(n)
			local ax = if abs(l.X) > 0.9999 then "X" elseif abs(l.Y) > 0.9999 then "Y" elseif abs(l.Z) > 0.9999 then "Z" else nil
			if ax and (K[i] == 0 or ax == "X") and (S[i] :: any)[ax] + d > 0.05 then
				S[i] += Vector3.new(if ax == "X" then d else 0, if ax == "Y" then d else 0, if ax == "Z" then d else 0)
				CF[i] += n * (d / 2)
			else
				CF[i] += n * d
			end
			V[i] = verts(i)
		end
		if not any then break end
	end
	M.changed = {}
	local most = 0
	for i = 1, #P do
		if (S[i] - s0[i]).Magnitude > 1e-5 or (CF[i].Position - c0[i].Position).Magnitude > 1e-5 then
			table.insert(M.changed, { P[i], S[i], CF[i], s0[i], c0[i] })
			most = max(most, (CF[i].Position - c0[i].Position).Magnitude)
		end
	end
	table.insert(M.log, #M.changed .. " of " .. #P .. " parts change, most " .. most)
	M.state = "done"
end
function M.apply() for k, c in M.changed do c[1].Size, c[1].CFrame = c[2], c[3] if k % 200 == 0 then breathe() end end M.state = "applied" end
function M.undo() for _, c in M.changed do c[1].Size, c[1].CFrame = c[4], c[5] end M.state = "undone" end
return M
