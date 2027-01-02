--!strict
-- Purpose: the pieces every heavy strike is made of (client): a band behind the blade, a contact shape, pictures on the ground, light on the grass, the screen, air that bends, a body that is dragged or pressed, a beat that comes later.
-- Dependencies: StrikeSchools lends its beams, bursts and loop (install, through StrikeCombos). CharacterLayers (optional). Used by every heavy strike; every number is in their rows of StrikeComboData.
-- Public: the functions in the table at the end; install(kit), stop().

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local StrikeHeavy = {}
local kit: any

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

local function between(range: { number }): number
	return lerp(range[1], range[2], math.random())
end

local function unit(v: Vector3, other: Vector3): Vector3
	return if v.Magnitude > 1e-3 then v.Unit else other
end

local function around(a: number): Vector3
	return Vector3.new(math.cos(a), 0, math.sin(a))
end

-- Any direction square to v.
local function aside(v: Vector3): Vector3
	local x = v:Cross(if math.abs(v.Y) < 0.9 then UP else Vector3.xAxis).Unit
	local a = math.random() * 2 * math.pi
	return x * math.cos(a) + x:Cross(v.Unit) * math.sin(a)
end

-- A picture lying on the ground, round its middle. size(t) = studs from the middle to its edge, or nil when it is over.
local function onGround(picture: string, tint: Color3, emission: number, bright: number, z: number, foot: Vector3, normal: Vector3, size: (t: number) -> number?, alpha: (t: number) -> number, up: Vector3?, deep: number?, paint: ((beam: Beam, t: number) -> ())?)
	local link = kit.takeLink(kit.image(picture), tint, emission, z, 1)
	link.beam.Brightness = bright
	local x = if up then -up else around(math.random() * 2 * math.pi) -- up = the way the top of the picture points
	x = (x - normal * x:Dot(normal)).Unit
	local y = normal:Cross(x)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local far = size(t)
			if not far then return false end
			local at = foot + normal * 0.09
			link.a0.WorldCFrame = CFrame.fromMatrix(at - x * far, x, y)
			link.a1.WorldCFrame = CFrame.fromMatrix(at + x * far, x, y)
			link.beam.FaceCamera = false
			local wide = far * 2 * (deep or 1)
			link.beam.Width0, link.beam.Width1 = wide, wide
			if paint then paint(link.beam, t) else link.beam.Transparency = NumberSequence.new(math.clamp(alpha(t), 0, 1)) end
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

