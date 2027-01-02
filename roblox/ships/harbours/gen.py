import json,pickle,numpy as np,re
AB="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
O=pickle.load(open('/tmp/rw/rocks.pkl','rb')); SH='/home/user/Elysium/roblox/ships/'
W={}
for n,o in O.items():
    b=o['bits'].reshape(-1).astype(int); b=np.pad(b,(0,-len(b)%6)).reshape(-1,6); s=''.join(AB[int(''.join(map(str,r)),2)] for r in b)
    W.setdefault('core' if o['base']==-6400 else 'under',[]).append('\t\t{ name = "%s", x = %d, z = %d, w = %d, h = %d, cell = %d, rows = "%s" },'%(n,o['x0'],o['z0'],o['w'],o['h'],o['c'],s))
open(SH+'BelowRocks.lua','w').write('''--!strict
-- Purpose: where rock, wreck and pier stand in the seas under the continent, as a hull meets them (from 12 studs under the water to 8 over it). Static data.
-- Dependencies: none. Made by roblox/ships/harbours/below.py from the solid shapes of the saved place: do not edit by hand, make it again when an island below moves.
-- Public: Digits, Waters[water] = { { name, x, z (corner), w, h (cells), cell (studs), rows (one bit a cell, six to a letter) } }.
return {
	Digits = "%s",
	Waters = {
%s
	} :: { [string]: { any } },
}
'''%(AB,'\n'.join('\t%s = {\n%s\n\t},'%(k,'\n'.join(v)) for k,v in W.items()).replace('\n\t\t{','\n\t\t\t{').replace('\tunder','\t\tunder').replace('\tcore','\t\tcore').replace('\n\t},','\n\t\t},')))
U=json.load(open('/tmp/rw/upper.json')); B=json.load(open('/tmp/rw/below.json'))
t=open('/tmp/rw/n9/ReplicatedStorage.Below.lua').read()
I={m[0]:(m[1],[float(v) for v in m[2].split(',')]) for m in re.findall(r'name = "(\w+)", title = "([^"]+)", arrive = Vector3.new\(([^)]*)\)',t)}
rows=[]
def row(id,name,desk,bs,extra=''):
    f=lambda l:'{ '+', '.join('{ %g, %g, %g }'%tuple(b[:3]) for b in l)+' }'
    rows.append('\t{ id = "%s", name = "%s", desk = { %g, %g, %g },%s\n\t\tS = %s,\n\t\tM = %s,\n\t\tG = %s },'%(id,name,*desk,extra,f(bs['S']),f(bs['M']),f(bs['G'])))
