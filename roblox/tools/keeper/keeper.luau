-- Plays KeeperMotion on a sleeper and prints every frame. ARGS[1] = scene; RIG is written in by film.py.
local KM = require({ __mod = "KeeperMotion" })
local ANIM = require({ __mod = "WeaponAnims" })
local parts = {}
for name, p in pairs(RIG) do
	local v = function(a) return a and Vector3.new(a[1], a[2], a[3]) or nil end
	parts[name] = { parent = p.parent, pivot = v(p.pivot), centre = v(p.centre), along = v(p.along) }
end
local state = KM.new(parts)
local b = Body.new(nil)
local names, seen = {}, {}
local function visit(name) -- parents before children
	if seen[name] then return end
	seen[name] = true
	if parts[name].parent then visit(parts[name].parent) end
	table.insert(names, name)
end
local all = {}
for name in pairs(parts) do table.insert(all, name) end
table.sort(all)
for _, name in ipairs(all) do visit(name) end
b:solve()
local rest = b.parts.W.CFrame:Inverse() * b.root.CFrame
local frames, marks, worst = {}, {}, 0
local at, look = 0, Vector3.new(3, 1, -9)
local function record(sleeper)
	local out = {}
	local function put(cf)
		local w, x, y, z = QuatOf(cf)
		for _, n in ipairs({ cf.X, cf.Y, cf.Z, w, x, y, z }) do table.insert(out, string.format("%.3f", n)) end
	end
	for _, key in ipairs(Body.ORDER) do put(b.parts[key].CFrame) end
	local world = {}
	for _, name in ipairs(names) do
		local p = parts[name]
		local up = p.parent and parts[p.parent]
		local base = up and world[p.parent] * CFrame.new(p.pivot - up.pivot) or b.root.CFrame * CFrame.new(p.pivot)
		world[name] = base * state.pose[name]
		put(world[name])
	end
	for _, n in ipairs({ sleeper.dark, sleeper.eyeFade, sleeper.fade }) do table.insert(out, string.format("%.3f", n)) end
	return "[" .. table.concat(out, ",") .. "]"
end
local last = {}
local function run(seconds, input)
	for i = 1, math.floor(seconds * 60 + 0.5) do
		at += 1 / 60
		local o = type(input) == "function" and input(i, i / 60) or input
		o.look = o.look or look
		b:solve()
		o.torso = b.root.CFrame:Inverse() * b.parts.W.CFrame * rest -- last frame's chest, as in the game
		local pose, s = KM.update(state, 1 / 60, o)
		for _, key in ipairs(Body.ORDER) do b.joints[key].Transform = s[key] and ANIM.toJoint(b.joints[key], s[key]) or CFrame.identity end
		b.joints.R.Transform = ANIM.offset(b.joints.R, Vector3.new(0, -s.drop, 0)) * b.joints.R.Transform
		b:solve()
		-- the largest turn of any piece in one frame: a jump shows here
		for name, cf in pairs(pose) do
			if last[name] and name ~= "Eye" and not name:find("Swallow") then
				local _, a = (last[name]:Inverse() * cf):ToAxisAngle()
				if a > worst then worst = a state.worstName = name .. " at " .. at end
			end
			last[name] = cf
		end
		if i % 2 == 0 then table.insert(frames, record(s)) end
	end
end
local function mark(text) table.insert(marks, string.format('[%d,"%s"]', #frames, text)) end
local function attack(name)
	mark(name)
	run(KM.Moves[name].frames / 60, function(i) return { mode = "fighting", move = name, frame = i } end)
	mark("")
	run(0.6, { mode = "fighting" })
end
local S = {
	feed = function() look = Vector3.new(4, 1, -60) mark("Feeding") run(tonumber(ARGS[2] or "16"), { mode = "still" }) end,
	hark = function() mark("It notices you") run(5, function(_, t) return { mode = "still", look = Vector3.new(6 - 2.4 * t, 1, -12) } end) end,
	speak = function() mark("Speaking, then listening") run(8, { mode = "speaking" }) end,
	fight = function() run(1.2, { mode = "fighting" }) for _, n in ipairs({ "Lash", "Sweep", "Embrace" }) do attack(n) end end,
	letgo = function() run(0.5, { mode = "still" }) mark("Letting go") run(KM.ReleaseSeconds, { mode = "letting_go" }) end,
}
S.all = function() S.feed() S.hark() S.speak() S.fight() mark("") S.letgo() end
if ARGS[1] == "cost" then
	local n = 20000
	local c = os.clock()
	for i = 1, n do KM.update(state, 1 / 60, { mode = "speaking", look = look }) end
	print(string.format("%.1f us a frame", (os.clock() - c) / n * 1e6))
	return
end
S[ARGS[1]]()
print(string.format('{"names":["%s"],"marks":[%s],"worst":"%.1f deg %s","frames":[%s]}', table.concat(names, '","'), table.concat(marks, ","), math.deg(worst), state.worstName or "", table.concat(frames, ",")))