local function limbOf(row: any, body: Model): BasePart?
	local limb = body:FindFirstChild(row.Limbs[math.random(#row.Limbs)])
	return if limb and limb:IsA("BasePart") then limb else kit.rootOf(body)
end

---------------------------------------------------------------------------
-- The screen of the two who fight: it goes dark while a power move gathers, one hard picture at most, then it comes back. One effect for all.
---------------------------------------------------------------------------
local screen: ColorCorrectionEffect? = nil
type Shade = { dark: number, hard: number, ease: number, look: any } -- look = the Screen numbers of its row
local shades: { [any]: Shade } = {}

local function grade()
	local dark, hard, ease = 0, 0, 0
	local G, most = nil :: any, -1
	for _, s in shades do
		if s.dark + s.hard + s.ease > most then G, most = s.look, s.dark + s.hard + s.ease end
		dark, hard, ease = math.max(dark, s.dark), math.max(hard, s.hard), math.max(ease, s.ease)
	end
	local camera = workspace.CurrentCamera
	if not screen and camera then
		local made = Instance.new("ColorCorrectionEffect")
		made.Name = "HeavyStrike"
		made.Parent = camera
		screen = made
	end
	local cc = screen
	if not cc then return end
	if not G then
		cc.Enabled = false
		return
	end
	local darkness, hardness = if kit.isNight() then G.DarkNight else G.Dark, if kit.isNight() then G.HardNight else G.Hard
	cc.Enabled = dark > 0.004 or hard > 0.004 or ease > 0.004
	cc.Brightness = darkness[1] * dark + hardness[1] * hard + G.After[1] * ease
	cc.Contrast = darkness[2] * dark + hardness[2] * hard + G.After[2] * ease
	cc.Saturation = math.max(-1, darkness[3] * dark + hardness[3] * hard + G.After[3] * ease)
	cc.TintColor = WHITE:Lerp(G.Tint, math.min(1, dark + ease * 0.5))
end

-- How much of it this player sees: all of it in or beside the fight, nothing from afar.
local function share(row: any, at: Vector3, info: HitInfo): number
	local camera = workspace.CurrentCamera
	if not camera or kit.host.level() < row.Screen.From then return 0 end
	-- only for the two who fight: anyone else sees the bolt, not a changed picture
	local me = Players.LocalPlayer
	local body = if me then me.Character else nil
	if not body or (body ~= info.target and body ~= info.attacker) then return 0 end
	local far = (camera.CFrame.Position - at).Magnitude
	return 1 - math.clamp((far - row.Screen.Near) / (row.Screen.Far - row.Screen.Near), 0, 1)
end

---------------------------------------------------------------------------
-- The cut: a band of pictures behind the blade (row.Wake). W.Crescent = pointed at both ends, and its tail runs after its head when the blade has passed.
---------------------------------------------------------------------------
-- Through four points in a row: the way between the middle two.
local function flow(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, f: number): Vector3
	return p1 + ((p2 - p0) * f + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * (f * f) + (p1 * 3 - p0 - p2 * 3 + p3) * (f * f * f)) * 0.5
end

local function band(cut: any)
	local row = cut.row
	local W = row.Wake
	local most = W.Pieces[kit.host.level()]
	if most == 0 or not kit.claim(W) then return end
	local tips: { Vector3 }, insides: { Vector3 }, along: { number }, paces: { number } = {}, {}, {}, {}
	cut.tips, cut.insides, cut.along, cut.paces = tips, insides, along, paces
	local start = math.random()
	local layers: { { links: { any }, spec: any } } = {}
	for _, spec in W.Layers do
		if kit.host.level() < (spec.From or 0) then continue end
		local links = {}
		local emission = if kit.isNight() then spec.Night or spec.Emission else spec.Emission
		for i = 1, most do links[i] = kit.takeLink(kit.image(spec.Picture), if spec.Dull and kit.isNight() then spec.Tint:Lerp(Color3.new(), spec.Dull) else spec.Tint, emission, spec.Z, 1) end
		table.insert(layers, { links = links, spec = spec })
	end
	local over: number? = nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if (cut.done or cut.halted) and not cut.held and not over then over = now end -- halted: the school lets it go before the swing is over; held: it stays until the school lets go
			local u = if over then (now - over) / (W.Life * (cut.quick or 1)) else 0 -- quick: an answered cut is gone sooner
			if u >= 1 then return false end
			local n = #tips
			if n < 3 then return over == nil end
			local camera = workspace.CurrentCamera
			local eye = if camera then camera.CFrame.Position else tips[n] + UP * 100
			local own = kit.rootOf(cut.body)
			local sight = if own then own.Position + UP * 0.6 - eye else nil
			-- even pieces over the whole way, however many points it has
			local total = along[n]
			local shown = math.min(most, math.max(2, math.ceil(total / W.Piece)))
			local at, frames, s0s, strong = 1, {}, {}, {}
			for k = 0, shown do
				local want = total * k / shown
				while at < n - 1 and along[at + 1] < want do at += 1 end
				local f = math.clamp((want - along[at]) / math.max(along[at + 1] - along[at], 1e-4), 0, 1)
				local b0, b3 = math.max(1, at - 1), math.min(n, at + 2)
				frames[k + 1] = { tip = flow(tips[b0], tips[at], tips[at + 1], tips[b3], f), inside = flow(insides[b0], insides[at], insides[at + 1], insides[b3], f) }
				if cut.move then frames[k + 1] = { tip = cut.move * frames[k + 1].tip, inside = cut.move * frames[k + 1].inside } end -- a swing that stays can be carried elsewhere
				s0s[k + 1] = want
				strong[k + 1] = lerp(W.Slow or 0.1, 1, lerp(paces[at] or 1, paces[at + 1] or 1, f)) -- as strong as the blade was fast there
			end
			-- a blade that swings back before it cuts makes a sharp corner: the band begins after it
			local from = 0
			for k = 2, math.floor(shown * 0.6) do
				local x, y = frames[k].tip - frames[k - 1].tip, frames[k + 1].tip - frames[k].tip
				if unit(x, UP):Dot(unit(y, UP)) < W.Corner then from = s0s[k] end
			end
			local to = total
			if W.Crescent then
				-- and where it turns back after the cut, the cut is over
				for k = math.floor(shown * 0.6) + 1, shown do
					local x, y = frames[k].tip - frames[k - 1].tip, frames[k + 1].tip - frames[k].tip
					if unit(x, UP):Dot(unit(y, UP)) < 0.6 then
						to = s0s[k]
						break
					end
				end
				from = lerp(from, to, 0.85 * u ^ 1.5)
			end
			-- a swing that is made again: only its stretch behind the blade is there
			if cut.sweep then
				local first, last = from, to
				to = lerp(first, last, cut.sweep)
				from = lerp(first, last, math.max(0, cut.sweep - (cut.trails or 1)))
			end
			for _, layer in layers do
				local spec = layer.spec
				local gone = math.clamp(u / spec.Ends, 0, 1)
				for i, link in layer.links do
					local a, b = frames[i], frames[i + 1]
					if not a or not b or s0s[i] >= to - 1e-3 then
						link.beam.Enabled = false
						continue
					end
					local before, after = (frames[i - 1] or a).tip, (frames[i + 2] or b).tip
					local x0, x1 = unit(b.tip - before, UP), unit(after - a.tip, UP)
					local grown = 1 + W.Swell * u
					local function lay(p: any, x: Vector3, s: number, strength: number): (CFrame, number, number)
						local inn = p.inside - p.tip
						inn = unit(inn - x * inn:Dot(x), aside(x))
						-- a level cut is seen on its edge from behind the player: the band leans a little toward the eye, its outer edge stays on the blade's path
						local side = unit(x:Cross(eye - p.tip), inn)
						inn = unit(inn:Lerp(if side:Dot(inn) < 0 then -side else side, W.Lean), inn)
						-- thin where the cut began, full behind the blade
						local full = math.clamp((s - from) / math.max(total - from, 1e-3) / 0.4, 0, 1) * math.clamp((total - s) / 0.8 + 0.35, 0, 1)
						if W.Crescent then
							local k = math.clamp((s - from) / math.max(to - from, 1e-3), 0, 1)
							full = math.max(0, math.sin(math.pi * k ^ 1.35)) ^ 0.9
						end
						full *= strength
						-- thin where it would lie over the one who cuts, as this player sees them
						if sight then
							local reach = p.tip + inn * 0.8 - eye
							local f = reach:Dot(sight) / sight:Dot(sight)
							full *= math.clamp(((reach / math.max(f, 0.1) - sight).Magnitude - W.Clear[1]) / (W.Clear[2] - W.Clear[1]), W.Clear[3], 1)
						end
						local wide = spec.Wide * (cut.wide or 1) * (0.08 + 0.92 * full) * grown
						return CFrame.fromMatrix(p.tip + inn * (wide / 2 - spec.Out * grown), x, inn), wide, full
					end
					local c0, w0, f0 = lay(a, x0, s0s[i], strong[i])
					local c1, w1, f1 = lay(b, x1, s0s[i + 1], strong[i + 1])
					link.a0.WorldCFrame, link.a1.WorldCFrame = c0, c1
					local bow = (b.tip - a.tip).Magnitude / 3
					link.beam.CurveSize0, link.beam.CurveSize1 = bow, bow
					link.beam.FaceCamera = false
					link.beam.Brightness = spec.Bright or 1
					if cut.dim then link.beam.Color = ColorSequence.new(spec.Tint:Lerp(cut.dim, cut.dims or 0)) end
					link.beam.Width0, link.beam.Width1 = w0, w1
					link.beam.TextureLength = (s0s[i + 1] - s0s[i]) / W.Picture
					link.beam:SetTextureOffset((start + s0s[i] / W.Picture + (spec.Flow or 0) * (now - t0)) % 1)
					local clear = 1 - (1 - spec.Alpha) * (1 - gone) ^ 1.3 * (cut.faint or 1) -- faint: it went through nobody
					-- a swing that stays gives way to the weapon that is raised again
					if cut.veil then f0, f1 = f0 * cut.veil(a.tip:Lerp(a.inside, 0.5)), f1 * cut.veil(b.tip:Lerp(b.inside, 0.5)) end
					link.beam.Transparency = NumberSequence.new(1 - (1 - clear) * f0 ^ (spec.Solid or 0.8) :: number, 1 - (1 - clear) * f1 ^ (spec.Solid or 0.8) :: number)
					link.beam.Enabled = true
				end
			end
			return true
		end,
		done = function()
			for _, layer in layers do kit.giveAll(layer.links) end
			kit.release(W)
		end,
	})
end

-- One more point of the cut, from the school's feed. Returns the studs it has travelled before and after it.
local cuts: { [Model]: Vector3 } = setmetatable({}, { __mode = "k" }) :: any -- the way each blade was going last
local function feed(s: any, at: Vector3, base: Vector3): (number?, number)
	local tips = s.tips
	if not tips then return nil, 0 end
	local n = #tips
	local before = s.along[n] or 0
	s.along[n + 1] = if n > 0 then before + (at - tips[n]).Magnitude else 0
	tips[n + 1], s.insides[n + 1] = at, base
	if s.paces then s.paces[n + 1] = s.pace or 1 end
	if n > 0 and (at - tips[n]).Magnitude > 0.05 then cuts[s.body] = (at - tips[n]).Unit end
	return before, s.along[n + 1]
end

-- The way a hit's cut ran, square to the blow.
local function cutOf(info: HitInfo): (Vector3?, Vector3)
	local cut = if info.attacker then cuts[info.attacker] else nil
	return cut, if cut then unit(cut - info.blow * cut:Dot(info.blow), aside(info.blow)) else aside(info.blow)
end

-- Light that falls on the grass round a hit.
local function shed(row: any, foot: Vector3, normal: Vector3, size: number, lives: number)
	local G = row.Pool
	onGround("StrikeGlow", G.Tint, if kit.isNight() then 1 else G.Emission, G.Bright, 0.02, foot, normal, function(t: number): number?
		return if t < lives then size else nil
	end, function(t: number): number return lerp(G.Alpha, 1, (t / lives) ^ 0.6) end)
end

local function sprinkle(row: any, name: string, foot: Vector3, count: number, out: number, up: number, size: number)
	local turn = math.random() * 6
	for i = 1, count do
		local way = around(turn + 2 * math.pi * i / count)
		kit.burst(row, { name }, foot + way * out + UP * 0.45, (way + UP * up).Unit, Vector3.zero, 1, size)
	end
end

-- Something that comes a moment later: every part of the blow has its own beat.
local function after(seconds: number, call_: () -> ())
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			if now - t0 < seconds then return true end
			call_()
			return false
		end,
		done = function() end,
	})
