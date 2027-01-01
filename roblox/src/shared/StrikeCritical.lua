--!strict
-- Purpose: what a weapon's critical hit adds to its school's strike (client). Before it: a gleam runs up the blade while it is held, to its point as the blow starts. On the last blow: a breath is held for as long as the blow stands still, one line right through them and what is near drawn into it, and only then the school's ending breaks out.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install) and asks for both; numbers in StrikeComboData.critical.
-- Public: blowOf(weapon, info), still(row), tell(attacker, row, startup), breathe(row, info, form, size, seconds, release), install(kit), stats(), stop(). Looks only: what a critical does is the server's.

local UP = Vector3.yAxis
local parent = script.Parent :: Instance
local StrikeHeavy = require(parent:WaitForChild("StrikeHeavy")) :: any
local C = (require(parent:WaitForChild("StrikeComboData")) :: any).critical
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3? }

local StrikeCritical = {}
local kit: any
local alive = { tells = 0, breaths = 0 }

local function smooth(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function lay(link: any, a: Vector3, b: Vector3, wide0: number, wide1: number, alpha: NumberSequence)
	local way = unit(b - a, UP)
	link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(a, way, aside(way)), CFrame.fromMatrix(b, way, aside(way))
	link.beam.Width0, link.beam.Width1 = wide0, wide1
	link.beam.Transparency = alpha
	link.beam.Enabled = true
end

-- Which blow of a critical this hit was: "first" when another one of the same critical is still to come, "last", or nil for any other hit.
function StrikeCritical.blowOf(weapon: any, info: any): string?
	if type(info) ~= "table" or info.kind ~= "skill" then return nil end
	local last = type(weapon) == "string" and C.LastFrom[weapon]
	return if last and type(info.frame) == "number" and info.frame < last then "first" else "last"
end

-- The gleam lies on the blade itself, so nothing hangs before it; it tells both of them when the blow comes.
function StrikeCritical.tell(attacker: Model, row: any, startup: number)
	local T = C.Tell
	local most = T.Most[kit.host.level()]
	local tip, base = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if alive.tells >= most or not tip or not base or not tip:IsA("Attachment") or not base:IsA("Attachment") then return end
	local looks = C.Looks[row and row.Name or "Plain"] or C.Looks.Plain
	local link = kit.takeLink(kit.image("PlainLine"), looks.Tint, if kit.isNight() then T.Emission[2] else T.Emission[1], T.Z, 1)
	local glint = kit.takeLink(kit.image("StrikeGlow"), looks.Tint, if kit.isNight() then T.Emission[2] else T.Emission[1], T.Z, 1)
	local t0 = os.clock() + math.max(0, startup - T.Before)
	alive.tells += 1
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return attacker.Parent ~= nil end
			local u = t / T.Time
			if t >= T.Time + T.Glint.For or not attacker.Parent then return false end
			local a, b = (base :: Attachment).WorldPosition, (tip :: Attachment).WorldPosition
			local flare = (t - T.Time * T.Glint.From) / (T.Time * (1 - T.Glint.From) + T.Glint.For)
			if flare > 0 then
				local k = math.sin(math.pi * math.min(1, flare))
				local camera = workspace.CurrentCamera
				local look = if camera then unit(b - camera.CFrame.Position, UP) else UP
				local side = unit((b - a):Cross(look), UP) * (T.Glint.Long * k)
				lay(glint, b - side, b + side, T.Glint.Wide * k, T.Glint.Wide * k, NumberSequence.new(0))
			end
			if u >= 1 then
				link.beam.Enabled = false
				return true
			end
			local at = smooth(u) * (1 + T.Long)
			local from, to = math.max(0, at - T.Long), math.min(1, at)
			if to - from < 0.02 then
				link.beam.Enabled = false
				return true
			end
			lay(link, a:Lerp(b, to), a:Lerp(b, from), T.Wide, 0, NumberSequence.new(0, T.Tail))
			return true
		end,
		done = function()
			kit.giveAll({ link, glint })
			alive.tells -= 1
		end,
	})
end

-- The colour the struck one stands in while the breath is held.
function StrikeCritical.still(row: any): (Color3, number)
	local shade = (C.Looks[row and row.Name or "Plain"] or C.Looks.Plain).Shade
	return if kit.isNight() then shade:Lerp(C.Breath.Night[1], C.Breath.Night[2]) else shade, C.Breath.Still
end

