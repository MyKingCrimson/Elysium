--!strict
-- Purpose: the holy strike as a heavy one (client): a judgement. Every hit calls a golden chain down from the heavens that shuts round a limb; on the last one light falls from above and its blow drags every chain its own way, until the shackles break.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); CharacterLayers (optional: the dragged limbs); numbers in StrikeComboData.holyHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), pulls (per body: joint -> {x, y, z, weight}), install(kit, helpers), stats(), stop(). Looks only: nobody is held by a chain, when a hit lands and what it does is the server's.

local RunService = game:GetService("RunService")

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Chain = { hold: any, links: { any }, born: number, side: Vector3, shut: boolean, broken: boolean, at: Vector3 }
type Mark = { target: Model, root: BasePart, chains: { Chain }, hits: number, last: number, foot: Vector3, normal: Vector3, away: Vector3, falls: number?, glow: number, gone: boolean, touch: any }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, around = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.around
local onGround, after, cutOf, limbOf, aside = StrikeHeavy.onGround, StrikeHeavy.after, StrikeHeavy.cutOf, StrikeHeavy.limbOf, StrikeHeavy.aside
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeHoly = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- By day light is mostly paint (added light over a pale sky always ends white), by night it is light.
local function lit(pair: { number }): number
	return if kit.isNight() then pair[2] else pair[1]
end

---------------------------------------------------------------------------
-- The limbs they drag: this client's picture of that body only, through CharacterLayers (CombatClient poses every joint with it)
---------------------------------------------------------------------------
StrikeHoly.pulls = {} :: { [Model]: { [string]: { number } } }
local layers: any = nil
local pulling: RBXScriptConnection? = nil

local function pull(body: Model, key: string, angles: { number }, weight: number)
	local all = StrikeHoly.pulls[body]
	if not all then
		all = {}
		StrikeHoly.pulls[body] = all
	end
	all[key] = { angles[1], angles[2], angles[3], weight }
	if pulling or not layers then return end
	-- after ConditionClient has written this frame's layers (RenderStepped), before CombatClient reads them (PreSimulation)
	pulling = RunService.PreAnimation:Connect(function()
		for who, joints in StrikeHoly.pulls do
			local state = layers.get(who)
			for name, p in joints do
				-- a broken arm or a hand on a wound that holds the joint harder keeps it
				if p[4] > (state.overW[name] or 0) then
					state.over[name] = p
					state.overW[name] = p[4]
				end
			end
		end
	end)
end

local function letGo(body: Model)
	StrikeHoly.pulls[body] = nil
	if layers then
		-- CharacterLayers' tables are only rebuilt near the camera
		local state = layers.peek(body)
		if state then state.over, state.overW = {}, {} end
	end
	if pulling and not next(StrikeHoly.pulls) then
		pulling:Disconnect()
		pulling = nil
	end
end

---------------------------------------------------------------------------
-- The chains
---------------------------------------------------------------------------
local function call_(row: any, m: Mark, hold: any, late: number)
	local C = row.Chain
	local links = { kit.takeLink(kit.image("HolyChain"), C.Tint, lit(C.Emission), 0.5, 6), kit.takeLink(kit.image("HolyCuff"), C.Tint, lit(C.Emission), 0.75, 1) }
	for _, link in links do
		link.beam.Brightness = lit(C.Bright)
		link.beam.Transparency = NumberSequence.new(0)
	end
	table.insert(m.chains, { hold = hold, links = links, born = os.clock() + late, side = around(math.random() * 6.3), shut = false, broken = false, at = m.root.Position })
end