end

-- How far a mark of `long` studs may run from `at` along `way`: a thrust's mark stops before the one who thrusts.
local function room(attacker: Model?, at: Vector3, way: Vector3, long: number): number
	local root = if attacker then kit.rootOf(attacker) else nil
	if not root then return long end
	local to = root.Position - at
	local off = to - way * to:Dot(way)
	return if to:Dot(way) > 0 and off.Magnitude < 2 then math.clamp(to:Dot(way) - 1, 0.3, long) else long
end

-- Which side of the struck one the weapon and the one who holds it are on, seen along `right`: -1 or 1, 0 when there is none to see.
-- What a school leaves hanging in a pause goes to the other side, so that the blow that comes can be read. was: the answer before; it
-- changes only when they are clearly on the other side.
local function armed(attacker: Model?, at: Vector3, right: Vector3, was: number?): number
	local tip = if attacker then attacker:FindFirstChild("TrailTip", true) else nil
	local root = if attacker then kit.rootOf(attacker) else nil
	if not tip or not tip:IsA("Attachment") or not root then return 0 end
	local off = ((tip.WorldPosition + (tip.Parent :: BasePart).CFrame.Position + root.Position) / 3 - at):Dot(right)
	if was and was ~= 0 and math.abs(off) < 0.5 then return was end
	return if off < 0 then -1 else 1
