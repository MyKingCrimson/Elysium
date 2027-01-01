S='/tmp/pt1/StarterPlayer.StarterPlayerScripts.ForestLOD.lua'
s=open(S).read()
def r(a,b):
    global s
    assert s.count(a)==1,(s.count(a),a[:80]); s=s.replace(a,b)
r('crownOnly = 3000, grove = 3800, cell = 120, storey = 40, overlap = 0.88, fade = 0.7, jitter = 40, perFrame = 250, nearQuality = 2 }',
  'crownOnly = 3000, grove = 3800, cell = 120, storey = 40, overlap = 0.88, fade = 0.7, jitter = 40, perFrame = 250, nearQuality = 2,\n\tfarSteps = 5, -- a far crown fades in this many steps; near ones every frame\n\tkeep = 300, -- parts of one shape kept for the next tree instead of being thrown away\n\tslice = 0.0015 } -- seconds per frame for trees that stream in')
r('model: Model?, deep: boolean, sets:','model: Model?, conn: RBXScriptConnection?, deep: boolean, k: { [number]: number }, sets:')
r('model = nil, deep = false, sets = {}','model = nil, conn = nil, deep = false, k = {}, sets = {}')
r('''-- the parts of one level, made when first needed
''','''-- Parts go round: a tree that changes its shape hands the old parts on to the next tree (copying and destroying them made fast travel stutter).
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
''')
r('local p = leaves:Clone()','local p = take(leaves)')
r('local p = tpl:Clone()','local p = take(tpl)')
r('''local function show(e: Entry, level: number, k: number) -- k = 0 gone .. 1 fully there
	if level == 1 then
''','''local function show(e: Entry, level: number, k: number) -- k = 0 gone .. 1 fully there
	if level >= 2 then k = math.ceil(k * CONFIG.farSteps) / CONFIG.farSteps end
	if (e.k[level] or (if level == 1 then -1 else 0)) == k then return end -- nothing to write
	e.k[level] = k
	if level == 1 then
''')
r('for _, p in s do p:Destroy() end','for _, p in s do give(p) end')
r('''local hasNear, hasHorizon =''','''-- with and without its trunk a tree keeps the same crown: only the trunk comes or goes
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
local hasNear, hasHorizon =''')
# want: cached settings and eye
r('''local function want(e: Entry, d: number): number
	local g = e.grove
	local edge: number = (Lighting:GetAttribute("TreeGrove") :: number?) or CONFIG.grove
''','''local setting: { [string]: number? } = {}
for _, n in { "TreeGrove", "TreeNear", "TreeFar" } do
	local function read() setting[n] = Lighting:GetAttribute(n) :: number? end
	Lighting:GetAttributeChangedSignal(n):Connect(read)
	read()
end
local function want(e: Entry, d: number): number
	local g = e.grove
	local edge: number = setting.TreeGrove or CONFIG.grove
''')
r('(Lighting:GetAttribute("TreeNear") :: number?) or','setting.TreeNear or')
r('(Lighting:GetAttribute("TreeFar") :: number?) or','setting.TreeFar or')
r('''	if e.model then byModel[e.model] = nil end
''','''	if e.model then byModel[e.model] = nil end
	if e.conn then e.conn:Disconnect() end
	e.k[1] = nil :: any -- new parts: write them whatever was written before
''')
r('''	m.ChildAdded:Connect(function() task.defer(function() if e.model == m then apply(e) end end) end) -- parts can stream in after their model
''','''	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
		if e.deep then
			task.defer(function() if e.model == m then e.k[1] = nil :: any apply(e) end end)
		elseif p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1 - math.max(0, e.k[1] or (if e.level == 1 then 1 else 0))
		end
	end)
''')
r('''GetInstanceAddedSignal("ForestClump"):Connect(function(m) task.defer(add, m) end)''','''GetInstanceAddedSignal("ForestClump"):Connect(function(m) table.insert(incoming, m) end)''')
r('''CollectionService:GetInstanceAddedSignal("ForestClump")''','''local incoming: { Instance } = {} -- a wood can arrive in one frame: it is taken in over the next ones, its far shapes stand until then
CollectionService:GetInstanceAddedSignal("ForestClump")''')
r('''	byModel[m] = nil
	e.model = nil
''','''	byModel[m] = nil
	if e.conn then e.conn:Disconnect() end
	e.model, e.conn, e.k[1] = nil, nil, nil :: any
''')
r('''	local eye = cam.CFrame.Position
	for _ = 1, math.min(CONFIG.perFrame, #list) do''','''	local eye = cam.CFrame.Position
	local stop = os.clock() + CONFIG.slice
	while #incoming > 0 and os.clock() < stop do add(table.remove(incoming) :: Instance) end
	for _ = 1, math.min(CONFIG.perFrame, #list) do''')
r('''			if l ~= e.level then e.next''','''			if l ~= e.level and not trunk(e, l) then e.next''')
open('/tmp/fix/out/StarterPlayer.StarterPlayerScripts.ForestLOD.lua','w').write(s)
