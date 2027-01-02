"""Builds install_city_in_steps.lua: python3 build_install.py <folder with the scripts after the line> [out folder for the changed scripts]"""
import sys,os
here=os.path.dirname(os.path.abspath(__file__)); live=sys.argv[1]
P=[]
def p(s,a,b): assert a and b; P.append((s,a,b))
G='ServerScriptService.CityGates'
p(G,'''	prefetch = 450, -- studs from a gate at which its city starts loading
	keepNear = 700, -- a city''','''	prefetch = 1500, -- studs from a gate at which its city starts loading
	keepNear = 1750, -- a city''')
p(G,'''	prestream = 400, -- [ElysiumBugfix] studs from a trigger at which its far side starts streaming to that player
''','''	prestream = 400, -- [ElysiumBugfix] studs from a trigger at which its far side starts streaming to that player (on the way out of a city)
	-- on the way in the city arrives evenly: the spot round which it streams comes closer to the gate from outside, so the streets at the gate lie there first
	approach = 1200, -- studs from a gate at which that begins
	reach = 1280, -- Workspace.StreamingTargetRadius: how far round a spot the engine streams
	pace = 50, -- studs of city a second
	hurry = 250, -- the same for somebody closer than rushNear (an F2 journey ends right before a gate)
	rushNear = 120,
''')
p(G,'''	copyTime = 0.003, -- seconds of each frame spent on copying a city in
''','''	copyTime = 0.003, -- seconds of each frame spent on copying a city in while somebody stands before its gate or waits behind it
	copyCalm = 0.001, -- the same while everybody is still farther than copyNear studs from its gates
	copyNear = 150,
''')
p(G,'''local cities: { [string]: CityState } = {}
''','''local cities: { [string]: CityState } = {}
local gateAway: { [string]: number } = {} -- studs from the nearest player to the nearest gate of each city, once a second
''')
p(G,'''		-- a few milliseconds of copying per frame: big districts go in piece by piece, however deep they are nested
		local till = os.clock() + CONFIG.copyTime
''','''		-- a little copying per frame: big districts go in piece by piece, however deep they are nested
		local function share(): number
			return if #s.waiters > 0 or next(s.inside) or (gateAway[name] or 0) < CONFIG.copyNear then CONFIG.copyTime else CONFIG.copyCalm
		end
		local till = os.clock() + share()
''')
p(G,'''				till = os.clock() + CONFIG.copyTime
''','''				till = os.clock() + share()
''')
p(G,'''local focusOf: { [Player]: BasePart } = {}
local function setFocus(p: Player, part: BasePart?)
	local old = focusOf[p]
	if old == part then return end
	focusOf[p] = part :: any
	if part then pcall(function() p:AddReplicationFocus(part) end) end
	if old then pcall(function() p:RemoveReplicationFocus(old) end) end
end
Players.PlayerRemoving:Connect(function(p)
	focusOf[p] = nil
end)
''','''-- far = the trigger on the other side; depth = studs of the land behind it that are within reach of the spot.
type Focus = { part: BasePart, far: BasePart, depth: number, into: boolean, speed: number }
local focusOf: { [Player]: Focus } = {}
local gliding = false
local function lay(f: Focus)
	-- a trigger looks into its city, so this is outside the walls until depth reaches the full radius
	f.part.Position = f.far.Position - f.far.CFrame.LookVector * (CONFIG.reach - f.depth)
end
local function glide()
	if gliding then return end
	gliding = true
	task.spawn(function()
		local last = os.clock()
		while true do
			task.wait(0.25)
			local now, more = os.clock(), false
			for _, f in pairs(focusOf) do
				if f.depth < CONFIG.reach then
					f.depth = math.min(CONFIG.reach, f.depth + f.speed * (now - last))
					lay(f)
					more = true
				end
			end
			last = now
			if not more then break end
		end
		gliding = false
	end)
end
local function dropFocus(p: Player)
	local old = focusOf[p]
	if not old then return end
	focusOf[p] = nil
	pcall(function() p:RemoveReplicationFocus(old.part) end)
	old.part:Destroy()
end
local function setFocus(p: Player, far: BasePart?, into: boolean, away: number)
	local old = focusOf[p]
	if not far then dropFocus(p) return end
	local speed = if away < CONFIG.rushNear then CONFIG.hurry else CONFIG.pace
	if old and old.far == far then old.speed = speed return end
	-- the way out of a city, and the way back into the one just left, are wanted whole at once: most of it is here already
	local depth = if not into or (old and not old.into) then CONFIG.reach elseif old then old.depth else 0
	local part = Instance.new("Part")
	part.Name = "GateFocus"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size = 1, Vector3.one
	local f: Focus = { part = part, far = far, depth = depth, into = into, speed = speed }
	lay(f)
	part.Parent = workspace
	pcall(function() p:AddReplicationFocus(part) end) -- the new one first, so nothing both hold is let go between
	dropFocus(p)
	focusOf[p] = f
	if depth < CONFIG.reach then glide() end
end
Players.PlayerRemoving:Connect(dropFocus)
''')
p(G,'''		if b and b.d < CONFIG.prestream then
			local city, gate = b.part:GetAttribute("City") :: string?, b.part:GetAttribute("Gate") :: string?
			setFocus(p, city and gate and counterpart(b.tag == "CityGateEntry" and "CityGateExit" or "CityGateEntry", city, gate) or nil)
		elseif not b or b.d > CONFIG.prestream + 150 then
			setFocus(p, nil)
		end
''','''		local into = b ~= nil and b.tag == "CityGateEntry"
		local from = if into then CONFIG.approach else CONFIG.prestream
		if b and b.d < from then
			local city, gate = b.part:GetAttribute("City") :: string?, b.part:GetAttribute("Gate") :: string?
			setFocus(p, city and gate and counterpart(into and "CityGateExit" or "CityGateEntry", city, gate) or nil, into, b.d)
		elseif not b or b.d > from + 150 then
			setFocus(p, nil, false, 0)
		end
''')
p(G,'''			if best < CONFIG.keepNear then
''','''			gateAway[city] = best
			if best < CONFIG.keepNear then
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
open(here+'/install_city_in_steps.lua','w').write(head.replace('--PLACES--\n',''.join('\t{ "%s",\n%s,\n%s },\n'%(s,q(a),q(b)) for s,a,b in P)))
if len(sys.argv)>2:
    os.makedirs(sys.argv[2],exist_ok=True)
    for s,t in text.items(): open(f'{sys.argv[2]}/{s}.lua','w').write(t)
print(len(P),'places')
