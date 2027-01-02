-- Offline only: the script texts that group 5 (Arrendell, woods, ground in use, wood floors, light) put into the real file. Never run in Studio.
local RS=game:GetService("ReplicatedStorage") local SP=game:GetService("StarterPlayer").StarterPlayerScripts
local function sw(n,list) local m=RS:FindFirstChild(n) local s=m.Source if string.sub(s,-1)~="\n" then s..="\n" end
 for i,w in list do local a,b=string.find(s,w[1],1,true) assert(a and not string.find(s,w[1],b+1,true),n.." place "..i) s=string.sub(s,1,a-1)..w[2]..string.sub(s,b+1) end m.Source=s end
local function mk(n,s) local m=Instance.new("ModuleScript") m.Name,m.Source,m.Parent=n,s,RS end
if RS:FindFirstChild("GrassGround") then return "it is in already" end
do
local SWAPS = {
	{ [===[
		end
		if kind then
]===], [===[
		end
		if kind == "Bank" and Cover.Use and Cover.Use.meadow(inst, hit.Position) then kind = "Grass" end -- up from the water
		if kind then
]===] },
	{ [===[
Cover.Sea = require(ReplicatedStorage:WaitForChild("SeaField")) :: any
]===], [===[
Cover.Sea = ReplicatedStorage:FindFirstChild("SeaField") and require(ReplicatedStorage:WaitForChild("SeaField")) :: any
]===] },
	{ [===[
	local out = here.Z < 15000 and here.Y > -60 and here.Y < 150 and Cover.Sea.shore(here.X, here.Z) > Cover.radius() + 150
]===], [===[
	local out = here.Z < 15000 and here.Y > -60 and here.Y < 150 and Cover.Sea and Cover.Sea.shore(here.X, here.Z) > Cover.radius() + 150
]===] },
	{ [===[
					local wa, wb = chunkWind(data, ws, wx, wz)
					local alongMid = data.x * wx + data.z * wz
]===], [===[
					local wa, wb = chunkWind(data, ws, wx, wz)
					local calm = if Cover.hush then Cover.calmAt(data.x, data.z, now) else 1 -- 0: it leans, but nothing sways
					local alongMid = data.x * wx + data.z * wz
]===] },
	{ [===[
						local s = 0.55 + main * sin(t * speed + b.phase * 0.35 - along * wave)
							+ crossA * sin(t * speed * 1.73 + b.phase - (along * 0.6 + across) * wave * 1.9)
]===], [===[
						local s = 0.55 + calm * (main * sin(t * speed + b.phase * 0.35 - along * wave)
							+ crossA * sin(t * speed * 1.73 + b.phase - (along * 0.6 + across) * wave * 1.9))
]===] },
	{ [===[
						local lean = (sway * s + gustA * max(0, g * 1.6)) * wl
]===], [===[
						local lean = (sway * s + gustA * max(0, g * 1.6) * calm) * wl
]===] },
	{ [===[
						local flutter = sin(t * 6.3 + b.phase) * CFG.Flutter * wl
]===], [===[
						local flutter = sin(t * 6.3 + b.phase) * CFG.Flutter * wl * calm
]===] },
	{ [===[
-- sprig meshes are installed or changed while the game runs).
function Grass.reloadSprigs()
]===], [===[
-- sprig meshes are installed or changed while the game runs).
-- The grass round a spot stops swaying for some seconds and keeps its lean (a deer looks up). Feet still move it.
-- hush(nil) or 0 seconds: the wind comes back.
function Grass.hush(position, radius, seconds)
	local now = os.clock()
	local h = Cover.hush
	if not position or (seconds or 0) <= 0 then
		if h then h.untilT = math.min(h.untilT, now) end
		return
	end
	local from = if h then 1 - Cover.calmAt(h.x, h.z, now) else 0 -- already still: it does not stir again
	Cover.hush = { x = position.X, z = position.Z, r = math.clamp(radius or 30, 8, 80), t0 = now, from = from, untilT = now + math.min(seconds, 60) }
end
function Cover.calmAt(x, z, now)
	local h = Cover.hush
	if not h then return 1 end
	local k = h.from + (1 - h.from) * math.clamp((now - h.t0) / 0.25, 0, 1)
	if now > h.untilT then
		k *= 1 - (now - h.untilT) / 2.5
		if k <= 0 then
			Cover.hush = nil
			return 1
		end
	end
	local d = math.sqrt((x - h.x) ^ 2 + (z - h.z) ^ 2)
	return 1 - k * math.clamp((h.r + 10 - d) / 10, 0, 1)
end

function Grass.reloadSprigs()
]===] },
	{ [===[
			local Arrivals: any = require(game:GetService("ReplicatedStorage"):WaitForChild("Arrivals"))
			table.insert(connections, Arrivals.parts(30, map, function(d)
]===], [===[
			local function arrived(d: any)
]===] },
	{ [===[
				Cover.way(d)
			end))
]===], [===[
				Cover.way(d)
			end
			local arrivals = ReplicatedStorage:FindFirstChild("Arrivals") :: any -- one shared listener for the whole game, where it is installed
			table.insert(connections, if arrivals then require(arrivals).parts(30, map, arrived) else map.DescendantAdded:Connect(function(d) -- smooth: ok only where Arrivals is not installed
				if d:IsA("BasePart") then arrived(d) end
			end))
]===] },
}
-- GrassBiomes: the woods whose trees are one mesh each count as forest, so fern and bramble grow there
local WOODS = {
	{ [===[
	TreeFolders = { "ForestPilot", "Forest", "Nature", "Trees", "Woods" }, -- under workspace.ElysiumMap
	TreeTag = "WindTree",
]===], [===[
	TreeFolders = { "ForestPilot", "Forest", "Nature", "Trees", "Woods" }, -- under workspace.ElysiumMap
	WoodFolders = { "Wood", "Forests" }, -- the same under any child of ElysiumMap: there one mesh is a whole tree
	WholeTree = 14, -- studs a mesh in those is at least high to count as a tree
	TreeTag = "WindTree",
]===] },
	{ [===[
local seen = {} -- instances already counted in this scan
local scan, sHead = {}, 1
]===], [===[
local seen = {} -- instances already counted in this scan
local whole = {} -- [folder] = true: what lies in it are whole trees
local scan, sHead = {}, 1
]===] },
	{ [===[
		if pos then addTree(pos, 1) end
	elseif inst:IsA("BasePart") then
]===], [===[
		if pos then addTree(pos, 1) end
	elseif whole[inst.Parent] and inst:IsA("BasePart") then
		if inst.Size.Y >= CFG.WholeTree then addTree(inst.Position, 1) end
	elseif inst:IsA("BasePart") then
]===] },
	{ [===[
	elseif inst:IsA("Folder") or inst:IsA("Model") then
		for _, child in inst:GetChildren() do table.insert(scan, child) end
]===], [===[
	elseif inst:IsA("Folder") or inst:IsA("Model") then
		if whole[inst.Parent] then whole[inst] = true end
		for _, child in inst:GetChildren() do table.insert(scan, child) end
]===] },
	{ [===[
	table.clear(seen)
	building = {}
]===], [===[
	table.clear(seen)
	table.clear(whole)
	building = {}
]===] },
	{ [===[
			if f then table.insert(scan, f) end
		end
]===], [===[
			if f then table.insert(scan, f) end
		end
		for _, child in map:GetChildren() do
			for _, name in CFG.WoodFolders do
				local f = if child.Name == name then child else child:FindFirstChild(name)
				if f and not f:IsA("BasePart") then
					whole[f] = true
					table.insert(scan, f)
				end
			end
		end
]===] },
}
local MESHES = [===[
--!strict
-- GENERATED by roblox/tools/grass/export_meadow.py. Do not edit by hand.
-- W, H = the drawn width and height in studs; Size = the mesh's box and Off = its middle seen from the root,
-- both in shares of that width and height.
return {
	Trodden1 = { W = 4.247, H = 0.489, Size = Vector3.new(0.9169, 1.0000, 0.8338), Off = Vector3.new(0.0416, 0.5000, 0.0831), Tris = 92 },
	Trodden2 = { W = 3.832, H = 0.584, Size = Vector3.new(0.9918, 1.0000, 0.9635), Off = Vector3.new(0.0041, 0.5000, -0.0182), Tris = 92 },
	Joint = { W = 1.126, H = 0.833, Size = Vector3.new(0.9543, 1.0000, 0.6948), Off = Vector3.new(-0.0229, 0.5000, -0.0277), Tris = 82 },
	Wallweed = { W = 2.810, H = 1.620, Size = Vector3.new(0.9916, 1.0000, 0.2611), Off = Vector3.new(0.0042, 0.5000, 0.1395), Tris = 338 },
	Reed = { W = 6.912, H = 7.480, Size = Vector3.new(0.5554, 1.0000, 0.8330), Off = Vector3.new(0.1250, 0.5000, -0.0835), Tris = 788 },
	Cattail = { W = 2.975, H = 5.401, Size = Vector3.new(0.6816, 1.0000, 0.8479), Off = Vector3.new(0.0663, 0.5000, 0.0761), Tris = 248 },
	Sedge = { W = 3.028, H = 1.859, Size = Vector3.new(0.9780, 1.0000, 0.8847), Off = Vector3.new(0.0018, 0.5000, -0.0577), Tris = 204 },
	Lily = { W = 5.538, H = 0.290, Size = Vector3.new(0.9194, 0.8918, 0.8035), Off = Vector3.new(-0.0403, 0.5541, -0.0241), Tris = 248 },
	ReedFar = { W = 6.766, H = 7.272, Size = Vector3.new(0.5701, 1.0000, 0.8270), Off = Vector3.new(0.1263, 0.5000, -0.0865), Tris = 210 },
	Clump1 = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 144 },
	Clump2 = { W = 2.839, H = 1.503, Size = Vector3.new(0.8480, 1.0000, 0.8144), Off = Vector3.new(0.0760, 0.5000, -0.0928), Tris = 144 },
	Clump3 = { W = 2.783, H = 1.565, Size = Vector3.new(0.8008, 1.0000, 0.9624), Off = Vector3.new(0.0996, 0.5000, -0.0188), Tris = 144 },
	Tuft1 = { W = 3.339, H = 1.532, Size = Vector3.new(0.7715, 1.0000, 0.9727), Off = Vector3.new(0.1142, 0.5000, -0.0136), Tris = 48 },
	Sward1 = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 300 },
	Stand1 = { W = 4.837, H = 2.627, Size = Vector3.new(0.8740, 1.0000, 0.9699), Off = Vector3.new(0.0630, 0.5000, 0.0151), Tris = 244 },
	Broad1 = { W = 11.294, H = 1.535, Size = Vector3.new(0.9836, 1.0000, 0.9930), Off = Vector3.new(0.0082, 0.5000, -0.0035), Tris = 240 },
	Horizon1 = { W = 36.602, H = 1.921, Size = Vector3.new(0.9941, 1.0000, 0.9865), Off = Vector3.new(0.0030, 0.5000, 0.0068), Tris = 130 },
	Lawn1 = { W = 5.487, H = 0.665, Size = Vector3.new(0.9897, 1.0000, 0.9963), Off = Vector3.new(-0.0051, 0.5000, -0.0018), Tris = 680 },
	Tuft2 = { W = 3.043, H = 1.511, Size = Vector3.new(0.7629, 1.0000, 0.8995), Off = Vector3.new(0.1185, 0.5000, 0.0502), Tris = 48 },
	Sward2 = { W = 6.131, H = 1.282, Size = Vector3.new(0.9911, 1.0000, 0.9716), Off = Vector3.new(0.0045, 0.5000, -0.0142), Tris = 300 },
	Stand2 = { W = 5.041, H = 2.617, Size = Vector3.new(0.8625, 1.0000, 0.9878), Off = Vector3.new(0.0688, 0.5000, 0.0061), Tris = 244 },
	Broad2 = { W = 11.068, H = 1.626, Size = Vector3.new(0.9729, 1.0000, 0.9670), Off = Vector3.new(-0.0136, 0.5000, -0.0165), Tris = 240 },
	Horizon2 = { W = 35.194, H = 2.127, Size = Vector3.new(0.9800, 1.0000, 0.9982), Off = Vector3.new(-0.0100, 0.5000, -0.0009), Tris = 130 },
	Lawn2 = { W = 5.541, H = 0.658, Size = Vector3.new(0.9960, 1.0000, 0.9933), Off = Vector3.new(-0.0020, 0.5000, 0.0033), Tris = 680 },
	Dock = { W = 3.142, H = 2.683, Size = Vector3.new(0.9741, 1.0418, 0.7559), Off = Vector3.new(0.0129, 0.4791, -0.0080), Tris = 356 },
	DockFar = { W = 3.142, H = 2.683, Size = Vector3.new(0.9741, 1.0175, 0.7265), Off = Vector3.new(0.0129, 0.4913, 0.0068), Tris = 80 },
	Thistle = { W = 2.705, H = 2.780, Size = Vector3.new(0.8975, 1.0000, 0.8640), Off = Vector3.new(0.0512, 0.5000, 0.0250), Tris = 248 },
	ThistleFar = { W = 2.705, H = 2.780, Size = Vector3.new(0.8885, 1.0000, 0.8640), Off = Vector3.new(0.0557, 0.5000, 0.0250), Tris = 98 },
	Nettle = { W = 3.005, H = 2.286, Size = Vector3.new(0.9358, 1.0000, 0.8782), Off = Vector3.new(0.0321, 0.5000, -0.0121), Tris = 408 },
	NettleFar = { W = 3.005, H = 2.334, Size = Vector3.new(0.9292, 1.0000, 0.8108), Off = Vector3.new(0.0354, 0.5000, -0.0458), Tris = 108 },
	Parsley = { W = 2.381, H = 3.112, Size = Vector3.new(0.8568, 1.0000, 0.7192), Off = Vector3.new(0.0716, 0.5000, -0.0230), Tris = 270 },
	ParsleyFar = { W = 2.381, H = 3.112, Size = Vector3.new(0.8568, 1.0000, 0.6726), Off = Vector3.new(0.0716, 0.5000, -0.0463), Tris = 168 },
	Bracken = { W = 4.378, H = 1.878, Size = Vector3.new(0.8518, 1.0000, 0.8712), Off = Vector3.new(-0.0741, 0.5000, 0.0240), Tris = 440 },
	BrackenFar = { W = 4.436, H = 1.862, Size = Vector3.new(0.8068, 0.8837, 0.9081), Off = Vector3.new(-0.0523, 0.5582, -0.0459), Tris = 140 },
	Bramble = { W = 5.930, H = 1.347, Size = Vector3.new(0.8958, 0.9555, 0.8192), Off = Vector3.new(0.0521, 0.5222, 0.0382), Tris = 552 },
	BrambleFar = { W = 5.923, H = 1.347, Size = Vector3.new(0.8997, 0.9555, 0.8482), Off = Vector3.new(0.0502, 0.5222, 0.0152), Tris = 192 },
	Dandelion = { W = 1.544, H = 0.930, Size = Vector3.new(0.9532, 1.0000, 0.8430), Off = Vector3.new(-0.0234, 0.5000, 0.0390), Tris = 140 },
	DandelionFar = { W = 1.544, H = 0.930, Size = Vector3.new(0.9532, 1.0000, 0.8430), Off = Vector3.new(-0.0234, 0.5000, 0.0390), Tris = 64 },
	Mullein = { W = 2.444, H = 3.550, Size = Vector3.new(0.8537, 1.0000, 0.9186), Off = Vector3.new(0.0252, 0.5000, -0.0407), Tris = 206 },
	MulleinFar = { W = 2.444, H = 3.550, Size = Vector3.new(0.8537, 1.0000, 0.9186), Off = Vector3.new(0.0252, 0.5000, -0.0407), Tris = 46 },
	Poppy = { W = 1.791, H = 2.695, Size = Vector3.new(0.9577, 1.0000, 0.7312), Off = Vector3.new(0.0212, 0.5000, -0.0339), Tris = 228 },
	PoppyFar = { W = 1.791, H = 2.695, Size = Vector3.new(0.9498, 1.0000, 0.7220), Off = Vector3.new(0.0251, 0.5000, -0.0385), Tris = 152 },
	Clump1Single = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 72 },
	Sward1Single = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 150 },
}
]===]
local GROUND = [===[
--!native
--!optimize 2
-- GrassGround: what grows on ground that is in use: trodden camps, paved streets, the water's edge.
-- Put this ModuleScript in ReplicatedStorage, named "GrassGround". Client only, owner: grass thread.
-- Used by GrassSystem and GrassRings. It knows no places: the map marks a piece of ground, this decides the rest.
--
-- For the map: give the ground piece the CollectionService tag "GroundUse" and the attribute Ground:
-- Mud, moss, straw and puddles are painted into the ground's own picture (paint_ground_in_use.py): nothing thin lies
-- on top of it that could flicker.
--   "Trodden"  camps, yards, the sides of a cart road. Bare mud where people walk, pressed grass round it, and living
--              grass and weeds only where no boot comes: against tents, walls, wheels and stacks, and along the meadow.
--   "Paved"    streets and squares. Weeds only at the foot of walls, in corners, and in a few joints near them.
--   "Bank"     silt, a slope or a ledge that dips into water. Needs the attribute WaterY (height of the surface).
--              A river that falls: WaterY at the piece's middle and WaterSlope = Vector3 (rise per stud along x and z).
--              Give the piece the tag "GrassGround" too and the meadow takes over from 2.8 studs above the water,
--              up to MeadowTo studs above it (left out: all the way; the earth between vines stays bare).
--              Bulrush and reed in the shallows, water lilies further out, sedge on the wet edge.
-- Piers, steps and moorings: tag the piece "Mooring" (long side = the way people walk). Reeds and lilies then leave a
-- clear lane of water round it and out from its end, and a trodden line leads to it over the bank.
-- Nothing grows on or in a part named Walk, NoGrass, Road..., Stair... or ...Path, nor between two walls less than 5 studs apart.
-- Wear 0 to 1 (attribute, 0.6 if left out): how much the place is used. 1 = hardly anything survives.
--
-- API
--   Ground.USES[kind]                      true for the three kinds
--   Ground.plants(cx, cz, ask) -> list     everything on a 16-stud tile: { x, y, z, kind, w, h, turn, tone, own }
--                                          w, h in studs; turn about the upright axis; tone multiplies the colour;
--                                          own = the mesh has its own colours (else: take the grass colour there)
--       ask.piece(x, z) -> kind, y, wear, waterY, flows   the marked piece on top there, or nil (no lilies where it flows)
--       ask.wall(x, y, z, dx, dz, reach) -> distance, nx, nz, door   the first standing thing that way, or nil;
--                                                  door = the middle of a house front, where people go in and out
--       ask.open(x, y, z) -> bool                  nothing overhead there (grass does not start under a roof)
--       ask.pier(x, z) -> along, side, half, track  studs past the end of the nearest pier or mooring, studs from its
--                                                  middle line, half its width, studs from the trodden line that bends away
--                                                  from it over land; nil where none is near (may be left out)
--       ask.rest()                                 called often: the caller may wait for the next frame here
--       ask.piece(x, z, true) may skip looking whether something stands there
--   Ground.start(params), Ground.stop()    follows the tagged pieces; params = RaycastParams that pass grass and people
--   Ground.tile(cx, cz, rest) -> list      Ground.plants on the real world, remembered; nil where no such ground lies
--   Ground.meadow(piece, position) -> bool whether the meadow grows at this spot of a Bank
--   Ground.forget(x0, z0, x1, z1)          something arrived over this box: work it out again when asked
-- The same tile always gives the same plants.

local Ground = {}
Ground.USES = { Trodden = true, Paved = true, Bank = true }

local CFG = {
	Tile = 16,
	Wear = 0.6,
	TroddenCells = 8, -- cells a side (a cell of 2 studs holds at most one thing)
	Near = 2.6, -- studs from a standing thing where nobody steps
	Clear = 0.8, -- a tuft's middle keeps this far from a wall
	Kerb = 2, -- a wall lower than this is a kerb or a step: people step over it, only small things grow there
	Seeds = 18, -- places a tile looks for a wall from
	Look = 9, -- how far each looks
	Joints = 34, -- places a tile looks for an open joint
	Shallow = 2.6, -- deepest water reed stands in
	Turn = 7, -- studs from a pier's end to where its trodden line turns along the water
	Lane = 26, Path = 40, -- studs the clear water, and the trodden line on land, go on past a pier's ends
	WetEdge = 1.3, -- height above the water where the wet edge ends
	Meadow = 2.8, Top = 3.6, -- height above the water where the meadow begins, and where the bank's own plants end
	Sky = 260, -- anything standing up to this high over a spot is a roof
	Door = 3, -- studs each side of the middle of a house front that stay free
	Alley = 5, -- between two standing things closer than this people walk from wall to wall: nothing grows at their feet
	Kept = 0.6, -- studs beside a walkway that stay free
}
Ground.CFG = CFG

local noise, clamp = math.noise, math.clamp
local function ss(a, b, v)
	local q = clamp((v - a) / (b - a), 0, 1)
	return q * q * (3 - 2 * q)
end
local function fbm(x, z, s)
	return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3)
end
local DIRS = {}
for i = 0, 7 do DIRS[i + 1] = { math.cos(i * math.pi / 4), math.sin(i * math.pi / 4) } end

-- The nearest standing thing within reach: distance and the way it faces, or nil.
local function nearest(ask, x, y, z, reach, step)
	local best, nx, nz, door = nil, 0, 0, nil
	for i = 1, 8, step do
		local d, a, b, c = ask.wall(x, y, z, DIRS[i][1], DIRS[i][2], reach)
		if d and (not best or d < best) then best, nx, nz, door = d, a, b, c end
	end
	return best, nx, nz, door
end

local function put(list, x, y, z, kind, w, h, turn, tone, own)
	table.insert(list, { x = x, y = y, z = z, kind = kind, w = w, h = h, turn = turn, tone = tone, own = own })
end

-- Camps -----------------------------------------------------------------------------------------------------------
local function trodden(list, x, y, z, wear, rng, ask, inland)
	local a, b, c, turn = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber() * 6.283
	local used = wear + 0.55 * fbm(x / 13, z / 13, 12.3) + 0.12 * (a - 0.5)
	-- where the meadow begins, grass creeps in
	local edge = 0
	for i = 1, if inland then 0 else 8, 2 do
		if ask.piece(x + DIRS[i][1] * 5, z + DIRS[i][2] * 5, true) ~= "Trodden" then edge += 0.16 end
		if ask.piece(x + DIRS[i][1] * 2.5, z + DIRS[i][2] * 2.5, true) ~= "Trodden" then edge += 0.14 end
	end
	used -= edge
	local d, nx, nz = nil, 0, 0
	-- walked so bare that a wall beside it changes nothing: not asked
	if used < 1.32 then d, nx, nz = nearest(ask, x, y + 0.7, z, CFG.Near, 2) end
	if d and ask.wall(x, y + 0.7, z, nx, nz, CFG.Alley - d) then d = nil end -- a way through between two things is walked bare
	if d and d < CFG.Clear then x += nx * (CFG.Clear - d) z += nz * (CFG.Clear - d) end -- beside the wall, not through it
	if d then used -= 0.62 * (1 - d / CFG.Near * 0.75) end
	if used > 0.7 then
		if b > 0.93 then put(list, x, y, z, "Trodden1", 1.6 + a, 0.26, turn, 0.72, false) end
	elseif used > 0.4 then
		if b < 0.8 then put(list, x, y, z, if c < 0.5 then "Trodden1" else "Trodden2", 2.7 + 1.1 * a, 0.42, turn, 0.8 + 0.1 * c, false) end
	else
		local low = ss(0, 0.4, used)
		put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.1 + 0.6 * a, (1.25 - 0.65 * low) * (0.8 + 0.4 * b), turn, 0.92, false)
		if low > 0.3 and c < 0.5 then put(list, x + 0.5, y, z + 0.4, "Trodden2", 2.6, 0.36, turn + 1, 0.82, false) end
		if d and a < 0.2 then
			local k = 0.5 + 0.35 * b
			local kind = if c < 0.35 then "Nettle" elseif c < 0.7 then "Dock" else "Dandelion"
			put(list, x, y, z, kind, 2.8 * k, (if kind == "Dandelion" then 0.9 else 2.4) * k, turn, 0.95, true)
		end
	end