end

-- How much of something at p may be seen where it stands before `behind`, as this player sees them: 0 within `near` studs of it on the screen.
local function before(V: any, behind: Vector3, p: Vector3, near: number): number
	local camera = workspace.CurrentCamera
	if not camera then return 1 end
	local eye = camera.CFrame.Position
	local sight = behind - eye
	local f = (p - eye):Dot(sight) / math.max(sight:Dot(sight), 1e-3)
	if f > 1.06 or f < 0.05 then return 1 end
	local off = ((p - eye) / f - sight).Magnitude
	return math.clamp((off - near) / V.Soft, 0, 1)
end

-- The same for the one who strikes, both hands and the raised weapon, so that the next blow can be read. V = { Sight, Near, Soft, Weapon }
local function reads(V: any, attacker: Model?): (p: Vector3) -> number
	local tip = if attacker then attacker:FindFirstChild("TrailTip", true) else nil
	local striker = if attacker then kit.rootOf(attacker) else nil
	return function(p: Vector3): number
		if not striker then return 1 end
		local left = before(V, striker.Position + UP * 0.9, p, V.Sight)
		if left > 0 then left *= before(V, striker.Position - UP * 0.6, p, V.Sight) end
		if left > 0 and tip and tip:IsA("Attachment") then
			local a, b = tip.WorldPosition, (tip.Parent :: BasePart).CFrame.Position
			for _, k in V.Weapon do
				if left > 0 then left *= before(V, a:Lerp(b, k), p, V.Near) end
			end
		end
		return left
	end
