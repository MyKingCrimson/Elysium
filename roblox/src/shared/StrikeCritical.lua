--!strict
-- Purpose: what a weapon's critical hit adds to its school's strike (client). Before it: a gleam runs up the blade while it is held, to its point as the blow starts. On the last blow: a breath is held for as long as the blow stands still, one line right through them and nothing of the school yet, and only then the school's ending breaks out.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams and loop (through StrikeCombos.install) and asks for both; numbers in StrikeComboData.critical.
-- Public: blowOf(weapon, info), still(), tell(attacker, row, startup), breathe(row, info, form, size, seconds, release), install(kit), stats(), stop(). Looks only: what a critical does is the server's.

local UP = Vector3.yAxis
local parent = script.Parent :: Instance
local StrikeHeavy = require(parent:WaitForChild("StrikeHeavy")) :: any
local C = (require(parent:WaitForChild("StrikeComboData")) :: any).critical
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }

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

-- A light runs up the blade and stands as a star on its point. It warns the defender, so it is fair: it always faces the eye, never shrinks below a clear size and is drawn before the bodies.
function StrikeCritical.tell(attacker: Model, row: any, startup: number)
	local T = C.Tell
	local most = T.Most[kit.host.level()]
	local tip, base = attacker:FindFirstChild("TrailTip", true), attacker:FindFirstChild("TrailBase", true)
	if alive.tells >= most or not tip or not base or not tip:IsA("Attachment") or not base:IsA("Attachment") then return end
	local tint = (C.Tints[row and row.Name or "Plain"] or C.Tints.Plain):Lerp(Color3.new(1, 1, 1), T.White)
	local halo = if kit.isNight() then nil else kit.takeLink(kit.image("StrikeGlow"), T.Halo.Color, 0, T.Z - 0.3, 1)
	local function take() return kit.takeLink(kit.image("PlainLine"), tint, T.Emission, T.Z, 1) end
	local line, across, along = take(), take(), take()
	local links = { line, across, along, halo }
	local t0 = os.clock() + math.max(0, startup - T.Before)
	alive.tells += 1
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return attacker.Parent ~= nil end
			local camera = workspace.CurrentCamera
			if t >= T.Time + T.For or not attacker.Parent or not camera then return false end
			local a, b = (base :: Attachment).WorldPosition, (tip :: Attachment).WorldPosition
			local run = smooth(t / T.Time)
			local stays = math.clamp((t - T.Time) / T.For, 0, 1)
			local at = a:Lerp(b, run)
			line.beam.Enabled = stays < 1 and run > 0.05
			if line.beam.Enabled then lay(line, at, a:Lerp(b, math.max(0, lerp(run - T.Long, 1, stays))), T.Wide, 0, NumberSequence.new(0, T.Tail)) end
			local eye = camera.CFrame
			local far = (at - eye.Position).Magnitude
			local k = lerp(T.Star.Starts, 1, run) * (1 - stays ^ 3)
			local blade = b - a
			local flat = blade - eye.LookVector * blade:Dot(eye.LookVector)
			local up = if flat.Magnitude > 0.3 then flat.Unit else eye.UpVector
			local side = eye.LookVector:Cross(up)
			local size = math.max(1, far * T.Star.See / T.Star.Across) * k
			local thick = T.Star.Thick * size
			lay(across, at - side * (T.Star.Across * size), at + side * (T.Star.Across * size), thick, thick, NumberSequence.new(0))
			lay(along, at - up * (T.Star.Along * size), at + up * (T.Star.Along * size), thick, thick, NumberSequence.new(0))
			if halo then
				local wide = T.Halo.Size * size
				lay(halo, at - side * wide, at + side * wide, wide * 2, wide * 2, NumberSequence.new(1 - T.Halo.Alpha * k))
			end
			return true
		end,
		done = function()
			for _, link in links do kit.giveAll({ link }) end
			alive.tells -= 1
		end,
	})
end

-- How the struck one stands while the breath is held, the same in every school: fill, how dense, rim, how dense.
function StrikeCritical.still(): (Color3, number, Color3, number)
	local S = C.Breath.Still
	return S.Fill, S.Alpha, S.Rim, S.RimAlpha
end

-- seconds: how long the blow stands still. A thrust's line runs on through them, every other one lies along the cut.
function StrikeCritical.breathe(row: any, info: HitInfo, form: string?, size: number, seconds: number, release: () -> ())
	local B = C.Breath
	local q = kit.host.level()
	if alive.breaths >= B.Most[q] then return release() end
	alive.breaths += 1
	local _, along = StrikeHeavy.cutOf(info)
	if form == "point" then along = info.blow end
	local at = info.position
	local wide = B.Wide * (B.Form[form or ""] or 1)
	local emission = B.Emission[if kit.isNight() then 2 else 1]
	local root = kit.rootOf(info.target)
	local striker = if info.attacker then kit.rootOf(info.attacker) else nil
	local away = unit((if striker and root then root.Position - striker.Position else info.blow) * Vector3.new(1, 0, 1), info.blow)
	local shade = if q >= 1 then kit.takeLink(kit.image("StrikeGlow"), B.ShadeTint, 0, B.Z - 0.1, 1) else nil
	local links = { kit.takeLink(kit.image("PlainLine"), B.Tint, emission, B.Z, 4), kit.takeLink(kit.image("PlainLine"), B.Tint, emission, B.Z, 4) }
	local room = { StrikeHeavy.room(info.attacker, at, along, B.Long * size), StrikeHeavy.room(info.attacker, at, -along, B.Long * size) }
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
				links[i].beam.Enabled = shot > 0.15 -- shorter it would stand there as a dot
				if links[i].beam.Enabled then lay(links[i], at + way * (room[i] * shot), at, thin, thin, NumberSequence.new(0)) end
			end
			if shade then
				local dark = wide * B.Shade * (1 - gone)
				lay(shade, at + along * (room[1] * shot), at - along * (room[2] * shot), dark, dark, NumberSequence.new(lerp(B.Dark, 1, gone)))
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
