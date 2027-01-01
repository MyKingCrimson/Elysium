--!strict
-- Purpose: the one reusable pool for instances that are made and thrown away often (effect parts, emitters, UI rows).
-- Dependencies: none.
-- Public: ObjectPool.new(make, cap?) -> pool; pool:take(), pool:give(inst), pool:fill(count), pool:size(), pool:destroy().

local ObjectPool = {}
ObjectPool.__index = ObjectPool

export type Pool = typeof(setmetatable({} :: { _make: () -> Instance, _free: { Instance }, _cap: number }, ObjectPool))

local DEFAULT_CAP = 64

-- make() builds one fresh instance. cap is the most spare instances kept;
-- anything given back beyond it is destroyed, so a burst cannot grow the pool for good.
function ObjectPool.new(make: () -> Instance, cap: number?): Pool
	return setmetatable({ _make = make, _free = {}, _cap = cap or DEFAULT_CAP }, ObjectPool)
end

function ObjectPool.take(self: Pool): Instance
	return table.remove(self._free) or self._make()
end

-- Unparents the instance and keeps it for the next take.
function ObjectPool.give(self: Pool, inst: Instance)
	inst.Parent = nil
	if #self._free >= self._cap then
		inst:Destroy()
		return
	end
	table.insert(self._free, inst)
end

-- Makes spare instances ahead of time, up to the cap.
function ObjectPool.fill(self: Pool, count: number)
	for _ = 1, math.min(count, self._cap - #self._free) do
		table.insert(self._free, self._make())
	end
end

function ObjectPool.size(self: Pool): number
	return #self._free
end

function ObjectPool.destroy(self: Pool)
	for _, inst in self._free do
		inst:Destroy()
	end
	table.clear(self._free)
end

return ObjectPool