-- One more of them than there are, on the limb nearest to where the blade went in.
local function bind(row: any, m: Mark, count: number, along: Vector3)
	local C = row.Chain
	local right = m.away:Cross(UP) * -1
	local first = if along:Dot(right) > 0 then 1 else 0
	for i = 1, count do
		local n = #m.chains
		if n >= C.Most[kit.host.level()] then return end
		-- arms first, then legs, the body last; the first arm is the one on the cut's side
		local index = if n < 2 then (n + first) % 2 + 1 else n + 1
		if n == 1 and m.chains[1].hold == C.Holds[index] then index = 3 - index end
		call_(row, m, C.Holds[index], 0.035 * (i - 1))
	end
end

local function moveChains(row: any, m: Mark, now: number)
	local C, D, F = row.Chain, row.Doom, row.Fall
	local blow = if m.falls then now - m.falls - D.Waits - F.Drops else -1 -- seconds since the light has struck
	local wrench = if blow > 0 then 1 - (1 - math.min(1, blow / D.Wrench)) ^ 3 else 0
	local free = if m.falls then blow - D.Holds else now - m.last - row.Lasts + C.Leaves -- without a last blow they let go by themselves
	-- whoever strikes or guards is never dragged: what they are about to do must stay readable
	local phase = m.target:GetAttribute("CombatPhase")
	local still = phase == nil or phase == "idle"
	local ahead = -m.away -- the one who is hit looks at the striker
	local right = ahead:Cross(UP)
	for i, chain in m.chains do
		local hold = chain.hold
		local limb = m.target:FindFirstChild(hold.Limb)
		local t = now - chain.born
		local rope, cuff = chain.links[1], chain.links[2]
		if t <= 0 or m.gone or free >= C.Leaves then
			rope.beam.Enabled, cuff.beam.Enabled = false, false
			continue
		end
		if limb and limb:IsA("BasePart") and not chain.broken then chain.at = limb.CFrame:PointToWorldSpace(Vector3.new(0, hold.At, 0)) end
		local at = chain.at
		local high = m.root.Position + right * hold.Sky.X + ahead * hold.Sky.Z + UP * C.High
		local out = m.root.Position + right * hold.Out.X + UP * hold.Out.Y + ahead * hold.Out.Z
		-- its far end is torn from the sky to its own side
		local from = high:Lerp(out, wrench)
		local down = math.min(1, t / C.Falls) ^ 1.5
		local fast = math.max(0, 1 - math.max(0, t - C.Falls) / C.Trembles)
		local shake = 0.22 * fast * math.sin(now * 95 + i) + (if blow > 0 and free < 0 then 0.05 + 0.2 * math.max(0, 1 - blow / 0.2) else 0) * math.sin(now * 120 + i * 2)
		local a, b = from, from:Lerp(at, down)
		if free > 0 then
			-- broken loose: the end whips after the rest
			if not chain.broken then
				chain.broken = true
				kit.burst(row, { "Glint" }, at, unit(from - at, UP), Vector3.zero, 0.8, 1)
			end
			local u = (free / C.Leaves) ^ 1.5
			b = at:Lerp(from + UP * 2, u)
			shake = 1.6 * math.sin(free * 30 + i) * (1 - u)
			a = from + (from - at).Unit * 14 * u
		end
		local way = b - a
		local long = way.Magnitude
		if long < 0.3 then
			rope.beam.Enabled = false
		else
			local x = way / long
			local side = unit(x:Cross(chain.side), UP)
			-- it rings like a string, both halves the same way
			local x0, x1 = unit(x + side * shake * 4 / long, x), unit(x - side * shake * 4 / long, x)
			rope.a0.WorldCFrame, rope.a1.WorldCFrame = CFrame.fromMatrix(a, x0, aside(x0)), CFrame.fromMatrix(b, x1, aside(x1))
			rope.beam.CurveSize0, rope.beam.CurveSize1 = long / 3, long / 3
			rope.beam.Width0, rope.beam.Width1 = C.Wide, C.Wide
			rope.beam.FaceCamera = true
			local tiles = long / C.Picture
			rope.beam.TextureLength = tiles
			rope.beam:SetTextureOffset(-tiles % 1) -- the links stay where they are on the chain while it runs out
			local far = math.max(0, free / C.Leaves) ^ 2
			rope.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, far), NumberSequenceKeypoint.new(1, far) })
			rope.beam.Enabled = true
		end
		-- the shackle flies open on the chain's end and snaps shut
		local held = down >= 1 and free <= 0 and limb ~= nil
		cuff.beam.Enabled = held
		if held then
			local shut = math.clamp((t - C.Falls) / C.Shuts, 0, 1)
			if not chain.shut then
				chain.shut = true
				kit.burst(row, { "Glint" }, at, -unit(way, UP), Vector3.zero, 0.5, 0.8)
			end
			local up = (limb :: BasePart).CFrame.YVector
			local deep, wide = C.Cuff[1], (hold.Cuff or 1) * C.Cuff[2] * (1 + 0.7 * (1 - shut) ^ 2)
			local n = aside(up)
			cuff.a0.WorldCFrame, cuff.a1.WorldCFrame = CFrame.fromMatrix(at + up * deep, -up, n), CFrame.fromMatrix(at - up * deep, -up, n)
			cuff.beam.Width0, cuff.beam.Width1 = wide, wide
			cuff.beam.FaceCamera = true
		end
		-- and the limb goes where it is dragged
		local weight = if free > 0 then math.max(0, 1 - free / C.Leaves) else math.max(C.Tug * math.clamp((t - C.Falls) / 0.05, 0, 1) * math.max(0, 1 - (t - C.Falls) / 0.4), wrench)
		for key, angles in hold.Pose do pull(m.target, key, angles, if still then weight else 0) end
	end
