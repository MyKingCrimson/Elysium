--!strict
-- Purpose: the blood strike as a heavy one (client): the blade drinks. Every hit throws a splash out behind them that stops and lays itself on their back (StrikeSchools draws it, row.Cling); the last blow calls all of it home into the blade, and from the hilt into the one who holds it.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, loop and its own blood splash (through StrikeCombos.install); numbers in StrikeComboData.bloodHeavy.
-- Public: element (start, feed, stop, hit), install(kit, helpers, elements), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local unit, after, onGround = StrikeHeavy.unit, StrikeHeavy.after, StrikeHeavy.onGround

local StrikeBlood = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local schools: { [string]: any } -- StrikeSchools' elements: its Blood throws the splash and draws it back

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Liquid is paint: it goes dark with the night, but never so far that its edge is lost.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- The blade that has drunk: it comes over the point, runs up to the hilt and soaks in
---------------------------------------------------------------------------
local function drink(row: any, body: Model)
	local D = row.Drink
	local base, tip = body:FindFirstChild("TrailBase", true), body:FindFirstChild("TrailTip", true)
	if not base or not tip or not base:IsA("Attachment") or not tip:IsA("Attachment") then return end
	local coat = kit.takeLink(kit.image("BloodCoat"), dull(D.Tint, D.Night), 0, 0.28, 8)
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > D.Comes + D.Stays + D.Soaks or not tip:IsDescendantOf(workspace) then return false end
			local a, b = base.WorldPosition, tip.WorldPosition
			local x = unit(b - a, UP)
			coat.a0.WorldCFrame, coat.a1.WorldCFrame = CFrame.fromMatrix(a, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(b, x, StrikeHeavy.aside(x))
			local even = (b - a).Magnitude / 3
			coat.beam.CurveSize0, coat.beam.CurveSize1 = even, even
			coat.beam.FaceCamera = true
			local gone = math.clamp((t - D.Comes - D.Stays) / D.Soaks, 0, 1)
			local wide = D.Wide * (1 + 0.35 * math.exp(-9 * t)) * (1 - 0.35 * gone)
			coat.beam.Width0, coat.beam.Width1 = wide, wide
			local comes = smooth(t / D.Comes) * 1.15
			local keys = {}
			for k = 0, 8 do
				local u = k / 8
				-- from the point to the hilt, and away the same way
				keys[k + 1] = NumberSequenceKeypoint.new(u, 1 - math.clamp((comes - (1 - u)) / 0.15, 0, 1) * (1 - math.clamp((gone * 1.4 - (1 - u)) / 0.4, 0, 1)))
			end
			coat.beam.Transparency = NumberSequence.new(keys)
			coat.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ coat }) end,
	})
end

