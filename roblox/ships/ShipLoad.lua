--!strict
-- Purpose: how much the other ships' crews may cost: while a client cannot hold its frame rate they are drawn as if they stood farther off, and come back once there is room. The player's own ship is never touched.
-- Dependencies: none.
-- Public: ShipLoad.new(touch) -> load; load:step(dt, others) -> share (1 = everything, CFG.Least = the least); load.share.

local CFG = {
	Frame = 1 / 57, Phone = 1 / 28.5, -- seconds a frame may take: sixty a second, thirty on a phone
	Ease = 1, -- seconds over which frames are averaged
	Every = 1, Calm = 6, Wait = 90, -- seconds between two steps down; of good frames before a step up; the longest it waits when stepping up brought the trouble back
	Down = 0.12, Up = 0.06, -- of the share, each step
	Least = 0.45,
	Hitch = 0.2, -- a frame longer than this is a hiccup (loading, a window moved), not load
}

local ShipLoad = {}
ShipLoad.__index = ShipLoad

export type Load = typeof(setmetatable({} :: { share: number, mean: number, due: number, calm: number, patience: number, rose: number, clock: number, frame: number, climbing: boolean }, ShipLoad))

function ShipLoad.new(touch: boolean): Load
	local frame = touch and CFG.Phone or CFG.Frame
	return setmetatable({ share = 1, mean = frame * 0.9, due = 0, calm = 0, patience = CFG.Calm, rose = -1e9, clock = 0, frame = frame, climbing = false }, ShipLoad)
end

function ShipLoad.step(self: Load, dt: number, others: number): number
	if dt > CFG.Hitch then
		return self.share
	end
	self.clock += dt
	self.mean += (dt - self.mean) * math.min(dt / CFG.Ease, 1)
	if others == 0 then -- nobody else's crew in sight: nothing to save
		self.share, self.calm, self.patience = 1, 0, CFG.Calm
		return 1
	end
	if self.mean > self.frame then
		self.calm = 0
		if self.clock >= self.due and self.share > CFG.Least then
			self.due = self.clock + CFG.Every
			self.share, self.climbing = math.max(self.share - CFG.Down, CFG.Least), false
			if self.clock - self.rose < CFG.Calm then -- going up was too much: longer before the next try, so that nothing comes and goes
				self.patience = math.min(self.patience * 2, CFG.Wait)
			end
		end
	else
		self.calm += dt
		if self.share < 1 and self.calm > self.patience then
			if self.climbing then -- the step before this one did no harm
				self.patience = math.max(self.patience / 2, CFG.Calm)
			end
			self.climbing = true
			self.share = math.min(self.share + CFG.Up, 1)
			self.calm, self.rose = 0, self.clock
		end
	end
	return self.share
end

return ShipLoad
