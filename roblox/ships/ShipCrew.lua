--!strict
-- Purpose: the hands on deck of a ship, seen from the wheel: they stand at the bows and all go down together when the captain calls "Brace".
-- Dependencies: ShipConfig, ShipDeck, ShipGunnery, Muster, ElysiumTheme, ElysiumUI. Client only; decoration, never part of the rules.
-- Public: ShipCrew.places(hullId) -> { { x, y, z, yaw } }, .new(hullId, parent) -> crew; crew:pose(cf, brace, now, distance, roll, mending), crew:held({ post = userId }) (the hand there steps aside), crew:shout(), crew:destroy(); ShipCrew.setQuality(level).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ships = script.Parent :: any
local ShipConfig = require(Ships.ShipConfig) :: any
local ShipDeck = require(Ships.ShipDeck) :: any
local ShipGunnery = require(Ships.ShipGunnery) :: any
local Muster = require(Ships.Muster) :: any
local Theme = require(ReplicatedStorage:WaitForChild("ElysiumTheme")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local CFG = {
	Range = 420, -- studs from the camera within which hands are drawn
	Hands = { [0] = 5, 8, 11, 16 }, -- at most, by quality
	Down = 0.2, -- the last of them is down this many seconds after the call
	Bend = math.rad(62), -- how far they fold over the rail
	Knock = 1.15, -- hammer blows a second while they mend her
	Drop = 1.7, -- studs the hips come down
	Shout = 0.9, -- seconds the call is read
}

local ShipCrew = {}
ShipCrew.__index = ShipCrew
local quality = 2

-- One figure in five plain pieces: { size, offset from the hips, moves with the back? }
local PIECES: { { size: Vector3, at: Vector3, back: boolean, color: string } } = {
	{ size = Vector3.new(1.5, 2.3, 0.9), at = Vector3.new(0, -1.15, 0), back = false, color = "Fog" },
	{ size = Vector3.new(1.9, 2.1, 1.05), at = Vector3.new(0, 1.05, 0), back = true, color = "InkSoft" },
	{ size = Vector3.new(0.6, 2.1, 0.7), at = Vector3.new(-1.25, 1.0, 0), back = true, color = "InkSoft" },
	{ size = Vector3.new(0.6, 2.1, 0.7), at = Vector3.new(1.25, 1.0, 0), back = true, color = "InkSoft" },
	{ size = Vector3.new(1.05, 1.1, 1.05), at = Vector3.new(0, 2.7, 0), back = true, color = "Ink" },
}
local HIP = 2.3
local AWAY = CFrame.new(0, -5000, 0) -- below the world: cheaper than making and destroying a figure at every change of posts

-- Where they stand: one at every post but the wheel, then one behind each bow. Facing outboard.
function ShipCrew.places(hullId: string): { { x: number, y: number, z: number, yaw: number, post: string? } }
	local list: { any } = {}
	for _, p in Muster.list(hullId) do
		if p.id ~= "helm" and p.id ~= "port" and p.id ~= "starboard" then
			table.insert(list, { x = p.x, y = p.y, z = p.z, yaw = p.yaw, post = p.id })
		end
	end
	local function floor(x: number, z: number): number?
		for _, f in ShipDeck.floors(hullId) do
			if x >= f.x0 and x <= f.x1 and z >= f.z0 and z <= f.z1 then
				return f.y
			end
		end
		return nil
	end
	local function add(x: number, z: number, yaw: number)
		local y = floor(x, z)
		if y then
			table.insert(list, { x = x, y = y, z = z, yaw = yaw, post = x < 0 and "port" or "starboard" })
		end
	end
	local hull = ShipConfig.hull(hullId)
	local port, starboard = ShipGunnery.mounts(hullId, "port"), ShipGunnery.mounts(hullId, "starboard")
	for i = 1, #port do
		-- port and starboard in turn, so a small crew still stands on both sides
		local s, p = starboard[i], port[#port + 1 - i]
		add(s.x * 0.68, s.z, -math.pi / 2)
		add(p.x * 0.68, p.z, math.pi / 2)
	end
	if #port == 0 then
		for i = 1, math.min(hull.crew.max, 6) do
			local side = i % 2 == 0 and 1 or -1
			add(side * hull.beam * 0.26, hull.length * (-0.26 + 0.085 * i), -side * math.pi / 2)
		end
	end
	return list
end

function ShipCrew.setQuality(level: number)
	quality = math.clamp(level, 0, 3)
end

function ShipCrew.new(hullId: string, parent: Instance): any
	local places = ShipCrew.places(hullId)
	local self = setmetatable({
		hull = hullId, places = places, parent = parent, parts = {}, frames = {}, hands = 0, brace = false, called = -10, folder = Instance.new("Folder"), away = {},
	}, ShipCrew)
	self.folder.Name = "Crew"
	return self
end

local function fill(self: any, hands: number)
	for i = self.hands + 1, hands do
		for _, piece in PIECES do
			local p = Instance.new("Part")
			p.Name, p.Size, p.Color = "Hand" .. i, piece.size, Theme.Color[piece.color]
			p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, true
			p.Material, p.TopSurface, p.BottomSurface = Enum.Material.Fabric, Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			p.Parent = self.folder
			table.insert(self.parts, p)
		end
	end
	for i = #self.parts, hands * #PIECES + 1, -1 do
		self.parts[i]:Destroy()
		self.parts[i], self.frames[i] = nil, nil
	end
	self.hands = hands
end

-- mending: every second hand is down on the planks with a hammer. A call to brace comes first.
-- brace: does the captain hold it? The movement is one for all of them, with a hair's breadth between the first and the last.
function ShipCrew.pose(self: any, cf: CFrame, brace: boolean, now: number, distance: number, roll: number, mending: boolean?)
	if distance > CFG.Range then
		self.folder.Parent = nil
		return
	end
	local hands = math.min(#self.places, CFG.Hands[quality])
	if hands ~= self.hands then
		fill(self, hands)
	end
	if self.folder.Parent ~= self.parent then
		self.folder.Parent = self.parent
	end
	if brace ~= self.brace then
		self.brace, self.called = brace, now
	end
	local since = now - self.called
	local frames, n = self.frames, 0
	for i = 1, hands do
		local at = self.places[i]
		local late = (i * 0.618 % 1) * CFG.Down * 0.4
		local k = math.clamp((since - late) / (brace and CFG.Down * 0.6 or 0.5), 0, 1)
		k = k * k * (3 - 2 * k)
		if not brace then
			k = 1 - k
		end
		if self.away[i] then
			for j in PIECES do
				n += 1
				frames[n] = AWAY
			end
			continue
		end
		local arm = 0
		if mending and (at.post == "mend" or not at.post or i % 2 == 0) and k < 0.8 then
			k = 0.8
			-- up slowly, down at once
			local beat = (now * CFG.Knock + i * 0.37) % 1
			arm = 1.5 * (if beat < 0.7 then beat / 0.7 else (1 - beat) / 0.3)
		end
		-- feet stay on the plank; standing, they keep themselves upright against the roll
		local hips = cf * CFrame.new(at.x, at.y + HIP - CFG.Drop * k, at.z) * CFrame.Angles(0, 0, -roll * 0.6 * (1 - k)) * CFrame.Angles(0, at.yaw, 0)
		local back = hips * CFrame.Angles(-CFG.Bend * k + 0.03 * math.sin(now * 1.4 + i), 0, 0)
		for j, piece in PIECES do
			n += 1
			if j == 4 and arm > 0 then
				-- the right arm swings from the shoulder
				frames[n] = back * CFrame.new(piece.at + Vector3.new(0, 0.9, 0)) * CFrame.Angles(0.5 + arm, 0, 0) * CFrame.new(0, -0.9, 0)
			elseif piece.back then
				frames[n] = back * CFrame.new(piece.at)
			else
				-- kneeling: the legs fold forward under them
				frames[n] = hips * CFrame.new(0, -1.15 + CFG.Drop * 0.82 * k, 0) * CFrame.Angles(math.rad(68) * k, 0, 0)
			end
		end
	end
	if n > 0 then
		workspace:BulkMoveTo(self.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Posts that players hold. One hired figure makes room at each: the nearest to the post.
function ShipCrew.held(self: any, at: { [string]: number })
	table.clear(self.away)
	for id in at do
		local post = Muster.post(self.hull, id)
		local best, far = nil :: number?, math.huge
		for i, p in post and self.places or {} do
			local d = (p.x - post.x) ^ 2 + (p.z - post.z) ^ 2
			if p.post == id and d < far then
				best, far = i, d
			end
		end
		if best then
			self.away[best] = true
		end
	end
end

-- The mate's call, written over the deck so it is read without sound.
function ShipCrew.shout(self: any)
	local on = nil
	for i = 1, self.hands do
		if not self.away[i] then
			on = self.parts[(i - 1) * #PIECES + 2]
			break
		end
	end
	if not on then
		return
	end
	if not self.call then
		local board = Instance.new("BillboardGui")
		board.Name, board.Size, board.StudsOffset, board.AlwaysOnTop = "Call", UDim2.fromOffset(160, 32), Vector3.new(0, 5, 0), true
		local label = UI.text("HudValue", "Brace!", { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Center, Parent = board })
		UI.halo(label)
		self.call = board
	end
	self.call.Adornee = on
	self.call.Parent = self.folder
	self.callAt = (self.callAt or 0) + 1
	local mine = self.callAt
	task.delay(CFG.Shout, function()
		if self.callAt == mine and self.call then
			self.call.Parent = nil
		end
	end)
end

function ShipCrew.destroy(self: any)
	self.callAt = nil
	if self.call then
		self.call:Destroy()
		self.call = nil
	end
	self.folder:Destroy()
end

return ShipCrew
