--!strict
-- Purpose: the bright soft heart of what shines below: a glow laid on the water at the very spot where the eye looks through it at a jellyfish or a coral.
-- The water's own grid is far too coarse for a thing of five studs; this is one small picture each, and it lights nothing.
-- Dependencies: SeaConfig.Heart, Sea.open, SeaClear.seen, the glow SeaPaint paints. Client only.
-- Public: new(folder, picture, level) -> hearts; hearts:step(surface, eye, lists, now), hearts:destroy()

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local SeaClear = require(shared:WaitForChild("SeaClear"))
local Sea = require(shared:WaitForChild("Sea"))
local HEART, CLEAR = Config.Heart, Config.Clear

type Glow = { at: Attachment, gui: BillboardGui, soft: ImageLabel, core: ImageLabel, colour: Color3? }

local SeaHeart = {}
SeaHeart.__index = SeaHeart

local function label(gui: BillboardGui, picture: Content, share: number): ImageLabel
	local l = Instance.new("ImageLabel")
	l.BackgroundTransparency = 1
	l.AnchorPoint, l.Position, l.Size = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5), UDim2.fromScale(share, share)
	l.ImageContent = picture
	l.Parent = gui
	return l
end

function SeaHeart.new(folder: Instance, picture: Content, level: number): any
	local holder = Instance.new("Part")
	holder.Name = "Hearts"
	holder.Size, holder.Transparency = Vector3.one, 1
	holder.Anchored, holder.CanCollide, holder.CanTouch, holder.CanQuery, holder.CastShadow = true, false, false, false, false
	local glows: { Glow } = {}
	for i = 1, HEART.Count[level + 1] do
		local at = Instance.new("Attachment")
		at.Parent = holder
		local gui = Instance.new("BillboardGui")
		gui.LightInfluence, gui.Enabled = 0, false
		local soft, core = label(gui, picture, 1), label(gui, picture, HEART.Core)
		core.ZIndex = 2
		gui.Parent = at
		glows[i] = { at = at, gui = gui, soft = soft, core = core, colour = nil }
	end
	holder.Parent = folder
	return setmetatable({ holder = holder, glows = glows }, SeaHeart)
end

local function ease(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

-- 0 where a hull lies between the eye and the water, 1 a little beside it.
local function besideShips(ships: { any }?, x: number, z: number, half: number): number
	local free = 1
	for _, ship in ships or {} do
		local s, c = math.sin(ship.yaw), math.cos(ship.yaw)
		local dx, dz = x - ship.x, z - ship.z
		local along, side = (dx * s + dz * c) / (ship.length / 2 + half), (dx * c - dz * s) / (ship.beam / 2 + half)
		free = math.min(free, ease((along ^ 4 + side * side - 1) / HEART.Beside))
	end
	return free
end

-- lists = by owner: { x, y, z, radius, colour: Color3, strength, core: boolean? } each. The first come are shown.
function SeaHeart.step(self: any, surface: any, eye: Vector3, lists: { [any]: { any } }, now: number)
	local still, night, grey, open = surface.still, surface.night, surface.air.grey, if next(lists) then Sea.open(eye.X, eye.Z, now) else 0
	local glows: { Glow } = self.glows
	local used = 0
	for _, list in lists do
		for i, s in list do
			if used == #glows then
				break
			end
			local to = Vector3.new(s.x, s.y, s.z) - eye
			local far = to.Magnitude
			local steep = -to.Y / far -- how steeply the eye looks down on it
			if steep <= CLEAR.Flat or eye.Y <= still or s.y >= still or far > HEART.Range then
				continue
			end
			local share = (eye.Y - still) / (eye.Y - s.y) -- of the way to it, where the line of sight meets the water
			local seen = ease((steep - CLEAR.Flat) / (CLEAR.Steep - CLEAR.Flat)) * SeaClear.seen(still - s.y, "light", night, grey, open) * (HEART.Day + (1 - HEART.Day) * night) * ease((HEART.Range - far) / HEART.Fade)
			local size = s.radius * 2 * share * (1 + HEART.Pulse * math.sin(now * HEART.Beat + i * 2))
			local power = seen * s.strength * besideShips(surface.ships, eye.X + to.X * share, eye.Z + to.Z * share, size / 2)
			if power < 0.02 then
				continue
			end
			used += 1
			local g = glows[used]
			-- it stands upright before the eye: drawn nearer by so much that its lower edge stays out of the water, and smaller by as much
			local reach = far * share
			local pull = math.min(size / 2 * math.sqrt(1 - steep * steep) / steep + HEART.Lift, reach * HEART.Pull)
			size *= (reach - pull) / reach
			g.at.WorldPosition = eye + to * ((reach - pull) / far)
			g.gui.Size = UDim2.fromScale(size, size) -- studs
			if g.colour ~= s.colour then
				g.colour = s.colour
				g.soft.ImageColor3 = s.colour
				g.core.ImageColor3 = s.colour:Lerp(Color3.new(1, 1, 1), HEART.Pale)
			end
			g.soft.ImageTransparency = 1 - HEART.Soft * power
			g.core.ImageTransparency = if s.core then 1 - HEART.Bright * power else 1
			g.gui.Enabled = true
		end
	end
	for i = used + 1, #glows do
		if glows[i].gui.Enabled then
			glows[i].gui.Enabled = false
		end
	end
end

function SeaHeart.destroy(self: any)
	self.holder:Destroy()
	table.clear(self.glows)
end

return SeaHeart
