"""FaceBake outside Studio: one picture per look, changes, failures, clean-up, with signals at once and signals late.
Run: python3 tools/test_face_bake.py <luau>"""
import pathlib, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
STUBS = r"""
local queue = {}
local function send(f, ...) if DEFERRED then local a = { ... } table.insert(queue, function() f(table.unpack(a)) end) else f(...) end end
local function flush() while #queue > 0 do table.remove(queue, 1)() end end
local open_links = 0
local function signal()
	local s = { list = {} }
	function s.Connect(_, f)
		s.list[f] = true open_links += 1
		return { Disconnect = function() if s.list[f] then s.list[f] = nil open_links -= 1 end end }
	end
	function s.fire(...) for f in table.clone(s.list) do send(f, ...) end end
	return s
end
local Vector2 = { new = function(x, y) return setmetatable({ X = x, Y = y }, { __div = function(a, b) return a end }) end }
Vector2.zero = Vector2.new(0, 0)
local Vector3 = { zero = 0 }
local cmeta = {} cmeta.__index = cmeta cmeta.__eq = function(a, b) return a[1] == b[1] end function cmeta.ToHex(s) return s[1] end
local Color3 = { new = function(r) return setmetatable({ if r == 1 then "white" else tostring(r) }, cmeta) end }
local Enum = { NormalId = { Front = 1 }, ImageCombineType = { Overwrite = "Overwrite", Multiply = "Multiply", BlendSourceOver = "Over" }, CreateContentResult = { Success = "Success" } }
local Content = { fromUri = function(u) return u end, fromObject = function(o) return { made = o.log } end }
local world = { Name = "Workspace" }
local M = {}
function M.GetChildren(s) return table.clone(s.kids) end
function M.FindFirstChild(s, n) for _, k in s.kids do if k.Name == n then return k end end return nil end
function M.IsA(s, c) return s.ClassName == c or (c == "BasePart" and s.ClassName == "Part") end
function M.IsDescendantOf(s, w) return s.props.home == w end
function M.Destroy(s) s.Parent = nil end
function M.GetPropertyChangedSignal(s, p) s.sig[p] = s.sig[p] or signal() return s.sig[p] end
local Instance = {}
function Instance.new(class)
	local raw = { ClassName = class, kids = {}, sig = {}, props = { Transparency = 0 }, ChildAdded = signal(), ChildRemoved = signal() }
	return setmetatable(raw, {
		__index = function(_, k) if M[k] then return M[k] end return raw.props[k] end,
		__newindex = function(s, k, v)
			local old = raw.props[k]
			raw.props[k] = v
			if k == "Parent" then
				if old then table.remove(old.kids, table.find(old.kids, s)) old.ChildRemoved.fire(s) end
				if v then table.insert(v.kids, s) v.ChildAdded.fire(s) end
			elseif old ~= v and raw.sig[k] then raw.sig[k].fire() end
		end,
	})
end
local now, sleeping = 0, {}
local os = { clock = function() return now end }
local task = {
	spawn = function(f, ...) coroutine.wrap(f)(...) end,
	wait = function(t) table.insert(sleeping, { at = now + (t or 0.016), co = coroutine.running() }) coroutine.yield() end,
}
local function run(seconds)
	local stop = now + seconds
	flush()
	while now < stop do
		now += 0.05
		local due = {}
		for i = #sleeping, 1, -1 do if sleeping[i].at <= now then table.insert(due, table.remove(sleeping, i).co) end end
		for _, co in due do local ok, e = coroutine.resume(co) assert(ok, e) end
		flush()
	end
end
local images, painted, mode = 0, 0, "ok"
local function image(size)
	images += 1
	local i = { Size = size, log = {}, alive = true }
	function i.Destroy(s) if s.alive then s.alive = false images -= 1 end end
	function i.DrawRectangle(s, _, _, c, _, how) table.insert(s.log, how .. c[1]) end
	function i.DrawImageTransformed(s, _, _, _, src) s.log = { src.uri } end
	function i.DrawImage(s, _, src) table.insert(s.log, table.concat(src.log, "*")) end
	return i
end
local AS = {}
function AS.CreateEditableImage(_, o) if mode == "none" then return nil end return image(o.Size) end
function AS.CreateEditableImageAsync(_, u) if mode == "refused" then error("no permission") end local i = image(Vector2.new(1024, 1024)) i.uri = u return i end
function AS.CreateDataModelContentAsync(_, c) painted += 1 return "Success", c end
local tagged, added, removed = {}, signal(), signal()
local CS = {}
function CS.GetTagged() return tagged end
function CS.GetInstanceAddedSignal() return added end
function CS.GetInstanceRemovedSignal() return removed end
local warned = 0
local warn = function() warned += 1 end
local CFG = { FacePrefix = "ElysiumFace_", FaceOrder = { "Marks", "Brows", "Iris", "Face", "Extra1", "Extra2" }, FaceTag = "T" }
local game = { GetService = function(_, n) return ({ CollectionService = CS, AssetService = AS, Workspace = world, ReplicatedStorage = { WaitForChild = function() end } })[n] end }
local require = function() return { CFG = CFG } end
"""
TEST = r"""
local C, W = FaceBake.CFG, Color3.new(1)
local function layer(s, name, n, dye)
	local d = Instance.new("Decal")
	d.Name, d.Texture, d.Color3, d.ZIndex, d.Transparency = "ElysiumFace_" .. name, "id" .. n, dye or W, table.find(CFG.FaceOrder, name), 0
	d.Parent = s
	return d
end
local function head(where)
	local s = Instance.new("Part")
	s.home = where or world
	s.Position = setmetatable({}, { __sub = function() return { Magnitude = 5 } end })
	return s, layer(s, "Face", 4), layer(s, "Brows", 2, Color3.new("brown")), layer(s, "Iris", 3, Color3.new("blue"))
end
local function baked(s) return s:FindFirstChild(C.Name) end
local function layersShown(s) for _, d in s.kids do if d.Name ~= C.Name and d.Transparency ~= 0 then return false end end return true end
local function drawn(s) local n = 0 for _, d in s.kids do if d.Transparency < 1 then n += 1 end end return n end
FaceBake.start()

local a, face, brows = head()
added.fire(a)
run(0.3)
assert(not baked(a) and layersShown(a), "waits until the face rests")
run(2)
assert(baked(a) and drawn(a) == 1, "one picture")
local log = table.concat(baked(a).TextureContent.made, " ")
assert(string.find(log, "id2%*Multiplybrown id3%*Multiplyblue id4$"), "bottom layer first, dyed: " .. log)
assert(images == 0, "working pictures freed")

-- the hand-over: at every moment the layers or the finished picture show, and a change in the middle wins
local h, _, hb = head()
added.fire(h)
local overlap = false
for _ = 1, 60 do
	run(0.05)
	assert(layersShown(h) or baked(h), "never an empty face")
	if layersShown(h) and baked(h) then overlap = true end
end
assert(overlap and drawn(h) == 1, "picture first, then the layers go")
hb.Color3 = Color3.new("green")
repeat run(0.05) until baked(h)
hb.Color3 = Color3.new("brown")
run(0.1)
assert(layersShown(h) and not baked(h), "changed during the hand-over")
run(2)
assert(drawn(h) == 1)
removed.fire(h)
flush()
painted, FaceBake.CFG.KeepUnused = 1, 24
local had = FaceBake.stats().pictures

local b = head()
added.fire(b)
run(2)
assert(baked(b) and painted == 1 and FaceBake.stats().pictures == had, "the same look is painted once")

-- a face that changes shows its layers at once and is painted again
brows.Color3 = Color3.new("red")
flush()
assert(not baked(a) and layersShown(a), "back to layers")
run(2)
assert(baked(a) and painted == 2 and drawn(a) == 1, "painted again")
local extra = layer(a, "Extra1", 9)
flush()
assert(not baked(a))
run(2)
assert(baked(a) and extra.Transparency == 1 and painted == 3, "an extra joins")
extra:Destroy()
run(2)
assert(baked(a) and painted == 3, "the older picture is used again")

-- the X-ray menu hides every picture and puts it back
local saved = {}
for _, d in a:GetChildren() do saved[d] = d.Transparency d.Transparency = 1 end
run(2)
assert(drawn(a) == 0, "stays hidden")
for d, t in saved do d.Transparency = t end
run(2)
assert(drawn(a) == 1, "one picture again")
-- someone else fades a layer
face.Transparency = 0.5
flush()
assert(not baked(a) and face.Transparency == 0.5 and brows.Transparency == 0, "a fade by others is kept")
run(2)
assert(not baked(a), "no picture while faded")
face.Transparency = 0
run(2)
assert(baked(a) and drawn(a) == 1)

-- X-ray on a face that is not painted yet
local x, x1, x2, x3 = head()
added.fire(x)
flush()
for _, d in { x1, x2, x3 } do d.Transparency = 1 end
run(2)
assert(drawn(x) == 0, "nothing painted over the X-ray")
for _, d in { x1, x2, x3 } do d.Transparency = 0 end
run(2)
assert(drawn(x) == 1)

-- menus stay in layers; copies of a painted head start clean
local menu = head({})
added.fire(menu)
run(2)
assert(not baked(menu))
local copy = head()
for _, d in copy.kids do d.Transparency = 1 end
local old = Instance.new("Decal") old.Name = C.Name old.Parent = copy
added.fire(copy)
run(2)
assert(baked(copy) and baked(copy) ~= old and drawn(copy) == 1, "copy")

-- a head leaves
removed.fire(b)
flush()
assert(not baked(b) and layersShown(b))

-- not allowed on this client: layers stay, a few tries, then silence
FaceBake.stop()
flush()
assert(layersShown(a) and not baked(a) and open_links == 0, "stop puts everything back")
run(30)
mode = "refused"
FaceBake.start()
added.fire(a)
run(1)
assert(images == 0 and layersShown(a))
run(C.Retry * C.MaxFailures + 5)
assert(FaceBake.stats().off and warned == 1 and #sleeping == 0 and layersShown(a), "gives up")
FaceBake.stop()
assert(open_links == 0 and images == 0)
print("ok: face bake", DEFERRED)
"""
source = (ROOT / "src/shared/FaceBake.lua").read_text().replace("--!strict", "", 1)
code = 0
with tempfile.TemporaryDirectory() as tmp:
    for late in ("false", "true"):
        script = pathlib.Path(tmp) / "test.luau"
        script.write_text(f"local DEFERRED = {late}\n" + STUBS + "local FaceBake = (function()\n" + source + "\nend)()\n" + TEST)
        code |= subprocess.run([sys.argv[1], str(script)]).returncode
sys.exit(code)
