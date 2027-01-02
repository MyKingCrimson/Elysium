--!strict
-- Purpose: forest trees change with distance: round leafy crowns near by, simpler ones further off, so a wood stays at 60 fps.
-- Dependencies: tag ForestClump; ReplicatedStorage.TreeShapes (new crowns, four levels), ReplicatedStorage.ForestFar (one far shape for every other tree), QualityService.
-- Public: none (LocalScript StarterPlayerScripts.ForestLOD, replaces the older one of that name). Tuning: Lighting.TreeNear, Lighting.TreeFar (studs).
-- Levels: 0 = finest crown (a local copy, only near and never on the two lowest graphics levels), 1 = the tree in the map, 2 = far, 3 = horizon, 4 = horizon without its trunk (thousands of parts saved, the trunk is a pixel or two there).
-- 5 = far groves: trees of one kind that stand together share one wide crown (Lighting.TreeGrove, studs; 0 = off).
-- 6 = nothing: from Lighting.TreeGone studs on (0 = off) the haze hides a grove whole. Without it every wood once visited stood there for good, thousands of parts behind the haze.
-- Two shapes are shown for a short cross-fade and the distances overlap, so nothing pops or flickers. A tree that streams out keeps its far shape standing.
local CollectionService, RunService, Lighting = game:GetService("CollectionService"), game:GetService("RunService"), game:GetService("Lighting")
local RS = game:GetService("ReplicatedStorage")
local Quality: any = require(RS:WaitForChild("QualityService"))
local CONFIG = { near = 95, far = 420, horizon = 1300, crownOnly = 2200, grove = 3000, gone = 5500, cell = 120, storey = 40, overlap = 0.88, fade = 0.7, jitter = 40, perFrame = 250, nearQuality = 2,
	farSteps = 5, -- a far crown fades in this many steps; near ones every frame
	keep = 300, -- parts of one shape kept for the next tree instead of being thrown away
	slice = 0.0015 } -- seconds per frame for trees that stream in
local shapes, oldFar = RS:WaitForChild("TreeShapes"), RS:WaitForChild("ForestFar")
local holder = Instance.new("Folder")
holder.Name, holder.Parent = "ForestFarLocal", workspace

type Grove = { at: Vector3, low: Vector3, high: Vector3, first: any }
type Entry = { grove: Grove?, name: string, at: Vector3, pivot: CFrame, scale: number, jitter: number, toFar: number, model: Model?, conn: RBXScriptConnection?, deep: boolean, k: { [number]: number }, sets: { [number]: { BasePart } }, level: number, next: number?, t: number }
local list: { Entry }, index: { [string]: Entry }, fading: { [Entry]: boolean } = {}, {}, {}
local groves: { [string]: Grove } = {}
local byModel: { [Instance]: Entry } = {} -- a clump that streams out is found without searching all 11,000 (from PR 77)

-- Parts go round: a tree that changes its shape hands the old parts on to the next tree (copying and destroying them made fast travel stutter).
local spare: { [BasePart]: { BasePart } }, from: { [BasePart]: BasePart } = {}, {}
local function take(tpl: BasePart): BasePart
	local pool = spare[tpl]
	local p = pool and table.remove(pool)
	if p then return p end
	local new = tpl:Clone()
	from[new] = tpl
	return new
end
local function give(p: BasePart)
	local tpl = from[p]
	local pool = spare[tpl]
	if not pool then pool = {} spare[tpl] = pool end
	if #pool < CONFIG.keep then
		p.Parent = nil
		table.insert(pool, p)
	else
		from[p] = nil
		p:Destroy()
	end
end