end

-- The contact itself: a lens of light along the cut, whole for two frames, then it closes to a line.
local function gash(row: any, at: Vector3, along: Vector3, size: number, attacker: Model?)
	local G = row.Gash
	local back, fore = room(attacker, at, -along, G.Long * size * 2), room(attacker, at, along, G.Long * size * 2)
	local light = kit.takeLink(kit.image("StrikeGlow"), G.Tint, G.Emission, 1.8, 1)
	local shade = if kit.host.level() >= 1 then kit.takeLink(kit.image("StrikeGlow"), row.ShadeTint, 0, 1.5, 1) else nil
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= G.Life then return false end
			local u = math.max(0, t - G.Holds) / (G.Life - G.Holds)
			for i, link in { light, shade } do
				local far = G.Long * size * (1 + 0.35 * u) * (if i == 1 then 1 else 1.12)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - along * math.min(far, back), along, aside(along)), CFrame.fromMatrix(at + along * math.min(far, fore), along, aside(along))
				link.beam.FaceCamera = true
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.Brightness = if i == 1 then G.Bright else 1
				local wide = G.Wide * size * (1 - u) ^ 1.6 * (if i == 1 then 1 else 1.7)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(if i == 1 then 0 else 0.25 + 0.75 * u)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function() kit.giveAll(if shade then { light, shade } else { light }) end,
	})
end

-- Where a picture is in its life: keys are {seconds, share of its width, transparency}. Nil when it is over.
local function aged(keys: { { number } }, t: number): (number?, number)
	if t < keys[1][1] then return 0, 1 end
	for i = 2, #keys do
		local a, b = keys[i - 1], keys[i]
		if t < b[1] then
			local u = (t - a[1]) / (b[1] - a[1])
			return lerp(a[2], b[2], u), lerp(a[3], b[3], u)
		end
	end
	return nil, 1
end

-- Air that wavers, in the only way the engine offers: clear glass bends what lies behind it (transparency above 1 together with a
-- Highlight, from graphics level 8 up; below quality 2 there is none). Glass hides beams and
-- particles behind it, so it stands on the far side of what burns, seen from this player's eye, and comes when the flames have gone.
local air: { model: Model?, light: Highlight?, free: { BasePart }, alive: number } = { free = {}, alive = 0 }

local function lens(): BasePart
	local model = air.model
	if not model or not model.Parent then
		local made, light = Instance.new("Model"), Instance.new("Highlight")
		made.Name = "StrikeAir"
		light.FillTransparency, light.OutlineTransparency = 1, 1
		light.DepthMode = Enum.HighlightDepthMode.Occluded
		light.Parent = made
		made.Parent = workspace
		air.model, air.light, model = made, light, made
	end
	local part = table.remove(air.free)
	if not part then
		part = Instance.new("Part")
		part.Name, part.Shape, part.Material = "StrikeAir", Enum.PartType.Ball, Enum.Material.Glass
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	end
	part.Transparency = 4
	part.Parent = model
	return part
end

local function waver(row: any, at: () -> Vector3?, size: number, life: number)
	local A = row.Air
	local last = at()
	if not last then return end
	if air.alive >= A.Most[kit.host.level()] then return end
	air.alive += 1
	local part = lens()
	if air.light then air.light.Enabled = true end
	local t0, seed = os.clock(), math.random() * 9
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / life
			if u >= 1 then return false end
			last = at() or last
			local camera = workspace.CurrentCamera
			local sight = unit(last - (if camera then camera.CFrame.Position else last), UP)
			local far = size * math.max(0.05, math.max(0, math.sin(math.pi * u)) ^ 0.6)
			part.Size = Vector3.new(far, far, far)
			part.CFrame = CFrame.new(last + sight * (A.Beyond + far * 0.5) + UP * (A.Rise * (now - t0)) + aside(sight) * (0.3 * math.sin(now * 5 + seed)))
			return true
		end,
		done = function()
			air.alive -= 1
			part.Parent = nil
			table.insert(air.free, part)
			if air.alive <= 0 and air.light then air.light.Enabled = false end
		end,
	})
