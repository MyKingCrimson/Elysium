--!strict
-- Purpose: the server's hand on the sea: tide turns, dry reef, and everything that disturbs the water.
-- Dependencies: Sea, SeaClock, SeaConfig.
-- Public: start(), disturb(record) -> id?, calm(id), beast(id, record?) -> boolean, isDry(position), DryChanged(state, secondsLeft), Turning(secondsLeft).

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local folder = ReplicatedStorage :: any
local Config = require(folder:WaitForChild("SeaConfig"))
local Sea = require(folder:WaitForChild("Sea"))
local SeaClock = require(folder:WaitForChild("SeaClock"))

local SeaService = {}

local dryChanged, turning = Instance.new("BindableEvent"), Instance.new("BindableEvent")
SeaService.DryChanged = dryChanged.Event -- "high" | "ebb" | "low" | "flood", seconds until the next
SeaService.Turning = turning.Event -- the water comes back in this many seconds

---------------------------------------------------------------- disturbances
local list: { any } = {}
local nextId = 0
local KINDS = { swell = true, ring = true, hollow = true, hush = true, rogue = true }
local NUMBERS = { "x", "z", "t0", "t1", "radius", "height", "dirX", "dirZ", "speed", "span", "spin", "strength" }

local function publish()
	ReplicatedStorage:SetAttribute(SeaClock.Attribute, if #list == 0 then "" else HttpService:JSONEncode(list))
end

function SeaService.calm(id: number)
	for i, d in list do
		if d.id == id then
			table.remove(list, i)
			publish()
			return
		end
	end
end

-- Server code only (leviathans, storms, skills). Returns nil when the record is bad or the sea already carries its fill.
function SeaService.disturb(record: any): number?
	if type(record) ~= "table" or not KINDS[record.kind] then
		return nil
	end
	local clean: any = { kind = record.kind, water = if record.water and Sea[record.water] then record.water else nil }
	for _, key in NUMBERS do
		local v = record[key]
		if v ~= nil then
			if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
				return nil
			end
			clean[key] = math.round(v * 100) / 100
		end
	end
	if not (clean.x and clean.z and clean.t0 and clean.t1 and clean.radius) or clean.radius <= 0 or clean.t1 <= clean.t0 then
		return nil
	end
	local now = SeaClock.now()
	if clean.t1 <= now or #list >= Config.MaxDisturbances then
		return nil
	end
	nextId += 1
	clean.id = nextId
	table.insert(list, clean)
	publish()
	local id = nextId
	task.delay(clean.t1 - now, SeaService.calm, id)
	return id
end

---------------------------------------------------------------- leviathans
local beasts: { [string]: any } = {}
local BEASTS = Config.Beasts

local function sendBeasts()
	local out = {}
	for _, record in beasts do
		table.insert(out, record)
	end
	ReplicatedStorage:SetAttribute(SeaClock.Beasts, if #out == 0 then "" else HttpService:JSONEncode(out))
end

-- Rows of plain numbers, rounded; nil when one of them isn't.
local function rows(list: any, most: number, least: number, wide: number): { { number } }?
	if type(list) ~= "table" or #list > most then
		return nil
	end
	local out = {}
	for i, row in list do
		if type(row) ~= "table" or #row < least then
			return nil
		end
		out[i] = {}
		for k = 1, math.min(#row, wide) do
			local v = row[k]
			if type(v) ~= "number" or v ~= v or math.abs(v) == math.huge then
				return nil
			end
			out[i][k] = math.round(v * 100) / 100
		end
	end
	return out
end

-- Server code only: a leviathan's way through the water, `id` = her own name for it. record = { who, path = { { t, x, z, y, open? }, ... }, feet? } (SeaBeast).
-- Send it again when places are added; a place once sent must stay, and the newest should lie a second or more ahead, or the water jumps. No record = she is gone.
-- False when the record is bad or the sea already carries as many as it can.
function SeaService.beast(id: string, record: any?): boolean
	if record == nil then
		if beasts[id] then
			beasts[id] = nil
			sendBeasts()
		end
		return true
	end
	local path, feet = rows(record.path, BEASTS.Keys, 4, 5), rows(record.feet or {}, BEASTS.Feet, 4, 4)
	if not path or not feet or #path < 2 or not BEASTS.Kinds[record.who] then
		return false
	end
	for i = 2, #path do
		if path[i][1] <= path[i - 1][1] then
			return false
		end
	end
	if not beasts[id] then
		local count = 0
		for _ in beasts do
			count += 1
		end
		if count >= BEASTS.Most then
			return false
		end
	end
	beasts[id] = { who = record.who, water = if record.water and Sea[record.water] then record.water else nil, path = path, feet = if #feet > 0 then feet else nil }
	sendBeasts()
	return true
end

---------------------------------------------------------------- tide
local token = 0

local function follow()
	token += 1
	local mine = token
	local _, _, state, left = SeaClock.tide()
	ReplicatedStorage:SetAttribute("SeaTide", state)
	ReplicatedStorage:SetAttribute("SeaTideEnds", SeaClock.now() + left)
	dryChanged:Fire(state, left)
	if state == "low" then
		task.delay(math.max(0, left - Config.Tide.WarnSeconds), function()
			if mine == token then
				ReplicatedStorage:SetAttribute("SeaTurns", SeaClock.now() + math.min(left, Config.Tide.WarnSeconds))
				turning:Fire(math.min(left, Config.Tide.WarnSeconds))
			end
		end)
	end
	-- a breath past the edge, so the next look lands in the next state
	task.delay(left + 0.25, function()
		if mine == token then
			follow()
		end
	end)
end

-- True where the sea has drawn away and left its bed bare: below today's shoreline, above the still water.
function SeaService.isDry(position: Vector3): boolean
	if Sea.shore(position.X, position.Z) < Config.Bared.From then
		return false
	end
	return position.Y > Sea.level(position.X, position.Z, SeaClock.now()) + 0.5 and position.Y < Config.Bared.Below
end

function SeaService.start()
	SeaClock.start()
	SeaClock.Changed:Connect(follow) -- the clock was set by hand
	follow()
end

return SeaService
