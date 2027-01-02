"""Builds install_flicker_2.lua: python3 build_install.py <folder with the scripts after the line> [out folder for the changed scripts]"""
import sys,os
here=os.path.dirname(os.path.abspath(__file__)); live=sys.argv[1]
S='StarterPlayer.StarterPlayerScripts.'
P=[]
def p(s,a,b): assert a and b; P.append((s,a,b)) # an empty text would be found for ever

L='ReplicatedStorage.LensFX'
p(L,'local used = 1 -- the light the eye is used to\n','local used = 1 -- the light the eye is used to\nlocal seen = 1 -- the light there is, drawn out over CFG.Eye.Ease\n')
p(L,'		ToLight = 1.5, -- seconds to get used to more light\n','		ToLight = 1.5, -- seconds to get used to more light\n		Ease = 0.6, -- seconds: the open sky is counted with five rays, so the light itself goes in steps of a fifth and the whole screen jumped with each\n')
p(L,'''	local light = lightNow(directions)
	local time =''','''	seen += (lightNow(directions) - seen) * math.min(1, dt / CFG.Eye.Ease)
	local light = seen
	local time =''')

W='ReplicatedStorage.WaterSystem'
p(W,'''	mp.Reflectance = if opts.name == "WineRiver" then 0.03 else 0.12
	mp.Parent = folder
''','''	mp.Reflectance = if opts.name == "WineRiver" then 0.03 else 0.12
	-- not in the world yet: manageRivers shows it once it has its colours
''')
p(W,'''			rm.hidden[sg.part] = true
			sg.part.LocalTransparencyModifier = 1
''','''			rm.hidden[sg.part] = true -- manageRivers hides them when this mesh is drawn
''')
p(W,'''	rm.hidden = { [p] = true }
	p.LocalTransparencyModifier = 1
''','''	rm.hidden = { [p] = true }
''')
p(W,'''			rm.hidden[s] = true
			s.LocalTransparencyModifier = 1
''','''			rm.hidden[s] = true
''')
p(W,'''		local old = riverMeshes
		riverMeshes = fresh
''','''		local old = riverMeshes
		for _, rm in ipairs(fresh) do -- the new water has its colours before anyone sees it
			if not rm.part.Parent then
				updateRibbon(rm, serverNow())
				rm.part.Parent = folder
			end
		end
		riverMeshes = fresh
		task.wait() -- and it is drawn before the old water, or the plain piece of the map under it, goes
		task.wait()
''')
p(W,'''		-- pieces hidden by an old mesh but not by a new one show again
		for _, rm in ipairs(fresh) do
''','''		-- pieces hidden by an old mesh but not by a new one show again
		for _, rm in ipairs(if riverMeshes == fresh then fresh else {}) do -- not when the water was stopped meanwhile
''')

T=S+'PaintedSurfaces'
p(T,'function(d) if on() then add(root, d) end end)','''function(d)
			if not on() then return end
			if #queue == 0 and d:IsA("BasePart") then paint(d, root) else add(root, d) end -- at once: it waited in a second line here, the last come first, and stood plain meanwhile
		end)''')

M=S+'MeadowGround'
p(M,'	Over = 0.25, -- seconds the old painting of a piece lies under the new one\n','	Over = 0.25, -- seconds the old painting of a piece lies under the new one\n	Soft = 0.8, -- seconds in which the first painting of a piece comes up over its plain ground\n')
p(M,'local function breathe()\n','''local function rise(done: { any }) -- the first painting of a piece: it stood there all at once
	local from = os.clock()
	local function step(): boolean
		local left = math.max(0, 1 - (os.clock() - from) / CFG.Soft)
		for _, m in done do m.part.LocalTransparencyModifier = left end
		return left > 0
	end
	if not step() then return end
	task.spawn(function()
		repeat task.wait() until not step()
	end)
end
local function breathe()
''')
p(M,'	for _, m in done do m.part.Parent = folder table.insert(cell.meshes, m) end\n','	if #old == 0 then rise(done) end\n	for _, m in done do m.part.Parent = folder table.insert(cell.meshes, m) end\n')

F=S+'ForestLOD'
p(F,'overlap = 0.88, fade = 0.7,','overlap = 0.88, fade = 1.2,')

R='ReplicatedStorage.Ships.ShipSpray'
p(R,'passed: number, laid: boolean,','passed: number, laid: boolean, missed: number,')
p(R,'passed = 0, laid = false,','passed = 0, laid = false, missed = 0,')
p(R,'	d.laid = water:sea(pose, render.at, dt)\n','''	if water:sea(pose, render.at, dt) then
		d.laid, d.missed = true, 0
	else -- one corner without fine sea is enough for a no: what is drawn stays for a moment, all of it went and came back at once
		d.missed += dt
		if d.missed > MISSES then
			d.laid = false
		end
	end
''')
p(R,'-- First half of a step: the sea by her planks.\n','local MISSES = 0.6 -- seconds the water round a ship stays as it was while the fine sea has no answer\n\n-- First half of a step: the sea by her planks.\n')
p(R,'''			return water:press(x, z, y)
		end
		writeSea(d)
''','''			return water:press(x, z, y)
		end
		if d.missed == 0 then
			writeSea(d)
		end
''')
p(R,'''	if d.laid then
		water:fly(eye, dt)
''','''	if d.laid and d.missed == 0 then
		water:fly(eye, dt)
''')

text={}
for i,(s,a,b) in enumerate(P):
    if s not in text: text[s]=open(f'{live}/{s}.lua').read()
    assert text[s].count(a)==1,(i+1,s,text[s].count(a))
    text[s]=text[s].replace(a,b)
def q(t):
    n=''
    while ']'+n+']' in t or t.endswith(']'+n): n+='='
    return '['+n+'[\n'+t+']'+n+']'
head=open(here+'/install_head.lua').read()
open(here+'/install_flicker_2.lua','w').write(head.replace('--PLACES--\n',''.join('\t{ "%s",\n%s,\n%s },\n'%(s,q(a),q(b)) for s,a,b in P)))
if len(sys.argv)>2:
    os.makedirs(sys.argv[2],exist_ok=True)
    for s,t in text.items(): open(f'{sys.argv[2]}/{s}.lua','w').write(t)
print(len(P),'places')