-- seconds: how long the blow stands still. A thrust's line runs on through them, every other one lies along the cut.
function StrikeCritical.breathe(row: any, info: HitInfo, form: string?, size: number, seconds: number, release: () -> ())
	local B = C.Breath
	local q = kit.host.level()
	if alive.breaths >= B.Most[q] then return release() end
	alive.breaths += 1
	local looks = C.Looks[row.Name] or C.Looks.Plain
	local _, along = StrikeHeavy.cutOf(info)
	if form == "point" then along = info.blow end
	local at = info.position
	local wide = B.Wide * (B.Form[form or ""] or 1)
	local night = kit.isNight()
	local root = kit.rootOf(info.target)
	local striker = if info.attacker then kit.rootOf(info.attacker) else nil
	local away = unit((if striker and root then root.Position - striker.Position else info.blow) * Vector3.new(1, 0, 1), info.blow)
	local shade = if q >= 1 then kit.takeLink(kit.image("StrikeGlow"), looks.Shade, 0, B.Z - 0.1, 1) else nil
	local links = { kit.takeLink(kit.image("PlainLine"), looks.Tint, if night then 0.6 else looks.Emission, B.Z, 4), kit.takeLink(kit.image("PlainLine"), looks.Tint, if night then 0.6 else looks.Emission, B.Z, 4) }
	local lines = #links
	local room = { StrikeHeavy.room(info.attacker, at, along, B.Long * size), StrikeHeavy.room(info.attacker, at, -along, B.Long * size) }
	-- what is near is drawn in, from behind them only: never across the one who strikes
	local drawn: { { from: Vector3, late: number } } = {}
	for i = 1, B.Drawn.Count[q] do
		local turn = math.rad(lerp(-B.Drawn.Fan, B.Drawn.Fan, (i - 0.5) / B.Drawn.Count[q]) + between({ -8, 8 }))
		local way = unit(CFrame.Angles(0, turn, 0) * away + UP * between(B.Drawn.High), away)
		table.insert(links, kit.takeLink(kit.image("PlainLine"), looks.Tint, if night then 0.5 else looks.Emission * 0.7, B.Z - 0.2, 1))
		table.insert(drawn, { from = at + way * (between(B.Drawn.Far) * size), late = between({ 0, 0.25 }) })
	end
	local shared = StrikeHeavy.share(B, at, info)
	local quiet = if shared > 0 then { dark = 0, hard = 0, ease = 0, look = B.Screen } else nil
	if quiet then StrikeHeavy.shades[quiet] = quiet end
	local holds = math.clamp(seconds, B.Holds[1], B.Holds[2])
	local t0 = os.clock()
	local let = false
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= holds and not let then
				let = true
				-- who has struck in passing stands behind them by now: what breaks out goes to the side that is free
				if striker and root then
					local past = (root.Position - striker.Position) * Vector3.new(1, 0, 1)
					if past.Magnitude > 0.1 and past.Unit:Dot(away) < B.Passed then
						local side = unit(Vector3.new(-away.Z, 0, away.X), Vector3.xAxis)
						info.away = if past:Dot(side) < 0 then -side else side
					end
				end
				release()
			end
			if quiet then
				quiet.dark = shared * math.min(1, t / B.In) * math.clamp(1 - (t - holds) / B.Out, 0, 1)
				StrikeHeavy.grade()
			end
			local over = (t - holds) / B.Leaves
			if over >= 1 then return false end
			local shot = math.min(1, t / B.Shoots)
			local gone = math.max(0, over)
			local thin = wide * (1 - gone) ^ 1.5 * lerp(1, B.Closes, math.min(1, t / holds)) -- it closes while the breath is held
			for i = 1, 2 do
				local way = along * (if i == 1 then 1 else -1)
				lay(links[i], at + way * (room[i] * shot), at, thin, thin, NumberSequence.new(0))
			end
			if shade then
				local dark = wide * B.Shade * (1 - gone)
				lay(shade, at + along * (room[1] * shot), at - along * (room[2] * shot), dark, dark, NumberSequence.new(lerp(B.Dark, 1, gone)))
			end
			for i, d in drawn do
				local link = links[lines + i]
				local u = math.clamp((t / holds - d.late) / (1 - d.late), 0, 1)
				if u <= 0 or u >= 1 then
					link.beam.Enabled = false
				else
					local near = math.min(1, u * u * 1.15)
					local head, tail = d.from:Lerp(at, near), d.from:Lerp(at, near * near * 0.8)
					lay(link, tail, head, 0, B.Drawn.Wide, NumberSequence.new(0.9 - 0.8 * u, 0.1))
				end
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			if shade then kit.giveAll({ shade }) end
			if quiet then
				StrikeHeavy.shades[quiet] = nil
				StrikeHeavy.grade()
			end
			alive.breaths -= 1
		end,
	})
end

function StrikeCritical.install(lent: any)
	kit = lent
end

function StrikeCritical.stats(): { tells: number, breaths: number }
	return table.clone(alive)
end

function StrikeCritical.stop()
	alive.tells, alive.breaths = 0, 0
end

return StrikeCritical
