-- AmariaCloak beside the cloth of worn.luau (cloak.py)
CFrame.lookAt = CFrame.lookAt or function(a, b, up) local z = (a - b).Unit local x = (up or Vector3.yAxis):Cross(z).Unit return CFrame.fromMatrix(a, x, z:Cross(x), z) end
local lines, made, beats = {}, 0, nil
Instance = { new = function(class) made += 1 local o = inst(class, class, nil) o.Size = Vector3.new(1, 1, 1) o.Destroy = function() end return o end }
Enum = setmetatable({}, { __index = function() return setmetatable({}, { __index = function(_, k) return k end }) end })
world.at.AmariaCloak = true
local C = {} C.__index = C C.__eq = function(a, b) return a.R == b.R and a.G == b.G and a.B == b.B end
Color3 = { new = function(r, g, b) return setmetatable({ R = r or 0, G = g or 0, B = b or 0 }, C) end, fromHex = function(h) local function n(i) return tonumber(string.sub(h, i, i + 1), 16) / 255 end return Color3.new(n(2), n(4), n(6)) end }
function C.Lerp(a, b, t) return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t) end
tagged[1].Color = Color3.fromHex(CLOAKTONE)
local pieces = if CLOAKRIM then 48 else 32
function world:BulkMoveTo(ps, cfs) lines = {} for i, p in ipairs(ps) do p.CFrame = cfs[i] table.insert(lines, p) end end
local player = { Character = char, at = { AmariaWish = "Back" }, GetAttribute = function(s, k) return s.at[k] end }
services.Players.GetPlayers = function() return { player } end
services.Players.PlayerRemoving = quiet
services.RunService.Heartbeat = { Connect = function(_, f) beats = f end }
MODS.QualityService = function() return { GetLevel = function() return 3 end } end
I.WaitForChild = function(_, n) return { __mod = n } end
services.ReplicatedStorage.WaitForChild = I.WaitForChild
local was = services.ReplicatedStorage.FindFirstChild
services.ReplicatedStorage.FindFirstChild = function(s, n) return if n == "ClothSim" then { IsA = function() return true end, __mod = n } else was(s, n) end
setmetatable(I, { __index = nil })
I.__index = function(o, k) if k == "WorldPosition" then return o.WorldCFrame.Position end if k == "Transparency" then return 0 end return I[k] end
local far, off, count, long0, long1, where = 0, 0, 0, 99, 0, 0
function startCloak() require({ __mod = "AmariaCloak" }) beats(1) end
function cloakFrame(n, w, points)
	assert(#lines == pieces, "pieces " .. #lines)
	local fine = (w.shape.cols - 1) * FINE + 1
	for _, p in lines do
		-- how far its middle is from the drawn sheet: the nearest of the sheet's triangles, taken at many points
		local c, best = p.CFrame.Position, 99
		for i = 1, #points - fine do
			if i % fine == 0 then continue end
			local a, b, d, e = points[i], points[i + 1], points[i + fine], points[i + fine + 1]
			if (a - c).Magnitude > 1.2 then continue end
			for u = 0, 1, 0.25 do for v = 0, 1, 0.25 do best = math.min(best, (a:Lerp(b, u):Lerp(d:Lerp(e, u), v) - c).Magnitude) end end
		end
		if best > far then far, where = best, n end
		off += best count += 1
		long0, long1 = math.min(long0, p.Size.Z), math.max(long1, p.Size.Z)
	end
	if n == CLOAKSHOT then
		local function v(p) return string.format("[%.4f,%.4f,%.4f]", p.X, p.Y, p.Z) end
		local s, l, b = {}, {}, {}
		for _, p in points do table.insert(s, v(p)) end
		for _, p in lines do local h = p.CFrame * Vector3.new(0, 0, -p.Size.Z / 2) local t = p.CFrame * Vector3.new(0, 0, p.Size.Z / 2) local x = p.CFrame * Vector3.new(1, 0, 0) - p.CFrame.Position table.insert(l, string.format("[%s,%s,%s,%.4f,%.4f,[%.4f,%.4f,%.4f]]", v(h), v(t), v(x), p.Size.X, p.Size.Y, p.Color.R, p.Color.G, p.Color.B)) end
		for _, q in limbs do local o = q.CFrame.Position table.insert(b, string.format('["%s",%s,%s,%s,%s,%s]', q.Name, v(q.Size), v(o), v(q.CFrame * Vector3.xAxis - o), v(q.CFrame * Vector3.yAxis - o), v(q.CFrame * Vector3.zAxis - o))) end
		print("CLOAK {\"cols\":" .. fine .. ",\"sheet\":[" .. table.concat(s, ",") .. "],\"lines\":[" .. table.concat(l, ",") .. "],\"body\":[" .. table.concat(b, ",") .. "]}")
	end
end
function cloakReport()
	print(string.format("CLOAK 4 threads, %d parts made; off the drawn cloth %.3f studs on average, %.3f at most (frame %d); pieces %.2f to %.2f long", made, off / count, far, where, long0, long1))
	world.at.AmariaCloak = nil beats(1) lines = {} tick(1 / 60) assert(#lines == 0, "switched off: nobody has lines") world.at.AmariaCloak = true beats(1) tick(1 / 60) assert(#lines == pieces, "switched on again")
	player.at.AmariaWish = nil beats(1) lines = {} tick(1 / 60) assert(#lines == 0, "the wish is gone, the lines too")
	player.at.AmariaWish = "Back" beats(1) tick(1 / 60) assert(#lines == pieces and made == pieces, "taken from the pool again")
	local kept = tagged[1] kept.at.ClothKind = "Nothing" player.at.AmariaWish = nil beats(1) player.at.AmariaWish = "Back" beats(1) tick(1 / 60) assert(#lines == 18, "without a cloak: on the back, " .. #lines)
	local chest = char:FindFirstChild("UpperTorso") for _, p in lines do local q = chest.CFrame:PointToObjectSpace(p.CFrame.Position) assert(q.Z > 0.5 and q.Z < 0.53 and math.abs(q.Y) < 0.75 and math.abs(q.X) < 0.85, "on the back " .. tostring(q)) end
	kept.at.ClothKind = "Cape" print("CLOAK gone with the wish, back from the pool, on the back without a cloak: all pass")
end