end

---------------------------------------------------------------------------
-- A body that is dragged or pressed: this client's picture of it only, through CharacterLayers (CombatClient poses every joint with it)
---------------------------------------------------------------------------
type Pull = { joints: { [string]: { number } }, sink: number }
local pulls: { [Model]: Pull } = {}
local layers: any = nil
local pulling: RBXScriptConnection? = nil

local function pullOf(body: Model): Pull
	local mine = pulls[body]
	if not mine then
		mine = { joints = {}, sink = 0 }
		pulls[body] = mine
	end
	if pulling or not layers then return mine end
	-- after ConditionClient has written this frame's layers (RenderStepped), before CombatClient reads them (PreSimulation)
	pulling = RunService.PreAnimation:Connect(function()
		for who, p in pulls do
			-- whoever strikes or guards is never moved: what they are about to do must stay readable
			local phase = who:GetAttribute("CombatPhase")
			if phase ~= nil and phase ~= "idle" then continue end
			local state = layers.get(who)
			for name, joint in p.joints do
				-- a broken arm or a hand on a wound that holds the joint harder keeps it
				if joint[4] > (state.overW[name] or 0) then
					state.over[name] = joint
					state.overW[name] = joint[4]
				end
			end
			state.drop = math.max(state.drop, p.sink)
		end
	end)
	return mine
end

-- A joint goes towards a pose (WeaponAnims' angles) by weight.
local function pull(body: Model, key: string, angles: { number }, weight: number)
	pullOf(body).joints[key] = { angles[1], angles[2], angles[3], weight }
end

local LEG = 1.2 -- studs of a thigh, and of a shin
-- Knees that give way by so many studs; the feet stay where they are.
local function buckle(body: Model, studs: number)
	local mine = pullOf(body)
	mine.sink = studs
	local a = math.deg(math.acos(math.clamp(1 - studs / (2 * LEG), 0.3, 1)))
	local weight = math.clamp(studs / 0.2, 0, 1)
	for _, side in { "R", "L" } do
		pull(body, side .. "H", { a, 0, 0 }, weight)
		pull(body, side .. "K", { -2 * a, 0, 0 }, weight)
		pull(body, side .. "A", { a, 0, 0 }, weight)
	end
end

local function letGo(body: Model)
	pulls[body] = nil
	-- CharacterLayers' tables are only rebuilt near the camera
	local state = if layers then layers.peek(body) else nil
	if state then state.over, state.overW, state.drop = {}, {}, 0 end
	if pulling and not next(pulls) then
		pulling:Disconnect()
		pulling = nil
	end
end

StrikeHeavy.waver, StrikeHeavy.pull, StrikeHeavy.buckle, StrikeHeavy.letGo = waver, pull, buckle, letGo
StrikeHeavy.lerp, StrikeHeavy.between, StrikeHeavy.unit, StrikeHeavy.around, StrikeHeavy.aside = lerp, between, unit, around, aside
StrikeHeavy.onGround, StrikeHeavy.limbOf, StrikeHeavy.shed, StrikeHeavy.sprinkle = onGround, limbOf, shed, sprinkle
StrikeHeavy.after, StrikeHeavy.gash, StrikeHeavy.room, StrikeHeavy.armed, StrikeHeavy.aged = after, gash, room, armed, aged
StrikeHeavy.before, StrikeHeavy.reads = before, reads
StrikeHeavy.band, StrikeHeavy.feed, StrikeHeavy.cutOf = band, feed, cutOf
StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share = shades, grade, share

function StrikeHeavy.install(lent: any)
	kit = lent
	local found = (script.Parent :: Instance):FindFirstChild("CharacterLayers")
	layers = if found then require(found) :: any else nil
end

function StrikeHeavy.stop()
	if screen then screen:Destroy() end
	screen = nil
	table.clear(shades)
	table.clear(cuts)
	for body in table.clone(pulls) do letGo(body) end
	if air.model then air.model:Destroy() end
	for _, part in air.free do part:Destroy() end
	air = { free = {}, alive = 0 }
end

return StrikeHeavy
