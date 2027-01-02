import re
s=open('/tmp/vp/PlantLayer.orig.lua').read()
a='''			local size = L.Size or { 0.85, 1.15 }
			-- with a turn'''
assert a in s
s=s.replace(a,'''			local size = L.Size or { 0.85, 1.15 }
			local shape, scale = pick(L, c), size[1] + (size[2] - size[1]) * b
			if L.Grow then scale *= h.size.Y / 100 end -- winds round a trunk: as thick as its tree
			if recipe.Long and recipe.Long[shape] then
				shape, scale = fit(L, recipe.Long, shape, scale, at, ask)
				if not shape then continue end
			end
			-- with a turn''',1)
s=s.replace('''{ shape = pick(L, c), cf = CFrame.new(at) * turned, scale = math.round((size[1] + (size[2] - size[1]) * b) * 16) / 16,
				seen''','''{ shape = shape, cf = CFrame.new(at) * turned, scale = math.floor(scale * 16) / 16,
				seen''',1)
b='-- what hangs on trees or sits on bushes'
s=s.replace(b,'''-- A hanging shape must end in the air: 6.5 studs over a way, 1 stud elsewhere. Too long here: a shorter kind of the layer, else a little smaller, else none
local function fit(L, long, shape, scale, at, ask)
	local y = ask.ground(at.X, at.Z)
	for r = 4, 12, 4 do -- there is no ground to plant on over a path: the nearest beside it
		if y then break end
		y = ask.ground(at.X + r, at.Z) or ask.ground(at.X - r, at.Z) or ask.ground(at.X, at.Z + r) or ask.ground(at.X, at.Z - r)
	end
	if not y then return nil end
	local room = at.Y - y - (if ask.path(at.X, at.Z) < 7 then 6.5 else 1)
	if long[shape] * scale <= room then return shape, scale end
	local best, most = nil, 0
	for _, kind in L.Kinds do
		local l = (long[kind] or 0) * scale
		if l <= room and l > most then best, most = kind, l end
	end
	if best then return best, scale end
	if long[shape] * 0.6 <= room then return shape, room / long[shape] end
	return nil
end

'''+b,1)
open('/tmp/vp/g/roblox/src/shared/PlantLayer.lua','w').write(s)
t=open('/tmp/vp/bush.py').read().rstrip()
if 'Long =' not in t:
    i=t.rindex("open('/tmp/vp/r1.lua','w').write(t)")
    t=t[:i]+'''O_=pk.load(open('/tmp/vp/shapes.pkl','rb'));LONG={n:round(-min(float(m['V'][:,1].min()) for m in O_[n]['near'].values())+.05,1) for n in O_ if n.startswith(('VineHang','VineBundle','Grapes'))}
t=t.replace('\\tLayers = {\\n','\\tLong = { '+', '.join('%s = %s'%q for q in LONG.items())+' }, -- studs each hangs down at size 1\\n\\tLayers = {\\n',1).replace('{ Hook = "bark",','{ Hook = "bark", Grow = true,').replace('"VineHang3", "VineBundle2" }, Share','"VineHang3", "VineHang1", "VineBundle2" }, Share')
'''+t[i:]+'\n'
    open('/tmp/vp/bush.py','w').write(t)
