"""FaceGuard outside Studio: stand-in, retry, last resort, clean-up. Run: python3 tools/test_face_guard.py <luau>"""
import pathlib, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent
STUBS = r"""
local function signal()
	local s = { list = {} }
	function s.Connect(_, f)
		s.list[f] = true
		return { Disconnect = function() s.list[f] = nil end }
	end
	function s.fire(...) for f in table.clone(s.list) do f(...) end end
	return s
end
local Status = { Success = "Success", Failure = "Failure", TimedOut = "TimedOut", Loading = "Loading" }
local Enum = { AssetFetchStatus = Status, NormalId = { Front = "Front" } }
local Color3 = { new = function(r, g, b) return { r, g, b } end }
local Instance = {}
local M = {}
function M.GetChildren(s) return table.clone(s.kids) end
function M.FindFirstChild(s, n) for _, k in s.kids do if k.Name == n then return k end end return nil end
function M.FindFirstAncestorWhichIsA(s, c) local p = s.Parent while p and p.ClassName ~= c do p = p.Parent end return p end
function M.IsA(s, c) return s.ClassName == c or (c == "BasePart" and s.ClassName == "Part") end
function M.GetAttribute(s, k) return s.attrs[k] end
function M.Destroy(s) s.Parent = nil end
function Instance.new(class)
	local raw = { ClassName = class, Name = class, kids = {}, attrs = {}, props = {}, ChildAdded = signal() }
	return setmetatable(raw, {
		__index = function(s, k) return M[k] or raw.props[k] or (raw.props.kidsByName and nil) or (k ~= "Parent" and M.FindFirstChild(s, k)) or nil end,
		__newindex = function(s, k, v)
			if k == "Parent" then
				local old = raw.props.Parent
				if old then table.remove(old.kids, table.find(old.kids, s)) end
				if v then table.insert(v.kids, s) end
				raw.props.Parent = v
				if v then v.ChildAdded.fire(s) end
				return
			end
			raw.props[k] = v
		end,
	})
end
local waiting = {}
local task = {
	spawn = function(f, ...) coroutine.wrap(f)(...) end,
	wait = function() table.insert(waiting, coroutine.running()) coroutine.yield() end,
}
local function tick() local now = waiting waiting = {} for _, co in now do assert(coroutine.resume(co)) end end
local broken, changed, tries = {}, {}, {}
local CP = {}
function CP.GetAssetFetchStatus(_, t) return if broken[t] then Status.Failure else Status.Success end
function CP.GetAssetFetchStatusChangedSignal(_, t) changed[t] = changed[t] or signal() return changed[t] end
function CP.PreloadAsync(_, list, f) tries[list[1]] = (tries[list[1]] or 0) + 1 f(list[1], if broken[list[1]] == true then Status.Failure else Status.Success) end
local tagged, added, removed = {}, signal(), signal()
local CS = {}
function CS.GetTagged() return tagged end
function CS.GetInstanceAddedSignal() return added end
function CS.GetInstanceRemovedSignal() return removed end
local CFG = { FacePrefix = "ElysiumFace_", FaceOrder = { "Marks", "Brows", "Iris", "Face", "Extra1", "Extra2" }, FaceTag = "T", StandInAttr = "StandIn", StandInColorAttr = "StandInColor" }
local RS = { WaitForChild = function() return "RaceBodies" end }
local game = { GetService = function(_, n) return ({ CollectionService = CS, ContentProvider = CP, ReplicatedStorage = RS })[n] end }
local require = function() return { CFG = CFG } end
"""
TEST = r"""
local function id(n) return "rbxassetid://" .. n end
local function head(layers)
	local char = Instance.new("Model")
	local eyes = Instance.new("Model") eyes.Name = "ElysiumFace" eyes.Parent = char
	for _ = 1, 2 do local e = Instance.new("Part") e.Transparency = 1 e.Parent = eyes end
	local holder = Instance.new("Model") holder.Name = "ElysiumHead" holder.Parent = char
	local s = Instance.new("Part")
	for i, l in { "Brows", "Iris", "Face" } do s.attrs["StandIn" .. l] = 900 + i s.attrs["StandInColor" .. l] = "dye" .. l end
	for l, n in layers do local d = Instance.new("Decal") d.Name = "ElysiumFace_" .. l d.Texture = id(n) d.Color3 = "own" d.Parent = s end
	s.Parent = holder
	return s, eyes
end
local function look(s)
	local out = {}
	for _, d in s.kids do if d.ClassName == "Decal" then out[string.sub(d.Name, 13)] = d.Texture .. " " .. tostring(d.Color3) end end
	return out
end
local OWN, OTHER = id(1) .. " own", id(901) .. " dyeBrows"
FaceGuard.start()

-- all pictures load: nothing changes and nothing is asked for twice
local fine = head({ Marks = 9, Brows = 1, Iris = 2, Face = 3 })
added.fire(fine)
assert(look(fine).Brows == OWN and next(tries) == nil, "whole face untouched")

-- one missing picture: the whole stand-in, own marking kept; it comes back by itself
broken[id(12)] = true
local s = head({ Marks = 9, Brows = 1, Iris = 12, Face = 3 })
added.fire(s)
assert(look(s).Brows == OTHER and look(s).Iris == id(902) .. " dyeIris" and look(s).Marks == id(9) .. " own", "stand-in")
assert(look(fine).Brows == OWN, "other faces untouched")
assert(#FaceGuard.failed() == 1)
broken[id(12)] = nil
tick()
assert(look(s).Brows == OWN and look(s).Iris == id(12) .. " own" and #FaceGuard.failed() == 0, "own face back")

-- the status says failure but asking again works: no stand-in at all
broken[id(13)] = "once"
local once = head({ Brows = 13, Iris = 2, Face = 3 })
added.fire(once)
assert(look(once).Brows == id(13) .. " own" and tries[id(13)] == 1, "second try is enough")

-- a face without an iris of its own gets one with the stand-in, and loses it again
broken[id(14)] = true
local squint = head({ Brows = 1, Face = 14 })
added.fire(squint)
assert(look(squint).Iris == id(902) .. " dyeIris", "iris added")
broken[id(14)] = nil
tick()
assert(look(squint).Iris == nil and look(squint).Face == id(3 + 11) .. " own", "iris gone")

-- a missing marking is no reason for another face
broken[id(15)] = true
local mark = head({ Marks = 15, Brows = 1, Iris = 2, Face = 3 })
added.fire(mark)
assert(look(mark).Brows == OWN, "marking only")

-- the stand-in fails as well: plain eyes; tries end
broken[id(16)], broken[id(903)] = true, true
local worst, eyes = head({ Brows = 1, Iris = 2, Face = 16 })
added.fire(worst)
changed[id(903)].fire(Status.Failure)
assert(eyes.kids[1].Transparency == 0, "plain eyes")
for _ = 1, 10 do tick() end
assert(tries[id(16)] == #FaceGuard.CFG.Retry and #waiting == 0, "tries end")
broken[id(903)] = nil
changed[id(903)].fire(Status.Failure)
assert(eyes.kids[1].Transparency == 1 and look(worst).Brows == OTHER, "stand-in after plain eyes")

-- a picture fails after the face was already shown
broken[id(3)] = true
changed[id(3)].fire(Status.Failure)
assert(look(fine).Brows == OTHER, "late failure")

FaceGuard.stop()
assert(look(fine).Brows == OWN and #FaceGuard.failed() == 0, "stop puts everything back")
tick()
assert(#waiting == 0, "no thread left")
for t, c in changed do assert(next(c.list) == nil, t .. " still connected") end
print("ok: face guard")
"""
source = (ROOT / "src" / "shared" / "FaceGuard.lua").read_text().replace("--!strict", "", 1)
with tempfile.TemporaryDirectory() as tmp:
    script = pathlib.Path(tmp) / "test.luau"
    script.write_text(STUBS + "local FaceGuard = (function()\n" + source + "\nend)()\n" + TEST)
    sys.exit(subprocess.run([sys.argv[1], str(script)]).returncode)
