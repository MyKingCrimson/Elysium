--!strict
-- Purpose: keeps one fault from stopping the rest: runs a piece of work, says once what went wrong, lets that piece rest for a moment and tries it again. Everything beside it goes on.
-- Dependencies: none.
-- Public: ShipGuard.new(name, clock?, log?) -> guard; guard:run(key, fn, ...) -> ok, results of fn; guard:faults(key) -> faults in a row; guard:resting(key) -> boolean; guard:forget(key).

local CFG = {
	Rest = { 0.5, 1, 2, 4, 8 }, -- seconds a piece of work rests after its first, second, ... fault in a row
	Told = 24, -- different messages written to the log for each guard; a fault that changes its words every time may not fill it
}

local ShipGuard = {}
ShipGuard.__index = ShipGuard

export type Guard = typeof(setmetatable({} :: { name: string, clock: () -> number, log: (string) -> (), rest: { [string]: { till: number, n: number } }, told: { [string]: boolean }, count: number }, ShipGuard))

function ShipGuard.new(name: string, clock: (() -> number)?, log: ((string) -> ())?): Guard
	return setmetatable({ name = name, clock = clock or os.clock, log = log or warn, rest = {}, told = {}, count = 0 }, ShipGuard)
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
	local ok, a, b, c, d = pcall(fn, ...)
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