end

---------------------------------------------------------------------------
-- The light from above
---------------------------------------------------------------------------
local function descend(row: any, m: Mark, info: HitInfo, much: number)
	local F = row.Fall
	local q = kit.host.level()
	local links = {}
	for i, spec in F.Layers do
		if q >= spec.From then links[i] = kit.takeLink(kit.image(spec.Picture), F.Tint, lit(spec.Emission), spec.Z, 1) end
	end
	local at = m.foot + m.away * F.Behind
	local t0 = os.clock() + F.Hush -- it goes dark first, softly
	local b = if much > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if b then shades[m] = b end
	local landed = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > F.Drops + F.Stays + F.Leaves then return false end
			local down = math.clamp(t / F.Drops, 0, 1) ^ 2
			local out = math.max(0, (t - F.Drops - F.Stays) / F.Leaves)
			local swell = 1 + 0.35 * math.max(0, 1 - math.max(0, t - F.Drops) / 0.12)
			for i, link in links do
				local spec = F.Layers[i]
				local top = at + UP * F.High
				local low = top:Lerp(at, down)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(top, -UP, Vector3.xAxis), CFrame.fromMatrix(low - UP * 0.1, -UP, Vector3.xAxis)
				link.beam.FaceCamera = true
				link.beam.Brightness = lit(spec.Bright)
				-- it goes the way it came: narrower and narrower, never just clearer
				local wide = spec.Wide * swell * (1 - out) ^ 1.5
				link.beam.Width0, link.beam.Width1 = wide * 0.8, wide
				link.beam.Transparency = NumberSequence.new(lerp(spec.Alpha, 1, out * out))
				if spec.Runs then
					link.beam.TextureLength = spec.Tiles -- how many times the picture runs over its length
					link.beam:SetTextureOffset((spec.Runs * t) % 1)
				end
				link.beam.Enabled = t > 0.01 and out < 0.98
			end
			if b then
				b.dark = much * smooth(t / F.Hush + 1) * (1 - out)
				grade()
			end
			if not landed and t >= F.Drops then
				landed = true
				local P = row.Pool
				onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.05, m.foot, m.normal, function(k: number): number?
					local over = k / P.Lasts
					return if over < 1 then P.Out * (1 - math.exp(-9 * k)) * (1 - 0.55 * smooth((over - 0.35) / 0.65)) else nil
				end, function(k: number): number return smooth((k / P.Lasts - 0.55) / 0.45) end)
				kit.shine(row, function(): Vector3? return if os.clock() - t0 < F.Drops + F.Stays then m.foot + UP * 4 else nil end, info.bright)
				kit.burst(row, { "Glint" }, m.foot + UP * 0.4, UP, Vector3.zero, 1.6, 1)
				m.touch = help.touch("Bless", m.foot, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) or m.touch
			end
			return true
		end,
		done = function()
			local all = {}
			for _, link in links do table.insert(all, link) end
			kit.giveAll(all)
			if b then
				shades[m] = nil
				grade()
			end
		end,
	})
	-- what it leaves on them rises again
	for i = 1, row.Rise.Count[q] do
		after(F.Hush + F.Drops + 0.1 + row.Rise.For * i / row.Rise.Count[q], function()
			local limb = limbOf(row, info.target)
			if limb then kit.burst(row, { "Mote" }, limb.Position, UP, Vector3.zero, 1, 1) end
		end)
	end
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeHoly.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local foot, normal = help.groundUnder(root.Position, if info.attacker then { info.target, info.attacker } else { info.target })
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local D, F = row.Doom, row.Fall
		local m = marks[info.target]
		if m and (m.falls or m.gone or ((m.foot - foot) * FLAT).Magnitude > row.Rejoin) then m = nil :: any end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, chains = {}, hits = 0, last = now, foot = foot, normal = normal, away = away, falls = nil, glow = 0, gone = false, touch = nil }
			m = made
			marks[info.target] = made
			local P = row.Pool
			onGround("HolyPool", P.Tint, lit(P.Emission), lit(P.Bright), 0.03, foot, normal, function(_: number): number?
				if made.gone or (made.falls and os.clock() - made.falls > D.Waits + F.Drops) then return nil end
				made.glow += (P.Size[math.min(3, made.hits)] - made.glow) * 0.18
				return math.max(0.1, made.glow)
			end, function(t: number): number return P.Alpha + 0.06 * math.sin(t * 6) end)
			kit.host.run({
				step = function(t: number): boolean
					if not made.root:IsDescendantOf(workspace) then return false end
					local over = if made.falls then made.falls + D.Waits + F.Drops + D.Holds + row.Chain.Leaves else made.last + row.Lasts
					moveChains(row, made, t)
					return t < over
				end,
				done = function()
					made.gone = true
					for _, chain in made.chains do kit.giveAll(chain.links) end
					letGo(made.target)
					if marks[made.target] == made then marks[made.target] = nil end
					kit.release(row)
				end,
			})
		end
		m.hits += 1
		m.last = now
		local _, along = cutOf(info)
		bind(row, m, if big then 5 else 1, along)
		kit.burst(row, { "Glint" }, info.position, along, Vector3.zero, if big then 0.8 else 0.5, 1)
		if big then
			m.falls = now
			m.away = away
			local much = share(row, m.foot, info)
			after(D.Waits - F.Hush, function()
				if m.root:IsDescendantOf(workspace) then descend(row, m, info, much) end
			end)
		else
			m.touch = help.touch("Bless", foot, { Size = row.Send.Size * 0.4, Strength = 0.3, Seconds = 0.4 }) or m.touch
		end
	end,
}

function StrikeHoly.install(lent: any, helpers: any)
	kit, help = lent, helpers
	local found = (script.Parent :: Instance):FindFirstChild("CharacterLayers")
	layers = if found then require(found) :: any else nil
end

function StrikeHoly.stats(): { judged: number }
	local n = 0
	for _ in marks do n += 1 end
	return { judged = n }
end

function StrikeHoly.stop()
	table.clear(marks)
	for body in table.clone(StrikeHoly.pulls) do letGo(body) end
end

return StrikeHoly
