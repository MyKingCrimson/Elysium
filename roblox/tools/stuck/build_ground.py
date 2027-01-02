"""mended triangles -> install_ground.lua.  python3 build_ground.py out.lua mend9.json mend14.json : the second file only for holes the first could not close"""
import sys, json, numpy as np
A, B = (json.load(open(f))['holes'] for f in sys.argv[2:4]); b = {tuple(o['at'][::2]): o for o in B}; T, at = [], []
for k in {**{tuple(o['at'][::2]): o for o in B}, **{tuple(o['at'][::2]): o for o in A}}:
    a = next((o for o in A if tuple(o['at'][::2]) == k), None); o = a if a and (a['rest'] < 30 or k not in b or b[k]['rest'] >= a['rest']) else b[k]
    for t in o['tris']:
        t = np.array(t); c = t.mean(0); n = np.cross(t[1]-t[0], t[2]-t[0])
        if np.linalg.norm(n) < 2 or any(np.linalg.norm(c-q.mean(0)) < 1 for q in T): continue
        T.append(t)
    at.append(k)
rows = '\n'.join(' '.join(str(int(round(v*10))) for v in t.ravel()) for t in T)
lua = '''-- The missing triangles of the ground (roblox/tools/stuck/ground_holes.py): one fell through them into the sea under the land.
-- Run in Edit. Each triangle is two wedges like its neighbours, with the nearest neighbour's material and colour, in its folder. MODE "undo" takes them out. No uploads.
local MODE = "install" -- "check" | "install" | "undo"
local MARK, THICK, SINK = "GroundMend", 6, 0.05 -- studs the piece lies under the corners: no flicker where it overlaps a neighbour
local LINES = [[
'''+rows+'''
]]
local map = workspace:FindFirstChild("ElysiumMap")
local ground = map and map:FindFirstChild("Ground")
if not ground then return "stopped, nothing changed: no ElysiumMap.Ground" end
local function clear(): number
	local n = 0
	for _, d in ground:GetDescendants() do
		if d:GetAttribute(MARK) then d:Destroy() n += 1 end
	end
	return n
end
if MODE == "undo" then return ("out: %d pieces"):format(clear()) end
local function like(at: Vector3): BasePart?
	local best, far = nil :: BasePart?, math.huge
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Include, { ground }
	for _, p in workspace:GetPartBoundsInRadius(at, 120, params) do
		local d = (p.Position - at).Magnitude
		if p:IsA("WedgePart") and p.CanCollide and p.Transparency < 0.5 and p.Size.X < 8 and not p:GetAttribute(MARK) and d < far then best, far = p, d end
	end
	return best
end
local plan, lone = {}, {}
for line in string.gmatch(LINES, "[^\\n]+") do
	local v = {}
	for n in string.gmatch(line, "%S+") do table.insert(v, (tonumber(n) :: number) / 10) end
	local a, b, c = Vector3.new(v[1], v[2], v[3]), Vector3.new(v[4], v[5], v[6]), Vector3.new(v[7], v[8], v[9])
	local model = like((a + b + c) / 3)
	if model then table.insert(plan, { a, b, c, model }) else table.insert(lone, ("%d, %d"):format(a.X, a.Z)) end
end
if MODE == "check" or #lone > 0 then return ("%s: %d triangles have a neighbour to take the look from, %d have none (%s)"):format(if #lone > 0 then "stopped, nothing changed" else "fits", #plan, #lone, table.concat(lone, "; ")) end
clear()
local function wedge(model: BasePart, foot: Vector3, tip: Vector3, far: Vector3, out: Vector3)
	-- right angle at the foot: the tip stands over it, the slope runs down to the far corner
	local up, back = tip - foot, foot - far
	if up.Magnitude < 0.05 or back.Magnitude < 0.05 then return end
	local w = model:Clone()
	w:ClearAllChildren()
	w:SetAttribute(MARK, true)
	w.Size = Vector3.new(THICK, up.Magnitude, back.Magnitude)
	local y, z = up.Unit, back.Unit
	w.CFrame = CFrame.fromMatrix((tip + far) / 2 - out * (THICK / 2 + SINK), y:Cross(z), y, z)
	w.Parent = model.Parent
end
for _, t in plan do
	local a, b, c, model = t[1], t[2], t[3], t[4]
	local ab, bc, ca = (a - b).Magnitude, (b - c).Magnitude, (c - a).Magnitude
	if ab >= bc and ab >= ca then a, b, c = a, b, c elseif bc >= ca then a, b, c = b, c, a else a, b, c = c, a, b end -- ab is the longest side
	local out = (b - a):Cross(c - a).Unit
	if out.Y < 0 then out = -out end
	local foot = a + (b - a).Unit * (c - a):Dot((b - a).Unit)
	wedge(model, foot, c, a, out)
	wedge(model, foot, c, b, out)
end
game:GetService("ChangeHistoryService"):SetWaypoint("Ground mended")
return ("in: %d triangles"):format(#plan)
'''
open(sys.argv[1], 'w').write(lua); print(len(T), 'triangles in', len(at), 'places', len(lua), 'characters')
