-- Starts the real client and server scripts in a stand-in for the engine that is as strict as Roblox where the first playtest went wrong:
-- pictures of the wrong size, colours the theme doesn't have, scripts that have not arrived yet, meshes that go on growing, the finds at low water.
-- Built and started by start_test.sh; `mods` maps a script's name to a function that runs it.
return function(mods: { [string]: (any) -> any }, theme: (any) -> any, real: any)
	local failed = 0
	local function check(name: string, good: boolean, note: string?)
		print((if good then "ok    " else "FAIL  ") .. name .. (if note then "  " .. note else ""))
		failed += if good then 0 else 1
	end

	-- numbers with a shape ------------------------------------------------
	local V3: any, V2: any, C3: any, CF: any = {}, {}, {}, {}
	local function v3(x, y, z) return setmetatable({ X = x or 0, Y = y or 0, Z = z or 0 }, V3) end
	V3.__index = function(v, k)
		if k == "Magnitude" then return math.sqrt(v.X * v.X + v.Y * v.Y + v.Z * v.Z) end
		if k == "Unit" then return v / v.Magnitude end
		return V3[k]
	end
	V3.__add = function(a, b) return v3(a.X + b.X, a.Y + b.Y, a.Z + b.Z) end
	V3.__sub = function(a, b) return v3(a.X - b.X, a.Y - b.Y, a.Z - b.Z) end
	V3.__unm = function(a) return v3(-a.X, -a.Y, -a.Z) end
	V3.__mul = function(a, b)
		if type(a) == "number" then return v3(a * b.X, a * b.Y, a * b.Z) end
		return if type(b) == "number" then v3(a.X * b, a.Y * b, a.Z * b) else v3(a.X * b.X, a.Y * b.Y, a.Z * b.Z)
	end
	V3.__div = function(a, b) return v3(a.X / b, a.Y / b, a.Z / b) end
	function V3:Lerp(b, k) return self + (b - self) * k end
	function V3:Cross(b) return v3(self.Y * b.Z - self.Z * b.Y, self.Z * b.X - self.X * b.Z, self.X * b.Y - self.Y * b.X) end
	function V3:Dot(b) return self.X * b.X + self.Y * b.Y + self.Z * b.Z end
	local function v2(x, y) return setmetatable({ X = x or 0, Y = y or 0 }, V2) end
	V2.__index = V2
	V2.__add = function(a, b) return v2(a.X + b.X, a.Y + b.Y) end
	V2.__mul = function(a, b) return v2(a.X * b, a.Y * b) end
	V2.__div = function(a, b) return v2(a.X / b, a.Y / b) end
	local function c3(r, g, b)
		assert(type(r) == "number" and type(g) == "number" and type(b) == "number", "a colour needs three numbers")
		return setmetatable({ R = r, G = g, B = b }, C3)
	end
	C3.__index = C3
	function C3:Lerp(b, k) return c3(self.R + (b.R - self.R) * k, self.G + (b.G - self.G) * k, self.B + (b.B - self.B) * k) end
	local function hex(s)
		local n = tonumber(string.gsub(s, "#", ""), 16) :: number
		return c3(n // 65536 / 255, n // 256 % 256 / 255, n % 256 / 255)
	end
	-- turns are left out: only places matter here
	local function cf(p) return setmetatable({ Position = p, X = p.X, Y = p.Y, Z = p.Z, LookVector = v3(0, 0, -1) }, CF) end
	CF.__index = CF
	CF.__mul = function(a, b) return cf(a.Position + b.Position) end
	local function cfNew(x, y, z) return cf(if type(x) == "table" then x else v3(x, y, z)) end

	local function world(client: boolean, ours: boolean?)
		local growing, painted, reads = 0, 0, {}
		local services: { [string]: any } = {}
		local env: any = { now = 1000, warnings = {} :: { string } }
		local function signal()
			local list = {}
			return {
				Connect = function(_, fn) table.insert(list, fn) return { Disconnect = function() end } end,
				Fire = function(_, ...) for _, fn in list do fn(...) end end,
			}
		end
		-- an instance: unknown names are errors, as in the engine
		local PLAIN = { Parent = true, PrimaryPart = true, Texture = true, TextureContent = true, Attachment0 = true, OnInvoke = true, Character = true, ReplicationFocus = true, SkySystem = true, late = true, gone = true }
		local function node(class: string, name: string?): any
			local kids, props, attr, watch = {}, { Name = name or class, ClassName = class, order = {} } :: any, {}, {}
			local me: any = {}
			local m: any = {}
			function m:FindFirstChild(k) return kids[k] end
			function m:WaitForChild(k) return kids[k] or error(k .. " never arrives", 2) end
			function m:FindFirstChildOfClass() return nil end
			function m:FindFirstChildWhichIsA() for _, k in props.order do return k end return nil end
			function m:IsA(c) return c == class or c == "BasePart" and (class == "Part" or class == "MeshPart") end
			function m:IsDescendantOf(other)
				local up = props.Parent
				while up and up ~= other do up = up.Parent end
				return up ~= nil
			end
			function m:GetAttribute(k) return attr[k] end
			function m:GetAttributeChangedSignal(k) watch[k] = watch[k] or signal() return watch[k] end
			function m:SetAttribute(k, v) attr[k] = v if watch[k] then watch[k]:Fire() end end
			function m:Destroy() if props.Parent then props.Parent.drop(me) end props.Parent = nil props.gone = true end
			function m:Emit() end
			function m:GetPivot() return props.CFrame or cfNew(0, 0, 0) end
			if class == "BindableEvent" then
				props.Event = signal()
				function m:Fire(...) props.Event:Fire(...) end
			end
			if class == "ProximityPrompt" then props.Triggered = signal() end
			props.kids = kids
			props.drop = function(kid) if kids[kid.Name] == kid then kids[kid.Name] = nil end end
			return setmetatable(me, {
				__index = function(_, k)
					if props[k] ~= nil then return props[k] end
					if m[k] then return m[k] end
					if kids[k] and not kids[k].late then return kids[k] end
					if PLAIN[k] then return nil end
					return error(`{k} is not a valid member of {class} "{props.Name}"`, 2)
				end,
				__newindex = function(_, k, v)
					if k == "Parent" then
						if props.Parent then props.Parent.drop(me) end
						if v then
							v.kids[props.Name] = me
							table.insert(v.order, me)
						end
					end
					props[k] = v
				end,
			})
		end
		local storage = node("ReplicatedStorage")
		local home = node("Folder", "home")
		local function arrive(parent: any, name: string)
			local s = node("ModuleScript", name)
			s.Parent = parent
			s.late = client -- only WaitForChild finds it: it may still be on its way
		end
		for _, name in { "Sea", "SeaWater", "SeaConfig", "SeaClock", "SeaSurface", "SeaFar", "SeaLight", "SeaClear", "SeaWhirl", "SeaBeast", "SeaStrokes", "SeaChurn", "SeaMirror", "SeaField", "SeaFloat", "SeaBedData", "SeaShoreData", "SeaPoolData", "SeaCoastData1", "SeaCoastData2", "SeaCoastData3", "ElysiumTheme", "QualityService", "ElysiumUI" } do arrive(storage, name) end
		for _, name in { "SeaPaint", "SeaFixed", "SeaCollar", "SeaSpray", "SeaGlint", "SeaHeart", "SeaVault", "SeaPools", "SeaCoast", "SeaFocus", "SeaRender", "SeaSwim", "SeaService", "SeaFinds" } do arrive(home, name) end
		services.ReplicatedStorage = storage

		-- meshes and pictures ---------------------------------------------
		local function mesh(from: any?): any
			local base = if from then 1000000 else 0 -- a copy with other ids: nothing may lean on them staying the same
			local me: any = { FixedSize = from ~= nil, lists = { v = {}, n = {}, c = {}, u = {} }, has = {} }
			if from then
				for key, list in from.lists do
					for i, id in list do
						me.lists[key][i] = id + base
						me.has[id + base] = from.has[id]
					end
				end
			else
				growing += 1
			end
			local n = 0
			local function add(key) return function(_, value)
				assert(not me.FixedSize, "a mesh of fixed size cannot grow")
				n += 1
				table.insert(me.lists[key], n)
				me.has[n] = value or true
				return n
			end end
			me.AddVertex, me.AddNormal, me.AddColor, me.AddUV = add("v"), add("n"), add("c"), add("u")
			function me:AddTriangle(a, b, c) assert(not me.FixedSize and me.has[a] and me.has[b] and me.has[c]) return 1 end
			function me:SetFaceNormals() end
			function me:SetFaceColors() end
			function me:SetFaceUVs() end
			function me:GetVertices() return table.clone(me.lists.v) end
			function me:GetNormals() return table.clone(me.lists.n) end
			function me:GetColors() return table.clone(me.lists.c) end
			function me:GetUVs() return table.clone(me.lists.u) end
			function me:GetPosition(id) return me.has[id] end
			function me:BatchSetValues(ids, values)
				assert(not me.gone, "a destroyed mesh")
				for i, id in ids do
					assert(me.has[id] ~= nil, "this mesh has no such id")
					assert(values[i] ~= nil, "no value for a corner")
				end
				env.sets = (env.sets or 0) + 1
			end
			function me:Destroy()
				if not me.FixedSize and not me.gone then growing -= 1 end
				me.gone = true
			end
			return me
		end
		local assets: any = {}
		function assets:CreateEditableMesh()
			env.asked = (env.asked or 0) + 1
			if env.room and env.room(env.asked) == false then -- the two ways the engine says no
				if env.asked % 2 == 0 then error("Failed to create empty EditableMesh, memory budget") end
				return nil
			end
			local made = mesh()
			env.most = math.max(env.most or 0, growing)
			return made
		end
		function assets:CreateEditableMeshAsync(content, options) assert(options.FixedSize) return mesh(content.object) end
		function assets:CreateMeshPartAsync(content)
			local p = node("MeshPart")
			assert(not content.object.gone)
			return p
		end
		function assets:CreateEditableImage(options)
			local size = options.Size
			assert(size.X % 1 == 0 and size.Y % 1 == 0, "a picture needs whole pixels")
			return { Destroy = function() end, WritePixelsBuffer = function(_, _, area, pixels)
				assert(buffer.len(pixels) == area.X * area.Y * 4, "the buffer does not fit the picture")
				painted += 1
			end }
		end
		services.AssetService = assets

		-- the rest of the engine ------------------------------------------
		services.Lighting = node("Lighting")
		services.Lighting.ClockTime = 12
		services.Lighting.GetSunDirection = function() return v3(0.3, 0.6, -0.74) end
		services.Lighting.GetMoonDirection = services.Lighting.GetSunDirection
		services.Players = node("Players")
		services.Players.LocalPlayer = node("Player")
		services.Players.LocalPlayer.UserId = 7
		services.Players.PlayerRemoving = signal()
		services.Players.GetPlayers = function() return env.players or {} end
		services.CollectionService = { GetTagged = function(_, tag) return env.tagged and env.tagged[tag] or {} end }
		services.Players.LocalPlayer.CharacterAdded = signal()
		local sent = {} -- what JSON carries comes back the same
		services.HttpService = {
			JSONEncode = function(_, v) sent[#sent + 1] = v return `json{#sent}` end,
			JSONDecode = function(_, text) return sent[tonumber(string.sub(text, 5))] or error("bad JSON") end,
		}
		services.UserInputService = node("UserInputService")
		services.ServerStorage = node("ServerStorage")
		services.ServerScriptService = node("ServerScriptService")
		local bound
		services.RunService = { BindToRenderStep = function(_, _, _, fn) bound = fn end }
		local ws = node("Workspace")
		ws.Gravity, ws.GlobalWind = 196, v3(8, 0, 0)
		ws.GetServerTimeNow = function() return env.now end
		ws.CurrentCamera = node("Camera")
		ws.CurrentCamera.CFrame = cfNew(-14784, 40, 1792)
		ws.CurrentCamera.ViewportSize, ws.CurrentCamera.FieldOfView = v2(1920, 1080), 70
		local S: any
		ws.Raycast = function(_, from) -- the ground as the sea knows it
			local y = if env.ground then env.ground(from.X, from.Z) else S and S.bed(from.X, from.Z) or -200
			return { Position = v3(from.X, y, from.Z) }
		end
		services.Workspace = ws
		local later: { { at: number, run: () -> () } } = {}
		local task: any = {
			wait = function(s) -- time only moves with pass(); a short wait is over at once
				if not s then return 0 end
				local me = coroutine.running()
				table.insert(later, { at = env.now + s, run = function() assert(coroutine.resume(me, s)) end })
				return coroutine.yield()
			end,
			spawn = function(fn, ...) assert(coroutine.resume(coroutine.create(fn), ...)) end,
			delay = function(s, fn, ...) local args = { ... } table.insert(later, { at = env.now + s, run = function() fn(table.unpack(args)) end }) end,
		}
		local loaded = {}
		local G: any = {
			game = { GetService = function(_, n) return services[n] or error("no service " .. n) end }, workspace = ws, task = task, os = { clock = function() return os.clock() + (env.skip or 0) end },
			Vector3 = { new = v3, zero = v3(), one = v3(1, 1, 1), yAxis = v3(0, 1, 0) }, Vector2 = { new = v2, zero = v2() },
			Color3 = { new = c3, fromHex = hex }, CFrame = { new = cfNew, Angles = function() return cfNew(0, 0, 0) end, lookAt = cfNew },
			UDim2 = { fromScale = function(x, y) return { X = x, Y = y } end }, Instance = { new = function(c) return node(c) end }, Content = { fromObject = function(o) return { object = o } end },
			RaycastParams = { new = function() return {} end },
			NumberRange = { new = function(...) return { ... } end }, NumberSequence = { new = function(...) return { ... } end },
			NumberSequenceKeypoint = { new = function(...) return { ... } end }, ColorSequence = { new = function(...) return { ... } end },
			Random = { new = function(seed)
				local state = seed or 5
				local function draw() state = (state * 16807) % 2147483647 return state / 2147483647 end
				return { NextNumber = function(_, a, b) return (a or 0) + ((b or 1) - (a or 0)) * draw() end, NextInteger = function(_, a, b) return a + math.floor(draw() * (b - a + 1)) end }
			end },
			warn = function(...) table.insert(env.warnings, tostring((select(2, ...) or (...)))) end,
		}
		local function enum(path) return setmetatable({}, { __index = function(t, k) local v = enum(path .. "." .. k) rawset(t, k, v) return v end }) end
		G.Enum = enum("Enum")
		G.Enum.RenderPriority.Camera.Value = 200
		G.require = function(s: any)
			local name = s.Name
			if loaded[name] == nil then
				if name == "ElysiumTheme" then loaded[name] = theme(G.Color3)
				elseif name == "QualityService" then loaded[name] = { GetLevel = function() return env.level or 0 end, OnChanged = function(fn) env.quality = fn return {} end }
				elseif name == "ElysiumUI" then loaded[name] = { toast = function(_, title) env.toast = title end }
				elseif env.stand and env.stand[name] then loaded[name] = env.stand[name]
				else loaded[name] = mods[name](G) end
			end
			return loaded[name]
		end
		G.script = node("Script")
		G.script.Parent = home
		env.run = function(name, parent) G.script.Parent = parent return G.require({ Name = name }) end
		env.G, env.storage, env.home, env.services = G, storage, home, services
		env.node = node
		env.growing = function() return growing end
		env.painted = function() return painted end
		env.frame = function() return bound end
		env.pass = function(seconds) -- lets the clock run, with everything that was put off
			local stop = env.now + seconds
			while true do
				table.sort(later, function(a, b) return a.at < b.at end)
				local one = later[1]
				if not one or one.at > stop then break end
				table.remove(later, 1)
				env.now = math.max(env.now, one.at)
				one.run()
			end
			env.now = stop
		end
		env.shared = function(name)
			G.script.Parent = storage
			local m = G.require({ Name = name })
			G.script.Parent = home
			return m
		end
		env.shared("SeaConfig").SunlessOurs = ours == true
		for _, name in { "SeaConfig", "SeaBedData", "SeaShoreData", "SeaField", "SeaWhirl", "SeaBeast", "Sea", "SeaLight", "SeaClear", "SeaSurface", "SeaChurn", "SeaMirror", "SeaFar", "SeaClock" } do env.shared(name) end
		S = env.shared("Sea")
		return env
	end

	local function attempt(name: string, fn: () -> ()): boolean
		local ok, why = xpcall(fn, function(e) return tostring(e) .. "\n" .. debug.traceback() end)
		check(name, ok, if ok then nil else why)
		return ok
	end

	-- the client, on every quality level
	for level = 0, 3, 3 do
		local env = world(true)
		env.level = level
		if attempt(`the client starts on level {level}`, function() env.run("SeaClient", env.home) end) then
			check("four pictures painted, each in its own size", env.painted() == 4)
			check("no mesh goes on growing", env.growing() == 0, `{env.growing()} do`)
			attempt("it draws sixty frames, by day and by night", function()
				for i = 1, 60 do
					env.now += 1 / 60
					env.services.Lighting.ClockTime = if i > 30 then 0 else 12
					env.services.Workspace.CurrentCamera.CFrame = cfNew(-14784 + i * 4, 40, 1792)
					env.frame()(1 / 60)
				end
			end)
			attempt("the drawn water answers for a place, pressed by a hull or not", function()
				local render, Sea, Clock = env.run("SeaRender", env.home), env.shared("Sea"), env.shared("SeaClock")
				local eye = env.services.Workspace.CurrentCamera.CFrame.Position
				local ship = { x = eye.X, z = eye.Z, yaw = 0, speed = 0, length = 100, beam = 22, slam = 0 }
				render.useShips({ Wakes = { ship } })
				for k = 1, 40 do
					env.now += 1 / 60
					env.frame()(1 / 60)
					local most, sum = 0, 0
					for i = 0, 999 do
						local x, z = eye.X + (i % 40 - 20) * 6.1, eye.Z + (i // 40 - 12) * 9.7
						local y, rx, rz, r, g, b = render.at(x, z)
						assert(y and r > 0 and r < 1 and g < 1 and b < 1, "no water")
						local off = math.abs(y - Sea.height(x, z, Clock.now()))
						most, sum = math.max(most, off), sum + off
						assert(math.abs(rx - x) < 60 and math.abs(rz - z) < 60, "rest place far off")
					end
					assert(most < 4 and sum / 1000 < 0.7, `off by {most}, {sum / 1000} on average`)
					ship.press = function(_, _, y) return y - 50 end -- the answer stays the water without the hull and without what is raised
					render.raise(function(x, z) return 9 + math.sin(x + env.now * 3) end)
				end
				assert(render.at(eye.X + 5000, eye.Z) == nil, "water far away")
				local clock = os.clock()
				for i = 1, 1000 do render.at(eye.X + i % 60, eye.Z + i % 37) end
				print(`      a thousand places cost {math.round((os.clock() - clock) * 1e5) / 100} ms`)
				render.useShips(nil)
				render.raise(nil)
			end)
			attempt("it rests where a diver cannot see it and is whole when the eye comes out", function()
				local render, Sea, Clock = env.run("SeaRender", env.home), env.shared("Sea"), env.shared("SeaClock")
				local camera, sea = env.services.Workspace.CurrentCamera, env.services.Workspace.ClientSea
				local x, z = camera.CFrame.Position.X, camera.CFrame.Position.Z
				local function run(n: number, depth: number): number
					camera.CFrame = cfNew(x, Sea.level(x, z, Clock.now()) - depth, z)
					local before = env.sets
					for _ = 1, n do
						env.now += 1 / 60
						env.frame()(1 / 60)
					end
					return (env.sets - before) / n
				end
				local free = run(60, 40)
				sea:SetAttribute("Diver", 175)
				run(10, 40)
				local near, deep = run(60, 40), run(60, 260)
				assert(near < free * 0.7 and deep == 0, `{free} batches a frame, {near} for a diver, {deep} far down`)
				sea:SetAttribute("Diver", nil)
				run(1, -10)
				for i = 0, 99 do
					local px, pz = x + (i % 10 - 5) * 18, z + (i // 10 - 5) * 18
					local off = math.abs(render.at(px, pz) - Sea.height(px, pz, Clock.now()))
					assert(off < 4, `off by {off} in the first frame above`)
				end
			end)
			attempt("after a jump the sea catches up a little every frame", function()
				local render, Sea, Clock = env.run("SeaRender", env.home), env.shared("Sea"), env.shared("SeaClock")
				env.services.Workspace.CurrentCamera.CFrame = cfNew(-15800, 40, 300)
				local frames, longest = 0, 0
				repeat
					env.now += 1 / 60
					local clock = os.clock()
					env.frame()(1 / 60)
					longest, frames = math.max(longest, os.clock() - clock), frames + 1
				until render.at(-15800, 300) or frames > 400
				assert(frames > 1 and frames < 400, `{frames} frames`)
				for _ = 1, 20 do -- a slow machine starts out with water from a moment ago
					env.now += 1 / 60
					env.frame()(1 / 60)
				end
				local y = render.at(-15800, 300)
				assert(math.abs(y - Sea.height(-15800, 300, Clock.now())) < 3, `off by {math.abs((render.at(-15800, 300) :: number) - Sea.height(-15800, 300, Clock.now()))} after {frames}`)
				print(`      {frames} frames, the longest {math.round(longest * 1e4) / 10} ms`)
			end)
			attempt("a jellyfish at night gets its heart, one in the air does not", function()
				local eye = env.services.Workspace.CurrentCamera.CFrame.Position
				local list = { { x = eye.X, y = -40, z = eye.Z - 60, radius = 9, colour = c3(0, 1, 1), strength = 1, core = true } }
				env.run("SeaRender", env.home).hearts("test", list)
				env.frame()(1 / 60)
				local holder = env.services.Workspace.ClientSea.Hearts
				local first = holder.order[1]
				local gui = first.order[1]
				assert(gui.Enabled, "no heart")
				assert(first.WorldPosition.Y > -30 and first.WorldPosition.Y < eye.Y, "not on the water")
				list[1].y = 200
				env.frame()(1 / 60)
				assert(not gui.Enabled, "a heart in the air")
			end)
			attempt("a hollow keeps its water at ebb, only where the map has built it", function()
				local pool, Clock = env.shared("SeaPoolData")[1], env.shared("SeaClock")
				local folder = env.services.Workspace.ClientSea
				local function count()
					local n = 0
					for _, kid in folder.order do
						if kid.Name == "Pool" and not kid.gone then n += 1 end
					end
					return n
				end
				env.services.Workspace.CurrentCamera.CFrame = cfNew(pool.x, 20, pool.z)
				local built = false
				env.ground = function(x, z)
					for _, p in env.shared("SeaPoolData") do
						if p.x == x and p.z == z then return p.y - p.deep - (if built then 0 else 20) end
					end
					return -200
				end
				local function wait(state)
					for _ = 1, 4000 do
						if select(3, Clock.tide()) == state then break end
						env.now += 1
					end
					env.now += 20
					for _ = 1, 60 do env.frame()(0) end -- the sea catches up first: the camera has jumped
					for _ = 1, 20 do env.frame()(0.1) end
				end
				wait("low")
				assert(count() == 0, "water on ground that is not there")
				built = true
				for _ = 1, 20 do env.frame()(0.1) end
				assert(count() > 0, "no pool at low water")
				wait("high")
				assert(count() == 0, "a pool under the sea")
			end)
			attempt("the land left behind keeps its rough shape at sea, and only there", function()
				local ws, me = env.services.Workspace, env.services.Players.LocalPlayer
				ws.CurrentCamera.CFrame = cfNew(5300, 40, -3450)
				local focus = env.node("Part", "SeaFocus_7")
				focus.Position, focus.Parent = v3(5900, 0, -3450), ws
				local real, copy = env.node("MeshPart", "skull"), env.node("MeshPart", "skull")
				real:SetAttribute("Landmark", 1)
				copy:SetAttribute("Landmark", 1)
				real.Position, copy.Position = v3(4711, 124, -3947), v3(4711, 124, -3947)
				local function count()
					local n, clear = 0, 0
					for _, kid in ws.ClientSea.order do
						if kid.Name == "Coast" and not kid.gone then n, clear = n + 1, math.max(clear, kid.Transparency) end
					end
					return n, clear
				end
				local longest = 0
				for _ = 1, 400 do
					env.now += 0.1
					local clock = os.clock()
					env.frame()(0.1)
					longest = math.max(longest, os.clock() - clock)
				end
				local n, clear = count()
				assert(n >= 5 and n < 40 and clear == 0, `{n} pieces, {clear} clear`)
				focus.Position = v3(5300, 0, -3450) -- she lies still: the real land is there again
				for _ = 1, 60 do env.now += 0.1 env.frame()(0.1) end
				local less = count()
				assert(less < n, "the rough shape stays under the real land")
				ws.CurrentCamera.CFrame = cfNew(-3000, 200, 0)
				for _ = 1, 60 do env.now += 0.1 env.frame()(0.1) end
				assert(count() == 0, "rough shapes on land")
				focus:Destroy()
				ws.CurrentCamera.CFrame = cfNew(-14784, 40, 1792)
				for _ = 1, 60 do env.now += 0.1 env.frame()(0.1) end
				print(`      {n} pieces, {less} when she lies still; the longest frame with a whole piece in it {math.round(longest * 1e4) / 10} ms`)
			end)
			attempt("the quality may change", function() env.quality(1) env.frame()(1 / 60) end)
			check("nothing to warn of", #env.warnings == 0, env.warnings[1])
			check("still no mesh goes on growing", env.growing() == 0)
		end
	end

	-- the roof's lights in the sea below, once the underground sea gives their list
	attempt("the roof's lights mirror below", function()
		local env = world(true, true)
		env.level = 3
		local lights, asks = {}, 0
		for i = 1, 2000 do lights[i] = { x = 1130 + 150 * math.sqrt(i) * math.cos(i * 2.4), y = -1560, z = -2300 + 150 * math.sqrt(i) * math.sin(i * 2.4), size = 4 + i % 9, colour = env.G.Color3.new(0.6, 0.8, 0.9), soft = i % 20 == 0 } if i % 20 == 0 then lights[i].size = 600 end end
		env.stand = { BelowRoof = { lights = function() return lights end, glow = function() asks += 1 return 0.8 end } }
		local module = env.node("ModuleScript")
		module.Name, module.Parent = "BelowRoof", env.storage
		local camera = env.services.Workspace.CurrentCamera
		camera.CFrame = cfNew(1400, 40, 17460)
		env.run("SeaClient", env.home)
		local player = env.services.Players.LocalPlayer
		local function run(n) local clock = os.clock() for _ = 1, n do env.now += 1 / 60 env.frame()(1 / 60) end return (os.clock() - clock) / n * 1000 end
		local function mirror() for _, kid in env.services.Workspace.ClientSea.order do if kid.Name == "RoofMirror" and not kid.gone then return kid end end return nil end
		run(30)
		check("nothing of it above", mirror() == nil)
		player:SetAttribute("InCave", true)
		camera.CFrame = cfNew(1130, -2960, -2300)
		run(90)
		local part = mirror()
		check("it lies just over the waves", part ~= nil and math.abs(part.CFrame.Y + 2998.7) < 0.01 and rawget(part, "Transparency") ~= 1 and asks > 1000, `{asks} lights drawn`)
		local first = asks
		local cost = run(60)
		print(`      {(asks - first) / 60} lights and {math.round(cost * 100) / 100} ms a frame, the sea included`)
		local sea, rested = env.services.Workspace.ClientSea, asks
		sea:SetAttribute("Unseen", true)
		run(30)
		check("it rests while a mine hides it", asks == rested and sea.Parent == env.services.Workspace, `{asks - rested} lights drawn`)
		sea:SetAttribute("Unseen", nil)
		run(30)
		check("and moves on after", asks > rested)
		lights = table.clone(lights) -- the roof goes on to another square
		run(30)
		player:SetAttribute("InCave", nil)
		camera.CFrame = cfNew(1400, 40, 17460)
		for _ = 1, 20 do -- the sea above is worked out in slices of real time, so a busy machine needs more frames
			run(30)
			if rawget(mirror(), "Transparency") == 1 then break end
		end
		check("and is gone above", mirror().Transparency == 1 and env.growing() == 0 and #env.warnings == 0, env.warnings[1])
	end)

	-- a device without room for editable meshes: the sea lies flat and dark until there is some
	attempt("the sea copes without room for its meshes", function()
		local env = world(true)
		env.level = 3
		local open, seen = 0, 0
		env.room = function(n) return n <= open end
		env.services.Workspace.CurrentCamera.CFrame = cfNew(-14784, 40, 1792)
		env.run("SeaClient", env.home)
		local function run(n) for _ = 1, n do env.now += 1 / 60 env.frame()(1 / 60) env.pass(0) end end
		local function count(name) local n, y = 0, 0 for _, kid in env.services.Workspace.ClientSea.order do if kid.Name == name and not kid.gone then n += 1 y = kid.CFrame.Y end end return n, y end
		run(30)
		local quarters, y = count("Deep")
		check("the dark below is the sea now", quarters == 4 and y > -30 and y < 1 and count("Water") == 0 and count("ClearWater") == 0, `{quarters} at {y}`)
		seen = env.asked
		run(60)
		check("it does not ask in every frame", env.asked - seen <= 2, `{env.asked - seen} times in a second`)
		open = math.huge
		for _ = 1, 12 do env.skip = (env.skip or 0) + 6 run(10) end
		quarters, y = count("Deep")
		check("with room again the sea moves", count("Water") == 4 and count("ClearWater") == 1 and count("Foam") == 1 and y < -200, `{count("Water")} quarters, {count("ClearWater")} clear, {count("Foam")} foam, the dark at {y}`)
		check("one growing mesh at a time", env.most == 1 and env.growing() == 0, `{env.most} at most`)
		env.room, env.asked = function(n) return n ~= 3 end, 0 -- a change of quality with room for all but one
		env.quality(2)
		run(5)
		check("one quarter missing", count("Water") + count("ClearWater") == 4)
		env.skip += 6
		run(20)
		check("comes after", count("Water") + count("ClearWater") == 5 and count("Foam") == 1)
		check("nothing to warn of", #env.warnings == 0, env.warnings[1])
	end)

	-- the seas under the ground: the same meshes go down with the camera and come up again
	for level = 0, 3, 3 do
		local env = world(true, true)
		env.level = level
		attempt(`down and up again, level {level}`, function()
			local camera = env.services.Workspace.CurrentCamera
			camera.CFrame = cfNew(1400, 40, 17460)
			env.run("SeaClient", env.home)
			local render = env.run("SeaRender", env.home)
			local player = env.services.Players.LocalPlayer
			local function run(n)
				local spent, longest = 0, 0
				for _ = 1, n do
					env.now += 1 / 60
					local clock = os.clock()
					env.frame()(1 / 60)
					local took = os.clock() - clock
					spent, longest = spent + took, math.max(longest, took)
				end
				return spent / n * 1000, longest * 1000
			end
			local function parts(name)
				local low, high, n = math.huge, -math.huge, 0
				for _, kid in env.services.Workspace.ClientSea.order do
					if kid.Name == name and not kid.gone and kid.Parent then
						low, high, n = math.min(low, kid.CFrame.Y), math.max(high, kid.CFrame.Y), n + 1
					end
				end
				return low, high, n
			end
			local above = run(120)
			for _, place in { { 1130, -2960, -2300, -3000 }, { 9000, -6380, 300, -6400 } } do
				player:SetAttribute("InCave", true)
				player:SetAttribute("UnderSea", true)
				camera.CFrame = cfNew(place[1], place[2], place[3])
				local _, longest = run(90)
				local low, high, n = parts("Water")
				check(`the water lies at {place[4]}`, n == 4 and low == place[4] and high == place[4], `{n} pieces from {low} to {high}`)
				local y, _, _, r, g, b = render.at(place[1] + 20, place[3] + 12)
				check("and is drawn there, calm and dark", y ~= nil and math.abs(y - place[4]) < 1.5 and math.max(r, g, b) < 0.3 and r <= b, `{y}: {r}, {g}, {b}`)
				local cost = run(120)
				print(`      {math.round(cost * 100) / 100} ms a frame below, {math.round(above * 100) / 100} above; the longest while it goes over {math.round(longest * 10) / 10}`)
			end
			player:SetAttribute("InCave", nil)
			camera.CFrame = cfNew(1400, 40, 17460)
			run(90)
			local low, high, n = parts("Water")
			check("up again the sea lies where it was", n == 4 and low == 0 and high == 0, `{n} pieces from {low} to {high}`)
			check("nothing to warn of", #env.warnings == 0, env.warnings[1])
		end)
	end

	-- the pitch black Sunless Sea, once this sea fills it
	for level = 0, 3, 3 do
		local env = world(true, true)
		env.level = level
		attempt(`fire on black water, level {level}`, function()
			local config = env.shared("SeaConfig")
			local w = config.GreatWhirl
			config.Whirls.upper, config.Dark.On = w, true
			env.services.Lighting.ClockTime = 12
			env.services.Workspace.CurrentCamera.CFrame = cfNew(w.x + 1500, 40, w.z)
			env.run("SeaClient", env.home)
			local render = env.run("SeaRender", env.home)
			local neon = env.G.Enum.Material.Neon
			local function run(n)
				local spent = 0
				for _ = 1, n do
					env.now += 1 / 60
					local clock = os.clock()
					env.frame()(1 / 60)
					spent += os.clock() - clock
				end
				return spent / n * 1000
			end
			local function water()
				for _, kid in env.services.Workspace.ClientSea.order do
					if kid.Name == "ClearWater" and not kid.gone then return kid end
				end
			end
			local before = run(60)
			local x, z = w.x + 1500, w.z
			local _, _, _, r, g, b = render.at(x, z)
			assert(water().Material == neon, "not Neon in the dark")
			assert(math.max(r, g, b) < 0.06, `not black: {r} {g} {b}`)
			render.lanterns("ships", { { x = x, y = render.at(x, z) + 12, z = z } })
			run(60)
			local _, _, _, lr, lg, lb = render.at(x, z)
			assert(lr > r + 0.05 and lr < 0.35 and lr > lg and lg > lb, `a lantern gives no warm light: {lr} {lg} {lb}`)
			local _, _, _, off = render.at(x + 90, z)
			assert(off < 0.06, "a lantern reaches too far")
			render.lanterns("ships", nil)
			run(60)
			local _, _, _, out = render.at(x, z)
			assert(out < 0.06, "the lantern is out and its light still there")
			local calls = 0
			render.shine(function(px, py, pz)
				calls += 1
				local d = (px - x) ^ 2 + (pz - z) ^ 2
				local k = if d < 90000 then 2.6 / (1 + d / 900) else 0
				return k, k
			end)
			local after = run(60)
			local _, _, _, fr, fg, fb = render.at(x, z)
			assert(fr > r + 0.1 and fr > fg * 3 and fr <= 1, `no fire on it: {fr} {fg} {fb}`)
			local _, _, _, far = render.at(x + 200, z)
			local tell = {}
			for i = 0, 5 do
				local _, _, _, q = render.at(x + i * 20 - 100, z + 20)
				table.insert(tell, ("%.2f"):format(q))
			end
			print("      red along a line past it:", table.concat(tell, " "))
			assert(far and far < fr / 3, "it shines far too")
			render.shine(nil)
			local n = calls
			run(60)
			assert(calls == n, "asked without fire")
			local _, _, _, last = render.at(x, z)
			assert(last < 0.06, "it burns on")
			env.quality(1)
			run(2)
			assert(water().Material == neon, "a new quality forgot the dark")
			env.services.Workspace.CurrentCamera.CFrame = cfNew(-14784, 40, 1792)
			run(400)
			assert(water().Material ~= neon, "Neon in daylight")
			assert(#env.warnings == 0, env.warnings[1])
			print(`      a frame {math.round(before * 100) / 100} ms without fire, {math.round(after * 100) / 100} ms with one; asked {n // 60} times a frame; red {math.round(fr * 100) / 100}`)
		end)
	end

	-- the server, through a whole day of tides
	local env = world(false)
	local most, least = 0, math.huge
	if attempt("the server starts", function() env.run("SeaServer", env.home) end) then
		local finds, service, Config = env.run("SeaFinds", env.home), env.run("SeaService", env.home), env.shared("SeaConfig")
		local seen = {}
		service.DryChanged:Connect(function(state) seen[state] = true end)
		attempt("a day and a night of tides", function()
			for _ = 1, Config.Tide.DaySeconds + Config.Tide.NightSeconds, 5 do
				env.pass(5)
				most, least = math.max(most, finds.count()), if most > 0 then math.min(least, finds.count()) else least
			end
		end)
		local now, sea = env.shared("SeaClock").now(), env.shared("Sea")
		local way = { who = "lotan", path = { { now, -21500, -6500, -200 }, { now + 9, -20000, -6500, -200 } } }
		check("a leviathan reaches the sea", service.beast("one", way) and #sea.beasts() == 1 and service.beast("two", way) and not service.beast("three", way))
		check("and leaves it", service.beast("one") and service.beast("two") and #sea.beasts() == 0 and not service.beast("one", { who = "lotan", path = { { 0 / 0, 1, 1, 1 }, { 1, 1, 1, 1 } } }))
		check("the tide went through low and high", seen.low and seen.high == true)
		check("the sea leaves finds at low water", most > 0, `{most} at most`)
		check("and takes them back", least == 0)
	end
	attempt("what is loaded runs ahead of a sailing ship", function()
		local sail = world(false)
		local ship = { state = { x = 6000, z = -3400 } }
		local aboard: any, other: any = sail.node("Player", "a"), sail.node("Player", "b")
		for i, p in { aboard, other } do
			p.UserId, p.GameplayPaused = i, false
			p.Character = sail.node("Model")
			local root = sail.node("Part", "HumanoidRootPart")
			root.Position, root.Parent = v3(6000, 20, if i == 1 then -3400 else 9000), p.Character
		end
		sail.players = { aboard, other }
		sail.stand = { ShipService = { riderAt = function(p) return if p == aboard then 1 else nil end, get = function() return ship end } }
		sail.node("ModuleScript", "ShipService").Parent = sail.services.ServerScriptService
		local focus = sail.run("SeaFocus", sail.home)
		focus.start()
		local jump, last = 0, nil
		local function go(speed, seconds, turn)
			for _ = 1, seconds * 2 do
				ship.state.x += speed * 0.5 * math.cos(turn)
				ship.state.z += speed * 0.5 * math.sin(turn)
				sail.pass(0.5)
				local part = aboard.ReplicationFocus
				local ahead = if part then part.Position - v3(ship.state.x, 0, ship.state.z) else v3()
				if last then jump = math.max(jump, (ahead - last).Magnitude) end
				last = ahead
			end
			return last
		end
		go(0, 3, 0)
		assert(aboard.ReplicationFocus == nil, "a focus for a ship that lies still")
		assert(math.abs(go(55, 10, 0).X - 600) < 1, "not ahead at full speed")
		assert(math.abs(go(55, 20, math.pi / 2).Z - 600) < 1, "it does not turn with her")
		assert(jump < 76, `it jumps {jump} studs`)
		other.Character.HumanoidRootPart.Position = v3(ship.state.x, 20, ship.state.z - 1000)
		local near = go(0.001, 2, 0)
		other.Character.HumanoidRootPart.Position = v3(ship.state.x, 20, ship.state.z - 1000)
		assert(focus.lead(0, 1, 60, { v3(0, 0, -1000) }) <= 180.1, "somebody astern is lost")
		assert(focus.lead(0, 1, 60, { v3(0, 0, 1000) }) == 600, "somebody ahead holds her back")
		go(55, 10, 0)
		aboard.GameplayPaused = true
		assert(go(55, 10, 0).Magnitude < 281, "a weak machine")
		assert(other.ReplicationFocus == nil, "a focus ashore")
		go(0, 20, 0)
		assert(aboard.ReplicationFocus == nil and near, "it stays when she lies still")
		go(55, 5, 0)
		local title = sail.node("Part", "title")
		title.Position = v3()
		aboard.ReplicationFocus = title
		go(55, 5, 0)
		assert(aboard.ReplicationFocus == title, "it takes the title menu's place away")
	end)
	print(if failed == 0 then "START TEST OK" else `{failed} FAILED`)
	if failed > 0 then error("start test failed") end
end
