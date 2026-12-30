--!strict
-- Purpose: the plain strike (client): one white line, nothing else. It snaps where it hit, and the grass and the dust jump. Every other school starts from this.
-- Dependencies: StrikeHeavy (the pieces all heavy strikes share); StrikeSchools lends its beams, bursts and loop (through StrikeCombos.install); numbers in StrikeComboData.plainHeavy; WorldTouch (optional).
-- Public: element (start, feed, stop, hit), install(kit, helpers), stats(), stop(). Looks only: when a hit lands and what it does is the server's.

local UP = Vector3.yAxis

type HitInfo = { target: Model, attacker: Model?, position: Vector3, blow: Vector3, strength: number, finisher: boolean, bright: boolean }

local StrikeHeavy = require((script.Parent :: Instance):WaitForChild("StrikeHeavy")) :: any
local lerp, unit, aside, between = StrikeHeavy.lerp, StrikeHeavy.unit, StrikeHeavy.aside, StrikeHeavy.between
local cutOf, sprinkle = StrikeHeavy.cutOf, StrikeHeavy.sprinkle

local StrikePlain = {}
local kit: any
local help: any -- StrikeCombos' own helpers: groundUnder, onSlope, touch, isBig
local snaps = 0

-- The line goes through them whole, holds for a moment, breaks where it hit: both halves spring back and shrink, splinters fly on with the blow.
local function snap(row: any, at: Vector3, along: Vector3, blow: Vector3, size: number)
	local L = row.Line
	local tint = if kit.isNight() then L.Tint:Lerp(Color3.new(), L.Night) else L.Tint
	local halves = {}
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
				local long = L.Long * size
				-- the broken end runs outward and is thrown back, off the body; the thin end stays
				local near = at + way * (long * 0.72 * sprung) - blow * (0.9 * size * math.sin(math.pi * sprung) * (1 - 0.4 * broken))
				local far = at + way * (long * (1 + 0.12 * sprung))
				local x = unit(near - far, -way)
				link.a0.WorldCFrame, link.a1.WorldCFrame = CFrame.fromMatrix(far, -way, aside(way)), CFrame.fromMatrix(near, x, aside(x))
				local bend = (near - far).Magnitude * 0.35 * math.min(1, sprung * 2)
				link.beam.CurveSize0, link.beam.CurveSize1 = bend, bend
				link.beam.FaceCamera = true
				local wide = L.Wide * size * (1 - broken) ^ 1.3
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
		snap(row, info.position, along, info.blow, size)
		local ignore: { Instance } = if info.attacker then { info.target, info.attacker } else { info.target }
		local foot, _, soft = help.groundUnder(root.Position, ignore)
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
