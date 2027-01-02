--!strict
-- Purpose: one joined body for everything that travels with a ship. Its root is moved once a frame; what hangs on it rides along, and a piece costs something only when it moves on the deck itself.
-- Dependencies: none. Client only. The root is anchored and every piece hangs on it, so physics has nothing to do; nothing here may ever be moved by its own CFrame: that would take the whole body along.
-- Public: ShipBody.new(name, parent?) -> body { root }; body:add(part, at, moves?, on?), body:limb(name, at) -> part, body:put(part, at, near?) -> moved, body:drop(part), body:move(cf), body:destroy(); ShipBody.weld(part, to, at); ShipBody.writes (places written since the start).

local CFG = {
	Drive = "C0", -- how a piece that moves by itself is moved: "C0", or "Transform" (then seen one frame later)
	Least = 0.004, Turn = 0.0022, -- the smallest change that is written: studs, and how far the tip of an axis of length 1 has to go
}

local ShipBody = {}
ShipBody.__index = ShipBody
ShipBody.writes = 0
ShipBody.CFG = CFG

local function plain(name: string): Part
	local p = Instance.new("Part")
	p.Name, p.Size, p.Transparency = name, Vector3.one * 0.05, 1
	p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow, p.Massless = false, false, false, false, true
	return p
end

local function joint(part: BasePart, to: BasePart, at: CFrame, moves: boolean?): JointInstance
	local j = Instance.new(if moves then "Motor6D" else "Weld") :: JointInstance
	j.Name, j.C0, j.Part0, j.Part1 = "Rides", at, to, part
	j.Parent = part
	-- last: a piece without a joint would fall out of the world
	part.Massless, part.Anchored = true, false
	return j
end

-- A piece that only ever goes where another piece goes: hair on a head, a shoe on a foot. at: its place seen from that piece.
function ShipBody.weld(part: BasePart, to: BasePart, at: CFrame)
	local old = part:FindFirstChild("Rides") :: JointInstance?
	if old then
		old:Destroy()
	end
	joint(part, to, at)
end

function ShipBody.new(name: string, parent: Instance?): any
	local root = plain(name)
	root.Anchored = true
	root.Parent = parent
	return setmetatable({ root = root, joints = {} :: { [BasePart]: JointInstance }, places = {} :: { [BasePart]: CFrame } }, ShipBody)
end

-- at: in the space of the ship. moves: it will be put elsewhere time and again. on: the limb that carries it (limbs stand at the ship's own origin while they rest).
function ShipBody.add(self: any, part: BasePart, at: CFrame, moves: boolean?, on: BasePart?)
	self:drop(part)
	self.joints[part] = joint(part, on or self.root, at, moves)
	self.places[part] = at
	ShipBody.writes += 1
end

-- Something unseen that carries others: the mast with all its yards falls by moving this one thing.
function ShipBody.limb(self: any, name: string, at: CFrame?): BasePart
	local p = plain(name)
	self:add(p, at or CFrame.identity, true)
	p.Parent = self.root.Parent
	return p
end

-- near: the smallest change worth a write, in studs (a far hand may be a little late). True when it was written.
function ShipBody.put(self: any, part: BasePart, at: CFrame, near: number?): boolean
	local was: CFrame? = self.places[part]
	if not was then
		return false
	end
	local least = near or CFG.Least
	if (at.Position - was.Position).Magnitude < least then
		local turn = if near then math.max(near * 0.7, CFG.Turn) else CFG.Turn
		if (at.XVector - was.XVector).Magnitude < turn and (at.YVector - was.YVector).Magnitude < turn then
			return false
		end
	end
	local j = self.joints[part]
	if CFG.Drive == "Transform" and j:IsA("Motor6D") then
		j.Transform = j.C0:Inverse() * at
	else
		j.C0 = at
	end
	self.places[part] = at
	ShipBody.writes += 1
	return true
end

function ShipBody.drop(self: any, part: BasePart)
	local j = self.joints[part]
	if j then
		part.Anchored = true -- first: see joint()
		j:Destroy()
		self.joints[part], self.places[part] = nil, nil
	end
end

function ShipBody.move(self: any, cf: CFrame)
	self.root.CFrame = cf
	ShipBody.writes += 1
end

function ShipBody.destroy(self: any)
	table.clear(self.joints)
	table.clear(self.places)
	self.root:Destroy()
end

return ShipBody