---------------------------------------------------------------------------
-- And from the hilt into the one who holds it: threads wind up the arm, sink into the chest, and the body beats once
---------------------------------------------------------------------------
local function take(row: any, body: Model)
	local T = row.Take
	local base = body:FindFirstChild("TrailBase", true)
	local root = kit.rootOf(body)
	if not base or not base:IsA("Attachment") or not root then return end
	local links = {}
	for i = 1, T.Threads[kit.host.level()] do links[i] = kit.takeLink(kit.image("BloodThread"), dull(T.Tint, T.Night), 0, 0.5, 10) end
	local light: Highlight? = nil
	if kit.host.level() >= T.BeatFrom then
		local made = Instance.new("Highlight")
		made.Name = "StrikeBlood"
		made.OutlineTransparency, made.FillTransparency = 1, 1
		made.DepthMode = Enum.HighlightDepthMode.Occluded
		made.FillColor = T.Beat
		made.Adornee = body
		made.Parent = kit.host.folder()
		light = made
	end
	local t0 = os.clock()
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t > T.Runs + T.Sinks + T.Beats or not base:IsDescendantOf(workspace) or not root:IsDescendantOf(workspace) then return false end
			local hilt, heart = base.WorldPosition, root.CFrame:PointToWorldSpace(T.Heart)
			local way = heart - hilt
			local front, tail = smooth(t / T.Runs) * 1.2, smooth((t - T.Runs * 0.6) / T.Sinks) * 1.2
			for i, link in links do
				-- wound round the arm: every thread stands off to its own side and comes in from there
				local turn = i * 2 * math.pi / #links + t * 7
				local side = unit(way:Cross(UP), Vector3.xAxis)
				local off = side * math.cos(turn) + unit(side:Cross(way), UP) * math.sin(turn)
				local x0, x1 = unit(way + off * way.Magnitude * 0.9, UP), unit(way - off * way.Magnitude * 0.6, UP)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(hilt, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(heart, x1, StrikeHeavy.aside(x1))
				link.beam.CurveSize0, link.beam.CurveSize1 = way.Magnitude * 0.7, way.Magnitude * 0.6
				link.beam.FaceCamera = true
				link.beam.Width0, link.beam.Width1 = T.Wide, T.Wide * 0.55
				link.beam.TextureLength = 0.5
				link.beam:SetTextureOffset((i * 0.37 - 3 * t) % 1)
				local keys = {}
				for k = 0, 8 do
					local u = k / 8
					keys[k + 1] = NumberSequenceKeypoint.new(u, 1 - math.clamp((front - u) / 0.2, 0, 1) * (1 - math.clamp((tail - u) / 0.2, 0, 1)))
				end
				link.beam.Transparency = NumberSequence.new(keys)
				link.beam.Enabled = tail < 1.2
			end
			if light then
				local b = (t - T.Runs) / (T.Sinks + T.Beats)
				light.FillTransparency = 1 - (if b > 0 then T.Deep * math.sin(math.pi * math.min(1, b) ^ 0.55) else 0)
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if light then light:Destroy() end
		end,
	})
end

---------------------------------------------------------------------------
-- What runs off their back gathers on the ground behind them; the last blow lifts all of it
---------------------------------------------------------------------------
type Pool = { target: Model, foot: Vector3, normal: Vector3, away: Vector3, hits: number, last: number, born: number, size: number, lifted: number?, over: boolean }
local pools: { [Model]: Pool } = setmetatable({}, { __mode = "k" }) :: any

local function thread(link: any, a: Vector3, b: Vector3, x0: Vector3, x1: Vector3, bow: number, wide0: number, wide1: number)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, x0, StrikeHeavy.aside(x0)), CFrame.fromMatrix(b, x1, StrikeHeavy.aside(x1))
	link.beam.CurveSize0, link.beam.CurveSize1 = bow, bow
	link.beam.FaceCamera = true
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.TextureLength = math.max(0.1, (b - a).Magnitude / 6)
end