row('hearthholm','Hearthholm wharf',(-6657,4,5244),U['hearthholm'],' at = "hearthholm.wharf", bar = { -7850, 6344 },')
row('sirens_end',"Siren's End",(4672,9,-3457),U['sirens_end'],' at = "sirens_end.quay",')
row('dalbry','Dalbry landing',(-13515,7,-5945),U['dalbry'],' town = { "Dalbry", -13173, -6282 }, post = true,')
row('stormwall','StormWall landing',(-18175,2,-4955),U['stormwall'],' town = { "StormWall", -17223, -4866 }, post = true,')
row('ashenfell','AshenFell landing',(3085,8,-13425),U['ashenfell'],' town = { "AshenFell", 2870, -10263 }, post = true,')
v={'S':[(-5913,2091,-1.5708),(-6133,2151,0),(-5673,2111,1.5708),(-6133,2291,0)],'M':[(-5963,2121,1.83),(-6133,2151,0),(-5673,2111,1.5708),(-6133,2291,0)],'G':[(-5975,2093,1.7)]}
row('vessina',"Vessina's harbour",(-5951,101,2239),v,' at = "vessina.harbour", least = 60, most = 260, closed = true,')
row('fishing_bay','The fishing bay',(346,3,-2552),U['fishing_bay'],' at = "fishing_bay.beach",')
row('ferry_isle','Ferry Isle landing',(15645,3,-4265),U['ferry_isle'],' town = { "Ferry Isle", 15218, -4070 }, post = true,')
for n,bs in B.items(): row('below_'+n,I[n][0],I[n][1],bs)
open(SH+'HarbourBerths.lua','w').write('''--!strict
-- Purpose: where a ship lies at every harbour, pier and landing, above and below: fixed places that hold her at the lowest tide, clear of rock and piers, with an open way out to sea.
-- Dependencies: ShipConfig (sizes). The places were made by roblox/ships/harbours (plan.py, below.py) from the sea bed and the solid shapes of the saved place; play_harbours.luau tries every one.
-- Public: Places, class(hullId) -> "S" | "M" | "G", at(x, y, z) -> the harbour somebody stands or lies at, berths(place, hullId) -> places for her, nearest first; whence(x, z, toX, toZ) -> "north-west".

local ShipConfig = require("./ShipConfig") :: any

-- S: up to 105 studs long and 5 deep. M: up to 156 and 11.2. G: the great ones. Each place: x, z, yaw; the first lies nearest to the desk.
local SIZES = { { id = "S", long = 105, draft = 5 }, { id = "M", long = 160, draft = 11.5 }, { id = "G", long = math.huge, draft = math.huge } }
local REACH = 650 -- studs round the desk that count as "at the pier"
local BEYOND = 200 -- and round the farthest place

export type Berth = { number }
-- desk: where the ship's book opens (x, y, z). at: its marker in ElysiumMap.Locations, when it has one. town: the place above it that has no water of its own: the book opens there too.
-- post: the map has nothing there yet, so a mooring post with a lamp stands at the desk. least: the desk lies on a height, and only somebody above this is there. most: no longer ship fits. bar: the highest spot of the sand that lies across the way to sea at low tide (x, z); dug away, it says nothing any more.
export type Place = { id: string, name: string, desk: { number }, at: string?, town: { any }?, post: boolean?, least: number?, most: number?, bar: { number }?, S: { Berth }, M: { Berth }, G: { Berth }, reach: number? }

local HarbourBerths = {}

HarbourBerths.Places = {
%s
} :: { Place }

for _, p in HarbourBerths.Places do
	local far = REACH
	for _, size in SIZES do
		for _, b in (p :: any)[size.id] do
			far = math.max(far, math.sqrt((b[1] - p.desk[1]) ^ 2 + (b[2] - p.desk[3]) ^ 2) + BEYOND)
		end
	end
	p.reach = far
end

function HarbourBerths.class(hullId: string): string
	local hull = ShipConfig.hull(hullId)
	for _, size in SIZES do
		if hull.length <= size.long and hull.draft <= size.draft then
			return size.id
		end
	end
	return "G"
end

-- The nearest harbour within reach, in the same water. In the town above a landing one is at that landing.
function HarbourBerths.at(x: number, y: number, z: number): Place?
	local best, near = nil :: Place?, math.huge
	for _, p in HarbourBerths.Places do
		if math.abs(p.desk[2] - y) < 1400 and (not p.least or y > p.least) then
			local d = math.sqrt((x - p.desk[1]) ^ 2 + (z - p.desk[3]) ^ 2)
			local t = p.town
			if t then
				d = math.min(d, math.sqrt((x - t[2]) ^ 2 + (z - t[3]) ^ 2))
			end
			if d < (p.reach :: number) and d < near then
				best, near = p, d
			end
		end
	end
	return best
end

-- Every place there that carries her: her own size first, then the larger ones.
function HarbourBerths.berths(place: Place, hullId: string): { Berth }
	local list, own, found = {}, HarbourBerths.class(hullId), false
	if place.most and ShipConfig.hull(hullId).length > place.most then
		return list
	end
	for _, size in SIZES do
		found = found or size.id == own
		if found then
			for _, b in (place :: any)[size.id] do
				table.insert(list, b)
			end
		end
	end
	return list
end

local WINDS = { "east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east" }
function HarbourBerths.whence(x: number, z: number, toX: number, toZ: number): string
	return WINDS[math.round(math.atan2(toZ - z, toX - x) / (math.pi / 4)) %% 8 + 1]
end

return HarbourBerths
'''%'\n'.join(rows))
