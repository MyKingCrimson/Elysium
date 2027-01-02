"""The changes the Vine Wood needs in the grass thread's PlantLayer (commit 87db2dea): Spans (vines from tree to tree by rule, hosts themselves) and bark points that know their trunk."""
s=open('/tmp/vp/PlantLayer.orig.lua').read()
def put(a,b):
    global s;assert s.count(a)==1,(s.count(a),a);s=s.replace(a,b)
put("if tree and h.foot then","if tree and h.foot and not q[6] then")
put("""			local scale = size[1] + (size[2] - size[1]) * b
			local fine""","""			local own = recipe.Shapes and recipe.Shapes[name]
			if q[6] and own and own.Wraps then -- a point that knows its trunk, for trees stretched in height: how thick it is and how it leans
				local fits = q[6] * h.size.Y / own.Wraps
				size, grow, lean = { fits, fits * 1.06 }, false, CFrame.Angles(q[8] or 0, 0, -(q[7] or 0))
			end
			local scale = size[1] + (size[2] - size[1]) * b
			local fine""")
put('''		elseif L.Hook then''','''		elseif L.Spans then -- from one point to another: vines from tree to tree, { x, y, z, x, y, z, number of its kind }; they are hosts too
			for i, q in L.Spans do
				local a, b = Vector3.new(q[1], q[2], q[3]), Vector3.new(q[4], q[5], q[6])
				local mid = (a + b) / 2
				if mid.X // TILE == cx and mid.Z // TILE == cz then
					local name = L.Kinds[q[7]]
					local span = recipe.Shapes[name].Span -- { its length, the middle between its ends }
					local right = (b - a).Unit
					local back = right:Cross(Vector3.yAxis).Unit
					local cf = CFrame.fromMatrix(mid, right, back:Cross(right))
					local scale = (b - a).Magnitude / span[1]
					cf *= CFrame.new(Vector3.new(span[2], span[3], span[4]) * -scale)
					table.insert(list, { shape = name, cf = cf, scale = scale, seen = L.Seen, rank = A_hash(i), hook = true })
					hosts = table.clone(hosts)
					table.insert(hosts, { name = name, cf = cf, size = Vector3.one * (100 * scale) })
				end
			end
		elseif L.Hook then''')
open('/tmp/vp/g/roblox/src/shared/PlantLayer.lua','w').write(s)
