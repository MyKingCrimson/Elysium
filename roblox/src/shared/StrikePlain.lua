--!strict
-- Purpose: the plain strike (client): one clean white stroke, nothing else. The line it leaves in them parts in the middle, the cut itself flies on behind them and the grass jumps under its way. Every other school starts from this.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.plainHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean, away: Vector3?, critical: boolean? }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between
local cutOf, sprinkle = StrikeHeavy.cutOf, StrikeHeavy.sprinkle

local StrikePlain = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local snaps = 0

-- The line goes through them whole, holds for a moment, breaks where it hit: both halves spring back and shrink, splinters fly on with the blow.
local function snap(row: any, at: Vector3, along: Vector3, blow: Vector3, size: number, attacker: Model?)
	local L = row.Line
	local tint = if kit.isNight() then L.Tint:Lerp(Color3.new(), L.Night) else L.Tint
	local halves = {}
	local most = { StrikeHeavy.room(attacker, at, along, L.Long * size), StrikeHeavy.room(attacker, at, -along, L.Long * size) }
	for i = 1, 2 do halves[i] = kit.takeLink(kit.image("PlainLine"), tint, L.Emission, 1.6, 6) end
	local bits: { { link: any, way: Vector3, far: number, long: number } } = {}
	local links = table.clone(halves)
	for _ = 1, L.Bits[kit.host.level()] do
		local link = kit.takeLink(kit.image("PlainLine"), tint, L.Emission, 1.2, 1)
		table.insert(links, link)
		table.insert(bits, { link = link, way = unit(blow + aside(blow) * between({ 0.2, 0.9 }), blow), far = between(L.Flies) * size, long = between(L.Bit) * size })
	end
	local t0 = os.clock()
	snaps += 1
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			local u = (t - L.Holds) / L.Life
			if u >= 1 then return false end
			local broken = math.max(0, u)
			local sprung = 1 - (1 - broken) ^ 3
			for i, link in halves do
				local way = along * (if i == 1 then 1 else -1)
				local long = most[i]
				-- it parts where it hit: both halves run out along the cut, straight, and are gone at their thin ends
				local shot = math.min(1, t / L.Shoots)
				local near = at + way * (long * 0.94 * sprung)
				local far = at + way * (long * (if i == 1 then 1 else shot) * (1 + 0.18 * sprung) + 0.05)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(far, -way, aside(way)), CFrame.fromMatrix(near, -way, aside(way))
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = true
				local wide = L.Wide * size * (1 - broken) ^ 1.3 * (0.7 + 0.3 * shot)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.Transparency = NumberSequence.new(0)
				link.beam.Enabled = true
			end
			for _, b in bits do
				if broken <= 0 then continue end
				local out = b.far * sprung
				local long = b.long * (1 - broken)
				local head = at + b.way * (out + long) - UP * (1.2 * broken * broken)
				b.link.a0.WorldCFrame, b.link.a1.WorldCFrame = CFrame.fromMatrix(head - b.way * long, b.way, aside(b.way)), CFrame.fromMatrix(head, b.way, aside(b.way))
				b.link.beam.FaceCamera = true
				b.link.beam.Width0, b.link.beam.Width1 = L.Wide * 0.55 * size * (1 - broken), L.Wide * 0.55 * size * (1 - broken)
				b.link.beam.Transparency = NumberSequence.new(0)
				b.link.beam.Enabled = true
			end
			return true
		end,
		done = function()
			kit.giveAll(links)
			snaps -= 1
			kit.release(row)
		end,
	})
end

-- The cut goes on without the blade: an arc that flies out behind them, bends forward in the middle and thins to a hair.
local function fly(row: any, from: Vector3, along: Vector3, way: Vector3, size: number, floor: Vector3?)
	local F = row.Flight
	local link = kit.takeLink(kit.image("PlainArc"), if kit.isNight() then row.Line.Tint:Lerp(Color3.new(), row.Line.Night) else row.Line.Tint, row.Line.Emission, 1.4, F.Segments[kit.host.level()])
	local t0 = os.clock()
	local far, half = F.Far * size, F.Half * size
	local mown = 0
	kit.host.run({
		step = function(now: number): boolean
			local u = (now - t0) / F.Life
			if u >= 1 then return false end
			local run = 1 - (1 - u) ^ 2.2
			local at = from + way * (far * run)
			local h = half * (0.75 + 0.5 * run)
			local bow = h * lerp(0.35, 0.75, run)
			local x0, x1 = unit(along * h + way * bow * 1.6, along), unit(along * h - way * bow * 1.6, along)
			link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(at - along * h, x0, aside(x0)), CFrame.fromMatrix(at + along * h, x1, aside(x1))
			link.beam.CurveSize0, link.beam.CurveSize1 = h * 0.8, h * 0.8
			link.beam.FaceCamera = true
			-- its hard front is the side it flies to, as this player sees it
			local camera = workspace.CurrentCamera
			local look = if camera then unit(at - camera.CFrame.Position, way) else way
			local wide = F.Wide * size * (1 - u) ^ 0.9 * (if along:Cross(look):Dot(way) > 0 then -1 else 1)
			link.beam.Width0, link.beam.Width1 = wide, wide
			link.beam.TextureLength = 1
			link.beam.Transparency = NumberSequence.new(u ^ 3)
			link.beam.Enabled = true
			if floor and far * run > mown then
				mown += F.Mows
				kit.burst(row, { "Grass" }, floor + way * (far * run) + UP * 0.35, unit(UP + way * 0.7, UP), Vector3.zero, 1, 0.9 * size ^ 0.4)
			end
			return true
		end,
		done = function() kit.giveAll({ link }) end,
	})