local function gather(row: any, info: HitInfo, root: BasePart)
	local P = row.Pool
	local now = os.clock()
	local away = if info.attacker and kit.rootOf(info.attacker) then root.Position - kit.rootOf(info.attacker).Position else info.blow
	away = unit(away * Vector3.new(1, 0, 1), Vector3.xAxis)
	local foot, normal = help.groundUnder(root.Position + away * P.Behind, if info.attacker then { info.target, info.attacker } else { info.target })
	local p = pools[info.target]
	if p and not p.lifted and not p.over then
		p.hits += 1
		p.last = now
		return
	end
	if not kit.claim(P) then return end
	local own: Pool = { target = info.target, foot = foot, normal = normal, away = away, hits = 1, last = now, born = now, size = 0, lifted = nil, over = false }
	pools[info.target] = own
	local tint = dull(P.Tint, P.Night)
	onGround("BloodPool", tint, 0, 1, 0.06, foot, normal, function(_: number): number?
		return if own.over then nil else math.max(0.02, own.size)
	end, function(_: number): number return 0 end)
	local q = kit.host.level()
	local runs, lifts = {}, {}
	for i = 1, P.Runs.Count[q] do runs[i] = kit.takeLink(kit.image("BloodThread"), tint, 0, 0.3, 6) end
	local side = UP:Cross(away)
	kit.host.run({
		step = function(t: number, dt: number): boolean
			local left = 1 - smooth((t - own.last - row.Life + P.Sinks) / P.Sinks)
			local torso = own.target:FindFirstChild("UpperTorso")
			local back = if torso and torso:IsA("BasePart") then torso.Position else root.Position
			local lifted = if own.lifted then t - own.lifted - P.Lift.Waits else -1
			local up = math.clamp(lifted / P.Lift.Time, 0, 1)
			local want = if t - own.born < P.After then 0 else P.Size[math.min(#P.Size, own.hits)] * left * (1 - smooth(up / 0.8))
			own.size += (want - own.size) * math.min(1, dt * (if lifted > 0 then 14 else P.Pace))
			-- it keeps running off them into the pool, as long as they stand near it
			local near = ((back - own.foot) * Vector3.new(1, 0, 1)).Magnitude < 4
			for i, link in runs do
				local fall = math.clamp((t - own.born - P.After + P.Runs.Falls) / P.Runs.Falls, 0, 1)
				local f = i - (#runs + 1) / 2
				local a = back + own.away * 0.75 + side * (f * P.Runs.Apart * 0.7) - UP * 0.5
				local b = own.foot + side * (f * P.Runs.Apart)
				link.beam.Enabled = near and fall > 0 and lifted < 0 and left > 0.05
				if link.beam.Enabled then
					local to = a:Lerp(b, fall ^ 2)
					local x0 = unit(own.away * 0.7 - UP, UP)
					thread(link, a, to, x0, -UP, (to - a).Magnitude * 0.35, P.Runs.Wide * left, P.Runs.Wide * 0.7 * left)
					link.beam:SetTextureOffset((i * 0.37 - P.Runs.Speed * t) % 1)
					link.beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.15, 0), NumberSequenceKeypoint.new(1, 0) })
				end
			end
			if lifted > 0 then
				local L = P.Lift
				if not lifts[1] then
					for i = 1, L.Threads[q] do lifts[i] = kit.takeLink(kit.image("BloodThread"), tint, 0, 0.5, 12) end
				end
				local over_ = root.Position + UP * L.High + own.away * L.Behind
				local head, tail = smooth(up / 0.45), smooth((up - 0.5) / 0.5)
				for i, link in lifts do
					-- wound round each other like a rope being pulled tight
					local turn = i * 2 * math.pi / #lifts + lifted * L.Turns
					local off = side * math.cos(turn) + own.away * math.sin(turn)
					local a = own.foot + off * (P.Size[math.min(#P.Size, own.hits)] * 0.4 * (1 - tail)) + own.away * 0.5
					local x0, x1 = unit(UP - off * 0.3 + own.away * 0.5, UP), unit(over_ - a - own.away * 1.5, UP)
					local s0, s1 = a:Lerp(over_, tail), a:Lerp(over_, math.max(head, 0.02))
					if (s1 - s0).Magnitude > 0.1 then
						thread(link, s0, s1, x0, x1, (s1 - s0).Magnitude * 0.4, L.Wide * (1 - 0.5 * tail), L.Wide * 0.6)
						link.beam:SetTextureOffset((i * 0.37 - 5 * t) % 1)
						link.beam.Transparency = NumberSequence.new(0)
					end
					link.beam.Enabled = up < 1 and (s1 - s0).Magnitude > 0.1
				end
			end
			return left > 0 and up < 1 and root:IsDescendantOf(workspace)
		end,
		done = function()
			own.over = true
			kit.giveAll(runs)
			kit.giveAll(lifts)
			if pools[own.target] == own then pools[own.target] = nil end
			kit.release(P)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeBlood.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(s: any, row: any, info: HitInfo)
		local big = help.isBig(row, info)
		local home = table.clone(info)
		home.finisher = big -- the power blow calls it home, a combo's last blow or not
		schools.Blood.hit(s, row, home)
		local root = kit.rootOf(info.target)
		local p = pools[info.target]
		if big then
			if p then p.lifted = p.lifted or os.clock() end
		elseif root then
			gather(row, info, root)
		end
		local attacker = info.attacker
		if not big or not attacker or not kit.claim(row.Drink) then return end
		after(row.Drink.After, function()
			if attacker:IsDescendantOf(workspace) then drink(row, attacker) end
		end)
		after(row.Drink.After + row.Take.After, function()
			kit.release(row.Drink)
			if attacker:IsDescendantOf(workspace) then take(row, attacker) end
		end)
	end,
}

function StrikeBlood.install(lent: any, helpers: any, elements: { [string]: any })
	kit, help, schools = lent, helpers, elements
end

function StrikeBlood.stop()
	table.clear(pools)
end

return StrikeBlood
