"""Builds install_mesh_room.lua: python3 build_install.py <folder with the scripts after the line> -> tries every place, writes the installer beside this file."""
import sys,os
here=os.path.dirname(os.path.abspath(__file__)); live=sys.argv[1]
S='StarterPlayer.StarterPlayerScripts.'
P=[] # script, old, new
def p(s,a,b): P.append((s,a,b))
M=S+'MeadowGround'
p(M,'local MeadowMap: any = require(ReplicatedStorage:WaitForChild("MeadowMap"))\n','local MeadowMap: any = require(ReplicatedStorage:WaitForChild("MeadowMap"))\nlocal StillMesh: any = require(ReplicatedStorage:WaitForChild("StillMesh")) -- [ElysiumMeshRoom]\n')
p(M,'		m.part:Destroy()\n		m.mesh:Destroy()\n	end\n	table.clear(cell.meshes)','		m.part:Destroy()\n		if m.mesh then m.mesh:Destroy() end\n	end\n	table.clear(cell.meshes)')
p(M,'	local spare = AssetService:CreateEditableMesh()','	if StillMesh.works() then return { mesh = mesh, middle = middle, triangles = 0 } end -- finished land takes no room any more: nothing to keep free\n	local spare = AssetService:CreateEditableMesh()')
p(M,'''	local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(m.mesh), { FixedSize = true })
	if slimmed and slim then m.mesh:Destroy() m.mesh = slim end
	local ok, part = pcall(''','''	local options = { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise }
	local still = StillMesh.part(m.mesh, options) -- land never changes again: as plain content it takes no room at all
	if still then
		m.mesh = nil
	else
		local slimmed, slim = pcall(AssetService.CreateEditableMeshAsync, AssetService, Content.fromObject(m.mesh), { FixedSize = true })
		if slimmed and slim then m.mesh:Destroy() m.mesh = slim end
	end
	local ok, part = true, still
	if not still then ok, part = pcall(''')
p(M,'Content.fromObject(m.mesh), { CollisionFidelity = Enum.CollisionFidelity.Box, RenderFidelity = Enum.RenderFidelity.Precise })\n','Content.fromObject(m.mesh), options) end\n')
p(M,'		for _, m in done do m.part:Destroy() m.mesh:Destroy() end','		for _, m in done do m.part:Destroy() if m.mesh then m.mesh:Destroy() end end')
F=S+'SeaFixed'
p(F,'local AssetService = game:GetService("AssetService")\n','local AssetService = game:GetService("AssetService")\nlocal StillMesh = require(game:GetService("ReplicatedStorage"):WaitForChild("StillMesh")) :: any -- [ElysiumMeshRoom]\n')
p(F,'-- For a mesh that came to nothing.','''-- For a mesh that never changes again: its part alone, without an editable mesh that holds room. nil = it stays editable, use finish.
function SeaFixed.still(mesh: EditableMesh): MeshPart?
	local part = StillMesh.part(mesh, { CollisionFidelity = Enum.CollisionFidelity.Box })
	if part then
		done(mesh)
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	end
	return part
end

-- For a mesh that came to nothing.''')
C=S+'SeaCoast'
p(C,'	return SeaFixed.finish(mesh, {})','	local still = SeaFixed.still(mesh)\n	if still then\n		return nil, still\n	end\n	return SeaFixed.finish(mesh, {})')
p(C,'		if not mesh or not part then\n			self.rest','		if not part then\n			self.rest')
V=S+'MineView'
p(V,'				for id, p in pairs(chip) do em:SetPosition','				local still = require(ReplicatedStorage:WaitForChild("StillMesh")) :: any -- [ElysiumMeshRoom] nothing moves in it again\n				for id, p in pairs(chip) do em:SetPosition')
opt='{ CollisionFidelity = part.CollisionFidelity, RenderFidelity = Enum.RenderFidelity.Precise }'
new='				new = (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), '+opt+')\n'
p(V,new+'				mended[','				new = still.part(em, '+opt+') or (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), '+opt+')\n				mended[')
p(V,new+'				tinted[','				new = (require(ReplicatedStorage:WaitForChild("StillMesh")) :: any).part(em, '+opt+') or (assets :: any):CreateMeshPartAsync((Content :: any).fromObject(em), '+opt+') -- [ElysiumMeshRoom]\n				tinted[')
O='ReplicatedStorage.OilFire.OilView'
p(O,'local function strokes(parent: Instance, count: number)','''-- [ElysiumMeshRoom] The sea's own way to a mesh of fixed size (its module was once called SeaMesh): a growing one holds room for 60,000 corners.
local function fixed(m: any, ids: any): (any, MeshPart?)
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts") :: any
	local finisher = scripts and (scripts:FindFirstChild("SeaFixed", true) or scripts:FindFirstChild("SeaMesh", true))
	if not finisher then
		return m, partOf(m)
	end
	for i, id in ids.verts do -- apart from each other while it is copied, or the engine may take them for one corner
		m:SetPosition(id, Vector3.new(i % 24, i % 7, i / 24))
	end
	for i, id in ids.uvs or {} do
		m:SetUV(id, Vector2.new(i % 31 / 31, i / 1e4))
	end
	local copy, part = (require(finisher) :: any).finish(m, ids)
	if copy then
		copy:BatchSetValues(ids.verts, table.create(#ids.verts, AWAY))
	end
	return copy, part
end

local function strokes(parent: Instance, count: number)''')
p(O,'''	local finisher = Players.LocalPlayer:FindFirstChild("PlayerScripts") and Players.LocalPlayer.PlayerScripts:FindFirstChild("SeaMesh", true)
	if finisher then
		m, part = (require(finisher) :: any).finish(m, list)
	else
		part = partOf(m)
	end
''','	m, part = fixed(m, list)\n')
p(O,'	local part = partOf(m)\n	if not part then\n		return nil\n	end\n	part.Name, part.Material = "OilFilm"','	local copy, part = fixed(m, { verts = list, colors = colors, uvs = uvs })\n	if not copy or not part then\n		return nil\n	end\n	m = copy\n	part.Name, part.Material = "OilFilm"')
# P now applied in order
text={}
for s,a,b in P:
    t=text.setdefault(s,open(os.path.join(live,s+'.lua'),encoding='utf-8').read())
    n=t.count(a)
    assert n==1,(s,n,a[:90])
    text[s]=t.replace(a,b)
def q(x):
    e='='
    while ']'+e+']' in x or x.endswith(']'+e): e+='='
    return '['+e+'[\n'+x+']'+e+']'
out=open(os.path.join(here,'install_head.lua')).read()
rows=''.join('\t{ %s, %s, %s },\n'%('"'+s+'"',q(a),q(b)) for s,a,b in P)
out=out.replace('--PLACES--\n',rows).replace('--STILL--',q(open(os.path.join(here,'StillMesh.lua')).read()))
open(os.path.join(here,'install_mesh_room.lua'),'w').write(out)
if len(sys.argv)>2:
    os.makedirs(sys.argv[2],exist_ok=True)
    for s,t in text.items(): open(os.path.join(sys.argv[2],s+'.lua'),'w').write(t)
print(len(P),'places in',len(text),'scripts')
