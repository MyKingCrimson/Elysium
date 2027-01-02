"""Builds install_flicker.lua: python3 build_install.py <folder with the scripts after the line> [out folder for the changed scripts]"""
import sys,os
here=os.path.dirname(os.path.abspath(__file__)); live=sys.argv[1]
S='StarterPlayer.StarterPlayerScripts.'
P=[]
def p(s,a,b): assert a and b; P.append((s,a,b)) # an empty text would be found for ever
F=S+'ForestLOD'
p(F,'A tree that streams out keeps its far shape standing.\n','A tree that streams out keeps its far shape standing.\n-- The model of a tree is always on the client, its parts come and go: only a tree with trunk and leaves counts as there (Entry.here), until then another shape stands in.\n')
p(F,'model: Model?, conn: RBXScriptConnection?,','model: Model?, here: boolean, conn: RBXScriptConnection?, left: RBXScriptConnection?,')
p(F,'model = nil, conn = nil, deep = false','model = nil, here = false, conn = nil, left = nil, deep = false')
p(F,'	if not e.model then return if not hasHorizon[e.name] or d <= CONFIG.horizon then 2 elseif d > CONFIG.crownOnly * (if e.level == 4 then CONFIG.overlap else 1) then 4 else 3 end\n','	-- there or not, every tree goes by the same distances: nothing changes at the moment its model comes or goes\n')
p(F,'''	if hasNear[e.name] and Quality.GetLevel() >= CONFIG.nearQuality and not past(near + e.jitter * 0.5, 1) then return 0 end
	return 1
''','''	if hasNear[e.name] and Quality.GetLevel() >= CONFIG.nearQuality and not past(near + e.jitter * 0.5, 1) then return 0 end
	return if e.here then 1 else 2 -- its own parts are not there yet, or gone again: it was bare ground here, and then a tree all at once
''')
p(F,'local function add(m: Instance)\n','''local function whole(m: Instance): boolean
	return m:FindFirstChild("Trunk") ~= nil and m:FindFirstChild("Leaves") ~= nil
end
local function add(m: Instance)
''')
p(F,'''	if e.conn then e.conn:Disconnect() end
	e.k[1] = nil :: any -- new parts''','''	if e.conn then e.conn:Disconnect() end
	if e.left then e.left:Disconnect() end
	e.k[1] = nil :: any -- new parts''')
p(F,'''	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
''','''	local was = e.here
	e.here = whole(m)
	if was and not e.here then settle(e) end
	e.left = m.ChildRemoved:Connect(function(p)
		if not e.here or e.model ~= m or (p.Name ~= "Trunk" and p.Name ~= "Leaves") or whole(m) then return end
		e.here = false
		if e.level == 1 or e.next == 1 then settle(e) end -- the stand-in is there in the same frame
	end)
	e.conn = m.ChildAdded:Connect(function(p) -- parts can stream in after their model
		if not e.here and whole(m) then e.here = true end -- the next round fades them in over the stand-in
''')
p(F,'''	if e.conn then e.conn:Disconnect() end
	e.model, e.conn, e.k[1] = nil, nil, nil :: any''','''	if e.conn then e.conn:Disconnect() end
	if e.left then e.left:Disconnect() end
	e.model, e.here, e.conn, e.left, e.k[1] = nil, false, nil, nil, nil :: any''')
p(F,'''local cursor = 0
RunService.Heartbeat''','''-- a shape drawn for the first time shows nothing until its mesh has been fetched: a whole kind of tree went away for a moment
task.spawn(function()
	pcall(function() game:GetService("ContentProvider"):PreloadAsync({ shapes, oldFar }) end)
end)

local cursor = 0
local last: Vector3? = nil -- where the camera was
RunService.Heartbeat''')
p(F,"""	while #incoming > 0 and os.clock() < stop do""","""	if last and (last - eye).Magnitude > 300 then -- a jump: the round below needs most of a second for all trees, those near are right at once
		for _, e in list do
			if (e.at - eye).Magnitude < 700 then settle(e) end
		end
	end
	last = eye
	while #incoming > 0 and os.clock() < stop do""")
M=S+'MeadowGround'
p(M,'	clear(cell)\n	if not on() then\n','''	local old = cell.meshes -- the land that lies there stays until the new one has been drawn for some frames: it was bare in between
	cell.meshes = {}
	if #old > 0 then task.delay(CFG.Over, clear, { meshes = old }) end
	if not on() then
''')
p(M,'	Full = 10, --','	Over = 0.25, -- seconds the old painting of a piece lies under the new one\n	Full = 10, --')
p(M,'local function clear(cell: Cell)','local function clear(cell: any)')
C=S+'CaveLook'
p(C,'every = 0.5, far = 260, near = 110, leave = 1.08, lowLevel = 3 } -- leave: what shows goes again a little further out than it came','every = 0.1, far = 260, near = 110, soft = 40, lowLevel = 3 } -- soft: studs over which they fade\nlocal bright: { [Light]: number } = setmetatable({}, { __mode = "k" }) :: any -- what each lamp gives when it is fully there')
p(C,'''			local show = (p.Position - eye).Magnitude - math.max(p.Size.X, p.Size.Z) / 2 < reach * (if p.LocalTransparencyModifier < 0.5 then CONFIG.leave else 1)
			if low and p:GetAttribute("Kind") == "Soft" then show = false end
			p.LocalTransparencyModifier = if show then 0 else 1
			local l = p:FindFirstChildOfClass("PointLight")
			if l then l.Enabled = show end
''','''			local off = (p.Position - eye).Magnitude - math.max(p.Size.X, p.Size.Z) / 2
			local k = math.clamp((reach - off) / CONFIG.soft, 0, 1)
			if low and p:GetAttribute("Kind") == "Soft" then k = 0 end
			if p.LocalTransparencyModifier ~= 1 - k then p.LocalTransparencyModifier = 1 - k end
			local l = p:FindFirstChildOfClass("PointLight")
			if l then
				if not bright[l] then bright[l] = l.Brightness end
				if l.Enabled ~= (k > 0) then l.Enabled = k > 0 end
				if k > 0 and l.Brightness ~= bright[l] * k then l.Brightness = bright[l] * k end
			end
''')
V=S+'MineView'
p(V,'	if k > 0.5 and own and not sea then','	if k > 0.9 and own and not sea then -- not back before 0.7: whoever stood halfway down a mouth saw the sea come and go')
p(V,'	elseif k <= 0.5 and sea then','	elseif k <= 0.7 and sea then')
text={}
for s,a,b in P:
    t=text.setdefault(s,open(os.path.join(live,s+'.lua'),encoding='utf-8').read())
    n=t.count(a); assert n==1,(s,n,a[:90])
    text[s]=t.replace(a,b)
def q(x):
    e='='
    while ']'+e+']' in x or x.endswith(']'+e): e+='='
    return '['+e+'[\n'+x+']'+e+']'
out=open(os.path.join(here,'install_head.lua')).read()
out=out.replace('--PLACES--\n',''.join('\t{ "%s", %s, %s },\n'%(s,q(a),q(b)) for s,a,b in P))
open(os.path.join(here,'install_flicker.lua'),'w').write(out)
if len(sys.argv)>2:
    os.makedirs(sys.argv[2],exist_ok=True)
    for s,t in text.items(): open(os.path.join(sys.argv[2],s+'.lua'),'w').write(t)
print(len(P),'places in',len(text),'scripts')
