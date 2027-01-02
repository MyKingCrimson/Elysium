-- Stands plain bodies with the right names, sizes and bones in the Workspace, as an import would, and runs the body installers over them.
-- Needs: engine.luau, extras.luau ({ [file name] = source }). API: run(E).
local D = require("./datatypes")
local extras = require("./extras")
local RIGS = { { "^Drake_", "DrakeRig" }, { "^Amaria_(%a+%d)", "AmariaRig" } }
local function table_(src, name) -- the table an installer opens with
	local a = src:find("\nlocal " .. name .. " = {", 1, true)
	if not a then return nil end
	local b = src:find("\n}", a, true)
	local f = assert(loadstring(src:sub(a, b + 2) .. "\nreturn " .. name))
	setfenv(f, { Vector3 = D.Vector3, Color3 = D.Color3, CFrame = D.CFrame })
	return f()
end
return function(E)
	local world = E.world
	local ws, rs = world:GetService("Workspace"), world:GetService("ReplicatedStorage")
	local function rigOf(mesh)
		for _, r in RIGS do
			if mesh:match(r[1]) then
				local m = rs:FindFirstChild(r[2])
				if not m then return nil end
				local all
				E.run(function() all = E.require(m) end, { side = "server", name = "models" })
				return all and (all.Parts or all[mesh:match(r[1])])
			end
		end
		return nil
	end
	local function make(name, p)
		local top = E.raw("Model", name)
		local part = E.raw("MeshPart", name)
		part._.p.Size, part._.p.Anchored, part._.p.MeshSize = p.size or D.Vector3.one, true, p.size or D.Vector3.one
		part.Parent = top
		if p.picture or not p.glows then E.raw("SurfaceAppearance").Parent = part end
		local root = E.raw("Bone", "Root")
		root._.p.CFrame = D.CFrame.new(-(p.centre or D.Vector3.zero))
		root.Parent = part
		local rig, done = rigOf(name) or {}, { Root = root }
		local n = 1
		local function bone(k)
			if done[k] then return done[k] end
			local b = rig[k]
			local up = if b.parent and rig[b.parent] then bone(b.parent) else root
			local o = E.raw("Bone", k)
			o._.p.CFrame = D.CFrame.new(b.pivot - (if up == root then D.Vector3.zero else rig[b.parent].pivot))
			o.Parent = up
			done[k] = o
			n += 1
			return o
		end
		for k in rig do bone(k) end
		while n < (p.bones or 0) do n += 1 E.raw("Bone", "Extra" .. n).Parent = root end
		top.Parent = ws
	end
	local names = {}
	for file in extras do table.insert(names, file) end
	table.sort(names)
	for _, file in names do
		local src = extras[file]
		for name, p in table_(src, "MESHES") or {} do make(name, p) end
		for _, p in table_(src, "PIECES") or {} do if type(p) == "table" and p.mesh then make(p.mesh, p) end end
		local f, err = loadstring(src, "@" .. file)
		if not f then E.note("ERROR", err, file) continue end
		setfenv(f, E.env(nil, "server"))
		E.edit, E.verbose = true, true
		E.run(f, { side = "server", name = file })
		E.edit, E.verbose = false, false
	end
end