end

-- Streets ---------------------------------------------------------------------------------------------------------
-- A group along the foot of a wall. (nx, nz) is the way the wall faces.
local function foot(list, taken, x, z, nx, nz, wear, rng, ask)
	local rich = 0.7 + 1.1 * fbm(x / 9, z / 9, 31.7) - 0.75 * (wear - 0.4)
	if rich < 0.2 then return end
	local tx, tz = -nz, nx
	local face = math.atan2(nx, nz) -- a wall weed leans to its +z
	for i = -4, 4 do
		local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		-- bare stretches between the groups, or a long wall gets a hedge
		if noise((x + tx * i * 1.25) / 4.3, (z + tz * i * 1.25) / 4.3, 57.3) < -0.08 then continue end
		if a > rich * (1 - 0.11 * math.abs(i)) then continue end
		local px, pz = x + tx * (i * 1.25 + b * 0.6), z + tz * (i * 1.25 + b * 0.6)
		local kind, y = ask.piece(px + nx * 0.3, pz + nz * 0.3)
		if kind ~= "Paved" then continue end
		-- the wall must still be there (not a doorway: people walk through those)
		local d, _, _, door = ask.wall(px + nx * 1.2, y + 0.7, pz + nz * 1.2, -nx, -nz, 2)
		if not d or door then continue end
		if ask.wall(px + nx * 1.2, y + 0.7, pz + nz * 1.2, nx, nz, CFG.Alley - d) then continue end
		local qx, qz = px + nx * (1.2 - d + 0.1), pz + nz * (1.2 - d + 0.1)
		local key = qx // 1.1 * 4096 + qz // 1.1 -- one plant to a place, however often this wall is found
		if taken[key] then continue end
		taken[key] = true
		local k = (0.42 + 0.5 * c) * (0.7 + 0.5 * clamp(rich, 0, 1))
		local tone = 0.88 + 0.2 * b
		local kerb = not ask.wall(px + nx * 1.2, y + CFG.Kerb, pz + nz * 1.2, -nx, -nz, 2.6)
		if kerb then k *= 0.6 end
		-- a corner between two walls: nobody sweeps there
		local corner = ask.wall(qx + nx * 0.4, y + 0.7, qz + nz * 0.4, tx, tz, 1.6) or ask.wall(qx + nx * 0.4, y + 0.7, qz + nz * 0.4, -tx, -tz, 1.6)
		if corner and not kerb and a < 0.5 then
			put(list, qx + nx * 0.6, y, qz + nz * 0.6, if c < 0.6 then "Nettle" else "Dock", 2.7 * (k + 0.1), 2.3 * (k + 0.15), b * 6.283, tone, true)
		elseif c < 0.55 and not kerb then
			put(list, qx, y, qz, "Wallweed", 2.6 * k, 1.7 * k, face, tone, true)
		elseif c < 0.92 then
			put(list, qx + nx * 0.25, y, qz + nz * 0.25, "Joint", 1.5 * k + 0.4, 1.35 * k + 0.2, face, tone, true)
		else
			put(list, qx + nx * 0.4, y, qz + nz * 0.4, "Dandelion", 1.3 * k + 0.2, 0.85 * k + 0.1, b * 6.283, tone, true)
		end
	end
end
local function paved(list, x0, z0, rng, ask)
	local taken = {}
	for _ = 1, CFG.Seeds do
		local x, z, turn = x0 + rng:NextNumber() * CFG.Tile, z0 + rng:NextNumber() * CFG.Tile, rng:NextNumber() * 1.571
		local kind, y, wear = ask.piece(x, z)
		if kind ~= "Paved" or not ask.open(x, y, z) then continue end
		for i = 0, 3 do
			local dx, dz = math.cos(turn + i * 1.5708), math.sin(turn + i * 1.5708)
			local d, nx, nz = ask.wall(x, y + 0.7, z, dx, dz, CFG.Look)
			-- each stretch of wall belongs to the tile it stands in, or two tiles would plant it twice as thick
			if d and (x + dx * d) // CFG.Tile == x0 // CFG.Tile and (z + dz * d) // CFG.Tile == z0 // CFG.Tile then
				foot(list, taken, x + dx * d, z + dz * d, nx, nz, wear, rng, ask)
			end
		end
		ask.rest()
	end
	for _ = 1, CFG.Joints do -- the joints: near the walls only, the middle of a street is walked bare
		local x, z = x0 + rng:NextNumber() * CFG.Tile, z0 + rng:NextNumber() * CFG.Tile
		local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
		local kind, y, wear = ask.piece(x, z)
		if kind ~= "Paved" or a > 0.95 - 0.6 * wear + 0.5 * fbm(x / 7, z / 7, 44.1) or not ask.open(x, y, z) then continue end
		local d, nx, nz, door = nearest(ask, x, y + 0.7, z, 5, 2)
		if d and not door and d > 0.4 and b > d / 5 and not ask.wall(x, y + 0.7, z, nx, nz, CFG.Alley - d) then
			local k = (0.35 + 0.4 * c) * (1.15 - d / 8)
			put(list, x, y, z, if a < 0.14 then "Dandelion" else "Joint", 1.5 * k, 1.05 * k, math.atan2(nx, nz) + (if b > 0.8 then 1.571 else 0), 0.85 + 0.2 * c, true)
		end
		ask.rest()
	end
end

-- The water's edge ------------------------------------------------------------------------------------------------
local function bank(list, x, y, z, wear, water, flows, rng, ask)
	local along, side, half, track = nil, 0, 0, 0
	if ask.pier then along, side, half, track = ask.pier(x, z) end
	local a, b, c, turn = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber() * 6.283
	local up = y - water
	local drift = 0.5 + 1.25 * fbm(x / 15, z / 15, 71.9) -- reeds stand in a few beds with open water between them
	local quiet = 1.15 - 0.8 * wear
	if up < -CFG.Shallow or up > CFG.Meadow + (CFG.Top - CFG.Meadow) * a then return end -- too deep, or the meadow's
	local lean = (a - 0.5) * 1.2
	if along then
		local ragged = 1.6 * noise(x / 5, z / 5, 8.8)
		if up < 0.6 then
			-- boats come and go here: open water beside it and out from its end
			if side < half + 7 + ragged - 0.1 * along and along < CFG.Lane then return end
		elseif along < CFG.Path then
			local off = track - math.max(half * 0.75, 1.5) - 0.6 * ragged * math.min(1, along / 6)
			if off < 0 then return end -- walked bare
			if off < 3 then -- where nobody quite steps the grass gathers
				put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.3 + 0.5 * a, 1.15 + 0.55 * b, turn, 0.92, false)
				if b < 0.12 then put(list, x, y, z, "Dock", 2, 1.7, turn, 0.95, true) end
				return
			end
		end
	end
	if up < 0.25 then
		if drift > 0.62 and b < 0.62 * quiet then
			local tall = 0.72 + 0.4 * c
			local kind = if noise(x / 14, z / 14, 5.1) > -0.05 then "Reed" else "Cattail"
			put(list, x, y - 0.1, z, kind, (if kind == "Reed" then 4.4 else 3) * (0.8 + 0.3 * a), (if kind == "Reed" then 6.6 else 5.2) * tall, lean, 0.88 + 0.2 * c, true)
		elseif not flows and drift < 0.42 and up < -0.5 and b < 0.16 * quiet then
			put(list, x, water + 0.12, z, "Lily", 3.4 + 2 * a, 0.26, turn, 0.9 + 0.2 * c, true)
		elseif up > -0.5 and b < 0.55 then
			put(list, x, y - 0.1, z, "Sedge", 2.2 + 0.9 * a, 1.5 + 0.7 * c, turn, 0.85 + 0.2 * c, true)
		end
	elseif up < CFG.WetEdge then
		if b < 0.5 * quiet then
			put(list, x, y - 0.05, z, "Sedge", 2 + a, 1.1 + 0.8 * c, turn, 0.9 + 0.2 * c, true)
		elseif b < 0.6 * quiet then
			put(list, x, y, z, "Dock", 2.1, 1.7, turn, 0.95, true)
		elseif b < 0.92 then
			put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.2 + 0.6 * a, 0.7 + 0.5 * c, turn, 0.85, false)
		end
		put(list, x + 0.7 * (b - 0.5), y, z + 0.7 * (c - 0.5), if a < 0.5 then "Trodden1" else "Trodden2", 2.6 + a, 0.55, turn + 2, 0.85, false)
	else
		put(list, x, y, z, if c < 0.5 then "Tuft1" else "Tuft2", 2.4 + 0.6 * a, 0.75 + 0.5 * b, turn, 0.92, false)
		put(list, x + b - 0.5, y, z + c - 0.5, if a < 0.5 then "Trodden1" else "Trodden2", 3 + a, 0.7, turn + 2, 0.9, false)
		if a < 0.05 then put(list, x, y, z, "Dandelion", 1.2, 0.8, turn, 1, true) end
	end
end

