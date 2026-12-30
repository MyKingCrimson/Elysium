--!strict
-- Purpose: the blood strike as a heavy one (client): a leash. The splash behind the victim is the one the owner likes (StrikeSchools draws it); here every hit also ties a thread from it to the blade, the last blow pulls them tight, and the blade drinks.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts, loop and its own blood splash (through StrikeCombos.install); numbers in StrikeComboData.bloodHeavy.
-- Public: element (start, feed, stop, hit), install(kit, helpers, elements), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Tie = { attacker: Model, hits: number, last: number, pulled: number?, away: Vector3, over: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit = StrikeHeavy.lerp, StrikeHeavy.unit

local StrikeBlood = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local schools: { [string]: any } -- StrikeSchools' elements: its Blood throws the splash and draws it back
local ties: { [Model]: Tie } = setmetatable({}, { __mode = "k" }) :: any

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Liquid is paint: it goes dark with the night, but never so far that its edge is lost.
local function dull(c: Color3, night: number): Color3
	return if kit.isNight() then c:Lerp(Color3.new(), night) else c
end

---------------------------------------------------------------------------
-- The leash
---------------------------------------------------------------------------
local function bind(row: any, tie: Tie, target: Model)
	local L = row.Leash
	local q = kit.host.level()
	local links: { any } = {}
	local born: { number } = {}
	local from = Vector3.zero
	kit.host.run({
		step = function(now: number): boolean
			local home = kit.homeOf(tie.attacker)
			local root = kit.rootOf(target)
			if root then from = root.Position + tie.away * L.Behind + UP * L.Up end
			local late = if tie.pulled then now - tie.pulled else -1
			local loose = if tie.pulled then 0 else math.clamp((now - tie.last - L.Lasts) / L.Lets, 0, 1)
			if not home or loose >= 1 or late > L.Tight + L.Runs then return false end
			-- one more thread with every hit
			while #links < math.min(tie.hits, L.Most[q]) do
				table.insert(links, kit.takeLink(kit.image("BloodThread"), dull(L.Tint, L.Night), 0, 0.35, L.Segments[q]))
				table.insert(born, now)
			end
			local tight = smooth(late / L.Tight)
			local tail = math.clamp((late - L.Tight) / L.Runs, 0, 1) ^ 1.6
			local span = home - from
			local side = unit(span:Cross(UP), Vector3.xAxis)
			for i, link in links do
				local t = now - born[i]
				local front = smooth(t / L.Reaches)
				local s = i * 2.1
				-- slack it rides in the air over their shoulder and sways; pulled it is a string, and it trembles
				local high = lerp((L.High + 0.7 * (i - 2) + 0.35 * math.sin(now * 2.3 + s)) * math.clamp(span.Magnitude / 6, 0.35, 1), L.Taut, tight)
				local out = lerp((i - 2) * L.Apart + 0.4 * math.sin(now * 1.7 + s * 2), 0.14 * math.sin(now * 70 + s) * (1 - tail), tight)
				local x0, x1 = span * 0.18 + UP * high * 1.25 + side * out, -span * 0.3 + UP * high * 0.55 + side * out
				local d0, d1 = unit(x0, UP), unit(-x1, UP)
				link.a0.WorldCFrame = CFrame.fromMatrix(from, d0, StrikeHeavy.aside(d0))
				link.a1.WorldCFrame = CFrame.fromMatrix(home, d1, StrikeHeavy.aside(d1))
				link.beam.CurveSize0, link.beam.CurveSize1 = x0.Magnitude, x1.Magnitude
				link.beam.FaceCamera = true
				local wide = L.Wide * (0.8 + 0.2 * i) * lerp(1, L.Swells, tight)
				link.beam.Width0, link.beam.Width1 = wide * 1.5, wide * 0.7
				link.beam.TextureLength = L.Tiles
				link.beam:SetTextureOffset((i * 0.37 - (0.5 * t + (if late > 0 then 5 * late else 0))) % 1)
				-- it reaches the blade first; when it is drawn in its end follows
				local function seen(u: number): number
					return 1 - (1 - loose) * math.clamp((front * 1.15 - u) / 0.15, 0, 1) * math.clamp((u - tail * 1.15 + 0.15) / 0.15, 0, 1)
				end
				local keys = {}
				for k = 0, 8 do keys[k + 1] = NumberSequenceKeypoint.new(k / 8, seen(k / 8)) end
				link.beam.Transparency = NumberSequence.new(keys)
				link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			tie.over = true
			if ties[target] == tie then ties[target] = nil end
			kit.release(L)
		end,
	})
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
		local root, from = kit.rootOf(info.target), kit.rootOf(info.attacker)
		if not root or not from or not info.attacker then return end
		local now = os.clock()
		local tie = ties[info.target]
		if tie and (tie.over or tie.pulled or tie.attacker ~= info.attacker) then tie = nil :: any end
		if not tie then
			if ties[info.target] and not big then return end
			if not kit.claim(row.Leash) then return end
			tie = { attacker = info.attacker, hits = 0, last = now, pulled = nil, away = Vector3.zero, over = false }
			ties[info.target] = tie
			bind(row, tie, info.target)
		end
		tie.hits += 1
		tie.last = now
		tie.away = unit((root.Position - from.Position) * FLAT, Vector3.xAxis)
		if big then
			tie.hits += 1
			tie.pulled = now + row.Leash.Waits
			local attacker = info.attacker
			StrikeHeavy.after(row.Leash.Waits + row.Drink.After, function()
				if attacker:IsDescendantOf(workspace) then drink(row, attacker) end
			end)
		end
	end,
}

function StrikeBlood.install(lent: any, helpers: any, elements: { [string]: any })
	kit, help, schools = lent, helpers, elements
end

function StrikeBlood.stats(): { ties: number }
	local n = 0
	for _ in ties do n += 1 end
	return { ties = n }
end

function StrikeBlood.stop()
	table.clear(ties)
end

return StrikeBlood