end

-- A critical tears the ground open behind them: a dark furrow with lighter lips, and earth that flies up along it.
local function tear(row: any, foot: Vector3, normal: Vector3, way: Vector3, size: number)
	local F = row.Crit.Furrow
	local along = unit(way - normal * way:Dot(normal), way)
	local across = normal:Cross(along)
	local links = {}
	for i, tint in { F.Lip, F.Soil } do
		links[i] = kit.takeLink(kit.image("PlainLine"), if kit.isNight() then tint:Lerp(Color3.new(), 0.6) else tint, 0, 0.05 * i, 1)
		links[i].beam.FaceCamera = false
	end
	local t0 = os.clock()
	local long, thrown = F.Long * size, 0
	kit.host.run({
		step = function(now: number): boolean
			local t = now - t0
			if t >= F.Stays + F.Sinks then return false end
			local cut = math.min(1, t / F.Cuts)
			local gone = math.max(0, (t - F.Stays) / F.Sinks)
			for i, link in links do
				local from, to = foot - along * 0.5 + normal * 0.06 * i, foot + along * (long * cut) + normal * 0.06 * i
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(from, along, across), CFrame.fromMatrix(to, along, across)
				link.beam.CurveSize0, link.beam.CurveSize1 = 0, 0
				link.beam.FaceCamera = false
				local wide = F.Wide * size * (if i == 1 then 1.7 else 1)
				link.beam.Width0, link.beam.Width1 = wide, wide
				link.beam.TextureLength = 1
				link.beam.Transparency = NumberSequence.new(gone)
				link.beam.Enabled = true
			end
			while thrown < long * cut do
				kit.burst(row, { "Clod", "Grass" }, foot + along * thrown + UP * 0.25, unit(UP + along * 0.8, UP), Vector3.zero, 1, size)
				thrown += F.Every
			end
			return true
		end,
		done = function() kit.giveAll(links) end,
	})
end

StrikePlain.element = {
	start = function(s: any) StrikeHeavy.band(s) end,
	feed = function(s: any, at: Vector3, base: Vector3) StrikeHeavy.feed(s, at, base) end,
	stop = function(_: any) end,
	hit = function(_: any, row: any, info: HitInfo)
		local root = kit.rootOf(info.target)
		if not root or not kit.claim(row) then return end
		local big = help.isBig(row, info)
		local _, along = cutOf(info)
		local size = if big then row.Big else lerp(0.8, 1, info.strength)
		local K = row.Crit
		snap(row, info.position, along, info.blow, if info.critical then size * K.Line else size, info.attacker)
		local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
		local foot, normal, soft = help.groundUnder(root.Position, ignore)
		local striker = if info.attacker then kit.rootOf(info.attacker) else nil
		local away = unit((info.away or if striker then root.Position - striker.Position else info.blow) * Vector3.new(1, 0, 1), info.blow)
		if kit.host.level() >= row.Flight.From then fly(row, root.Position + away * 0.9 + UP * 0.3, unit(along - away * along:Dot(away), aside(away)), away, if info.critical then size * K.Flight else size, if soft then foot + away * 0.9 else nil) end
		if info.critical then tear(row, foot, normal or UP, away, size / row.Big) end
		sprinkle(row, "Dust", foot, if big then 7 else 3, if big then 1.4 else 0.7, 0.7, if big then 1.3 else 0.8)
		if soft then sprinkle(row, "Grass", foot, if big then 9 else 5, if big then 1.8 else 1, 1.6, if big then 1.2 else 1) end
		help.touch("Wind", foot, { Size = if big then row.Send.Size[2] else row.Send.Size[1], Strength = if big then 1 else row.Send.Strength })
	end,
}

function StrikePlain.install(lent: any, helpers: any)
	kit, help = lent, helpers
end

function StrikePlain.stats(): { snaps: number }
	return { snaps = snaps }
end

function StrikePlain.stop()
	snaps = 0
end

return StrikePlain