-- What ask.pier answers, for a set of { x, z, wx, wz (the way people walk), long, half (half its length and width) }.
function Ground.nearPier(set, x, z)
	local best, along, side, half, track = math.huge, nil, 0, 0, 0
	for _, q in set do
		local dx, dz = x - q.x, z - q.z
		local far = q.long + CFG.Path
		if dx > far or dx < -far or dz > far or dz < -far then continue end
		if q.long < 1.5 then -- a single post
			local d = math.sqrt(dx * dx + dz * dz)
			if not along and d < 4.5 then along, side, half, track = 0, d, -2.5, d end
			continue
		end
		local u, v = math.max(math.abs(dx * q.wx + dz * q.wz) - q.long, 0), dz * q.wx - dx * q.wz
		local bend = if (q.x * 0.37 + q.z * 0.73) % 1 < 0.5 then 1 else -1
		-- the trodden line: straight up from the pier, then round a corner and along the water
		local t = math.abs(v)
		if u > CFG.Turn then t = math.sqrt(t * t + (u - CFG.Turn) ^ 2) end
		if v * bend > 0 then t = math.min(t, math.abs(u - CFG.Turn - 0.8 * noise(v / 9, q.x / 7, 3.3))) end
		v = math.abs(v)
		local near = u + math.min(v, t)
		if u < CFG.Path and v < CFG.Path and math.min(v, t) < q.half + 12 and near < best then
			best, along, side, half, track = near, u, v, q.half, t
		end
	end
	return along, side, half, track
end

function Ground.plants(cx, cz, ask)
	local list, size = {}, CFG.Tile
	local rng = Random.new(cx * 73856093 + cz * 19349663 + 11)
	local x0, z0 = cx * size, cz * size
	local n = CFG.TroddenCells
	local cell = size / n
	-- a tile well inside the camp need not look for the meadow's edge
	local inland = true
	for i = -1, 3 do
		for j = -1, 3 do inland = inland and ask.piece(x0 + (i + 0.5) * size / 3, z0 + (j + 0.5) * size / 3, true) == "Trodden" end
	end
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = x0 + (i + rng:NextNumber()) * cell, z0 + (j + rng:NextNumber()) * cell
			local kind, y, wear, water, flows = ask.piece(x, z)
			if kind and kind ~= "Paved" and not ask.open(x, y, z) then
				kind = nil
			end
			if kind == "Trodden" then
				trodden(list, x, y, z, wear, rng, ask, inland)
			elseif kind == "Bank" and water then
				bank(list, x, y, z, wear, water, flows, rng, ask)
			end
			ask.rest()
		end
	end
	paved(list, x0, z0, rng, ask)
	return list
end

---------------------------------------------------------------------------
-- The real world: which pieces are marked, and what the rays find
---------------------------------------------------------------------------
local KINDS = { "Trodden1", "Trodden2", "Joint", "Wallweed", "Reed", "ReedFar", "Cattail", "Sedge", "Lily" }
Ground.KINDS = KINDS -- the meshes only this module uses

local TAG, PIER = "GroundUse", "Mooring"
local piers = {} -- [piece] = where it lies
local HUGE = 4096 -- a piece over more tiles than this is kept on a list of its own
local cells, large, boxes = {}, {}, {} -- [tile] = { [piece] = true }; { [piece] = box }; [piece] = box
local lists, building, count = {}, {}, 0
local conns = {}
local around = nil -- the caller's RaycastParams
local function key(cx, cz) return cx * 131072 + cz end

local function eachCell(b, fn)
	for cx = b.x0 // CFG.Tile, b.x1 // CFG.Tile do
		for cz = b.z0 // CFG.Tile, b.z1 // CFG.Tile do fn(key(cx, cz)) end
	end
end
function Ground.forget(x0, z0, x1, z1)
	if next(lists) == nil and next(building) == nil then return end
	x0, z0, x1, z1 = x0 - CFG.Look, z0 - CFG.Look, x1 + CFG.Look, z1 + CFG.Look -- a wall counts for the tile beside it too
	if (x1 - x0) * (z1 - z0) > HUGE * 256 then
		lists, building, count = {}, {}, 0
		return
	end
	eachCell({ x0 = x0, z0 = z0, x1 = x1, z1 = z1 }, function(k)
		if lists[k] then lists[k] = nil count -= 1 end
		building[k] = nil
	end)
end
local function add(p)
	if boxes[p] or not p:IsA("BasePart") or not Ground.USES[p:GetAttribute("Ground")] then return end
	local cf, sz = p.CFrame, p.Size
	local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
	local hx = (math.abs(r.X) * sz.X + math.abs(u.X) * sz.Y + math.abs(l.X) * sz.Z) / 2
	local hy = (math.abs(r.Y) * sz.X + math.abs(u.Y) * sz.Y + math.abs(l.Y) * sz.Z) / 2
	local hz = (math.abs(r.Z) * sz.X + math.abs(u.Z) * sz.Y + math.abs(l.Z) * sz.Z) / 2
	local at = cf.Position
	local b = { x0 = at.X - hx, x1 = at.X + hx, z0 = at.Z - hz, z1 = at.Z + hz, y0 = at.Y - hy, y1 = at.Y + hy }
	boxes[p] = b
	if (hx * 2 / CFG.Tile + 1) * (hz * 2 / CFG.Tile + 1) > HUGE then
		large[p] = b
	else
		eachCell(b, function(k)
			local c = cells[k]
			if not c then c = {} cells[k] = c end
			c[p] = true
		end)
	end
	Ground.forget(b.x0, b.z0, b.x1, b.z1)
end
local function remove(p)
	local b = boxes[p]
	if not b then return end
	boxes[p], large[p] = nil, nil
	eachCell(b, function(k)
		local c = cells[k]
		if c then
			c[p] = nil
			if next(c) == nil then cells[k] = nil end
		end
	end)
end

local function addPier(p)
	if piers[p] or not p:IsA("BasePart") then return end
	local cf, sz = p.CFrame, p.Size
	local way, long, wide = cf.RightVector, sz.X, sz.Z
	if sz.Z > sz.X then way, long, wide = cf.LookVector, sz.Z, sz.X end
	local flat = math.max(math.sqrt(way.X * way.X + way.Z * way.Z), 1e-3)
	local at = cf.Position
	piers[p] = { x = at.X, z = at.Z, wx = way.X / flat, wz = way.Z / flat, long = long / 2, half = wide / 2 }
	local r = long / 2 + CFG.Path
	Ground.forget(at.X - r, at.Z - r, at.X + r, at.Z + r)
end
local function removePier(p) piers[p] = nil end
function Ground.pier(x, z)
	return Ground.nearPier(piers, x, z)
end

local function waterAt(p, x, z)
	local y = p:GetAttribute("WaterY")
	local slope = y and p:GetAttribute("WaterSlope")
	if slope then
		local at = p.Position
		y += slope.X * (x - at.X) + slope.Z * (z - at.Z)
	end
	return y
end
function Ground.meadow(p, at)
	local y = waterAt(p, at.X, at.Z)
	if not y or at.Y - y < CFG.Meadow or at.Y - y > (p:GetAttribute("MeadowTo") or math.huge) then return false end
	if next(piers) == nil then return true end
	local along, _, half, track = Ground.pier(at.X, at.Z)
	return not along or along > CFG.Path or track > math.max(half, 1.5) + 3
end

function Ground.start(params)
	around = params
	if #conns > 0 then return end
	local Tags = game:GetService("CollectionService")
	for _, p in Tags:GetTagged(PIER) do addPier(p) end
	table.insert(conns, Tags:GetInstanceAddedSignal(PIER):Connect(addPier))
	table.insert(conns, Tags:GetInstanceRemovedSignal(PIER):Connect(removePier))
	for _, p in Tags:GetTagged(TAG) do add(p) end
	table.insert(conns, Tags:GetInstanceAddedSignal(TAG):Connect(add))
	table.insert(conns, Tags:GetInstanceRemovedSignal(TAG):Connect(remove))
end
function Ground.stop()
	for _, c in conns do c:Disconnect() end
	table.clear(conns)
	cells, large, boxes, lists, building, count, piers = {}, {}, {}, {}, {}, 0, {}
end

-- Parts people are meant to walk on, by the names the map gives them. One that lies level with the marked ground is not
-- seen by a ray from above, so they are gathered once per tile.
local function isWay(name)
	name = string.lower(name)
	return name == "walk" or name == "nograss" or string.match(name, "path$") ~= nil or string.match(name, "^road") ~= nil
		or string.find(name, "_road_", 1, true) ~= nil or string.match(name, "^stair") ~= nil
end
Ground.isWay = isWay
local function waysIn(cx, cz, y0, y1)
	local found, size = {}, CFG.Tile + 2 * CFG.Look
	local over = OverlapParams.new()
	over.FilterType = Enum.RaycastFilterType.Exclude
	over.FilterDescendantsInstances = around.FilterDescendantsInstances
	for _, p in workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * CFG.Tile, (y0 + y1) / 2, (cz + 0.5) * CFG.Tile), Vector3.new(size, y1 - y0 + 6, size), over) do
		if not boxes[p] and isWay(p.Name) then table.insert(found, { p.CFrame, p.Size.X / 2 + CFG.Kept, p.Size.Y / 2, p.Size.Z / 2 + CFG.Kept }) end
	end
	return found
end

local function real(pieces, y0, y1, rest, ways)
	local only = RaycastParams.new()
	only.FilterType = Enum.RaycastFilterType.Include
	only.FilterDescendantsInstances = pieces
	local ask = { rest = rest or function() end, pier = if next(piers) then Ground.pier else nil }
	function ask.piece(x, z, rough)
		-- the marked piece itself, also under the eaves of a roof
		local hit = workspace:Raycast(Vector3.new(x, y1 + 1, z), Vector3.new(0, y0 - y1 - 2, 0), only)
		if not hit or hit.Normal.Y < 0.6 then return nil end
		local p, y = hit.Instance, hit.Position.Y
		if not rough then
			local top = workspace:Raycast(Vector3.new(x, y + 2.6, z), Vector3.new(0, -2.55, 0), around)
			if top and not boxes[top.Instance] then return nil end -- a crate, a step, a road over it
			for _, w in ways do
				local at = w[1]:PointToObjectSpace(Vector3.new(x, y, z))
				if math.abs(at.X) < w[2] and math.abs(at.Z) < w[4] and at.Y > -w[3] - 2.6 and at.Y < w[3] + 1.2 then return nil end
			end
		end
		return p:GetAttribute("Ground"), y, p:GetAttribute("Wear") or CFG.Wear, waterAt(p, x, z), p:GetAttribute("WaterSlope") ~= nil
	end
	function ask.wall(x, y, z, dx, dz, reach)
		local hit = workspace:Raycast(Vector3.new(x, y, z), Vector3.new(dx * reach, 0, dz * reach), around)
		local p = hit and hit.Instance
		if not p or boxes[p] or not p.Anchored then return nil end -- a cart rolls on: no weed grows round it
		local n = hit.Normal
		local flat = math.sqrt(n.X * n.X + n.Z * n.Z)
		if flat < 0.5 then return nil end
		-- a house is one box with its front drawn on it: the door is taken to be in the middle
		local door, sz = nil, p.Size
		if sz.Y >= 10 and sz.X >= 14 and sz.Z >= 14 then
			local at, face = p.CFrame:PointToObjectSpace(hit.Position), p.CFrame:VectorToObjectSpace(n)
			door = math.abs(if math.abs(face.X) > math.abs(face.Z) then at.Z else at.X) < CFG.Door
		end
		return hit.Distance, n.X / flat, n.Z / flat, door
	end
	function ask.open(x, y, z)
		-- from above, so that a spot inside a solid house is not taken for open ground
		return workspace:Raycast(Vector3.new(x, y + CFG.Sky, z), Vector3.new(0, 1 - CFG.Sky, 0), around) == nil
	end
	return ask
end

function Ground.tile(cx, cz, rest)
	local k = key(cx, cz)
	if lists[k] then return lists[k] end
	local pieces, y0, y1 = {}, math.huge, -math.huge
	local function take(p)
		local b = boxes[p]
		table.insert(pieces, p)
		y0, y1 = math.min(y0, b.y0), math.max(y1, b.y1)
	end
	for p in cells[k] or {} do take(p) end
	for p, b in large do
		if b.x0 < (cx + 1) * CFG.Tile and b.x1 > cx * CFG.Tile and b.z0 < (cz + 1) * CFG.Tile and b.z1 > cz * CFG.Tile then take(p) end
	end
	if #pieces == 0 then return nil end
	-- the neighbours' pieces too: the edge of a tile looks a few studs further
	local own = {}
	for _, p in pieces do own[p] = true end
	for i = -1, 1 do
		for j = -1, 1 do
			for p in cells[key(cx + i, cz + j)] or {} do
				if not own[p] then own[p] = true take(p) end
			end
		end
	end
	building[k] = true
	local list = Ground.plants(cx, cz, real(pieces, y0, y1, rest, waysIn(cx, cz, y0, y1)))
	if building[k] then
		building[k] = nil
		if count >= 900 then lists, count = {}, 0 end
		if not lists[k] then count += 1 end
		lists[k] = list
	end
	return list
end

return Ground
]===]

