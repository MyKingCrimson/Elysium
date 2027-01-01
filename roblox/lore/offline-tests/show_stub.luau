-- What LifeShow needs beyond the creator's stand-ins: a clock, tags, pivots and an emitter that counts
NOW, FRAME, EMITTED, TAGS = 0, nil, {}, {}
rawset(workspace, "GetServerTimeNow", function() return NOW end)
rawset(workspace, "Raycast", function() return nil end)
local run, tags = game:GetService("RunService"), game:GetService("CollectionService")
rawset(run, "PreRender", { Connect = function(_, fn) FRAME = fn end })
rawset(tags, "GetTagged", function(_, tag) return TAGS[tag] or {} end)
local heard = {}
rawset(tags, "GetInstanceAddedSignal", function(_, tag) return { Connect = function(_, fn) heard[tag] = heard[tag] or {} table.insert(heard[tag], fn) end } end)
function TAGGED(tag, inst)
	TAGS[tag] = TAGS[tag] or {}
	table.insert(TAGS[tag], inst)
	for _, fn in ipairs(heard[tag] or {}) do fn(inst) end
end
rawset(game:GetService("Players"), "GetPlayers", function() return {} end)
local meta = getmetatable(workspace)
local plain = meta.__index
meta.__index = function(self, k)
	if k == "HasTag" then return function(m, tag) return table.find(TAGS[tag] or {}, m) ~= nil end end
	if k == "GetPivot" then return function(m) return (m.PrimaryPart or m).CFrame end end
	if k == "PivotTo" then return function(m, to) (m.PrimaryPart or m).CFrame = to end end
	if k == "WorldToViewportPoint" then return function() return Vector3.zero, SEEN == true end end
	if k == "Emit" then return function(e, n) EMITTED[e.Parent.Name] = (EMITTED[e.Parent.Name] or 0) + n end end
	return plain(self, k)
end
MODS.QualityService = function() return { GetLevel = function() return 3 end } end
os = { clock = function() return NOW end, time = os.time, date = os.date }
local lua = debug
debug = { profilebegin = function() end, profileend = function() end, traceback = lua.traceback, info = lua.info }
