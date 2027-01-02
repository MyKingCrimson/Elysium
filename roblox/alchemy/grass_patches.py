# the lines the alchemy step changes in the grass: [old, new] per script; used on the repo's texts and, as snippets, in the installer
P = {
"GrassRings": [
["local clearings = {}\n", "local clearings, clearCells = {}, {} -- by id; by cell of 16 studs, as many small ones stand about\n"],
["""	for _, c in clearings do
		local dx, dz = p.x - c.x, p.z - c.z
		local reach = c.r + p.size * 0.5
		if dx * dx + dz * dz < reach * reach then return CFG.ClearShow end
	end
	return 1
""", """	local list = clearCells[p.x // 16 * 65536 + p.z // 16]
	if not list then return 1 end
	local show = 1
	for _, c in list do
		local dx, dz = p.x - c.x, p.z - c.z
		local reach = c.r + p.size * 0.5
		if dx * dx + dz * dz < reach * reach then show = math.min(show, if c.flat then CFG.ClearFlat else CFG.ClearShow) end
	end
	return show
"""],
["	ClearShow = 0.3, -- height left inside a clearing (share)\n", "	ClearShow = 0.3, -- height left inside a clearing (share)\n	ClearFlat = 0.12, -- the same where it lies pressed flat\n"],
["""function Rings.clear(id, x, z, r)
	local c = { x = x, z = z, r = r }
	clearings[id] = c
""", """function Rings.clear(id, x, z, r, flat)
	local c = { x = x, z = z, r = r, flat = flat, cells = {} }
	clearings[id] = c
	local reach = r + 10 -- half a wide patch
	for i = (x - reach) // 16, (x + reach) // 16 do
		for j = (z - reach) // 16, (z + reach) // 16 do
			local k = i * 65536 + j
			clearCells[k] = clearCells[k] or {}
			table.insert(clearCells[k], c)
			table.insert(c.cells, k)
		end
	end
"""],
["""	clearings[id] = nil
	touch(c)
""", """	clearings[id] = nil
	for _, k in c.cells do
		local list = clearCells[k]
		table.remove(list, table.find(list, c))
		if #list == 0 then clearCells[k] = nil end
	end
	touch(c)
"""],
],
"GrassSystem": [
["""				if g < f then f = g end
			end
		end
	end
	b.cv, b.cf = clearVersion, f
""", """				if c.flat then g = math.min(g, 0.1 + 0.9 * math.clamp((t - 0.75) / 0.25, 0, 1)) end -- pressed down, up again at its rim
				if g < f then f = g end
			end
		end
	end
	b.cv, b.cf = clearVersion, f
"""],
["	for id, c in clearById do Carpet.clear(id, c.x, c.z, c.r) end\n", "	for id, c in clearById do Carpet.clear(id, c.x, c.z, c.r, c.flat) end\n"],
["function Grass.clear(position, radius)\n", "-- flat: pressed to the ground, for what is lower than the grass.\nfunction Grass.clear(position, radius, flat)\n"],
["z = position.Z, r = radius, cells = {} }\n", "z = position.Z, r = radius, flat = flat == true, cells = {} }\n"],
["	if Carpet then Carpet.clear(c.id, c.x, c.z, radius) end\n", "	if Carpet then Carpet.clear(c.id, c.x, c.z, radius, c.flat) end\n"],
],
}
def apply(name, t):
    for a, b in P[name]:
        assert t.count(a) == 1, (name, t.count(a), a)
        t = t.replace(a, b)
    return t
