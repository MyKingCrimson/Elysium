-- Purpose: the great whirlpool through the real ShipService and MusterService: the F2 row, the calls, the brim, the crew given back, the hook for the sea below. Run: python3 offline-tests/run_service.py whirl_service
local storage, server, sss = game:GetService("ReplicatedStorage"), game:GetService("ServerStorage"), game:GetService("ServerScriptService")
local fails = 0
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name, note or "") if not ok then fails += 1 end end

local bag, purse = {}, 10000
local function hook(name, fn) local b = Instance.new("BindableFunction", server) b.Name = name rawset(b, "Invoke", function(_, ...) return fn(...) end) end
hook("CountItem", function(_, id) return bag[id] or 0 end)
hook("TakeItem", function(_, id, n) assert((bag[id] or 0) >= n, "took what is not there: " .. id) bag[id] -= n return n end)
hook("GiveItem", function(_, id, n) bag[id] = (bag[id] or 0) + n return 0 end)
MODS.CraftService = function() return { gold = function() return purse end, spendGold = function(_, n) if purse < n then return false end purse -= n return true end } end
local ShipService, CompanyService, Data = require(sss.ShipService), require(sss.CompanyService), require(storage.Ships.CompanyData)

local player = game:GetService("Players").LocalPlayer
player.UserId, player.Name = 7, "Ann"
rawset(game:GetService("Players"), "GetPlayers", function() return { player } end)
rawset(game:GetService("Players"), "GetPlayerByUserId", function(_, id) return id == 7 and player or nil end)
local char = Instance.new("Model", workspace)
local root = Instance.new("Part", char) root.Name = "HumanoidRootPart"
player.Character = char
rawset(char, "PivotTo", function(_, cf) root.CFrame = cf end)
player.Parent = game:GetService("Players")
local heard = {}
local realNew = Instance.new
Instance.new = function(class, parent)
	local i = realNew(class, parent)
	if class:match("RemoteEvent$") then
		rawset(i, "FireClient", function(_, _, name, ...) heard[name] = (heard[name] or 0) + 1 if name == "Say" then heard.last = ... end end)
		rawset(i, "FireAllClients", function(_, name) heard[name] = (heard[name] or 0) + 1 end)
	end
	return i
end
local sheet = { name = "Ann" } -- the character's save table
CompanyService.init({ current = function() return sheet end, notify = function() end })
ShipService.start() CompanyService.start()
local function ask(what, args) CLOCK += 1 return storage.CompanyRemotes.Ask.OnServerInvoke(player, what, args) end
local function run(seconds) for _ = 1, seconds * 10 do CLOCK += 0.1 game:GetService("RunService").Heartbeat:Fire(0.1) end end
local h = Data.Harbours.sirens_end
root.CFrame = CFrame.new(h.x, 5, h.z)


require(sss.MusterService).start()
local admin = server.ShipAdmin
local function lay()
	local ship = ShipService.spawn("Jaeger", Vector3.new(0, 0, 0), 0, { owner = player })
	root.CFrame = CFrame.new(0, 18, 30)
	storage.ShipRemotes.Rider.OnServerEvent:Fire(player, ship.id, 0, 18, 30, 0)
	run(0.5)
	return ship
end
local ship = lay()
check("aboard", ShipService.riderAt(player) == ship.id)
local r = admin.OnInvoke("whirl", player) check("F2 lays her in the whirlpool", r.ok, r.msg)
local function ride(seconds) for _ = 1, seconds do storage.ShipRemotes.Rider.OnServerEvent:Fire(player, ship.id, 0, 18, 30, 0) root.CFrame = CFrame.new(require(storage.Ships.ShipSim).toWorld(ship.state, 0, 18, 30)) run(1) if ship.gone then break end end end
ride(300)
check("nobody at the wheel: she goes over the brim", ship.gone ~= nil and heard.taken == 1)
check("the hands called it out", (heard.word or 0) >= 3, heard.word .. " calls")
run(9)
local at = root.CFrame.Position
local far = math.sqrt((at.X - 60000) ^ 2 + at.Z ^ 2)
check("the ship is gone, her captain swims outside the stream", ShipService.get(ship.id) == nil and far > 2400 and far < 2600, string.format("%.0f studs", far))
local got
ShipService.whirl.taken = function(s, players, whole, keeps) got = { s, players, whole, keeps } return true end
ship = lay() admin.OnInvoke("whirl", player) ride(300) run(9)
check("the sea below can take ship and crew over", got and got[1] == ship and got[2][1] == player and got[3] == true and got[4] > 0.4 and ship.gone, got and string.format("hull %.0f%%", got[4] * 100))
print(fails == 0 and "ALL OK" or fails .. " FAILED")
