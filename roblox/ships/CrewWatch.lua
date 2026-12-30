--!strict
-- Purpose: what the hands on deck notice of the sea: who sees the wave coming, who ducks and how late, who shakes off the water, how the deck throws them about.
-- Dependencies: none. Pure sums, client only, decoration: nothing here is a rule of the game.
-- Public: CrewWatch.new(count) -> watch; watch:step(now, looms, wet, leanX, leanZ) (once a frame; lean = the world's up as the ship feels it); watch.hands[i] = { heed, duck, soaked, since }, watch.caller, watch.rough, .swayX, .swayZ (ship space).

local CFG = {
	See = 0.35, -- how certain the wave is (ShipSim.looms, 0 to 1) when the first heads turn
	Duck = 0.6, Clear = 0.3, -- when they go down, and when it is past
	Quick = 0.06, Slow = 0.5, -- seconds after which the first and the last of them react
	Bold = 0.24, -- the share that only turns the shoulder to it, another share every time
	Rest = 6, -- seconds before the same hand ducks again, unless the water really comes
	Wet = 0.4, Hold = 0.7, Drip = 1.7, -- so much water over the bow comes aboard; seconds they stay down after it; seconds of shaking it off
	Down = 7, Up = 3.2, Turn = 5, -- 1/s: how fast they go down, come up, turn the head
	Swing = 4.2, Damp = 0.4, Give = 1.9, -- radians/s and damping of a body hanging from one hand; how much of the deck's lean it shows
	RoughFrom = 0.07, RoughFull = 0.24, Forget = 5, -- lean of the deck at which feet go wide and at which everybody holds on; seconds the legs remember it
}

export type Hand = { heed: number, duck: number, soaked: number, since: number, at: number, last: number, bold: boolean, down: boolean }

local CrewWatch = {}
CrewWatch.__index = CrewWatch

local function chance(n: number): number
	return math.sin(n * 127.1 + 3.7) * 43758.5453 % 1
end

function CrewWatch.new(count: number): any
	local hands: { Hand } = {}
	for i = 1, count do
		hands[i] = { heed = 0, duck = 0, soaked = 0, since = 99, at = math.huge, last = -99, bold = false, down = false }
	end
	return setmetatable({ hands = hands, caller = 1, rough = 0, swayX = 0, swayZ = 0, goX = 0, goZ = 0, wave = 0, coming = false, wetAt = -99, now = nil :: number? }, CrewWatch)
end

function CrewWatch.step(self: any, now: number, looms: number, wet: number, leanX: number, leanZ: number)
	local dt = math.clamp(now - (self.now or now), 0, 0.1)
	self.now = now

	-- the deck goes first and the body comes after, a little too far: a weight on a spring, pulled to the low side
	local k, c = CFG.Swing * CFG.Swing * dt, 2 * CFG.Damp * CFG.Swing * dt
	self.goX += (-leanX * CFG.Give - self.swayX) * k - self.goX * c
	self.goZ += (-leanZ * CFG.Give - self.swayZ) * k - self.goZ * c
	self.swayX += self.goX * dt
	self.swayZ += self.goZ * dt
	local lean = math.sqrt(leanX * leanX + leanZ * leanZ)
	local now01 = math.clamp((lean - CFG.RoughFrom) / (CFG.RoughFull - CFG.RoughFrom), 0, 1)
	self.rough = math.max(now01 > self.rough and self.rough + (now01 - self.rough) * (1 - math.exp(-dt * 2.5)) or self.rough - dt / CFG.Forget, 0)

	if looms > CFG.See and not self.coming then
		self.coming = true
		self.wave += 1
		self.caller = 1 + math.floor(chance(self.wave * 3.3) * #self.hands)
	elseif looms < CFG.Clear * 0.7 then
		self.coming = false
	end
	if wet > CFG.Wet then
		self.wetAt = now
	end
	local water = now - self.wetAt < CFG.Hold

	for i, h in self.hands do
		local late = CFG.Quick + (CFG.Slow - CFG.Quick) * chance(i * 5.1 + self.wave * 1.7)
		-- going down: once for a wave, never the whole deck, and again within a few seconds only for real water
		if h.at == math.huge and not h.down and self.coming and (looms > CFG.Duck or water) and (water or now - h.last > CFG.Rest) then
			h.at = now + late
			h.bold = not water and chance(i * 2.3 + self.wave * 9.7) < CFG.Bold
			h.last = now
		end
		if now >= h.at then
			h.at, h.down = math.huge, true
		end
		if h.down and looms < CFG.Clear and not water and now - h.last > late + 0.35 then
			h.down = false -- it broke short or went under her: up again, from wherever they had got to
		end
		if water and h.duck > 0.3 then
			h.since = 0
		end
		local to = h.down and (h.bold and 0.32 or 1) or 0
		h.duck += (to - h.duck) * (1 - math.exp(-dt * (to > h.duck and CFG.Down or CFG.Up)))
		h.since = math.min(h.since + dt, 99)
		h.soaked = (1 - math.clamp((h.since - CFG.Drip + 0.4) / 0.4, 0, 1)) * (1 - math.clamp(h.duck * 1.6, 0, 1))
		local sees = self.coming and looms > CFG.See and now - h.last > -1 and 1 or 0
		h.heed += (sees - h.heed) * (1 - math.exp(-dt * CFG.Turn * (0.5 + chance(i * 7.9))))
	end
end

return CrewWatch
