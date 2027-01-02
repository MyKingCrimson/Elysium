-- Starts the whole game in the strict stand-in: server, one player, client. Needs engine.luau, tree.luau. Returns the engine; E.report() prints what was refused.
local E = require("./engine")
local t = os.clock()
if E.wantCover == nil then E.cover = E.counting end
local world = E.load(require("./tree"))
print(("loaded in %.1f s"):format(os.clock() - t))
if pcall(function() return require("./extras") end) then (require("./models") :: any)(E) end
local sss = world:GetService("ServerScriptService")
if E.before then E.before() end
for _, s in sss:GetDescendants() do if s._.class == "Script" then E.start(s, "server") end end
for _, n in { "Workspace", "ReplicatedStorage" } do for _, s in world:GetService(n):GetDescendants() do if s._.class == "Script" then E.start(s, "server") end end end
E.play(3)
print(("server up, %.1f s"):format(os.clock() - t))
if E.lateFor then print("arriving late:", E.late(E.lateFor, E.latePattern)) end
E.join("Tester")
E.play(1)
E.clientOn = true
do -- Roblox puts its own PlayerModule there
	local m = E.raw("ModuleScript", "PlayerModule")
	E.addSource(m, "local c = { Enable = function() end, Disable = function() end, GetMoveVector = function() return Vector3.zero end, GetActiveController = function() return nil end } return { GetControls = function() return c end, GetCameras = function() return {} end }")
	m.Parent = E.player.PlayerScripts
end
local function copy(from, to) for _, c in from:GetChildren() do c:Clone().Parent = to end end
local sp = world:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
copy(sp, E.player.PlayerScripts) copy(world:GetService("StarterGui"), E.player.PlayerGui)
for _, root in { world:GetService("ReplicatedFirst"), E.player.PlayerScripts, E.player.PlayerGui } do for _, s in root:GetDescendants() do if s._.class == "LocalScript" then E.start(s, "client") end end end
if not E.player.Character and world:GetService("Players").CharacterAutoLoads then E.character(E.player) end
E.deliver()
E.play(3)
print(("client up, %.1f s"):format(os.clock() - t))
return E
