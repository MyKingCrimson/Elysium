--!strict
-- Purpose: what the hands on deck notice of the sea: who sees the wave coming, who ducks and how late, what each does when the water has gone over, how the deck throws them about.
-- Dependencies: none. Pure sums, client only, decoration: nothing here is a rule of the game.
-- Public: CrewWatch.new(count) -> watch; watch:step(now, looms, wet, leanX, leanZ) (once a frame; lean = the world's up as the ship feels it); watch.hands[i] = { heed, duck, soaked, since, role }, watch.caller, watch.slip, watch.catch (0 to 1: one of a line of haulers loses a foot, the next holds on to them), watch.rough, .swayX, .swayZ (ship space).

local CFG = {
	See = 0.35, -- how certain the wave is (ShipSim.looms, 0 to 1) when the first heads turn
	Duck = 0.6, Clear = 0.3, -- when they go down, and when it is past
	Quick = 0.06, Slow = 0.5, -- seconds after which the first and the last of them react
	Bold = 0.24, -- the share that only turns the shoulder to it, another share every time
	Rest = 6, -- seconds before the same hand ducks again, unless the water really comes
	Wet = 0.4, Hold = 1.5, Late = 1.2, Long = 1.3, Drip = 3.2, -- so much water over the bow comes aboard; seconds until it has run off; the last gets up so much after the first, whoever clings so much after that; seconds of shaking it off
	Slip = 0.5, Fall = 0.3, Catch = 0.6, Stand = 2.1, Rise = 1.3, New = 4, -- seconds after the water: a foot goes, is gone, a hand has them, they are pulled up; how long that takes; dry seconds before water counts as another wave
	Down = 10, Up = 3.4, Turn = 5, -- 1/s: how fast they go down, come up (both start and end softly), turn the head
	Swing = 4.2, Damp = 0.4, Give = 1.9, -- radians/s and damping of a body hanging from one hand; how much of the deck's lean it shows
	RoughFrom = 0.07, RoughFull = 0.24, Forget = 5, -- lean of the deck at which feet go wide and at which everybody holds on; seconds the legs remember it
}

export type Hand = { heed: number, duck: number, soaked: number, since: number, at: number, last: number, bold: boolean, down: boolean, wet: boolean, role: string, go: number }

local ROLES = { "wipe", "cling", "shake" } -- what they do about the water: a hand down the face, both fists on the rail a while longer, the head flung about

local CrewWatch = {}
CrewWatch.__index = CrewWatch

local function chance(n: number): number
	return math.sin(n * 127.1 + 3.7) * 43758.5453 % 1
end

local function ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function CrewWatch.new(count: number): any
	local hands: { Hand } = {}
	for i = 1, count do
		hands[i] = { heed = 0, duck = 0, soaked = 0, since = 99, at = math.huge, last = -99, bold = false, down = false, wet = false, role = ROLES[i % 3 + 1], go = 0 }
	end
	return setmetatable({ hands = hands, caller = 1, rough = 0, swayX = 0, swayZ = 0, goX = 0, goZ = 0, wave = 0, coming = false, wetAt = -99, hit = -99, slip = 0, catch = 0, now = nil :: number? }, CrewWatch)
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
		if now - self.wetAt > CFG.New then
			self.hit = now
		end
		self.wetAt = now
	end
	local water = now - self.wetAt < CFG.Hold
	local fell = now - self.hit
	local up = 1 - ease((fell - CFG.Stand) / CFG.Rise)
	self.slip = ease((fell - CFG.Slip) / CFG.Fall) * up
	self.catch = ease((fell - CFG.Slip - CFG.Fall * 0.5) / (CFG.Catch - CFG.Fall * 0.5)) * up

	for i, h in self.hands do
		local late = CFG.Quick + (CFG.Slow - CFG.Quick) * chance(i * 5.1 + self.wave * 1.7)
		-- going down: once for a wave, never the whole deck, and again within a few seconds only for real water
		if h.at == math.huge and not h.down and self.coming and (looms > CFG.Duck or water) and (water or now - h.last > CFG.Rest) then
			h.at = now + late
			h.bold = not water and chance(i * 2.3 + self.wave * 9.7) < CFG.Bold
			h.last = now
			h.role = ROLES[(i + self.wave) % 3 + 1]
		end
		if now >= h.at then
			h.at, h.down = math.huge, true
		end
		if water and h.duck > 0.3 then
			h.wet = true
		end
		local stay = h.wet and CFG.Hold + CFG.Late * chance(i * 3.7 + self.wave * 5.3) + (h.role == "cling" and CFG.Long or 0) or 0
		if h.down and looms < CFG.Clear and now - self.wetAt > stay and now - h.last > late + 0.35 then
			h.down = false -- the water has run off, or it broke short: up again, one after the other
		end
		if h.wet and h.down then
			h.since = 0
		elseif h.since > CFG.Drip then
			h.wet = false
		end
		local to = h.down and (h.bold and 0.32 or 1) or 0
		local fast = h.down and CFG.Down or CFG.Up
		h.go += ((to - h.duck) * fast * fast - 2 * fast * h.go) * dt
		h.duck = math.clamp(h.duck + h.go * dt, 0, 1)
		h.since = math.min(h.since + dt, 99)
		h.soaked = (1 - ease((h.since - CFG.Drip + 0.7) / 0.7)) * (1 - math.clamp(h.duck * 1.6, 0, 1))
		local sees = self.coming and looms > CFG.See and now - h.last > -1 and 1 or 0
		h.heed += (sees - h.heed) * (1 - math.exp(-dt * CFG.Turn * (0.5 + chance(i * 7.9))))
	end
end

return CrewWatch
