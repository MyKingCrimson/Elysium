-- What the places need before the creatures begin: a map with two markers, the clock, the hooks of the pack, prompts.
do local real = math math = setmetatable({ random = function(a, b) if a or not CHANCE then return if b then real.random(a, b) elseif a then real.random(a) else real.random() end return CHANCE end }, { __index = real }) end
NIGHT, CLOCK_NOW, BAGS, STANDING, PACK, NOTICES = {}, 12, {}, {}, {}, {}
CACHE.WorldTime = { on = function(_, f) table.insert(NIGHT, f) end, clock = function() return CLOCK_NOW end }
CACHE.LootService = { spawn = function(at, items, name) table.insert(BAGS, { at = at, items = items, name = name }) end }
CACHE.ReputationService = { add = function(_, who, n) STANDING[who] = (STANDING[who] or 0) + n end }
services.ReplicatedStorage.GetAttribute = function() return true end
SIGNALS.Triggered = true
function I.ClearAllChildren(o) for _, k in table.clone(o.kids) do k:Destroy() end end
Random = { new = function() return { NextNumber = function(_, a, b) return (a + b) / 2 end } end }
Enum = Enum or {}
for _, n in { "RaycastFilterType", "Material" } do pcall(function() if not Enum[n] then Enum[n] = setmetatable({}, { __index = function(_, k) return k end }) end end) end
MODS.LootService, MODS.ReputationService = true, true
do
	local map = new("Folder", "ElysiumMap", workspace)
	local places = new("Folder", "Locations", map)
	new("Part", "amaria.back", places, { CFrame = CFrame.new(1000, 0, 0) })
	new("Part", "amaria.seen", places, { CFrame = CFrame.new(3000, 0, 0) })
	new("Part", "amaria.inquisition", places, { CFrame = CFrame.new(5000, 0, 0) })
	I.GetPivot = function(o) return if o.ClassName == "Part" then o.CFrame else o:FindFirstChild("HumanoidRootPart").CFrame end
	new("Part", "amaria.back.room", places, { CFrame = CFrame.new(1012, 0, 0) })
	local signs = new("Folder", "AmariaSigns", ss) -- what has changed inside the house: a stand-in that can be copied and set down
	for _, id in { "Back", "Held" } do
		local set = new("Part", id, signs)
		set.Clone = function() local copy = new("Part", "Set" .. id, nil) copy.PivotTo = function(o, at) o.CFrame = at end return copy end
	end
	local remote = new("RemoteEvent", "InventoryRemote", rs)
	I.FireClient = function(_, _, _, text) table.insert(NOTICES, text) end
	new("BindableFunction", "TakeItem", ss).OnInvoke = function(_, id, n) local had = math.min(PACK[id] or 0, n) PACK[id] = (PACK[id] or 0) - had return had end
end
