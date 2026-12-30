--!strict
-- Purpose: the death strike as a heavy one (client): the essence of death, forced into a body. Every hit drives black splinters into them from all sides; what they touch breaks up in black pieces that are torn off, a little more with every hit. The last one takes everything in, there is one light, and then nothing: the body drops.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.deathHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: the black lies over the body, no part of it is changed, and the one who drops is posed on this client only and never while they strike or guard; who dies is the server's.

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }
type Rot = { limb: BasePart, link: any, born: number, start: number }
type Mark = { target: Model, root: BasePart, away: Vector3, hits: number, last: number, weight: number, rots: { Rot }, ends: number?, share: number, over: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, between, after = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.between, StrikeHeavy.after
local shades, grade, share = StrikeHeavy.shades, StrikeHeavy.grade, StrikeHeavy.share

local StrikeDeath = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local marks: { [Model]: Mark } = setmetatable({}, { __mode = "k" }) :: any
local lights: { Highlight } = {}

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

---------------------------------------------------------------------------
-- A splinter: it stands in the air for a moment, points at them, and is gone into them
---------------------------------------------------------------------------
local function splinter(row: any, m: Mark, at: Vector3, way: Vector3, long: number, late: number)
	local P = row.Splinter
	local link = kit.takeLink(kit.image("DeathShard"), WHITE, 0, 0.9, 1)
	local t0 = os.clock() + late
	local off = at - m.root.Position
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t < 0 then return true end
			local u = math.clamp((t - P.Stands) / P.Drives, 0, 1) ^ 2
			if u >= 1 then return false end
			local grown = math.min(1, t / 0.03)
			local goal = m.root.Position + off
			-- the point goes in first, the rest is swallowed
			local point = goal - way * (P.Out * (1 - u) ^ 1.2 - 0.3 * u)
			local rear = goal - way * lerp(P.Out + long * grown, 0, u * u)
			local x = unit(point - rear, way)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(rear, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(point, x, StrikeHeavy.aside(x))
			link.beam.FaceCamera = true
			link.beam.Width0, link.beam.Width1 = P.Wide * long, P.Wide * long
			link.beam.Transparency = NumberSequence.new(0)
			link.beam.Enabled = true
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

-- From all sides but the striker's: they stay in sight.
local function drive(row: any, m: Mark, at: Vector3, count: number, long: { number }, over: number)
	local side = m.away:Cross(UP)
	local turn = math.random() * 6
	for i = 1, count do
		local a = turn + i * 2.39996
		local out = unit(side * math.cos(a) + UP * (math.sin(a) + 0.15) + m.away * between({ 0.1, 0.9 }), UP)
		splinter(row, m, at:Lerp(m.root.Position + UP * between({ -1.2, 1.4 }), 0.6), -out, between(long), over * (i - 1) / count)
	end
end

---------------------------------------------------------------------------
-- The body as it comes apart: black over one limb after another, pieces torn off it in jerks
---------------------------------------------------------------------------
local function spread(row: any, m: Mark)
	local R = row.Rot
	local q = kit.host.level()
	local want = math.min(R.Most[q], R.Limbs[math.min(m.hits, #R.Limbs)])
	local now = os.clock()
	for _, name in row.Limbs do
		if #m.rots >= want then break end
		local limb = m.target:FindFirstChild(name)
		if not limb or not limb:IsA("BasePart") then continue end
		local has = false
		for _, r in m.rots do has = has or r.limb == limb end
		if has then continue end
		table.insert(m.rots, { limb = limb, link = kit.takeLink(kit.image("DeathRot"), WHITE, 0, R.Z, 1), born = now + 0.03 * #m.rots, start = math.random() })
	end
end

local function decay(row: any, m: Mark)
	local R, E, H = row.Rot, row.End, row.Hide
	local light = table.remove(lights)
	if not light then
		light = Instance.new("Highlight")
		light.Name = "StrikeDeath"
		light.DepthMode = Enum.HighlightDepthMode.Occluded
	end
	light.FillColor, light.OutlineColor = H.Fill, H.Edge
	light.FillTransparency, light.OutlineTransparency = 1, 1
	light.Adornee = m.target
	light.Parent = kit.host.folder()
	local shade = if m.share > 0 then { dark = 0, hard = 0, ease = 0, look = row.Screen } else nil
	if shade then shades[m] = shade end
	local shown, torn, jerk = 0, 0, {} :: { [string]: { number } }
	local lit = false
	local flash: any = nil
	kit.host.run({
		step = function(now: number, dt: number): boolean
			local e = if m.ends then now - m.ends else -1 -- since the light
			local t = now - m.last
			local going = if m.ends then 0 else smooth((t - row.Lasts) / R.Leaves)
			if (m.ends and e > E.Still + E.Rises) or going >= 1 or m.target.Parent == nil then return false end
			if e < 0 then
				-- it keeps eating while they stand, in jerks, never evenly
				shown += (m.weight * (1 - going) - shown) * math.min(1, dt * (if m.ends then 16 else 10))
				if now > torn and going <= 0 then
					torn = now + between(R.Every) * (if m.ends then 0.35 else 1)
					local r = m.rots[math.random(math.max(1, #m.rots))]
					if r then
						r.start = math.random()
						kit.burst(row, { if m.ends then "Drawn" else "Shred" }, r.limb.Position, unit(m.away + UP * between({ -0.1, 0.8 }) + StrikeHeavy.aside(m.away) * 0.6, UP), Vector3.zero, 1, 1)
					end
					for key, most in row.Jerk do jerk[key] = { (math.random() - 0.5) * most, (math.random() - 0.5) * most, (math.random() - 0.5) * most } end
				end
				local hold = math.clamp((torn - now) / R.Every[2], 0, 1) * (1 - going)
				for key, angles in jerk do StrikeHeavy.pull(m.target, key, angles, 0.8 * hold * m.weight) end
				light.FillTransparency = 1 - shown
				light.OutlineTransparency = 1 - H.Rim * math.min(1, shown * 1.6)
			end
			for _, r in m.rots do
				local age = now - r.born
				r.link.beam.Enabled = e < 0 and age > 0 and r.limb:IsDescendantOf(workspace)
				if r.link.beam.Enabled then
					local size = r.limb.Size
					local long, wide = size.Y * R.Over, math.max(size.X, size.Z) * R.Over
					local x = -r.limb.CFrame.YVector
					local grown = smooth(age / R.Grows)
					local middle = r.limb.Position
					r.link.a0.WorldCFrame, r.link.a1.WorldCFrame = CFrame.fromMatrix(middle - x * long / 2, x, StrikeHeavy.aside(x)), CFrame.fromMatrix(middle + x * long / 2, x, StrikeHeavy.aside(x))
					r.link.beam.FaceCamera = true
					r.link.beam.Width0, r.link.beam.Width1 = wide * grown, wide * grown
					r.link.beam.TextureLength = long / R.Picture
					r.link.beam:SetTextureOffset(r.start)
					r.link.beam.Transparency = NumberSequence.new(going)
				end
			end
			if shade then
				shade.dark += ((if e >= 0 then m.share * (1 - smooth((e - E.Quiet) / E.Rises)) elseif m.ends then m.share * 0.6 else 0) - shade.dark) * math.min(1, dt * 18)
				grade()
			end
			if e >= 0 then
				-- one light. Then it is over, all of it, at once
				if not lit then
					lit = true
					kit.shine(row, function(): Vector3? return if os.clock() - (m.ends :: number) < E.Light then m.root.Position else nil end, true)
					flash = kit.takeLink(kit.image("DeathFlash"), WHITE, 1, 2.2, 1)
				end
				if flash then
					local u = e / E.Light
					local camera = workspace.CurrentCamera
					if u >= 1 or not camera then
						kit.giveAll({ flash })
						flash = nil
					else
						local size = E.Size * lerp(0.75, 1.1, u ^ 0.4) / 2
						local up = camera.CFrame.UpVector
						flash.a0.WorldCFrame, flash.a1.WorldCFrame = CFrame.fromMatrix(m.root.Position + up * size, -up, camera.CFrame.RightVector), CFrame.fromMatrix(m.root.Position - up * size, -up, camera.CFrame.RightVector)
						flash.beam.FaceCamera = true
						flash.beam.Width0, flash.beam.Width1 = size * 2, size * 2
						flash.beam.Transparency = NumberSequence.new(math.clamp((u - 0.35) / 0.65, 0, 1) ^ 0.7)
						flash.beam.Enabled = true
					end
				end
				light.FillColor = H.Flash
				light.FillTransparency = lerp(0.05, 1, smooth((e - 0.05) / (E.Light - 0.05)))
				light.OutlineTransparency = 1
				-- the strings are cut
				local limp = smooth(e / E.Drops) * (1 - smooth((e - E.Still) / E.Rises))
				StrikeHeavy.buckle(m.target, E.Sinks * limp)
				for key, angles in row.Limp do StrikeHeavy.pull(m.target, key, angles, limp) end
			end
			return true
		end,
		done = function()
			for _, r in m.rots do kit.giveAll({ r.link }) end
			if flash then kit.giveAll({ flash }) end
			light.Adornee = nil
			light.FillTransparency, light.OutlineTransparency = 1, 1
			table.insert(lights, light)
			if shade then
				shades[m] = nil
				grade()
			end
			m.over = true
			-- the same body may already be a new mark
			if marks[m.target] == m then
				StrikeHeavy.letGo(m.target)
				marks[m.target] = nil
			end
			kit.release(row)
		end,
	})
end

---------------------------------------------------------------------------
-- What StrikeSchools calls
---------------------------------------------------------------------------
StrikeDeath.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root then return end
		local now = os.clock()
		local q = kit.host.level()
		local from = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((if from then root.Position - from.Position else info.blow) * FLAT, Vector3.xAxis)
		local big = help.isBig(row, info)
		local m = marks[info.target]
		if m and m.ends then
			if now < m.ends then return end -- it is being taken in already
			m.last = now
			m = nil :: any
		end
		if not m then
			if not kit.claim(row) then return end
			local made: Mark = { target = info.target, root = root, away = away, hits = 0, last = now, weight = 0, rots = {}, ends = nil, share = share(row, root.Position, info), over = false }
			m = made
			marks[info.target] = made
			decay(row, made)
		end
		m.hits += 1
		m.last = now
		m.away = away
		local n = math.min(m.hits, 3)
		local P = row.Splinter
		if big then
			m.hits = #row.Rot.Limbs
			m.weight = row.Rot.Weight[4]
			m.ends = now + row.End.Waits
			spread(row, m)
			drive(row, m, info.position, P.Count[4][q], P.Long[4], row.End.Waits - P.Stands - P.Drives)
			after(row.End.Waits, function() help.touch("Bless", root.Position, { Size = row.Send.Size, Strength = row.Send.Strength, Seconds = row.Send.Seconds }) end)
		else
			m.weight = row.Rot.Weight[n]
			spread(row, m)
			drive(row, m, info.position, P.Count[n][q], P.Long[n], 0.03)
			kit.burst(row, { "Shred" }, info.position, unit(away + UP * 0.3, UP), Vector3.zero, 1 + n, 1)
		end
	end,
}

function StrikeDeath.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikeDeath.stats(): { marks: number }
	local n = 0
	for _ in marks do n += 1 end
	return { marks = n }
end

function StrikeDeath.stop()
	table.clear(marks)
	for _, light in lights do light:Destroy() end
	table.clear(lights)
end

return StrikeDeath
