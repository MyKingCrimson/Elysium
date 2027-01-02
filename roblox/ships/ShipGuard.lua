--!strict
-- Purpose: keeps one fault from stopping the rest: runs a piece of work, says once what went wrong, lets that piece rest for a moment and tries it again. Everything beside it goes on.
-- Dependencies: none.
-- Public: ShipGuard.new(name, clock?, log?) -> guard; guard:run(key, fn, ...) -> ok, results of fn; guard:faults(key) -> faults in a row; guard:resting(key) -> boolean; guard:forget(key); guard:measure(seconds, done) adds up what each piece costs and hands over the list; guard:mark(label, since) for a stretch inside a piece.

local CFG = {
	Rest = { 0.5, 1, 2, 4, 8 }, -- seconds a piece of work rests after its first, second, ... fault in a row
	Told = 24, -- different messages written to the log for each guard; a fault that changes its words every time may not fill it
}

local ShipGuard = {}
ShipGuard.__index = ShipGuard

export type Guard = typeof(setmetatable({} :: { name: string, clock: () -> number, log: (string) -> (), rest: { [string]: { till: number, n: number } }, told: { [string]: boolean }, count: number, meter: { [string]: { spent: number, calls: number, most: number } }? }, ShipGuard))

function ShipGuard.new(name: string, clock: (() -> number)?, log: ((string) -> ())?): Guard
	return setmetatable({ name = name, clock = clock or os.clock, log = log or warn, rest = {}, told = {}, count = 0, meter = nil :: any }, ShipGuard)
end

local function tell(self: Guard, key: string, why: any)
	local text = key .. ": " .. tostring(why)
	local same = string.gsub(text, "%d+", "#") -- ship 3 and ship 4 have the same fault
	if not self.told[same] and self.count < CFG.Told then
		self.told[same] = true
		self.count += 1
		self.log(self.name .. ", " .. text .. " (this part rests and is tried again, the others go on)")
	end
end

function ShipGuard.run(self: Guard, key: string, fn: (...any) -> ...any, ...: any): (boolean, any, any, any, any)
	local r = self.rest[key]
	if r and self.clock() < r.till then
		return false
	end
	local began = self.meter and os.clock() or 0
	local ok, a, b, c, d = pcall(fn, ...)
	if self.meter then
		self:mark(key, began)
	end
	if ok then
		if r then
			self.rest[key] = nil
		end
		return true, a, b, c, d
	end
	local n = (r and r.n or 0) + 1
	self.rest[key] = { till = self.clock() + CFG.Rest[math.min(n, #CFG.Rest)], n = n }
	tell(self, key, a)
	return false
end

-- While somebody measures: what has passed since `since` (os.clock) is written down under this label. Ship 3 and ship 4 count together.
function ShipGuard.mark(self: Guard, label: string, since: number)
	local meter = self.meter
	if not meter then
		return
	end
	local spent = os.clock() - since
	local key = string.gsub(label, " %d+$", "")
	local m = meter[key]
	if not m then
		m = { spent = 0, calls = 0, most = 0 }
		meter[key] = m
	end
	m.spent += spent
	m.calls += 1
	m.most = math.max(m.most, spent)
end

-- For so many seconds; then done(list, seconds) with the dearest first: { label, seconds spent, calls, longest call }.
function ShipGuard.measure(self: Guard, seconds: number, done: ({ any }, number) -> ())
	if self.meter then
		return
	end
	self.meter = {}
	local began = self.clock()
	task.delay(seconds, function()
		local list = {}
		for label, m in self.meter :: any do
			table.insert(list, { label, m.spent, m.calls, m.most })
		end
		self.meter = nil
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		done(list, self.clock() - began)
	end)
end

-- How many times in a row it has failed: 0 when it works.
function ShipGuard.faults(self: Guard, key: string): number
	local r = self.rest[key]
	return r and r.n or 0
end

function ShipGuard.resting(self: Guard, key: string): boolean
	local r = self.rest[key]
	return r ~= nil and self.clock() < r.till
end

function ShipGuard.forget(self: Guard, key: string)
	self.rest[key] = nil
end

return ShipGuard