-- the parts of one level, made when first needed
local function set(e: Entry, level: number): { BasePart }
	local s = e.sets[level]
	if s then return s end
	s = {}
	if level == 6 then
		e.sets[level] = s
		return s
	end
	if level == 5 then -- only the first tree of a grove carries its crown
		local g, tpl = e.grove, shapes:FindFirstChild(e.name .. "_L3")
		local leaves = tpl and tpl:FindFirstChild("Leaves") :: BasePart?
		if g and g.first == e and leaves then
			local p = take(leaves)
			p.Size, p.CFrame = g.high - g.low, CFrame.new((g.low + g.high) / 2) * leaves.CFrame.Rotation
			table.insert(s, p)
		end
		e.sets[level] = s
		return s
	end
	local function put(tpl: BasePart?)
		if not tpl then return end
		local p = take(tpl)
		p.Size, p.CFrame = tpl.Size * e.scale, e.pivot * CFrame.new(tpl.Position * e.scale) * tpl.CFrame.Rotation
		table.insert(s, p)
	end
	local pick = shapes:FindFirstChild(string.format("%s_L%d", e.name, math.min(level, 3)))
	if pick then
		for _, p in pick:GetChildren() do if level < 4 or p.Name ~= "Trunk" then put(p :: BasePart) end end
	elseif level >= 2 then
		put(oldFar:FindFirstChild(e.name) :: BasePart?)
	end
	e.sets[level] = s
	return s
end
local function show(e: Entry, level: number, k: number) -- k = 0 gone .. 1 fully there
	if level >= 2 then k = math.ceil(k * CONFIG.farSteps) / CONFIG.farSteps end
	if (e.k[level] or (if level == 1 then -1 else 0)) == k then return end -- nothing to write
	e.k[level] = k
	if level == 1 then
		local m = e.model
		if m then
			for _, p in if e.deep then m:GetDescendants() else m:GetChildren() do
				if p:IsA("BasePart") then p.LocalTransparencyModifier = 1 - k end
			end
		end
		return
	end
	if k <= 0 then
		local s = e.sets[level]
		if s then
			for _, p in s do give(p) end
			e.sets[level] = nil :: any
		end
		return
	end
	for _, p in set(e, level) do
		p.LocalTransparencyModifier = 1 - k
		if p.Parent == nil then p.Parent = holder end
	end
end
-- the new shape is fully there before the old one leaves, so a crown is never see-through
local function apply(e: Entry)
	if e.next then
		show(e, e.next, math.clamp(e.t * 2, 0, 1))
		show(e, e.level, 1 - math.clamp(e.t * 2 - 1, 0, 1))
	else
		for l = 0, 6 do if l ~= e.level then show(e, l, 0) end end
		show(e, e.level, 1)
	end
end
-- with and without its trunk a tree keeps the same crown: only the trunk comes or goes
local function trunk(e: Entry, level: number): boolean
	local s = e.sets[e.level]
	if not s or e.level + level ~= 7 or math.abs(e.level - level) ~= 1 then return false end
	if level == 4 then
		for i = #s, 1, -1 do if s[i].Name == "Trunk" then give(table.remove(s, i) :: BasePart) end end
	else
		local tpl: any = shapes:FindFirstChild(e.name .. "_L3")
		for _, t in if tpl then tpl:GetChildren() else {} do
			if t.Name == "Trunk" then
				local p = take(t)
				p.Size, p.CFrame = t.Size * e.scale, e.pivot * CFrame.new(t.Position * e.scale) * t.CFrame.Rotation
				p.LocalTransparencyModifier = 0
				p.Parent = holder
				table.insert(s, p)
			end
		end
	end
	e.sets[e.level], e.sets[level] = nil :: any, s
	e.k[e.level], e.k[level] = 0, 1
	e.level = level
	return true
end
local hasNear, hasHorizon = {} :: { [string]: boolean }, {} :: { [string]: boolean }
for _, f in shapes:GetChildren() do
	local n, l = string.match(f.Name, "^(.+)_L(%d)$")
	if n and l == "0" then hasNear[n] = true elseif n and l == "3" then hasHorizon[n] = true end
end
local setting: { [string]: number? } = {}
for _, n in { "TreeGrove", "TreeGone", "TreeNear", "TreeFar" } do
	local function read() setting[n] = Lighting:GetAttribute(n) :: number? end
	Lighting:GetAttributeChangedSignal(n):Connect(read)
	read()
