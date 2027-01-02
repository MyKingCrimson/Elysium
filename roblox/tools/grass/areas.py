"""The areas: every stretch of country its own grass. areas.py DIR (on top of look.py's result)"""
import sys
D=sys.argv[1]
def load(n): return open(f'{D}/{n}.lua').read()
def sw(t,a,b,n=1):
    assert t.count(a)==n,(t.count(a),a[:90]); return t.replace(a,b)
m=load('GrassMeadow')
AREAS='''
-- The areas: every stretch of country has its own grass. x, z, r in studs, the last `edge` studs run into the neighbour (400 when
-- not named; a later row lies over an earlier one). Colours as on the blades' tips: deep, fresh, dry, gold (ripe), cool (in shade);
-- earth, straw = the patches, bare and dry = how much of the land they take. tall = height factor, rough = how much tufts differ,
-- stands = ripe tall patches, weeds = how many plants and `kinds` which (a name twice = twice as often), density = share of the
-- ground that is grown, flowers = { share of the tufts, colours } (the colour picks the flower), own = how far the colours stay
-- themselves in the mist look, which otherwise draws every green together. A wood instead has wood = true, h = { lowest,
-- highest } in studs and cover = share of its open ground; its flowers and big plants are models, so none grow here.
local AREAS = {
	{ name = "West coast", x = -12480, z = -6400, r = 3900, edge = 700, deep = rgb(72, 92, 80), fresh = rgb(108, 128, 106), dry = rgb(144, 146, 116), gold = rgb(160, 156, 122), cool = rgb(50, 78, 74),
		earth = rgb(104, 88, 70), straw = rgb(146, 138, 104), bare = 0.35, dry_ = 0.25, tall = 0.66, rough = 0.3, stands = 0.1, weeds = 0.25, kinds = { "Dandelion", "Dock" }, density = 1,
		flowers = { 0.17, { rgb(238, 150, 184), rgb(238, 150, 184), rgb(246, 246, 240) } }, own = 0.85 }, -- salt turf combed by the wind, thrift
	{ name = "Moor round Coppmansthorpe", x = -7808, z = -12680, r = 2900, edge = 700, deep = rgb(72, 70, 50), fresh = rgb(102, 96, 64), dry = rgb(138, 112, 78), gold = rgb(160, 128, 90), cool = rgb(70, 64, 54),
		earth = rgb(58, 46, 38), straw = rgb(144, 116, 80), bare = 0.4, dry_ = 0.5, tall = 0.82, rough = 1, stands = 0.5, weeds = 0.7, kinds = { "Bracken", "Bracken", "Thistle" }, density = 0.92,
		flowers = { 0.4, { rgb(170, 104, 168), rgb(150, 92, 158), rgb(190, 134, 190) } }, own = 1 }, -- rust and heather
	{ name = "Hearthholm's common", x = -6924, z = 5028, r = 1500, edge = 500, deep = rgb(58, 88, 46), fresh = rgb(100, 128, 60), dry = rgb(130, 136, 74), gold = rgb(170, 160, 98), cool = rgb(50, 82, 54),
		earth = rgb(90, 72, 52), straw = rgb(150, 138, 92), bare = 0.15, dry_ = 0.15, tall = 0.95, rough = 0.5, stands = 0.6, weeds = 0.9, kinds = { "Dandelion", "Dandelion", "Parsley", "Dock" }, density = 1,
		flowers = { 0.13, { rgb(244, 214, 80), rgb(250, 250, 244), rgb(250, 250, 244), rgb(226, 140, 170) } }, own = 0.6 }, -- grazed, clover, daisies, buttercups
	{ name = "Vessina's wine country", x = -6214, z = 1651, r = 2750, edge = 700, deep = rgb(122, 106, 66), fresh = rgb(154, 136, 90), dry = rgb(184, 154, 106), gold = rgb(200, 168, 122), cool = rgb(82, 88, 60),
		earth = rgb(104, 76, 64), straw = rgb(172, 148, 100), bare = 0.42, dry_ = 0.6, tall = 0.9, rough = 0.7, stands = 1.6, weeds = 0.8, kinds = { "Poppy", "Poppy", "Thistle", "Mullein" }, density = 0.9,
		flowers = { 0.08, { rgb(150, 104, 176), rgb(240, 206, 92), rgb(150, 104, 176) } }, own = 0.9 }, -- dry and warm, wild thyme, poppies between the rows
	{ name = "Aurumvale", x = -3919, z = -1299, r = 1900, edge = 500, deep = rgb(128, 110, 62), fresh = rgb(164, 142, 84), dry = rgb(194, 162, 100), gold = rgb(212, 180, 116), cool = rgb(96, 98, 56),
		earth = rgb(126, 98, 68), straw = rgb(196, 164, 98), bare = 0.25, dry_ = 0.7, tall = 1.15, rough = 0.5, stands = 2.6, weeds = 0.6, kinds = { "Poppy", "Parsley", "Mullein" }, density = 1,
		flowers = { 0.07, { rgb(96, 126, 214), rgb(250, 250, 244), rgb(96, 126, 214) } }, own = 1 }, -- honey coloured hay with cornflowers
	{ name = "Lumengard and the War Road", x = -2634, z = 4925, r = 1900, edge = 400, deep = rgb(50, 70, 52), fresh = rgb(82, 102, 70), dry = rgb(116, 116, 86), gold = rgb(144, 138, 108), cool = rgb(46, 68, 58),
		earth = rgb(74, 62, 54), straw = rgb(132, 122, 94), bare = 0.75, dry_ = 0.3, tall = 0.8, rough = 0.9, stands = 0.6, weeds = 1, lots = 2.2, kinds = { "Dock", "Nettle", "Dock", "Thistle" }, density = 0.95,
		flowers = { 0.03, { rgb(246, 246, 240) } }, own = 0.8 }, -- cold, wet and trodden; dock and nettle where wagons stand
	{ name = "Astorre's mountains", x = -5230, z = -6915, r = 2300, edge = 600, deep = rgb(82, 92, 72), fresh = rgb(112, 120, 92), dry = rgb(146, 142, 112), gold = rgb(168, 158, 126), cool = rgb(72, 86, 76),
		earth = rgb(104, 98, 90), straw = rgb(156, 146, 114), bare = 0.6, dry_ = 0.4, tall = 0.62, rough = 0.9, stands = 0.4, weeds = 0.35, kinds = { "Thistle", "Dandelion" }, density = 0.72,
		flowers = { 0.09, { rgb(92, 112, 216), rgb(248, 248, 242), rgb(244, 220, 96) } }, own = 0.85 }, -- thin and grey green, gentians
	{ name = "Kairos marsh", x = 11954, z = 8022, r = 2600, edge = 500, deep = rgb(36, 60, 54), fresh = rgb(60, 88, 70), dry = rgb(92, 102, 72), gold = rgb(124, 114, 82), cool = rgb(34, 58, 56),
		earth = rgb(40, 36, 32), straw = rgb(116, 108, 76), bare = 0.35, dry_ = 0.3, tall = 1.2, rough = 1, stands = 1.4, weeds = 1, lots = 1.8, kinds = { "Sedge", "Cattail", "Sedge", "Reed" }, density = 0.95,
		flowers = { 0.03, { rgb(232, 214, 120), rgb(240, 242, 236) } }, own = 1 }, -- cold, dark, wet: sedge, reed and cattail
	{ name = "Siren's End", x = 4090, z = -3450, r = 2200, edge = 500, deep = rgb(92, 94, 76), fresh = rgb(122, 120, 98), dry = rgb(152, 142, 120), gold = rgb(172, 160, 138), cool = rgb(80, 86, 76),
		earth = rgb(70, 62, 56), straw = rgb(160, 148, 124), bare = 0.5, dry_ = 0.5, tall = 0.66, rough = 0.8, stands = 0.3, weeds = 0.3, kinds = { "Thistle", "Bracken" }, density = 0.85,
		flowers = { 0.14, { rgb(160, 104, 164), rgb(240, 238, 228), rgb(188, 140, 188) } }, own = 1 }, -- pale as bone, ling
	{ name = "Arrendell", x = 1534, z = 6458, r = 2200, edge = 500, deep = rgb(44, 78, 54), fresh = rgb(76, 110, 72), dry = rgb(102, 120, 78), gold = rgb(138, 138, 96), cool = rgb(40, 74, 58),
		earth = rgb(52, 46, 40), straw = rgb(116, 116, 82), bare = 0.2, dry_ = 0.08, tall = 0.95, rough = 0.7, stands = 0.4, weeds = 1, kinds = { "Bracken", "Parsley", "Sedge" }, density = 1,
		flowers = { 0.07, { rgb(250, 250, 246), rgb(150, 150, 226) } }, own = 0.9 }, -- jade and wet
	{ name = "Valley of Amaria", x = -11993, z = 10174, r = 4300, edge = 800, deep = rgb(54, 90, 50), fresh = rgb(88, 124, 62), dry = rgb(116, 132, 74), gold = rgb(170, 162, 104), cool = rgb(46, 84, 58),
		earth = rgb(76, 60, 42), straw = rgb(144, 134, 86), bare = 0.1, dry_ = 0.2, tall = 1.25, rough = 0.5, stands = 0.9, weeds = 1, kinds = { "Parsley", "Poppy", "Parsley", "Thistle" }, density = 1,
		flowers = { 0.15, { rgb(246, 232, 120), rgb(250, 250, 244), rgb(236, 120, 150), rgb(130, 170, 240) } }, own = 0.7 }, -- too rich, too tall
	{ name = "Sunless Wastes", x = 6560, z = 9760, r = 3800, edge = 700, deep = rgb(112, 108, 98), fresh = rgb(136, 130, 118), dry = rgb(156, 148, 134), gold = rgb(170, 162, 146), cool = rgb(100, 98, 92),
		earth = rgb(74, 68, 64), straw = rgb(150, 140, 124), bare = 0.7, dry_ = 0.4, tall = 0.75, rough = 0.9, stands = 0.3, weeds = 0.1, kinds = { "Thistle" }, density = 0.4,
		flowers = { 0.006, { rgb(226, 224, 214) } }, own = 1 }, -- dead and silver
	{ name = "Ashen Fell", x = 2768, z = -9976, r = 2500, edge = 600, deep = rgb(70, 68, 58), fresh = rgb(94, 92, 74), dry = rgb(118, 108, 86), gold = rgb(138, 122, 98), cool = rgb(62, 64, 58),
		earth = rgb(46, 41, 40), straw = rgb(116, 102, 82), bare = 0.7, dry_ = 0.5, tall = 0.7, rough = 1, stands = 0.4, weeds = 0.5, kinds = { "Bracken", "Thistle" }, density = 0.75,
		flowers = { 0.02, { rgb(190, 140, 186) } }, own = 1 }, -- black hills
	{ name = "The orchards", x = 700, z = -2200, r = 1700, edge = 500, deep = rgb(58, 94, 46), fresh = rgb(100, 132, 58), dry = rgb(132, 138, 76), gold = rgb(170, 160, 100), cool = rgb(50, 88, 54),
		earth = rgb(94, 76, 54), straw = rgb(148, 138, 92), bare = 0.12, dry_ = 0.15, tall = 1.05, rough = 0.5, stands = 0.9, weeds = 1, kinds = { "Parsley", "Dandelion", "Parsley", "Dock" }, density = 1,
		flowers = { 0.11, { rgb(250, 250, 244), rgb(244, 214, 80), rgb(236, 170, 196) } }, own = 0.6 }, -- the freshest of all, cow parsley
}
Meadow.AREAS = AREAS
-- how deep a spot lies in an area, with a wandering edge
local function within(a, x, z)
	local dx, dz = x - a.x, z - a.z
	local d2 = dx * dx + dz * dz
	if d2 >= a.r * a.r then return 0 end
	local edge = a.edge or 400
	local d = math.sqrt(d2)
	if d < a.r - 1.5 * edge then return 1 end
	return 1 - ss(a.r - edge, a.r, d + 0.3 * edge * noise(x / 170, z / 170, 61.3))
end
-- The area whose flowers and weeds grow at a spot: near an edge those of both stand mixed. roll 0..1.
function Meadow.areaAt(x, z, roll)
	for i = #AREAS, 1, -1 do
		local k = within(AREAS[i], x, z)
		if k > 0 then
			if roll < k then return AREAS[i] end
			roll = (roll - k) / (1 - k)
		end
	end
	return nil
end
'''
m=sw(m,'''local spot = { color''',AREAS+'''
local spot = { color''')
# palette, heights and patches of the area
m=sw(m,'''	local c = care(x, z)
	local wild = c.wild
	local t = tallness(x, z)
''','''	local c = care(x, z)
	local wild = c.wild
	local t = tallness(x, z)
	local own, roughly, thick = 0, 0, m.density
	table.clear(held)
	for i, a in AREAS do
		local k = within(a, x, z)
		if k > 0 then
			held[i] = k
			if not a.five then
				a.five = {}
				for j, n in TONES do a.five[3 * j - 2], a.five[3 * j - 1], a.five[3 * j] = a[n].R, a[n].G, a[n].B end
			end
			local ki = k * (1 - 0.55 * shade) -- under trees the wood leads
			for j = 1, 15 do five[j] += (a.five[j] - five[j]) * ki end
			own += (a.own - own) * ki
			landTall += (a.tall - landTall) * ki
			stands += (a.stands - stands) * ki
			weeds += (a.weeds - weeds) * ki
			thick += (a.density - thick) * ki
		end
	end
''')
m=sw(m,'local five = table.create(15, 0)\n','local five = table.create(15, 0)\nlocal held, TONES = {}, { "deep", "fresh", "dry", "gold", "cool" }\n')
m=sw(m,'local c1 = toned(Color3.new(out1, out2, out3))','local c1 = Color3.new(out1, out2, out3)\n	c1 = toned(c1):Lerp(c1, own)')
m=sw(m,'''	local mr, mg, mb = MOSS.R, MOSS.G, MOSS.B
''','''	for i, a in AREAS do
		local k = held[i]
		if k then
			k *= 1 - shade
			scaleMix(1 - k)
			mix_.earth, mix_.straw, mix_.bare, mix_.dry, mix_.rough = a.earth, a.straw, a.bare, a.dry_, a.rough
			addMix(mix_, k)
		end
	end
	local mr, mg, mb = MOSS.R, MOSS.G, MOSS.B
''')
m=sw(m,'local mixOf = nil\n','local mixOf, mix_ = nil, {}\n')
m=sw(m,'spot.density = m.density *','spot.density = thick *').replace('local own, roughly, thick = 0, 0, m.density','local own, thick = 0, m.density')
# a drawn region's grass tone: half where an area speaks
m=sw(m,'local kg = 0.7 * k * (1 - 0.6 * shade)','local kg = 0.7 * (1 - 0.85 * own) * k * (1 - 0.6 * shade)')
m=sw(m,'if look then 0.6 else 0.35','if look and areaOwn < 0.5 then 0.6 else 0.35')
m=sw(m,'return Meadow.lit(s.color:Lerp(toned(Color3.new(five[10], five[11], five[12])),','local ripe = Color3.new(five[10], five[11], five[12])\n		return Meadow.lit(s.color:Lerp(toned(ripe):Lerp(ripe, areaOwn),')
m=sw(m,'	c1 = toned(c1):Lerp(c1, own)','	c1 = toned(c1):Lerp(c1, own)\n	areaOwn = own')
m=sw(m,'local held, TONES =','local areaOwn = 0\nlocal held, TONES =')
# weeds
m=sw(m,'		if q > many or (shade','		local area = if shade > 0.4 then nil else Meadow.areaAt(x, z, a * 53.7 % 1)\n		if area and area.lots then many *= area.lots end\n		if q > many or (shade')
m=sw(m,'''		local kinds = if shade > 0.4 then SHADE elseif wild > 0.75 then WILD else OPEN
''','''		local kinds = if area and area.list then area.list elseif shade > 0.4 then SHADE elseif wild > 0.75 then WILD else OPEN
''')
m=sw(m,'''function Meadow.plants(cx, cz)
''','''-- An area's own weeds, as far as their shapes are there (sedge, reed and cattail came later than the meadow).
function Meadow.takeKinds(has)
	for _, a in AREAS do
		a.list = {}
		for _, n in a.kinds or {} do
			if MESH[n] and has(n) then table.insert(a.list, n) end
		end
		if #a.list == 0 then a.list = nil end
	end
end
Meadow.takeKinds(function(n) return not USED[n] end)

function Meadow.plants(cx, cz)
''')
open(f'{D}/GrassMeadow.lua','w').write(m)
g=load('GrassSystem')
g=sw(g,'''	Cover.meshOf, Cover.variantOf = {}, {}
''','''	Cover.meshOf, Cover.variantOf = {}, {}
	Cover.Look.takeKinds(function(n) return source:FindFirstChild(n) ~= nil end)
''')
g=sw(g,'''					local f = Biomes.pick(mixed, warm).Flowers
					if f and flowerRoll < f[1] * mixed.drift * Cover.patch(x, z) then
						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], warm)])''','''					local area = if s.shade > 0.4 then nil else Look.areaAt(x, z, warm)
					local f = if area then area.flowers else Biomes.pick(mixed, warm).Flowers
					if f and flowerRoll < f[1] * mixed.drift * Cover.patch(x, z) then
						flower = tonedTint(f[2][Cover.flowerKind(x, z, #f[2], if area then flowerRoll * 311.7 % 1 else warm)])''')
g=sw(g,'if p.stand then p.kind else p.kind .. "Far", p.roll','if p.stand or not MESH[p.kind .. "Far"] then p.kind else p.kind .. "Far", p.roll')
open(f'{D}/GrassSystem.lua','w').write(g)
r=load('GrassRings')
r=sw(r,'local name = if plant.stand then plant.kind','local name = if plant.stand or not MESH[plant.kind .. "Far"] then plant.kind')
open(f'{D}/GrassRings.lua','w').write(r)
