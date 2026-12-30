-- Purpose: what the captain reads in the great whirlpool: the same wheel as helm.luau, with a whirlpool in the stub's sea. GAIN: studs/s outward, FOAM: white water under her.
GAIN, FOAM, FROM = 0, 1, 1000
do local was = MODS.Sea MODS.Sea = function() local sea = type(was) == "function" and was() or was sea.whirl = function(_, _, t) return 700 + GAIN * (t - FROM), FOAM, -0.867, -0.497 end return sea end end
local L = LAB
local storage, uis = game:GetService("ReplicatedStorage"), game:GetService("UserInputService")
require(storage.ShipView).burst = function() end -- the stub has no particles
local ShipSim, Client = require(storage.ShipSim), require(storage.ShipClient)
local folder = Instance.new("Folder", storage) folder.Name = "ShipRemotes"
local sent = {}
for _, n in { "Ask", "Event", "Input", "State", "Rider" } do
	local r = Instance.new("RemoteEvent", folder) r.Name = n
	rawset(r, "FireServer", function(_, ...) sent[n] = { ... } sent[n .. "N"] = (sent[n .. "N"] or 0) + 1 end)
end
local hulls = storage.ShipMeshes
local function mesh(parent, name) local p = Instance.new("MeshPart", parent) p.Name = name return p end
mesh(hulls.Jaeger, "Hull") mesh(hulls.Jaeger, "Lamp") mesh(hulls.Jaeger, "RibBow")
local sail = mesh(hulls.Jaeger, "SailMain") sail:SetAttribute("OpensFrom", 0) sail:SetAttribute("OpensTo", 1) sail.Size = Vector3.new(30, 20, 6)
sail.CFrame = CFrame.new(0, 32, -10)
local top = mesh(hulls.Jaeger, "SailTop") top:SetAttribute("OpensFrom", 0) top:SetAttribute("OpensTo", 1) top.Size, top.CFrame = Vector3.new(20, 14, 4), CFrame.new(0, 90, -10)
local mark = mesh(hulls.Jaeger, "MarkMain") mark.Size = Vector3.new(30, 20, 6.2) mark.CFrame = sail.CFrame
local fits = Instance.new("Model", hulls) fits.Name = "JaegerFits"
for _, n in { "Fit_RedLantern", "Fit_RedLanternLight", "Fit_IronBeak" } do mesh(fits, n) end
Instance.new("SurfaceAppearance", hulls).Name = "Pale"
local me = game:GetService("Players").LocalPlayer me.UserId = 7
local char = Instance.new("Model", workspace) local root = Instance.new("Part", char) root.Name = "HumanoidRootPart" me.Character = char
Client.company = L.Client
Client.start()
local FRAME
local s = ShipSim.new("Jaeger", 0, 0, 0, CLOCK)
local ev = folder.Event.OnClientEvent
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 7, helm = 0, health = 1800, maxHealth = 1800, flags = 0, state = ShipSim.pack(s), fit = { "RedLantern", "StormCanvas", "AshBowArms" } })
local function frames(n) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end end end
local x, y, z = ShipSim.toWorld(s, 0, 18.4, 30)
root.CFrame = CFrame.new(x, y, z)
frames(3)
assert(Client.aboard() == 1, "aboard")
ev:Fire("helm", 1, 7) assert(Client.atHelm(), "helm")
local cas = game:GetService("ContextActionService")
local B, E = Enum.UserInputState.Begin, Enum.UserInputState.End
local key = { UserInputType = Enum.UserInputType.Keyboard }
for _ = 1, 2 do cas.BOUND.ShipSailUp("ShipSailUp", B, key) end
local function hud(name, gain, foam, title, text, warn)
	GAIN, FOAM, FROM = gain, foam, CLOCK
	if title then require(storage.ElysiumUI).toast("On deck", title, text, warn and "warn" or nil, 5) end
	folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 1800, 0.95, 0, 1, 1, 1, 1, 0, 1, 1, 0.3, 3, 0, false, 64)
	frames(100)
	L.shot(name)
end
hud("40-race", -8, 1, "She's in the race", "Never show the stream her side. Slant out along it, with every sail that holds.", true)
cas.BOUND.ShipSailUp("ShipSailUp", B, key)
CLOCK += 8 hud("41-white", -4, 1)
CLOCK += 8 hud("42-dark", 9, 0, "Dark water", "The pull slackens. Gain what you can.")
print("whirl: all ok")