end
local function want(e: Entry, d: number): number
	local g = e.grove
	local edge: number = setting.TreeGrove or CONFIG.grove
	if g and edge > 0 then -- measured to the grove, so all its trees change together
		local cam = workspace.CurrentCamera
		local away = if cam then (cam.CFrame.Position - g.at).Magnitude else 0
		local gone: number = setting.TreeGone or CONFIG.gone
		if gone > edge and away > gone * (if e.level == 6 then 0.95 else 1) then return 6 end
		if away > edge * (if e.level >= 5 then CONFIG.overlap else 1) then return 5 end
	end
	if not e.model then return if not hasHorizon[e.name] or d <= CONFIG.horizon then 2 elseif d > CONFIG.crownOnly * (if e.level == 4 then CONFIG.overlap else 1) then 4 else 3 end
	local near: number = setting.TreeNear or CONFIG.near
	local far: number = if e.toFar ~= CONFIG.far then e.toFar else setting.TreeFar or CONFIG.far
	-- edge of a level; once a tree is on the far side of it, it comes back a little later
	local function past(edge: number, l: number): boolean
		return d > (edge - e.jitter) * (if e.level >= l then CONFIG.overlap else 1)
	end
	if hasHorizon[e.name] and past(CONFIG.crownOnly, 4) then return 4 end
	if hasHorizon[e.name] and past(CONFIG.horizon, 3) then return 3 end
	if past(far, 2) then return 2 end
	if hasNear[e.name] and Quality.GetLevel() >= CONFIG.nearQuality and not past(near + e.jitter * 0.5, 1) then return 0 end
	return 1
end

local function entry(name: string, pivot: CFrame, scale: number, farAt: any): Entry?
	local key = string.format("%s/%d/%d", name, math.round(pivot.X), math.round(pivot.Z))
	if index[key] then return index[key] end
	if not shapes:FindFirstChild(name .. "_L2") and not oldFar:FindFirstChild(name) then return nil end
	local j = (math.round(pivot.X) * 7 + math.round(pivot.Z) * 13) % (CONFIG.jitter + 1)
	local e: Entry = { grove = nil, name = name, at = pivot.Position, pivot = pivot, scale = scale, jitter = j, toFar = farAt or CONFIG.far, model = nil, conn = nil, deep = false, k = {}, sets = {}, level = 2, next = nil, t = 0 }
	index[key] = e
	local tpl = shapes:FindFirstChild(name .. "_L3")
	local leaves = tpl and tpl:FindFirstChild("Leaves") :: BasePart?
	if leaves then
		local cell = Vector3.new(CONFIG.cell, CONFIG.storey, CONFIG.cell)
		local c = pivot.Position / cell
		local kind = string.gsub(name, "%d+", "")
		local gkey = string.format("%s/%d/%d/%d", kind, math.floor(c.X), math.floor(c.Y), math.floor(c.Z))
		local mid, half = pivot * (leaves.Position * scale), leaves.Size * scale / 2
		local g = groves[gkey]
		if g then
			g.low, g.high = g.low:Min(mid - half), g.high:Max(mid + half)
			local shown = g.first.sets[5]
			if shown and shown[1] then shown[1].Size, shown[1].CFrame = g.high - g.low, CFrame.new((g.low + g.high) / 2) * shown[1].CFrame.Rotation end
		else
			g = { at = Vector3.new(math.floor(c.X) + 0.5, math.floor(c.Y) + 0.5, math.floor(c.Z) + 0.5) * cell, low = mid - half, high = mid + half, first = e }
			groves[gkey] = g
		end
		e.grove = g
	end
	table.insert(list, e)
	return e
end
local function settle(e: Entry) -- at once, without a fade
	local cam = workspace.CurrentCamera
	fading[e] = nil
	e.next, e.t = nil, 0
	e.level = if cam then want(e, (cam.CFrame.Position - e.at).Magnitude) else 2
	apply(e)
end
local function add(m: Instance)
	if not m:IsA("Model") or not m:IsDescendantOf(workspace) then return end
	local known = #list
	local e = entry(m:GetAttribute("FarName") :: any or m.Name, m:GetPivot(), m:GetScale(), m:GetAttribute("FarAt"))
	if not e then return end
	if e.model then byModel[e.model] = nil end
	if e.conn then e.conn:Disconnect() end
	e.k[1] = nil :: any -- new parts: write them whatever was written before
	byModel[m] = e
	e.model, e.deep = m, m:GetAttribute("FarName") ~= nil -- a landmark hides its chest too, or it hangs in the air far away
	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
		if e.deep then
			task.defer(function() if e.model == m then e.k[1] = nil :: any apply(e) end end)
		elseif p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1 - math.max(0, e.k[1] or (if e.level == 1 then 1 else 0))
		end
	end)
	if #list > known then settle(e) else apply(e) end