sw("GrassSystem",SWAPS) sw("GrassBiomes",WOODS) RS.GrassMeadowMeshes.Source=MESHES mk("GrassGround",GROUND) end
do
local SWAPS = {
	GrassSystem = {
		{ [===[
		if ok then Cover.Ground = mod else warn("[GrassSystem] GrassGround failed to load:", mod) end
	end
]===], [===[
		if ok then Cover.Ground = mod else warn("[GrassSystem] GrassGround failed to load:", mod) end
	end
	-- the floors of the five woods come with it, once their shapes are installed
	m = Cover.Ground and ReplicatedStorage:FindFirstChild("GrassWoodFloor")
	if m then
		local ok, mod = pcall(require, m)
		if ok then Cover.Floor = mod else warn("[GrassSystem] GrassWoodFloor failed to load:", mod) end
	end
]===] },
		{ [===[
	Cover.Rings.Use = Cover.Use
	Cover.meshOf, Cover.variantOf = {}, {}
]===], [===[
	Cover.Rings.Use = Cover.Use
	local floor = if Cover.Use and Cover.Floor and Cover.Look.hasFloor(source) then Cover.Floor else nil
	if Cover.Ground then Cover.Ground.Floor = floor end
	Cover.Look.Floor = floor
	if floor then floor.start(Cover.groundAt, Cover.Ground.isWay) end
	Cover.meshOf, Cover.variantOf = {}, {}
]===] },
		{ [===[

-- Places a chunk's blades once. Returns nil to try again later when nothing
]===], [===[

Cover.groundAt = groundAt

-- Places a chunk's blades once. Returns nil to try again later when nothing
]===] },
		{ [===[
			end)
]===], [===[
			end, topY)
]===] },
		{ [===[
					data[data.n].still = low
				end
]===], [===[
					data[data.n].still = low
					if p.sx then data[data.n].yaw = Look.leaning(CFrame.new(), p) * data[data.n].yaw end
				end
]===] },
	},
	GrassGround = {
		{ [===[
--   Ground.tile(cx, cz, rest) -> list      Ground.plants on the real world, remembered; nil where no such ground lies
]===], [===[
--   Ground.tile(cx, cz, rest, topY) -> list  Ground.plants on the real world, remembered; nil where no such ground lies
--   Ground.Floor                           GrassWoodFloor, once GrassSystem has found its shapes: its plants come along in Ground.tile
]===] },
		{ [===[
function Ground.forget(x0, z0, x1, z1)
	if next(lists) == nil and next(building) == nil then return end
]===], [===[
function Ground.forget(x0, z0, x1, z1)
	if Ground.Floor then Ground.Floor.forget(x0, z0, x1, z1) end
	if next(lists) == nil and next(building) == nil then return end
]===] },
		{ [===[
function Ground.tile(cx, cz, rest)
]===], [===[
local function usedTile(cx, cz, rest)
]===] },
		{ [===[
	return list
end

return Ground
]===], [===[
	return list
end
-- topY: from how high to look for a wood's floor
function Ground.tile(cx, cz, rest, topY)
	local used = usedTile(cx, cz, rest)
	local floor = if Ground.Floor then Ground.Floor.tile(cx, cz, topY, rest) else nil
	if not (used and floor) then return used or floor end
	local both = table.clone(used)
	table.move(floor, 1, #floor, #both + 1, both)
	return both
end

return Ground
]===] },
	},
	GrassRings = {
		{ [===[
local SMALL = { Joint = true, Dandelion = true, Trodden1 = true, Trodden2 = true }
]===], [===[
local SMALL = { Joint = true, Dandelion = true, Trodden1 = true, Trodden2 = true, PaleCaps = true }
]===] },
		{ [===[
		plane = CFrame.new(p.x, if Meadow.FLAT[p.kind] then p.y + 0.08 else p.y, p.z), turn = p.turn,
]===], [===[
		plane = Meadow.leaning(CFrame.new(p.x, if Meadow.FLAT[p.kind] then p.y + 0.08 else p.y, p.z), p), turn = p.turn,
]===] },
		{ [===[
					end) or {} do
]===], [===[
					end, topY) or {} do
]===] },
	},
	GrassMeadow = {
		{ [===[
Meadow.FLAT = { Lily = true }
]===], [===[
Meadow.FLAT = { Lily = true, Ivy = true, IvyFar = true, PaleCaps = true, WoodMoss = true, WoodDrift = true }
-- the plants of GrassWoodFloor: everything else works without them
local FLOOR = { LaceFern = true, LaceFernFar = true, PaleCaps = true, Bilberry = true, BilberryFar = true, Ivy = true,
	IvyFar = true, Shoots = true, ShootsFar = true, WoodBell = true, WoodBellFar = true, WoodMoss = true, WoodDrift = true }
]===] },
		{ [===[
	if bare > 0.4 then weeds, stands = weeds * 0.35, 0 end
	spot.stands, spot.weeds = stands, weeds
]===], [===[
	if bare > 0.4 then weeds, stands = weeds * 0.35, 0 end
	local wood = Meadow.Floor and Meadow.Floor.meadow(x, z, shade)
	if wood then -- one of the five woods: its own floor
		local k = if wood.Bare then 1 else ss(0.15, 0.5, shade)
		spot.density *= 1 + (wood.Density - 1) * k
		spot.height *= 1 + (wood.Height - 1) * k
		spot.color = spot.color:Lerp(wood.Color, wood.Mix * k)
		weeds *= 1 - k -- its ferns, nettles and brambles come from GrassWoodFloor
		if wood.Bare then stands = 0 end
	end
	spot.stands, spot.weeds = stands, weeds
]===] },
		{ [===[
		if not (part and part:IsA("MeshPart")) and string.sub(name, -6) ~= "Single" and not USED[name] then return false end
]===], [===[
		if not (part and part:IsA("MeshPart")) and string.sub(name, -6) ~= "Single" and not USED[name] and not FLOOR[name] then return false end
]===] },
		{ [===[
end
-- The colour of one of GrassGround's plants: its own, or that of the grass there.
function Meadow.useColor(p)
	if p.own then
]===], [===[
end
function Meadow.hasFloor(folder)
	for name in FLOOR do
		if not MESH[name] or not folder:FindFirstChild(name) then return false end
	end
	return true
end
-- A plant that lies low follows the slope it stands on.
function Meadow.leaning(cf, p)
	local rise = math.sqrt((p.sx or 0) ^ 2 + (p.sz or 0) ^ 2)
	if rise < 0.02 then return cf end
	return cf * CFrame.fromAxisAngle(Vector3.new(-p.sz / rise, 0, p.sx / rise), math.atan(rise))
end
-- The colour of one of GrassGround's plants: its own, or that of the grass there.
function Meadow.useColor(p)
	if p.r then
		local k = if look then LOOK.Weeds else 1
		return Color3.new(math.min(1, p.r * k), math.min(1, p.g * k), math.min(1, p.b * k))
	end
	if p.own then
]===] },
	},
	GrassMeadowMeshes = {
		{ [===[
	PoppyFar = { W = 1.791, H = 2.695, Size = Vector3.new(0.9498, 1.0000, 0.7220), Off = Vector3.new(0.0251, 0.5000, -0.0385), Tris = 152 },
	Clump1Single = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 72 },
	Sward1Single = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 150 },
}
]===], [===[
	PoppyFar = { W = 1.791, H = 2.695, Size = Vector3.new(0.9498, 1.0000, 0.7220), Off = Vector3.new(0.0251, 0.5000, -0.0385), Tris = 152 },
	LaceFern = { W = 3.971, H = 1.531, Size = Vector3.new(0.9336, 0.9673, 0.9196), Off = Vector3.new(-0.0041, 0.5163, 0.0402), Tris = 558 },
	PaleCaps = { W = 1.578, H = 0.974, Size = Vector3.new(0.7846, 1.0000, 0.9238), Off = Vector3.new(-0.0140, 0.5000, 0.0381), Tris = 322 },
	Bilberry = { W = 2.828, H = 1.096, Size = Vector3.new(0.9544, 1.0000, 0.9042), Off = Vector3.new(0.0228, 0.5000, 0.0276), Tris = 872 },
	Ivy = { W = 4.564, H = 0.555, Size = Vector3.new(0.9609, 0.9640, 0.9398), Off = Vector3.new(0.0196, 0.5180, 0.0114), Tris = 840 },
	Shoots = { W = 5.315, H = 3.143, Size = Vector3.new(0.9708, 1.0000, 0.9942), Off = Vector3.new(0.0008, 0.5000, -0.0029), Tris = 624 },
	LaceFernFar = { W = 3.867, H = 1.517, Size = Vector3.new(0.9206, 0.7938, 0.9787), Off = Vector3.new(0.0148, 0.6031, 0.0106), Tris = 156 },
	BilberryFar = { W = 2.805, H = 1.035, Size = Vector3.new(0.9523, 0.8237, 0.9586), Off = Vector3.new(-0.0239, 0.5881, -0.0020), Tris = 156 },
	IvyFar = { W = 4.838, H = 0.542, Size = Vector3.new(0.9489, 0.7179, 0.8409), Off = Vector3.new(0.0255, 0.6411, 0.0505), Tris = 280 },
	ShootsFar = { W = 5.179, H = 2.973, Size = Vector3.new(0.9920, 1.0000, 0.9906), Off = Vector3.new(0.0023, 0.5000, -0.0047), Tris = 168 },
	WoodBellFar = { W = 3.321, H = 1.837, Size = Vector3.new(0.8809, 1.0000, 0.7409), Off = Vector3.new(-0.0595, 0.5000, -0.0373), Tris = 82 },
	Clump1Single = { W = 2.899, H = 1.482, Size = Vector3.new(0.8697, 1.0000, 0.9111), Off = Vector3.new(0.0652, 0.5000, -0.0444), Tris = 72 },
	Sward1Single = { W = 5.923, H = 1.253, Size = Vector3.new(0.9943, 1.0000, 0.9886), Off = Vector3.new(0.0028, 0.5000, -0.0057), Tris = 150 },
	WoodBell = { W = 3.398, H = 1.889, Size = Vector3.new(1.0000, 1.0000, 0.9149), Off = Vector3.new(0.0000, 0.5000, 0.0000), Tris = 400 },
	WoodMoss = { W = 4.802, H = 0.992, Size = Vector3.new(1.0000, 1.0000, 0.6599), Off = Vector3.new(0.0000, 0.4200, 0.0000), Tris = 400 },
	WoodDrift = { W = 12.149, H = 1.842, Size = Vector3.new(1.0000, 1.0000, 0.5387), Off = Vector3.new(0.0000, 0.4200, 0.0000), Tris = 400 },
}
]===] },
	},
}
local NEW = {
	GrassWoodFloor = [===[
--!native
--!optimize 2
-- GrassWoodFloor: what grows on the floor of each of the five woods, every wood its own.
-- ModuleScript for ReplicatedStorage, client only. Owner: grass thread. NOT in the game yet; the drawings use the same rules
-- (tools/grass/wood_floor.py). GrassGround adds Floor.tile to its own plants once the shapes in Floor.NEW are there.
--
--   Floor.WOODS[name]                       the recipe, layer by layer, large plants first
--   Floor.plants(name, cx, cz, ask) -> list everything on a 16-stud tile, always the same for the same tile:
--                                          { x, y, z, sx, sz, kind, w, h, turn, r, g, b }   w, h in studs; sx, sz = slope, for what lies low; r, g, b multiplies the mesh's colours
--       ask.ground(x, z) -> y               or nil where nothing may grow (water, a floor, a building)
--       ask.path(x, z) -> studs from the nearest path's edge
--       ask.near(x, z, group, reach) -> d, turn   studs to the edge of the nearest Trunk, Stone, Wall, Stump, Yard, Bed, and how it
--                                       is turned (leaves lie along a wall); nil beyond reach. Edge = the rim of a yard
--       ask.inside(x, z) -> 0..1            how deep in the wood, near its rim less grows (may be left out)
--       ask.things(cx, cz, group) -> list   the things of a group whose middle lies on this tile: { x, z, size }
--   Floor.start(groundAt), Floor.stop()     groundAt(x, z, fromY) -> position or nil: where the meadow could grow
--   Floor.tile(cx, cz, topY, rest) -> list  Floor.plants on the real world, remembered; nil outside the five woods
--   Floor.woodAt(x, z) -> name or nil       which wood a spot belongs to
--   Floor.meadow(x, z, shade) -> { Density, Height, Color, Mix, Bare } or nil   what the wood does to the meadow's own grass
--   Floor.forget(x0, z0, x1, z1)            something arrived over this box: work it out again when asked
--   The grass layers (Grass = true) are for drawings: in the game the meadow's own blades follow Floor.meadow instead.
--   Kinds named Game_ are stand-ins for the woods' own models, for drawings (ask.extra = true). In the game a layer with
--   Own grows that model itself: Floor.BORROWED says which one, the installer copies it into GrassMeadowParts, nothing is
--   uploaded. OwnColor = its tint. A layer without Own is left to the models that stand there.

local Floor = {}
local TILE = 16
Floor.TILE = TILE

local noise, clamp = math.noise, math.clamp
local function fbm(x, z, s) return noise(x, z, s) + 0.5 * noise(x * 2.1, z * 2.1, s + 3.3) end
local function rgb(r, g, b) return { r / 255, g / 255, b / 255 } end
local WHITE = { rgb(228, 228, 228), rgb(255, 255, 255) }

-- A layer: Kinds (one is picked), Cell (studs between two places), Base (chance 0..1 before anything else), Patch (how much
-- drifts add or take, over Scale studs; patches with the same Seed lie in the same spots), By = { group = { reach, gain } },
-- Path = nothing nearer than this to a path, Verge = { reach, gain } more beside the path, W and H = { low, high },
-- Room = no other roomy plant nearer than this, Clear = studs kept from trunks and stones, Color = { one, other }.
local function grass(t)
	return { Kinds = { "Tuft1", "Tuft2" }, Cell = t.Cell or 1.6, Base = t.Base, Patch = t.Patch or 0.6, Scale = t.Scale or 15, Seed = t.Seed or 3, Path = t.Path or 1.2,
		By = t.By, W = { 1.9, 2.7 }, H = t.H or { 0.5, 1.1 }, Color = t.Color, Clear = 0.3, Verge = t.Verge, Under = true, Grass = true }
end
-- the last studs to a path: pressed and short, so that grass never stops in a line
local function pressed(color, base)
	return { Kinds = { "Trodden1", "Trodden2" }, Cell = 1.9, Base = base or 0.05, Patch = 0.5, Scale = 7, Seed = 9, Path = 0.3, Verge = { 7, 0.55 },
		W = { 2.2, 3.4 }, H = { 0.3, 0.5 }, Color = color, Clear = 0.3, Under = true, Grass = true }
end

local GREEN = { rgb(88, 112, 66), rgb(120, 136, 78) }
Floor.WOODS = {
	-- moss over everything; lacy fern in drifts; small pale mushrooms and one ring of them
	Elven = {
		{ Kinds = { "Game_MossPad" }, Own = "WoodMoss", OwnColor = { rgb(196, 222, 214), rgb(226, 236, 226) }, Cell = 4.2, Base = -0.05, Patch = 0.5, Scale = 19, Seed = 1, Path = 4, By = { Trunk = { 6, 0.7 }, Stone = { 6, 0.7 } }, W = { 3, 6 }, H = { 0.4, 0.8 }, Room = 1.2, Color = { rgb(88, 116, 94), rgb(108, 126, 98) } },
		{ Kinds = { "LaceFern" }, Cell = 2.2, Base = 0.24, Patch = 1.5, Scale = 21, Seed = 21, Path = 2.6, W = { 2.6, 4.2 }, H = { 1.1, 1.9 }, Room = 1.05, Clear = 1, Color = { rgb(180, 204, 186), rgb(232, 226, 190) } },
		{ Kinds = { "PaleCaps" }, Cell = 3, Base = -0.16, Patch = 0.4, Scale = 9, Seed = 33, Path = 1, By = { Trunk = { 4, 0.35 } }, W = { 0.8, 1.4 }, H = { 0.4, 0.75 }, Color = WHITE },
		{ Ring = "PaleCaps", Around = "Ring", At = { -12.5, 9.5 }, Radius = 4.2, Count = 21, W = { 0.7, 1.15 }, H = { 0.45, 0.8 }, Color = WHITE },
		grass({ Cell = 1.25, Base = 0.5, Patch = 0.8, Scale = 17, Seed = 44, H = { 0.4, 1 }, Color = { rgb(112, 138, 92), rgb(160, 172, 110) } }),
		pressed({ rgb(120, 146, 88), rgb(158, 172, 104) }),
	},
	-- needles: bare. Bilberry and pale moss only where the stones are warm; grass lies flat where the deer sleep
	Hollow = {
		{ Kinds = { "Bilberry" }, Cell = 2.9, Base = -0.34, Patch = 0.55, Scale = 15, Seed = 5, Path = 2.4, By = { Stone = { 17, 0.95 } }, W = { 2.4, 4.2 }, H = { 0.8, 1.5 }, Room = 1.1, Clear = 0.6, Color = { rgb(220, 224, 200), rgb(255, 244, 214) } },
		{ Kinds = { "Game_MossPad" }, Own = "WoodMoss", Cell = 3.4, Base = -0.3, Patch = 0.4, Scale = 11, Seed = 1, Path = 1.2, By = { Stone = { 11, 0.95 } }, W = { 2.2, 4.8 }, H = { 0.35, 0.8 }, Room = 1.2, Color = { rgb(212, 208, 186), rgb(236, 230, 206) } },
		{ Ring = "Trodden1", Around = "Bed", At = { 0, 0 }, Radius = 3.2, Count = 11, Fill = true, W = { 2.6, 3.6 }, H = { 0.3, 0.5 }, Color = { rgb(178, 160, 108), rgb(204, 182, 124) } },
		grass({ Base = -0.2, Patch = 0.42, Scale = 13, Seed = 47, By = { Stone = { 15, 0.3 }, Bed = { 9, 0.5 } }, H = { 0.4, 1.0 }, Color = { rgb(160, 150, 98), rgb(192, 174, 114) } }),
	},
	-- bluebells lead, in wide drifts up to three studs from the path; short gold-green grass; oak leaves blown against the old walls
	Golden = {
		{ Kinds = { "Game_Drift" }, Own = "WoodDrift", Along = true, Cell = 4, Base = -0.6, Patch = 0.3, Scale = 11, Seed = 6, Path = 1.8, By = { Wall = { 5, 1.6 }, Built = { 4, 1.1 } }, W = { 6, 10 }, H = { 0.7, 1.5 }, Room = 2.5, Clear = -1, Color = WHITE },
		{ Kinds = { "Game_Bell" }, Own = "WoodBell", Cell = 2.9, Base = 0.3, Patch = 2.4, Scale = 30, Seed = 61, Path = 3.2, W = { 3.6, 5.2 }, H = { 1.7, 2.6 }, Room = 0.8, Clear = 0.5, Color = WHITE },
		{ Kinds = { "LaceFern" }, Cell = 4, Base = -0.25, Patch = 0.5, Scale = 23, Seed = 21, Path = 5, By = { Wall = { 7, 0.45 }, Trunk = { 7, 0.25 } }, W = { 2.4, 3.6 }, H = { 1.1, 1.8 }, Room = 1.2, Clear = 0.8, Color = { rgb(255, 232, 168), rgb(255, 214, 140) } },
		{ Kinds = { "Game_Caps" }, Cell = 5, Base = -0.2, Patch = 0.15, Scale = 9, Seed = 33, Path = 2, By = { Trunk = { 3.5, 0.5 } }, W = { 2, 3.4 }, H = { 0.8, 1.4 }, Color = WHITE },
		grass({ Base = 0.5, Patch = 0.6, Scale = 15, Seed = 44, H = { 0.55, 1.2 }, Color = { rgb(160, 154, 62), rgb(212, 182, 74) } }),
		pressed({ rgb(178, 164, 72), rgb(212, 186, 82) }, 0.12),
	},
	-- the burner's yard is trodden black; whatever boots leave alone stands at its edge, and the stumps shoot again
	Working = {
		{ Ring = "Shoots", Around = "Stump", At = { 0, 0 }, Radius = 0, Count = 1, Chance = 0.7, Sized = true, W = { 1, 1.15 }, H = { 2.4, 4 }, Color = { rgb(226, 232, 200), rgb(255, 250, 214) } },
		{ Kinds = { "Bramble" }, Cell = 3.8, Base = -0.3, Patch = 0.7, Scale = 15, Seed = 71, Path = 2.4, By = { Edge = { 15, 1.05 } }, W = { 4.6, 6.6 }, H = { 1.3, 2.2 }, Room = 1.8, Clear = 1, Color = { rgb(214, 214, 190), rgb(240, 232, 204) } },
		{ Kinds = { "Nettle" }, Cell = 1.9, Base = -0.3, Patch = 1, Scale = 11, Seed = 73, Path = 1.4, By = { Edge = { 11, 0.95 }, Built = { 6, 0.5 } }, W = { 2.2, 3.2 }, H = { 1.8, 3.1 }, Room = 0.8, Clear = 0.4, Color = { rgb(196, 198, 164), rgb(228, 222, 188) } },
		{ Kinds = { "Dock" }, Cell = 5, Base = -0.05, Patch = 0.3, Scale = 9, Seed = 75, Path = 1.2, By = { Edge = { 10, 0.25 } }, W = { 2, 2.8 }, H = { 1.5, 2.3 }, Clear = 0.5, Color = WHITE },
		grass({ Base = 0.4, Patch = 0.75, Scale = 14, Seed = 44, By = { Yard = { 26, -1.2 } }, H = { 0.5, 1.15 }, Color = { rgb(132, 144, 80), rgb(172, 172, 98) } }),
		pressed({ rgb(122, 124, 78), rgb(154, 148, 96) }, 0.18),
	},
	-- wine-red leaves blown against the terraces; ivy over the ground; tall dry grass
	Vine = {
		{ Kinds = { "Game_DriftWine" }, Own = "WoodDrift", OwnColor = { rgb(214, 112, 100), rgb(255, 150, 120) }, Along = true, Cell = 3.6, Base = -0.5, Patch = 0.4, Scale = 11, Seed = 6, Path = 0.4, By = { Wall = { 6, 1.7 }, Trunk = { 4, 0.5 } }, W = { 6, 11 }, H = { 0.8, 1.7 }, Room = 2.2, Clear = -1, Color = WHITE },
		{ Kinds = { "Ivy" }, Cell = 2.6, Base = 0.05, Patch = 0.9, Scale = 17, Seed = 81, Path = 1.2, By = { Wall = { 9, 0.6 }, Trunk = { 6, 0.45 } }, W = { 3.4, 5.4 }, H = { 0.4, 0.75 }, Room = 1, Color = { rgb(226, 230, 200), rgb(255, 250, 220) } },
		{ Kinds = { "Bramble" }, Cell = 5, Base = -0.3, Patch = 0.6, Scale = 21, Seed = 71, Path = 5, By = { Wall = { 9, 0.25 } }, W = { 4.4, 6 }, H = { 1.2, 2 }, Room = 2, Clear = 1, Color = { rgb(232, 196, 170), rgb(250, 220, 190) } },
		{ Kinds = { "Stand1", "Stand2" }, Cell = 2.6, Base = -0.12, Patch = 0.95, Scale = 19, Seed = 83, Path = 4.5, W = { 2.8, 4 }, H = { 1.7, 2.7 }, Room = 0.8, Clear = 0.5, Color = { rgb(196, 168, 104), rgb(224, 194, 122) } },
		grass({ Base = 0.3, Patch = 0.7, Scale = 15, Seed = 44, H = { 0.55, 1.35 }, Color = { rgb(168, 150, 88), rgb(208, 178, 106) } }),
		pressed({ rgb(164, 140, 88), rgb(192, 160, 102) }, 0.1),
	},
}

-- the newest kinds have a lighter form for further off, like the meadow's weeds
Floor.NEW = { "LaceFern", "LaceFernFar", "PaleCaps", "Bilberry", "BilberryFar", "Ivy", "IvyFar", "Shoots", "ShootsFar", "WoodBellFar" }
-- and these stand in the woods already: [name in GrassMeadowParts] = the part's name there
Floor.BORROWED = { WoodBell = "Bell1", WoodMoss = "MossPad0", WoodDrift = "Drift1" }

-- What each wood does to the meadow's own blades: how many stand, how high, and the colour they lean to.
local MEADOW = {
	Elven = { Density = 1, Height = 0.72, Color = Color3.fromRGB(92, 118, 72), Mix = 0.45 },
	Hollow = { Density = 0.14, Height = 0.7, Color = Color3.fromRGB(128, 116, 76), Mix = 0.7 },
	Golden = { Density = 1, Height = 0.8, Color = Color3.fromRGB(150, 136, 58), Mix = 0.65 },
	Working = { Density = 0.7, Height = 0.75, Color = Color3.fromRGB(104, 108, 62), Mix = 0.45 },
	Vine = { Density = 0.85, Height = 1.05, Color = Color3.fromRGB(150, 128, 76), Mix = 0.6 },
}

local BARE = { Density = 0, Height = 0.6, Color = Color3.fromRGB(96, 88, 62), Mix = 0.7, Bare = true } -- a trodden yard
local OPEN = 0.15 -- thinner shade than this is no wood

local CLEAR = { "Trunk", "Stone", "Wall", "Stump", "Built" }

local LOW = { Game_MossPad = true, Game_Drift = true, Game_DriftWine = true, Ivy = true, Bilberry = true, Trodden1 = true, Trodden2 = true, WoodMoss = true, WoodDrift = true }
local function add(list, L, ask, x, z, kind, b, c, turn, size, size2)
	local y = ask.ground(x, z)
	if not y then return end
	local colors = if kind == L.Own and L.OwnColor then L.OwnColor else L.Color
	local one, other = colors[1], colors[2]
	local t = clamp(0.5 + 0.9 * noise(x / 11, z / 11, 90.1) + 0.35 * (c - 0.5), 0, 1)
	-- what lies low follows the slope: how much the ground rises per stud along x and z
	local sx, sz = 0, 0
	if LOW[kind] then
		local e = math.max(size * 0.35, 0.8)
		sx, sz = ((ask.ground(x + e, z) or y) - (ask.ground(x - e, z) or y)) / (2 * e), ((ask.ground(x, z + e) or y) - (ask.ground(x, z - e) or y)) / (2 * e)
	end
	table.insert(list, { x = x, y = y, z = z, sx = sx, sz = sz, kind = kind, w = size, h = size2, turn = turn,
		r = one[1] + (other[1] - one[1]) * t, g = one[2] + (other[2] - one[2]) * t, b = one[3] + (other[3] - one[3]) * t })
end

local function scatter(list, taken, index, L, cx, cz, ask)
	local rest = ask.rest
	local rng = Random.new(cx * 73856093 + cz * 19349663 + index * 83492791 + 17)
	local n = math.max(1, math.round(TILE / L.Cell))
	local cell = TILE / n
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			local x, z = (cx * n + i + rng:NextNumber()) * cell, (cz * n + j + rng:NextNumber()) * cell
			local a, b, c, d = rng:NextNumber(), rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			if rest then rest() end
			local path = ask.path(x, z) + 1.1 * noise(x / 4.3, z / 4.3, 15.2)
			if path < L.Path then continue end
			local v, along = L.Base + L.Patch * fbm(x / L.Scale, z / L.Scale, L.Seed), nil
			if ask.inside then v -= 0.8 * (1 - ask.inside(x, z)) end
			if L.Verge then v += L.Verge[2] * math.max(0, 1 - path / L.Verge[1]) end
			if L.By then
				for group, rule in L.By do
					local far, lies = ask.near(x, z, group, rule[1])
					if far and L.Along then along = lies end
					if far then v += rule[2] * (1 - far / rule[1]) end
				end
			end
			if a > v then continue end
			local free = true
			local keep = L.Clear or 0
			if keep >= 0 then
				for _, group in CLEAR do
					if ask.near(x, z, group, keep + 0.01) then free = false break end
				end
			end
			if free and L.Room then
				for _, t in taken do
					local r = L.Room + t[3]
					if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then free = false break end
				end
			elseif free then -- small things stay out from under the middle of a large one
				for _, t in taken do
					local r = t[3] * (if t[4] then 1 elseif L.Under then 0.55 else 0.8)
					if t[4] and L.H[2] < 0.5 then r = 0 end
					if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 < r * r then free = false break end
				end
			end
			if not free then continue end
			-- plants grow smaller towards a path and towards the rim of their own patch
			local k = (0.62 + 0.38 * clamp((path - L.Path) / 5, 0, 1)) * (0.78 + 0.22 * clamp((v - a) * 2.5, 0, 1))
			add(list, L, ask, x, z, if L.Own and not ask.extra then L.Own else L.Kinds[1 + math.floor(d * #L.Kinds)], b, c, if along then along + 0.3 * (c - 0.5) else d * 97 % 6.283, (L.W[1] + (L.W[2] - L.W[1]) * b) * k, (L.H[1] + (L.H[2] - L.H[1]) * (0.5 * b + 0.5 * c)) * k)
			if L.Room then table.insert(taken, { x, z, L.Room * k }) end
		end
	end
end

local function gather(ask, cx, cz, n, group)
	local found = {}
	for i = -n, n do
		for j = -n, n do
			for _, s in ask.things(cx + i, cz + j, group) do table.insert(found, s) end
		end
	end
	return found
end

-- a ring, a bed or a single plant at something that stands there
local function around(list, taken, index, L, cx, cz, ask)
	local reach = math.max(math.abs(L.At[1]), math.abs(L.At[2])) + L.Radius
	local n = if L.Radius > 0 then math.ceil(reach / TILE) else 0
	for _, s in gather(ask, cx, cz, n, L.Around) do
		local rng = Random.new(math.floor(s.x) * 73856093 + math.floor(s.z) * 19349663 + index)
		if rng:NextNumber() > (L.Chance or 1) then continue end
		for i = 1, L.Count do
			local a, b, c = rng:NextNumber(), rng:NextNumber(), rng:NextNumber()
			local turn = (i + 0.55 * (a - 0.5)) / L.Count * 6.283
			local r = L.Radius * (if L.Fill then math.sqrt(a) else 0.93 + 0.14 * c)
			local x, z = s.x + L.At[1] + math.cos(turn) * r, s.z + L.At[2] + math.sin(turn) * r
			local w = L.W[1] + (L.W[2] - L.W[1]) * b
			if n > 0 and (x // TILE ~= cx or z // TILE ~= cz) then continue end -- its neighbour grows that one
			if not L.Fill and n > 0 and ask.path(x, z) < 0.5 then continue end
			if L.Sized then w *= s.size * 1.25 end -- the shoots stand just outside the stump, whatever its width
			add(list, L, ask, x, z, L.Ring, b, c, turn * 7 % 6.283, w, L.H[1] + (L.H[2] - L.H[1]) * c)
		end
	end
end

function Floor.plants(name, cx, cz, ask)
	local list, taken = {}, {}
	for _, L in Floor.WOODS[name] do -- inside a ring nothing tall grows, also where it reaches into the next tile
		if L.Ring and L.Radius > 0 and not L.Fill then
			for i = -2, 2 do
				for j = -2, 2 do
					for _, s in ask.things(cx + i, cz + j, L.Around) do table.insert(taken, { s.x + L.At[1], s.z + L.At[2], L.Radius + 0.9, true }) end
				end
			end
		end
	end
	for index, L in Floor.WOODS[name] do
		if L.Ring then
			around(list, taken, index, L, cx, cz, ask)
		elseif ask.extra or L.Own or not L.Grass and string.sub(L.Kinds[1], 1, 5) ~= "Game_" then
			scatter(list, taken, index, L, cx, cz, ask)
		end
	end
	return list
end

---------------------------------------------------------------------------
-- The real world
---------------------------------------------------------------------------
local LOOK = 14 -- studs around a tile in which paths and standing things count
local ABOVE = 40 -- a tile's ground is looked for from this far above its middle
local groundAt, isWay = nil, nil
-- Walls, stones and stumps have CanCollide and CanQuery off in the map, so no ray and no box query finds them: they are baked
-- (GrassWoodPlaces.Things, by tools/grass/bake_wood_things.py). Only trunks and paths are looked for in the world.
local GROUPS = { S = "Stone", W = "Wall", U = "Stump", D = "Bed", B = "Built" }
-- In the woods a part named Walk is the solid side of a trunk, a stone or a wall. People walk on NoGrass plates, on the roads'
-- own Walk pieces and on the held ways.
local function pathLike(p)
	if p.Name ~= "Walk" then return isWay ~= nil and isWay(p.Name) end
	local at = p.Parent
	if at and at.Name == "HeldWays" then return true end
	at = at and at.Parent
	at = at and at.Parent
	return at ~= nil and at.Name == "Roads"
end

local cells, places = nil, nil -- [key] = name of the wood
local function key(cx, cz) return cx * 131072 + cz end
local function read()
	cells = {}
	local m = game:GetService("ReplicatedStorage"):FindFirstChild("GrassWoodPlaces")
	places = if m then require(m) else nil
	for name, text in if places then places.Cells else {} do
		for _, row in string.split(text, ";") do
			local x, runs = string.match(row, "^(%-?%d+):(.+)$")
			for _, run in string.split(runs, ",") do
				local z, n = string.match(run, "^(%-?%d+)%+?(%d*)$")
				for i = 0, tonumber(n) or 0 do cells[key(tonumber(x), tonumber(z) + i)] = name end
			end
		end
	end
end
function Floor.woodAt(x, z)
	if not cells then read() end
	return places and cells[key(x // places.Cell, z // places.Cell)]
end

function Floor.start(ground, way) groundAt, isWay = ground, way end
function Floor.meadow(x, z, shade)
	if not cells then read() end
	for _, q in if places then places.Yards else {} do
		local dx, dz = x - q.x, z - q.z
		local d = dx * dx + dz * dz
		if d < (q.r + 4) ^ 2 and math.sqrt(d) + 4 * noise(x / 6.1, z / 6.1, 15.2) < q.r then return BARE end
	end
	if shade and shade <= OPEN then return nil end
	local name = Floor.woodAt(x, z)
	return name and MEADOW[name]
end

-- what is baked of a wood, as it stands now: with the trees of trees-v3 (ElysiumMap.<Wood>Wood5) or without
local stands = {} -- [name of the wood and state] = list
local function standing(name)
	local map = workspace:FindFirstChild("ElysiumMap")
	local state = if map and map:FindFirstChild(name .. "Wood5") then "After" else "Before"
	local id = name .. state
	if stands[id] then return stands[id] end
	local list, t = {}, places.Things and places.Things[name]
	for _, text in if t then { t.Both, t[state] } else {} do
		for row in string.gmatch(text, "[^;]+") do
			local q = string.split(string.sub(row, 2), ",")
			local a, b, turn = tonumber(q[3]), tonumber(q[4]), math.rad(tonumber(q[5]))
			table.insert(list, { g = GROUPS[string.sub(row, 1, 1)], x = tonumber(q[1]), z = tonumber(q[2]), a = a, b = b, c = math.cos(turn), s = -math.sin(turn), turn = turn, size = math.min(a, b), r = math.sqrt(a * a + b * b) })
		end
	end
	stands[id] = list
	return list
end

local lists, building, count = {}, {}, 0
function Floor.stop() groundAt, lists, building, count = nil, {}, {}, 0 end
function Floor.forget(x0, z0, x1, z1)
	if next(lists) == nil and next(building) == nil then return end
	local a, b, c, d = (x0 - LOOK) // TILE, (x1 + LOOK) // TILE, (z0 - LOOK) // TILE, (z1 + LOOK) // TILE
	if (b - a) * (d - c) > 900 then
		lists, building, count = {}, {}, 0
		return
	end
	for cx = a, b do
		for cz = c, d do
			local k = key(cx, cz)
			if lists[k] then lists[k] = nil count -= 1 end
			building[k] = nil
		end
	end
end

-- studs from a spot to the edge of a turned box, seen from above
local function off(q, x, z)
	local dx, dz = x - q.x, z - q.z
	local u, v = math.abs(dx * q.c + dz * q.s) - q.a, math.abs(dz * q.c - dx * q.s) - q.b
	if u < 0 and v < 0 then return 0 end
	u, v = math.max(u, 0), math.max(v, 0)
	return math.sqrt(u * u + v * v)
end

local function world(cx, cz, topY, rest)
	local middle = groundAt((cx + 0.5) * TILE, (cz + 0.5) * TILE, topY) or groundAt((cx + 0.2) * TILE, (cz + 0.3) * TILE, topY) or groundAt((cx + 0.8) * TILE, (cz + 0.7) * TILE, topY)
	if not middle then return nil end
	local size = TILE + 2 * LOOK
	local ways, things = {}, {}
	for _, p in workspace:GetPartBoundsInBox(CFrame.new((cx + 0.5) * TILE, middle.Y, (cz + 0.5) * TILE), Vector3.new(size, 36, size)) do
		local g = if p.Name == "Trunk" then "Trunk" else nil
		local way = not g and pathLike(p)
		if not (g or way) then continue end
		local cf, sz = p.CFrame, p.Size
		local r, l = cf.RightVector, cf.LookVector
		-- the side that lies flattest gives the turn
		local flat = math.sqrt(r.X * r.X + r.Z * r.Z)
		local c, s = 1, 0
		if flat > 0.3 then c, s = r.X / flat, r.Z / flat else local f = math.max(math.sqrt(l.X * l.X + l.Z * l.Z), 1e-3) c, s = -l.Z / f, l.X / f end
		local q = { x = cf.X, z = cf.Z, a = sz.X / 2, b = sz.Z / 2, c = c, s = s, turn = math.atan2(-s, c), size = math.min(sz.X, sz.Z) / 2 }
		if g == "Trunk" then
			q.a = math.clamp(sz.Y * 0.022, 0.5, 3) -- its block holds the limbs too
			q.b = q.a
		end
		if way then table.insert(ways, q) else
			things[g] = things[g] or {}
			table.insert(things[g], q)
		end
	end
	local name = Floor.woodAt((cx + 0.5) * TILE, (cz + 0.5) * TILE)
	for _, q in standing(name) do
		local reach = TILE / 2 + LOOK + q.r
		if math.abs(q.x - (cx + 0.5) * TILE) < reach and math.abs(q.z - (cz + 0.5) * TILE) < reach then
			things[q.g] = things[q.g] or {}
			table.insert(things[q.g], q)
		end
	end
	local ask = { rest = rest }
	function ask.ground(x, z)
		local pos = groundAt(x, z, middle.Y + ABOVE)
		return pos and pos.Y
	end
	local function toYard(x, z)
		local best = 99
		for _, q in places.Yards do best = math.min(best, math.max(0, math.sqrt((x - q.x) ^ 2 + (z - q.z) ^ 2) - q.r)) end
		return best
	end
	function ask.path(x, z)
		local best = toYard(x, z)
		for _, q in ways do best = math.min(best, off(q, x, z)) end
		return best
	end
	function ask.inside(x, z)
		local n = 0
		for i = -1, 1, 2 do
			if Floor.woodAt(x + i * 24, z) == name then n += 0.25 end
			if Floor.woodAt(x, z + i * 24) == name then n += 0.25 end
		end
		return n
	end
	function ask.near(x, z, g, reach)
		if g == "Edge" then
			local d = ask.path(x, z)
			return if d < reach then d else nil
		end
		local best, turn = nil, nil
		for _, q in things[g] or {} do
			local d = off(q, x, z)
			if d < reach and (not best or d < best) then best, turn = d, q.turn end
		end
		return best, turn
	end
	function ask.things(tx, tz, g)
		local found = {}
		for _, q in if g == "Ring" then places.Rings else things[g] or {} do
			if q.x // TILE == tx and q.z // TILE == tz then table.insert(found, q) end
		end
		return found
	end
	return ask
end

function Floor.tile(cx, cz, topY, rest)
	local name = groundAt and Floor.woodAt((cx + 0.5) * TILE, (cz + 0.5) * TILE)
	if not name then return nil end
	local k = key(cx, cz)
	if lists[k] then return lists[k] end
	local ask = world(cx, cz, topY, rest)
	if not ask then return nil end -- not there yet: asked again when it arrives
	building[k] = true
	local list = Floor.plants(name, cx, cz, ask)
	if building[k] then
		building[k] = nil
		if count >= 900 then lists, count = {}, 0 end
		count += 1
		lists[k] = list
	end
	return list
end

return Floor
]===],
	GrassWoodPlaces = [===[
--!strict
-- GENERATED by roblox/tools/grass/bake_wood_places.py from the playtest file of Jan 1 2027, 19:45 Brussels. Do not edit by hand.
-- Which wood a spot belongs to, known without waiting for its trees to stream in, and where the grown rings stand.
return {
	Cell = 64, -- studs; "x:z+n" = the cells z to z + n of row x
	Cells = {
		Elven = "-25:25+1,31,43;-24:17,19+1,24+3,31;-23:17+4,23+9;-22:17+15;-21:17+15;-20:18+14;-19:18+14,57+2;-18:19+16,56+3,61;-17:14+10,28+7,38,42,45,50,54+1;-16:15+8,27,29+6,37+1,44+4,51+4;-15:3,5,16+6,29+5,36+3,43+11,58+3,63;-14:0+2,15+2,19+2,27+6,36+3,42+18;-13:-1+3,7+10,19+1,24+36,64;-12:-1+3,5+55,65;-11:0+2,5+56;-10:0+2,5+57;-9:0+2,6+56;-8:0+3,7+47,57+5,65;-7:0+4,7+43,57+4;-6:-1+6,8+42,56+3,61;-5:-1+6,8+1,14+36,55+3;-4:-2+6,15+36,55+3;-3:-2+4,15+42;-2:-2+3,15+42,64;-1:-2+2,15+42,65;0:4,12,14+42,63;1:5,11+45,64+1;2:-2,10+46,64+2;3:-3,1,8,10+46,64+2;4:9,13+44,63+3;5:1,3,14+44,61+3;6:7+1,10,13+45,60+4;7:6,13+53;8:14+51;9:9,15+50;10:8+2,15+50;11:8+2,14+50;12:9+2,13+52,67;13:9+57;14:9+57;15:9+57;16:9+57;17:5,9+1,12+9,23+43;18:9,12+8,24+42;19:8,12+8,24+42;20:5,7,12+7,23+43;21:11+8,23+42;22:5,11+53;23:11+53;24:11+52;25:11+52;26:11+52;27:11+52;28:12+14,31+19,53+4;29:14+12,31+26;30:15+10,28,31+17,50+4,57;31:16+9,45+2,50+5;32:15+9,30+3,48,51+4;33:13,15+3,20+4,28+5,45,50+5;34:19+5,27+6,50+4;35:21+3,27+5,49+4;36:12,21+3,26+6,50+2;37:9,12,14,22+1,26+5;38:5+2,22,25+6;39:5+1,11,25+6;40:5+1,11,25+5;41:5,25+4;42:13,26+2;43:27",
		Golden = "-85:52+5;-84:49+9;-83:22,40+1,46+14;-82:22,24,37,39+2,45+17;-81:38+3,45+18;-80:37+5,44+20;-79:22,35+29;-78:35+16,53+15;-77:23,35+15,54+17;-76:35+14,54+17;-75:21,35+15,54+17;-74:24,27,35+1,39+32;-73:25+2,35,38+34;-72:24+3,33,38+34;-71:21+6,36+35;-70:22+5,37+34;-69:22+5,36+36;-68:22+8,32+34,69+3;-67:22+45,69+2;-66:22+46;-65:22+46;-64:22+4,28+41;-63:22+2,32+38;-62:33+38;-61:21,34+11,48+23;-60:34+12,48+23;-59:22,35+36;-58:29+2,35+36;-57:36+35;-56:36+35;-55:36+35;-54:36+36;-53:35+37;-52:35+37;-51:34+38;-50:34+28,65+6;-49:34+26,65+5;-48:33+27,64+5;-47:32+29,64+3;-46:32+35;-45:33+33;-44:32+33;-43:32+28,63;-42:33+26;-41:33+26;-40:33+27;-39:34+26;-38:34+25;-37:35+19,57+1;-36:41+5",
		Hollow = "-58:-73;-57:-74+1;-51:-89+2;-50:-96+2,-90+4;-49:-96+2,-91+6,-82,-80+4,-58+1;-48:-96+24;-47:-96+10,-84+14,-58,-55;-46:-96+10,-84+16,-61;-45:-96+29,-55;-44:-95+8,-85+3,-78+12,-56+2;-43:-94+6,-85+3,-78+14,-57+2;-42:-94+5,-85+22,-57+2;-41:-102+13,-86+24,-58+3;-40:-101+13,-86+25;-39:-100+40,-55;-38:-96+42;-37:-98,-96+42;-36:-95+41;-35:-100,-94+40;-34:-92+36,-54;-33:-100+1,-91+35;-32:-93+38,-53;-31:-95+40,-53;-30:-95+39;-29:-95+25,-68+11;-28:-97,-94+23,-67+10;-27:-98+1,-94+22,-68+11;-26:-99,-96,-94+21,-69+12;-25:-101,-94+20,-70+12;-24:-94+1,-91+7,-81+7,-70+12;-23:-99,-96,-91+6,-81+8,-70+11;-22:-102,-100,-91+6,-82+9,-69+10;-21:-90+5,-83+10,-69+10,-53;-20:-99,-89+31,-54;-19:-96,-90+34;-18:-102,-98,-95+38;-17:-96+39;-16:-97+41;-15:-97+42;-14:-96+10,-84+31;-13:-96+43;-12:-96+8,-86+32;-11:-97+43;-10:-99+2,-94+40;-9:-99+1,-93+40;-8:-93+41;-7:-93+21,-70+18;-6:-99,-93+20,-69+17;-5:-99,-93+20,-71+18;-4:-95+26,-67+13;-3:-99+30,-67+12;-2:-101+32,-67+11;-1:-101+9,-90+21,-67+11;0:-101+4,-88+32;1:-101+3,-87+31;2:-90,-88+6,-79+12,-64+7;3:-89+7,-79+11,-64+6;4:-89+7,-80+13,-64+4;5:-92,-88+21,-63+1;6:-95+1,-87+18;7:-94,-91,-87+16;8:-87+15;9:-88+15;10:-88+15;11:-91,-88+14;12:-90+15;13:-90+3,-83+7;14:-89+1,-86,-82+4;15:-84",
		Vine = "-139:66+2;-138:64+4;-137:63+5;-136:50+3,62+5;-135:46+8,61+5;-134:47+9,60+6;-133:44,49+18;-132:44,51+16;-131:45,51+16;-130:51+17;-129:51+18;-128:52+21;-127:52+26;-126:43,51+28;-125:43,51+29;-124:42,51+29;-123:51+28;-122:51+28;-121:49+30;-120:47+33;-119:45+35;-118:44+35;-117:45+32;-116:46+30;-115:47+28;-114:48+27;-113:50+24;-112:51+22;-111:51+21;-110:51+19;-109:51+18;-108:52+16;-107:52+16;-106:52+16;-105:52+4,59+6,68;-104:52+2,61+4;-103:53,62+3;-102:62+3,67;-101:62+4;-100:62+4;-99:62+3",
		Working = "-55:-32,-17;-54:-37+2,-16+1;-53:-37+8,-20+1,-16+1,-13;-52:-37+9,-19+2,-11;-51:-35+8,-19+3;-50:-35+9,-21+9;-49:-36+25,-8;-48:-36+28;-47:-37+29;-46:-36+28;-45:-43,-37+29;-44:-42+34;-43:-43+35;-42:-43+36;-41:-42+2,-37+29;-40:-46,-36+12,-22+15;-39:-46,-35+28;-38:-36+30;-37:-38+35;-36:-40+37;-35:-41+38;-34:-46+43;-33:-46+43;-32:-46+43;-31:-46+43;-30:-46+43;-29:-46+43;-28:-46+43;-27:-46+43;-26:-46+43;-25:-46+43;-24:-46+43;-23:-46+43;-22:-46+43;-21:-45+41;-20:-45+41;-19:-44+11,-31+27;-18:-44+41;-17:-45+42;-16:-45+42;-15:-45+42",
	},
	Rings = { { x = 832.8, z = -2288.1 }, { x = 1836.1, z = 2195.5 }, { x = 1312.3, z = 2231.9 }, { x = 2389.0, z = 2099.5 }, { x = 1741.0, z = 5604.2 }, { x = -1665.9, z = 4281.3 } },
	Yards = { { x = -2612.5, z = -1554.0, r = 36 } }, -- the charcoal burner's: trodden bare as far as r
	-- GENERATED by bake_wood_things.py: what no ray finds. Kind, middle x, z, half long, half wide, turn in degrees.
	-- S stone, W wall, U stump, D sleeping deer, B built. Before / After = without / with the trees of trees-v3.
	Things = {
		Elven = { Both = "B-506.3,3703.1,16.3,2.9,1;B103.0,836.7,16.3,2.9,110;B1170.0,3991.2,16.3,2.9,27;B1233.7,2179.6,16.3,2.9,126;B1731.1,2299.6,16.3,2.9,110;B402.3,1400.5,16.3,2.9,126;B503.2,2965.8,16.3,2.9,123;B608.1,3570.7,16.3,2.9,110;B644.4,2951.7,16.3,2.9,126;B77.4,3310.9,16.3,2.9,102;S-369.8,3592.1,5.8,4.5,167;S188.6,3227.0,5.8,4.5,126;S319.7,1237.5,5.8,4.5,25;S543.3,1829.4,5.8,4.5,118;S582.9,2095.5,2.0,1.5,101;S584.5,2099.5,1.2,0.9,86;S585.1,2074.7,1.9,1.4,91;S590.1,2066.8,2.3,1.7,44;S590.8,2225.5,2.3,1.8,172;S591.0,2225.5,1.8,1.4,9;S591.2,2221.1,1.9,1.5,103;S593.2,2129.1,1.7,1.3,117;S596.7,2161.4,1.3,1.0,168;S598.1,2093.6,1.3,1.0,2;S598.2,2083.0,1.1,0.8,5;S599.6,2176.0,1.7,1.3,140;S599.7,2189.1,2.0,1.6,83;S600.1,2075.7,1.7,1.3,30;S602.2,2070.6,2.0,1.5,43;S606.7,2060.5,1.4,1.1,161;S607.3,2222.9,2.2,1.7,33;S608.2,2220.7,1.6,1.2,104;S608.7,2133.5,1.3,1.0,116;S608.9,2221.4,1.6,1.2,84;S612.9,2201.8,1.4,1.1,47;S614.3,2175.8,1.6,1.2,136;S640.1,3130.5,5.8,4.5,25;S656.8,2067.1,7.9,6.1,57;S660.0,2493.8,5.8,4.5,118;S758.9,3686.3,5.8,4.5,1;S798.9,2047.1,5.8,4.5,118", Before = "", After = "B1817.6,2175.0,2.7,3.2,43;B1818.8,2176.2,3.4,3.9,43;B1833.2,2191.8,3.4,3.9,43;B1834.4,2193.0,2.7,3.2,43" },
		Golden = { Both = "B-2846.6,3145.7,6.9,6.3,95;B-3095.4,3103.2,4.0,1.1,162;B-3108.7,3138.9,14.9,2.7,118;S-2670.1,3826.6,1.9,1.3,1;S-2675.8,3802.9,2.0,1.4,139;S-2681.8,3779.7,1.8,1.3,8;S-2682.5,3816.1,0.9,0.6,147;S-2687.7,3756.5,1.9,1.3,55;S-2694.3,3732.7,1.7,1.2,129;S-2700.5,3709.5,2.0,1.4,112;S-2708.0,3881.1,0.6,0.5,52;S-2711.1,3875.9,1.4,1.0,91;S-2717.9,3886.9,1.7,1.2,110;S-2723.1,3863.7,2.0,1.5,42;S-2723.3,3830.5,1.1,0.8,82;S-2727.6,3842.7,1.5,1.1,8;S-2728.5,3840.6,1.8,1.3,118;S-2729.7,3786.1,1.4,1.0,47;S-2734.1,3817.6,1.9,1.4,61;S-2739.8,3794.7,1.8,1.3,163;S-2744.6,3601.3,1.3,1.0,39;S-2745.9,3771.5,1.9,1.5,154;S-2749.8,3727.6,0.8,0.6,112;S-2750.4,3710.6,0.8,0.6,74;S-2752.0,3748.7,1.7,1.2,144;S-2758.4,3725.6,1.8,1.4,69;S-2759.6,3555.2,0.8,0.6,113;S-2763.6,3660.9,0.7,0.5,70;S-2780.6,3455.9,1.7,1.2,36;S-2788.6,3433.3,1.8,1.2,84;S-2796.7,3410.5,1.8,1.3,1;S-2804.8,3388.0,1.8,1.2,169;S-2806.8,3566.2,1.7,1.2,43;S-2813.1,3365.3,1.7,1.2,142;S-2814.2,3543.3,1.8,1.3,55;S-2817.0,3502.6,1.4,1.0,21;S-2821.3,3342.9,2.0,1.4,1;S-2821.7,3521.1,2.0,1.5,113;S-2826.4,3365.2,1.1,0.8,56;S-2829.4,3498.5,2.0,1.4,44;S-2829.6,3320.1,1.7,1.2,111;S-2830.9,3354.2,1.0,0.7,67;S-2837.1,3476.1,1.9,1.3,7;S-2838.3,3297.8,1.9,1.3,138;S-2845.1,3453.4,1.9,1.5,130;S-2846.7,3274.9,1.8,1.3,169;S-2853.0,3431.0,1.7,1.2,97;S-2855.4,3252.6,1.9,1.3,9;S-2861.2,3408.3,1.8,1.4,4;S-2864.2,3230.0,1.8,1.3,96;S-2869.4,3386.0,1.9,1.3,117;S-2872.8,3207.6,1.8,1.3,75;S-2874.8,3332.6,1.1,0.8,122;S-2877.7,3363.4,2.0,1.5,140;S-2881.7,3185.3,1.6,1.2,104;S-2885.9,3341.2,1.7,1.2,139;S-2888.5,3205.0,1.4,1.0,135;S-2890.6,3162.8,1.8,1.3,12;S-2894.4,3318.8,2.0,1.5,86;S-2899.5,3140.7,1.7,1.2,66;S-2902.8,3296.5,1.8,1.3,36;S-2908.5,3118.4,2.0,1.5,7;S-2911.4,3274.2,1.9,1.4,92;S-2917.6,3096.0,1.7,1.2,74;S-2918.8,3219.7,1.5,1.1,119;S-2920.0,3252.0,1.8,1.3,137;S-2925.0,3112.3,1.3,0.9,74;S-2926.6,3073.9,1.9,1.4,142;S-2928.7,3229.7,1.8,1.4,97;S-2935.8,3051.6,1.8,1.3,87;S-2937.5,3207.3,1.9,1.3,63;S-2944.3,3068.3,0.9,0.6,126;S-2945.1,3029.1,1.8,1.4,29;S-2946.4,3185.1,1.9,1.4,95;S-2950.6,3170.3,0.9,0.7,84;S-2954.2,3007.1,1.8,1.3,106;S-2955.3,3158.0,1.1,0.9,114;S-2959.9,3170.6,1.4,1.1,141;S-2963.5,2984.8,2.0,1.5,25;S-2964.3,3140.6,1.8,1.3,66;S-2969.5,3161.3,1.6,1.2,19;S-2972.8,2962.5,1.8,1.3,131;S-2973.2,3118.7,1.9,1.3,171;S-2973.4,2995.5,1.2,0.9,114;S-2974.8,3175.4,1.3,1.0,145;S-2975.7,3078.2,0.9,0.7,100;S-2980.6,3066.0,1.4,1.0,51;S-2982.0,2940.4,1.9,1.4,176;S-2982.2,3096.4,1.6,1.2,28;S-2983.2,3057.9,0.8,0.6,164;S-2991.3,2918.3,1.7,1.2,37;S-2991.3,3074.2,1.9,1.3,67;S-3000.3,3052.4,1.7,1.2,74;S-3000.6,2896.5,1.8,1.4,149;S-3003.6,3161.8,2.0,1.6,13;S-3009.8,3029.9,2.0,1.4,78;S-3010.1,2874.2,1.7,1.2,64;S-3017.0,2891.7,1.3,1.0,167;S-3018.5,3130.1,1.4,1.1,131;S-3018.7,3008.0,1.7,1.2,101;S-3019.0,3129.8,1.8,1.4,171;S-3019.5,2852.0,1.9,1.4,56;S-3020.7,3129.0,0.9,0.7,8;S-3025.0,3141.3,1.5,1.1,142;S-3026.7,2867.6,1.4,1.0,175;S-3028.1,2985.9,1.9,1.3,23;S-3028.7,3141.0,1.5,1.1,21;S-3028.8,2829.9,1.8,1.3,42;S-3030.7,3140.4,1.6,1.2,17;S-3033.2,2854.9,1.1,0.8,140;S-3034.0,3122.5,1.6,1.3,178;S-3034.3,3139.1,1.5,1.2,49;S-3037.2,2963.7,1.8,1.3,28;S-3037.2,3122.8,1.9,1.4,77;S-3037.9,2927.1,1.4,1.0,122;S-3038.3,2807.9,1.8,1.4,20;S-3043.0,3120.5,1.4,1.1,92;S-3046.5,2941.7,1.8,1.3,100;S-3046.5,3134.8,1.1,0.9,111;S-3047.3,2820.2,1.1,0.8,53;S-3047.8,2785.6,1.7,1.2,63;S-3048.0,3120.2,1.9,1.4,48;S-3050.2,3133.9,2.2,1.7,5;S-3055.0,2883.9,1.3,1.0,142;S-3055.9,2919.4,1.6,1.2,164;S-3057.1,2763.8,1.8,1.4,48;S-3058.2,2798.0,1.1,0.8,120;S-3060.5,3131.7,1.3,1.0,95;S-3063.4,3119.6,2.1,1.6,130;S-3065.3,2897.7,1.8,1.2,21;S-3066.8,2741.5,1.8,1.3,25;S-3072.8,3120.4,1.9,1.5,55;S-3074.6,2875.7,1.7,1.2,14;S-3076.1,2719.6,1.9,1.4,123;S-3081.6,2823.5,0.7,0.5,21;S-3084.0,2853.3,2.0,1.4,5;S-3085.6,2697.6,1.7,1.2,120;S-3089.4,3131.0,2.2,1.7,84;S-3091.4,3073.7,4.8,3.7,11;S-3093.5,2831.2,1.7,1.3,9;S-3095.0,2675.6,1.8,1.4,62;S-3102.3,3087.2,3.7,2.8,175;S-3102.7,2809.6,1.9,1.3,104;S-3104.5,2653.6,1.8,1.3,135;S-3109.4,3152.9,4.2,3.2,93;S-3112.5,2787.2,1.8,1.3,148;S-3119.7,3081.9,2.6,2.0,126;S-3121.7,2765.6,1.9,1.3,15;S-3126.6,3152.3,5.3,4.1,109;S-3128.0,3072.5,3.2,2.4,159;S-3131.2,2743.3,1.7,1.2,21;S-3140.9,2721.3,2.0,1.4,158;S-3148.2,2694.6,0.7,0.5,74;S-3150.2,2699.3,1.7,1.3,34;S-3159.8,2677.0,1.9,1.3,42;S-3161.5,2521.3,1.7,1.2,14;S-3169.1,2655.4,1.6,1.2,39;S-3169.9,2618.2,1.0,0.7,77;S-3170.9,2499.4,1.8,1.4,7;S-3174.2,2532.1,1.3,0.9,87;S-3178.5,2633.2,1.8,1.2,128;S-3180.3,2477.4,1.7,1.2,147;S-3185.9,2580.9,0.7,0.5,24;S-3188.2,2611.2,1.7,1.2,112;S-3189.9,2455.2,1.8,1.4,71;S-3190.9,2489.3,1.1,0.8,85;S-3197.7,2588.9,1.8,1.3,11;S-3199.2,2433.1,1.7,1.2,141;S-3203.8,2537.8,1.1,0.8,23;S-3207.1,2567.1,1.8,1.3,89;S-3208.6,2411.2,2.0,1.5,63;S-3209.9,2443.2,1.2,0.9,26;S-3216.7,2545.0,1.8,1.3,132;S-3218.0,2389.1,1.9,1.3,142;S-3223.1,2412.0,1.4,1.0,44;S-3226.0,2522.8,1.7,1.3,175;S-3227.5,2366.9,1.9,1.4,44;S-3235.5,2500.8,2.0,1.4,18;S-3236.7,2344.8,1.8,1.3,23;S-3245.1,2478.8,1.8,1.3,117;S-3246.9,2357.2,0.8,0.6,96;S-3254.4,2456.8,1.9,1.3,13;S-3259.6,2419.0,1.0,0.7,35;S-3262.8,2412.0,0.9,0.7,155;S-3263.8,2434.5,1.7,1.3,53;S-3269.5,2397.8,0.6,0.4,170;S-3273.1,2412.5,1.8,1.2,162;S-3282.6,2390.4,1.8,1.3,33;S-3291.8,2368.3,1.8,1.2,153;S-3316.3,2290.6,1.3,0.9,29;U-3098.4,3195.9,4.1,4.1,129", Before = "W-3085.7,3092.7,4.5,0.8,173;W-3098.4,3077.0,7.5,0.8,72;W-3113.3,3080.5,11.0,0.8,162;W-3122.8,3068.0,6.5,0.8,72", After = "W-3085.7,3092.7,4.3,1.6,173;W-3098.4,3077.0,7.2,1.6,72;W-3113.3,3080.5,10.6,1.6,162;W-3122.8,3068.0,6.2,1.6,72" },
		Hollow = { Both = "B-1013.5,-5663.5,1.8,1.8,29;B-1033.8,-5445.3,2.2,2.2,141;B-1064.4,-5642.1,1.2,1.2,51;B-1069.7,-5613.1,0.9,0.9,62;B-1070.4,-5526.0,1.0,1.0,101;B-1086.8,-5451.7,1.0,1.0,125;B-1090.0,-5554.6,1.9,1.9,88;B-1366.7,-5243.4,16.3,2.9,82;B-1542.6,-5232.1,23.5,4.2,34;B-1558.3,-5288.5,24.7,4.4,27;B-1592.9,-5215.6,23.1,4.1,37;B-1604.6,-5260.1,18.2,3.2,24;B-1850.9,-4806.8,16.3,2.9,161;B-2337.7,-4324.9,16.3,2.9,49;B-2604.6,-4997.8,16.3,2.9,49;B-819.7,-5536.7,1.2,1.2,84;B-823.7,-5495.4,2.1,2.1,66;B-826.9,-5571.2,1.8,1.8,99;B-843.9,-5627.5,1.0,1.0,126;B-849.4,-5473.7,0.9,0.9,53;B-862.9,-5635.2,0.9,0.9,134;B-902.9,-5679.6,1.9,1.9,160;B-922.6,-5420.9,1.9,1.9,12;B-931.0,-5671.4,1.0,1.0,171;B-969.8,-5707.8,1.2,1.2,7;B-999.6,-5405.3,0.9,0.9,161;D-920.8,-5586.6,2.7,1.8,164;D-927.8,-5592.0,2.7,1.8,121;S-1059.2,-5696.6,15.7,12.1,123;S-1074.6,-5879.8,14.5,11.1,25;S-1094.5,-5665.6,17.4,13.4,98;S-1162.4,-5457.0,17.1,13.1,172;S-1168.2,-5536.4,17.7,13.6,41;S-1179.0,-5281.7,21.1,16.2,164;S-1191.6,-5421.7,4.6,6.6,50;S-1250.1,-5327.4,9.9,7.6,1;S-1271.8,-5433.2,3.9,4.8,165;S-1280.1,-5508.6,19.6,15.0,148;S-1303.1,-5634.5,18.0,13.8,90;S-1340.8,-5537.4,18.0,13.8,58;S-1480.7,-5144.3,5.8,4.5,6;S-1937.7,-4673.8,5.8,4.5,131;S-2415.1,-4176.7,5.8,4.5,119;S-2438.5,-5031.1,5.8,4.5,119;S-2697.2,-3612.7,5.8,4.5,10;S-559.5,-5326.0,20.4,15.6,156;S-611.8,-5480.9,14.3,11.0,106;S-624.2,-5810.1,16.4,12.6,57;S-674.7,-5498.1,14.0,10.7,131;S-709.5,-5316.6,16.0,12.3,33;S-719.6,-5674.6,20.8,16.0,115;S-767.0,-5729.0,21.1,16.2,172;S-769.6,-5732.0,12.5,9.6,66;S-789.9,-5797.5,16.2,12.5,82;S-894.2,-5229.3,9.8,7.5,139;S-910.8,-5560.8,5.8,7.3,127;S-918.7,-5597.9,4.8,4.8,80;S-932.5,-5530.7,6.3,9.1,22;S-943.2,-5355.3,15.4,11.8,17;S-946.7,-5568.3,7.5,10.8,57;S-952.5,-5529.6,4.4,5.4,99;S-968.9,-5398.8,5.8,4.5,57;S-987.3,-5062.3,16.7,12.8,49;S-997.9,-6020.8,15.4,11.8,9", Before = "", After = "B-883.6,-5573.7,3.6,3.9,104;B-885.2,-5567.0,3.3,1.9,84;B-885.7,-5560.5,3.5,3.3,64;B-888.6,-5578.5,3.2,1.3,124;B-888.9,-5554.3,3.7,4.4,44;B-891.6,-5584.4,3.5,3.2,144;B-893.2,-5546.0,1.6,6.5,23;B-894.1,-5548.8,4.0,6.1,24;B-897.9,-5586.3,3.3,2.1,164;B-901.6,-5548.3,3.8,4.7,4;B-903.3,-5548.5,1.1,4.8,179;B-904.2,-5589.4,3.7,4.5,3;B-909.3,-5547.4,4.1,6.5,164;B-911.0,-5587.6,3.7,4.3,23;B-911.0,-5587.9,1.1,4.9,23;B-914.1,-5553.7,3.5,2.9,144;B-918.4,-5585.2,4.1,6.4,43;B-920.3,-5587.1,1.6,6.4,44;B-920.9,-5579.0,1.1,5.0,61;B-922.2,-5578.6,3.9,5.5,63;B-924.9,-5571.5,4.0,6.1,83;S-934.9,-5553.5,1.7,0.7,0;S-935.0,-5549.9,1.9,1.0,0;S-935.3,-5547.1,1.3,0.7,0;S-935.6,-5549.5,1.3,1.7,0;S-937.0,-5548.6,1.1,1.2,0;S-937.9,-5554.0,1.5,1.1,0;S-938.4,-5549.7,1.3,1.2,0;S-939.6,-5550.3,1.0,1.1,0;S-940.9,-5575.8,1.9,1.6,0;S-941.5,-5584.0,1.4,1.3,0;S-944.1,-5544.1,1.3,0.9,0;S-944.5,-5529.1,2.1,1.5,0;S-945.5,-5542.9,1.6,1.6,0;S-945.6,-5546.0,0.8,1.0,0;S-949.6,-5537.2,0.7,1.8,0;S-952.6,-5559.9,1.5,1.8,0;S-954.2,-5560.5,1.8,1.4,0;S-954.3,-5559.7,0.9,1.4,0;S-960.5,-5541.8,1.3,0.9,0" },
		Vine = { Both = "B-7318.9,4243.5,16.3,2.9,82;B-7894.0,3934.4,16.3,2.9,161;B-8130.8,3608.1,16.5,13.8,60;B-8176.4,3751.6,14.3,8.8,60;S-6941.2,4420.9,5.8,4.5,57;S-7460.8,4186.7,5.8,4.5,6;S-8065.6,3470.7,5.8,4.5,37", Before = "W-8090.9,3705.7,9.8,0.8,150;W-8110.1,3694.6,12.0,0.8,150;W-8111.0,3733.3,9.4,0.8,150;W-8124.8,3764.6,10.4,0.8,150;W-8128.5,3683.9,8.8,0.8,150;W-8133.0,3720.6,9.9,0.8,150;W-8140.0,3795.1,11.5,0.8,150;W-8143.4,3753.9,10.7,0.8,150;W-8145.8,3673.9,10.7,0.8,150;W-8155.1,3707.8,9.6,0.8,150;W-8159.6,3783.8,10.8,0.8,150;W-8162.0,3743.1,10.4,0.8,150;W-8164.9,3820.0,9.5,0.8,150;W-8176.2,3695.6,8.8,0.8,150;W-8177.3,3655.7,9.7,0.8,150;W-8178.7,3772.7,10.9,0.8,150;W-8181.4,3731.9,11.6,0.8,150;W-8183.8,3809.1,11.9,0.8,150;W-8189.7,3884.2,9.8,0.8,150;W-8192.7,3843.2,10.6,0.8,150;W-8196.3,3644.7,11.9,0.8,150;W-8197.1,3762.1,9.9,0.8,150;W-8205.5,3678.6,11.0,0.8,150;W-8207.5,3873.9,10.4,0.8,150;W-8211.0,3832.6,10.2,0.8,150;W-8213.7,3713.2,9.8,0.8,150;W-8221.1,3630.4,10.7,0.8,150;W-8223.6,3668.2,9.5,0.8,150;W-8225.9,3863.3,10.4,0.8,150;W-8228.0,3744.2,11.8,0.8,150;W-8230.0,3703.8,8.6,0.8,150;W-8232.6,3820.1,8.7,0.8,150;W-8238.3,3620.4,8.8,0.8,150;W-8239.8,3658.8,8.8,0.8,150;W-8244.9,3852.3,11.2,0.8,150;W-8246.9,3733.3,9.7,0.8,150;W-8247.8,3693.5,11.6,0.8,150;W-8260.1,3764.9,11.4,0.8,150;W-8260.9,3646.6,9.6,0.8,150;W-8262.3,3802.9,11.5,0.8,150;W-8264.2,3723.3,9.9,0.8,150;W-8272.1,3679.4,10.4,0.8,150;W-8282.6,3712.6,10.9,0.8,150;W-8294.1,3823.8,8.5,0.8,150;W-8298.3,3782.1,8.7,0.8,150;W-8298.5,3742.7,9.5,0.8,150;W-8311.5,3813.8,11.2,0.8,150;W-8315.0,3772.4,10.2,0.8,150;W-8319.6,3730.5,8.9,0.8,150;W-8335.3,3799.9,10.4,0.8,150", After = "W-8090.9,3705.7,9.4,1.6,150;W-8110.1,3694.6,11.5,1.6,150;W-8111.0,3733.3,9.0,1.6,150;W-8124.8,3764.6,10.0,1.6,150;W-8128.5,3683.9,8.5,1.6,150;W-8133.0,3720.6,9.5,1.6,150;W-8140.0,3795.1,11.1,1.6,150;W-8143.4,3753.9,10.2,1.6,150;W-8145.8,3673.9,10.3,1.6,150;W-8155.1,3707.8,9.2,1.6,150;W-8159.6,3783.8,10.3,1.6,150;W-8162.0,3743.1,10.0,1.6,150;W-8164.9,3820.0,9.1,1.6,150;W-8176.2,3695.6,8.5,1.6,150;W-8177.3,3655.7,9.3,1.6,150;W-8178.7,3772.7,10.5,1.6,150;W-8181.4,3731.9,11.1,1.6,150;W-8183.8,3809.1,11.4,1.6,150;W-8189.7,3884.2,9.4,1.6,150;W-8192.7,3843.2,10.1,1.6,150;W-8196.3,3644.7,11.4,1.6,150;W-8197.1,3762.1,9.5,1.6,150;W-8205.5,3678.6,10.6,1.6,150;W-8207.5,3873.9,10.0,1.6,150;W-8211.0,3832.6,9.8,1.6,150;W-8213.7,3713.2,9.4,1.6,150;W-8221.1,3630.4,10.3,1.6,150;W-8223.6,3668.2,9.1,1.6,150;W-8225.9,3863.3,10.0,1.6,150;W-8228.0,3744.2,11.3,1.6,150;W-8230.0,3703.8,8.3,1.6,150;W-8232.6,3820.1,8.4,1.6,150;W-8238.3,3620.4,8.5,1.6,150;W-8239.8,3658.8,8.5,1.6,150;W-8244.9,3852.3,10.7,1.6,150;W-8246.9,3733.3,9.3,1.6,150;W-8247.8,3693.5,11.1,1.6,150;W-8260.1,3764.9,11.0,1.6,150;W-8260.9,3646.6,9.2,1.6,150;W-8262.3,3802.9,11.1,1.6,150;W-8264.2,3723.3,9.5,1.6,150;W-8272.1,3679.4,10.0,1.6,150;W-8282.6,3712.6,10.5,1.6,150;W-8294.1,3823.8,8.2,1.6,150;W-8298.3,3782.1,8.4,1.6,150;W-8298.5,3742.7,9.1,1.6,150;W-8311.5,3813.8,10.7,1.6,150;W-8315.0,3772.4,9.8,1.6,150;W-8319.6,3730.5,8.6,1.6,150;W-8335.3,3799.9,10.0,1.6,150" },
		Working = { Both = "B-2230.4,-2009.4,16.3,2.9,40;B-2564.2,-1472.2,8.3,7.2,127;B-2569.0,-1500.8,10.3,11.9,112;B-2585.8,-1440.3,5.8,1.4,33;B-2589.6,-1574.4,8.5,7.9,159;B-2590.8,-2524.8,16.3,2.9,26;B-2590.9,-1464.1,5.8,1.4,5;B-2592.8,-1452.6,5.8,1.4,22;B-2595.8,-1554.7,4.0,1.1,112;B-2600.0,-1503.6,9.4,9.1,56;B-2610.2,-1624.6,3.1,10.3,16;B-2611.1,-1595.9,5.4,1.9,45;B-2613.1,-1541.3,12.1,12.1,22;B-2616.3,-1572.5,10.0,9.6,22;B-2629.2,-1578.9,3.5,1.8,79;B-2633.6,-1580.5,3.4,1.8,14;B-2643.8,-1548.3,8.5,9.8,33;S-1099.4,-1990.9,1.2,0.9,87;S-1124.3,-1986.2,1.0,0.7,88;S-1155.5,-1982.5,1.0,0.7,90;S-1160.7,-1951.8,1.0,0.7,19;S-1202.6,-1971.2,1.1,0.8,103;S-1290.4,-1951.7,1.3,1.0,134;S-1298.6,-1950.1,0.7,0.5,174;S-1332.7,-1919.5,1.1,0.8,158;S-1357.2,-1936.6,1.0,0.7,114;S-1683.3,-1877.4,0.7,0.5,101;S-1716.7,-1846.8,0.9,0.7,118;S-1733.1,-1843.7,0.9,0.6,150;S-1762.6,-1838.2,1.0,0.7,109;S-1778.0,-1858.1,0.6,0.5,110;S-1874.3,-1817.5,0.9,0.6,117;S-1908.1,-1811.0,1.0,0.7,173;S-1979.9,-1799.0,1.2,0.9,107;S-2014.9,-1792.2,0.8,0.6,14;S-2106.5,-1773.9,0.8,0.6,155;S-2173.6,-1759.9,0.8,0.6,80;S-2231.4,-1783.7,1.2,0.9,59;S-2240.5,-1747.1,1.1,0.8,15;S-2408.4,-1411.7,5.3,4.1,13;S-2413.9,-1408.4,5.7,4.4,162;S-2417.6,-1363.8,4.0,3.1,95;S-2419.3,-1339.6,4.5,3.5,33;S-2425.5,-1349.4,6.3,4.8,14;S-2426.9,-1379.2,5.4,4.2,82;S-2462.5,-1739.6,1.1,0.8,35;S-2462.9,-1286.8,4.5,3.5,80;S-2503.0,-1289.0,4.1,3.2,109;S-2547.8,-1693.2,1.1,0.8,1;S-2549.8,-1315.6,6.3,4.8,84;S-2564.5,-1409.3,4.7,3.6,33;S-2576.6,-1688.0,0.7,0.5,64;S-2585.4,-1359.2,6.7,5.2,32;S-2627.9,-1677.6,0.9,0.6,32;S-2674.1,-1696.3,0.8,0.6,81;S-2681.3,-1668.3,1.2,0.9,158;S-2739.8,-1656.5,1.5,1.1,80;S-2743.3,-1682.1,0.8,0.6,154;S-2759.4,-1678.3,1.3,0.9,162;S-2802.6,-1670.3,0.7,0.5,23;S-2832.6,-1639.5,1.5,1.1,49;S-2868.4,-1657.5,0.8,0.6,155;S-2868.7,-1632.9,1.1,0.8,20;S-2897.2,-1628.3,0.9,0.6,45;S-2940.1,-1620.5,1.0,0.8,75;S-2952.0,-1618.8,1.6,1.1,29;S-3029.5,-1605.7,1.1,0.8,145;S-3081.6,-1597.0,0.6,0.5,146;U-2521.0,-1523.3,1.9,1.9,123;U-2527.9,-1539.6,1.9,1.9,4;U-2546.2,-1557.8,1.7,1.7,1;U-2546.4,-1522.6,1.7,1.7,48;U-2548.8,-1524.3,1.5,1.5,24;U-2550.1,-1595.2,1.5,1.4,167;U-2553.6,-1564.4,1.5,1.5,4;U-2554.5,-1512.0,1.4,1.4,27;U-2558.2,-1595.1,1.5,1.5,138;U-2561.7,-1571.5,2.0,2.0,161;U-2571.7,-1607.6,1.5,1.5,128;U-2584.2,-1485.5,1.4,1.4,155;U-2598.7,-1473.9,1.3,1.3,174;U-2600.5,-1492.2,1.6,1.5,68;U-2601.4,-1578.0,1.4,1.3,63;U-2615.0,-1505.2,2.0,2.0,72;U-2615.1,-1469.0,1.5,1.5,68;U-2617.5,-1598.3,1.5,1.5,10;U-2627.1,-1516.6,2.0,2.0,90;U-2629.7,-1494.4,2.0,2.0,55;U-2635.7,-1560.5,2.0,2.0,145;U-2638.6,-1509.1,2.0,2.0,91;U-2638.9,-1477.1,1.8,1.8,30;U-2639.5,-1476.2,2.1,2.0,14;U-2639.7,-1490.4,1.7,1.6,126;U-2647.4,-1584.9,1.7,1.7,162;U-2650.3,-1503.5,1.8,1.8,124;U-2653.7,-1528.0,1.3,1.3,168;U-2653.8,-1493.6,1.7,1.7,33", Before = "", After = "B-2565.4,-1538.9,2.4,2.4,139;B-2568.3,-1539.9,2.4,2.4,122;B-2570.1,-1532.9,2.4,2.4,97;B-2570.2,-1540.9,2.4,2.4,85;B-2571.9,-1534.2,2.4,2.4,136;B-2580.9,-1576.7,2.5,2.5,167;B-2584.5,-1581.5,2.5,2.5,101;B-2587.3,-1583.6,2.5,2.5,92;B-2587.8,-1585.3,2.5,2.5,67;B-2588.1,-1576.6,2.5,2.5,10;B-2618.1,-1515.5,2.2,2.2,172;B-2620.5,-1571.2,14.7,1.7,148;B-2623.0,-1516.7,2.2,2.2,58;B-2624.5,-1513.6,2.2,2.2,63;B-2626.7,-1515.0,2.2,2.2,153;B-2627.4,-1516.1,2.2,2.2,32;B-2638.1,-1599.9,2.0,2.0,164;B-2640.7,-1595.0,2.0,2.0,176;B-2641.5,-1597.8,2.0,2.0,157;B-2641.9,-1601.2,2.0,2.0,58;B-2645.5,-1607.2,2.0,2.0,68;U-2464.3,-1578.1,2.7,2.7,36;U-2472.1,-1566.4,2.7,2.7,126;U-2481.2,-1564.3,2.8,2.8,144;U-2492.3,-1577.4,2.7,2.7,48;U-2507.5,-1569.9,2.2,2.2,77;U-2507.9,-1558.3,2.2,2.2,54;U-2515.1,-1579.7,2.3,2.3,0;U-2517.3,-1533.8,2.8,2.8,54;U-2518.7,-1566.7,2.0,2.0,154;U-2527.2,-1554.1,1.9,1.9,28;U-2534.2,-1524.6,1.5,1.5,169;U-2536.1,-1562.4,1.8,1.8,57;U-2545.0,-1574.4,1.6,1.6,87;U-2549.6,-1490.2,2.6,2.6,4;U-2550.2,-1538.5,2.2,2.2,152;U-2552.5,-1499.2,1.7,1.7,20;U-2559.0,-1528.5,2.7,2.7,8;U-2559.2,-1540.0,2.4,2.4,176;U-2559.3,-1487.1,2.6,2.6,167;U-2563.9,-1584.7,1.9,1.9,86;U-2572.1,-1520.2,2.1,2.1,155;U-2572.1,-1565.7,1.7,1.7,152;U-2577.1,-1469.7,2.1,2.1,48;U-2578.9,-1453.6,2.0,2.0,125;U-2581.3,-1520.6,2.7,2.7,166;U-2587.9,-1470.4,2.9,2.9,148;U-2588.0,-1544.1,1.9,1.9,141;U-2592.1,-1518.0,2.7,2.7,86;U-2592.9,-1527.3,2.1,2.1,44;U-2608.9,-1484.5,1.7,1.7,22;U-2609.4,-1425.5,2.2,2.2,178;U-2609.5,-1446.5,1.6,1.6,171;U-2611.1,-1455.6,2.7,2.7,82;U-2612.7,-1436.0,2.3,2.3,165;U-2613.2,-1517.1,2.7,2.7,136;U-2625.1,-1411.9,2.6,2.6,178;U-2625.4,-1506.8,2.5,2.5,160;U-2626.6,-1438.8,2.0,2.0,91;U-2628.4,-1449.1,2.6,2.6,165;U-2632.1,-1466.4,2.1,2.1,137;U-2633.2,-1525.7,2.7,2.7,72;U-2633.3,-1425.4,2.9,2.9,68;U-2644.3,-1526.9,2.9,2.9,159" },
	},
}
]===],
}

for n,l in SWAPS do sw(n,l) end for n,s in NEW do mk(n,s) end end
do
local BLOCK = [==[
-- Grown towns (tag GrownFine, shapes in ReplicatedStorage.GrownShapes): Arrendell's trunks, pod houses, decks and bridges stand in the file in their light shape.
-- Whatever comes near the eye gets its fine shape and gives it back behind. Both shapes fill the same box, so size and place never change.
local GROWN = { near = 200, nearLow = 90, lowQuality = 1, back = 1.14, perFrame = 90, swaps = 3 }
local grown: { MeshPart }, place: { [Instance]: number }, isFine: { [Instance]: boolean } = {}, {}, {}
local grownShapes = RS:FindFirstChild("GrownShapes")
local function grownAdd(p: Instance)
	if not p:IsA("MeshPart") or place[p] or not p:IsDescendantOf(workspace) then return end
	table.insert(grown, p)
	place[p] = #grown
end
local function grownGone(p: Instance)
	local i = place[p]
	if not i then return end
	local last = grown[#grown]
	grown[i], place[last] = last, i
	grown[#grown], place[p], isFine[p] = nil :: any, nil :: any, nil :: any
end
local grownCursor = 0
if grownShapes then
	CollectionService:GetInstanceAddedSignal("GrownFine"):Connect(grownAdd)
	CollectionService:GetInstanceRemovedSignal("GrownFine"):Connect(grownGone)
	for _, p in CollectionService:GetTagged("GrownFine") do grownAdd(p) end
	RunService.Heartbeat:Connect(function()
		local cam = workspace.CurrentCamera
		if not cam or #grown == 0 then return end
		local eye = cam.CFrame.Position
		local near = if Quality.GetLevel() <= GROWN.lowQuality then GROWN.nearLow else GROWN.near
		local left = GROWN.swaps
		for _ = 1, math.min(GROWN.perFrame, #grown) do
			grownCursor = grownCursor % #grown + 1
			local p = grown[grownCursor]
			local was = isFine[p] == true
			local fine = (p.Position - eye).Magnitude < near * (if was then GROWN.back else 1)
			if fine ~= was then
				local shape = grownShapes:FindFirstChild(p.Name .. (if fine then "_Near" else "_Far"))
				if shape then
					local size = p.Size
					p:ApplyMesh(shape :: MeshPart)
					p.Size = size
				end
				isFine[p] = fine
				left -= 1
				if left == 0 then break end
			end
		end
	end)
end
]==]
local s=SP.ForestLOD.Source local a=string.find(s,"-- Fine parts of grown towns",1,true) assert(a,"ForestLOD") SP.ForestLOD.Source=string.sub(s,1,a-1)..BLOCK end
do local LIFT=1.2
local FIRST, LAST = "\t-- FIVE WOODS, first line (world-surfaces/group-5/5-16_woods_light.lua)\n", "\t-- FIVE WOODS, last line\n"
-- name, x, z, full to, fades over, haze towards the sun, haze away from it, sun, shade, haze, density
local WOODS = {
	{ "Hollow Wood heart", -940, -5560, 190, 190, "226, 212, 182", "150, 154, 148", "255, 220, 170", "132, 138, 140", 1.6, 0.4 },
	{ "Elven Wood heart", 1815, 2210, 190, 190, "222, 232, 214", "158, 180, 172", "240, 246, 224", "116, 148, 138", 1.6, 0.4 },
	{ "Golden Wood heart", -3105, 3110, 190, 190, "244, 212, 154", "156, 146, 122", "255, 214, 142", "136, 132, 112", 1.5, 0.38 },
	{ "Working Wood heart", -2612, -1554, 170, 170, "232, 212, 180", "150, 158, 172", "255, 220, 166", "124, 134, 148", 1.5, 0.38 },
	{ "Vine Wood heart", -8170, 3670, 190, 190, "244, 216, 172", "160, 146, 142", "255, 212, 152", "138, 130, 138", 1.5, 0.38 },
}
local rows = { FIRST }
for _, w in WOODS do
	table.insert(rows, string.format("\t{\n\t\tname = %q, x = %d, z = %d, r = %d, fade = %d, from = 8, to = 17,\n\t\tlook = {\n\t\t\tToward = rgb(%s), Away = rgb(%s), Decay = rgb(%s),\n\t\t\tSun = rgb(%s), SunMix = 0.8, Shade = rgb(%s), ShadeMix = 0.8, ShadeLift = %.2f,\n\t\t\tFinalHaze = %g, FinalOffset = 0.03, FinalDensity = %g, FinalGlare = 0.05, Ambient = %.2f, Exposure = %.2f, Contrast = 0.08,\n\t\t},\n\t},\n",
		w[1], w[2], w[3], w[4], w[5], w[6], w[7], w[7], w[8], w[9], 1.45 * LIFT, w[10], w[11], 1.5 * LIFT, 0.1))
end
table.insert(rows, LAST)

local text=RS.PlaceLook.Source local stop=string.find(text,"} :: { any }\n",1,true) assert(stop,"PlaceLook") RS.PlaceLook.Source=string.sub(text,1,stop-1)..table.concat(rows)..string.sub(text,stop) end
return "group 5 texts are in"