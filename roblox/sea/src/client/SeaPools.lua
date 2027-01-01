--!strict
-- Purpose: still water left behind in the hollows of the tidal beaches while the sea is out.
-- Dependencies: SeaPoolData, SeaConfig.Pools, Sea, SeaFar.colour (the same light as the flat sea). Client only.
-- Public: new(folder, tones, params) -> pools; pools:step(dt, surface, eye, now), pools:destroy(). A hollow the map has not built stays empty: the ground is asked first.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local shared = ReplicatedStorage :: any
local Config = require(shared:WaitForChild("SeaConfig"))
local Data = require(shared:WaitForChild("SeaPoolData"))
local Sea = require(shared:WaitForChild("Sea"))
local SeaFar = require(shared:WaitForChild("SeaFar"))
local POOLS = Config.Pools

type Pool = { at: any, parts: { Part }?, tile: any }

local SeaPools = {}
SeaPools.__index = SeaPools

function SeaPools.new(folder: Instance, tones: any, params: RaycastParams): any
	local list: { Pool } = {}
	for i, at in Data do
		list[i] = { at = at, parts = nil, tile = nil }
	end
	return setmetatable({ folder = folder, tones = tones, params = params, list = list, turn = 0, due = 0 }, SeaPools)
end

local function lay(self: any, pool: Pool)
	local parts = {}
	for i, box in pool.at.boxes do
		local p = Instance.new("Part")
		p.Name = "Pool"
		p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
		p.Material = Enum.Material.SmoothPlastic
		p.Reflectance, p.Transparency = POOLS.Shine, POOLS.Clear
		p.Size = Vector3.new(box[3], POOLS.Thick, box[4])
		p.CFrame = CFrame.new(box[1], pool.at.y - POOLS.Under - POOLS.Thick / 2, box[2])
		p.Parent = self.folder
		parts[i] = p
	end
	local tone = self.tones[Sea.region(pool.at.x, pool.at.z)]
	local function mix(c: number): number
		return tone.mid[c] + (tone.shallow[c] - tone.mid[c]) * POOLS.Pale
	end
	pool.parts, pool.tile = parts, { x = pool.at.x, z = pool.at.z, r = mix(1), g = mix(2), b = mix(3) }
end

local function drain(pool: Pool)
	for _, p in pool.parts or {} do
		p:Destroy()
	end
	pool.parts = nil
end

-- True when the sea has left the hollow and the ground there really is one.
local function holds(self: any, pool: Pool, eye: Vector3, now: number): boolean
	local at = pool.at
	if (Vector3.new(at.x, at.y, at.z) - eye).Magnitude > POOLS.Range or Sea.level(at.x, at.z, now) > at.y + POOLS.Over then
		return false
	end
	local hit = workspace:Raycast(Vector3.new(at.x, at.y + 30, at.z), Vector3.new(0, -60, 0), self.params)
	return hit ~= nil and math.abs(hit.Position.Y - (at.y - at.deep)) < POOLS.Match
end

-- A few pools a frame: each is looked at once in POOLS.Every seconds.
function SeaPools.step(self: any, dt: number, surface: any, eye: Vector3, now: number)
	local list: { Pool } = self.list
	self.due = math.min(self.due + dt * #list / POOLS.Every, #list)
	while self.due >= 1 do
		self.due -= 1
		self.turn = self.turn % #list + 1
		local pool = list[self.turn]
		if not holds(self, pool, eye, now) then
			drain(pool)
			continue
		end
		if not pool.parts then
			lay(self, pool)
		end
		if pool.tile then
			local colour = Color3.new(SeaFar.colour(pool.tile, pool.at.y, surface.air, surface.eye))
			for _, p in pool.parts or {} do
				p.Color = colour
			end
		end
	end
end

function SeaPools.destroy(self: any)
	for _, pool in self.list do
		drain(pool)
	end
end

return SeaPools