end
local marks = RS:FindFirstChild("ForestLandmarks")
if marks then
	for _, v: any in marks:GetChildren() do
		local e = entry(v:GetAttribute("FarName"), v.Value, 1, v:GetAttribute("FarAt"))
		if e then apply(e) end
	end
end
local incoming: { Instance } = {} -- a wood can arrive in one frame: it is taken in over the next ones, its far shapes stand until then
CollectionService:GetInstanceAddedSignal("ForestClump"):Connect(function(m) table.insert(incoming, m) end)
CollectionService:GetInstanceRemovedSignal("ForestClump"):Connect(function(m)
	local e = byModel[m]
	if not e then return end
	byModel[m] = nil
	if e.conn then e.conn:Disconnect() end
	e.model, e.conn, e.k[1] = nil, nil, nil :: any
	settle(e)
end)
for _, m in CollectionService:GetTagged("ForestClump") do add(m) end

local cursor = 0
RunService.Heartbeat:Connect(function(dt)
	local cam = workspace.CurrentCamera
	if not cam or #list == 0 then return end
	local eye = cam.CFrame.Position
	local stop = os.clock() + CONFIG.slice
	while #incoming > 0 and os.clock() < stop do add(table.remove(incoming) :: Instance) end
	for _ = 1, math.min(CONFIG.perFrame, #list) do
		cursor = cursor % #list + 1
		local e = list[cursor]
		if not e.next then
			local l = want(e, (e.at - eye).Magnitude)
			if l ~= e.level and not trunk(e, l) then e.next, e.t = l, 0 fading[e] = true end
		end
	end
	for e in fading do
		e.t = math.min(1, e.t + dt / CONFIG.fade)
		if e.t >= 1 then
			local was = e.level
			e.level, e.next, e.t = e.next :: number, nil, 0
			fading[e] = nil
			show(e, was, 0)
			show(e, e.level, 1)
		else
			apply(e)
		end
	end
end)

-- Fine parts of grown towns (tag GrownFine: the ribs of Arrendell's pod houses, the ropes of its bridges). High and normal graphics keep them all;
-- on the two lowest graphics levels they rest beyond FINE.far, which takes about a third of the city's triangles away on weak machines.
local FINE = { far = 260, soft = 60, lowQuality = 1, perFrame = 60 }
local fine: { BasePart }, place: { [Instance]: number } = {}, {}
local function fineAdd(p: Instance)
	if not p:IsA("BasePart") or place[p] or not p:IsDescendantOf(workspace) then return end
	table.insert(fine, p)
	place[p] = #fine
end
local function fineGone(p: Instance)
	local i = place[p]
	if not i then return end
	local last = fine[#fine]
	fine[i], place[last] = last, i
	fine[#fine], place[p] = nil :: any, nil :: any
end
CollectionService:GetInstanceAddedSignal("GrownFine"):Connect(fineAdd)
CollectionService:GetInstanceRemovedSignal("GrownFine"):Connect(fineGone)
for _, p in CollectionService:GetTagged("GrownFine") do fineAdd(p) end
local fineCursor, resting = 0, false
RunService.Heartbeat:Connect(function()
	local cam = workspace.CurrentCamera
	if not cam or #fine == 0 then return end
	local low = Quality.GetLevel() <= FINE.lowQuality
	if not low and not resting then return end
	if not low then
		for _, p in fine do p.LocalTransparencyModifier = 0 end
		resting = false
		return
	end
	resting = true
	local eye = cam.CFrame.Position
	for _ = 1, math.min(FINE.perFrame, #fine) do
		fineCursor = fineCursor % #fine + 1
		local p = fine[fineCursor]
		p.LocalTransparencyModifier = math.clamp(((p.Position - eye).Magnitude - FINE.far) / FINE.soft, 0, 1)
	end
end)
