-- Purpose: runs the real ShipClient at the wheel on the stub: a ship with parts comes by, the wheel is taken, the keys and the book are tried, the HUD is pictured.
local L = LAB
local storage, uis = game:GetService("ReplicatedStorage"), game:GetService("UserInputService")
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
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 7, helm = 0, health = 1500, maxHealth = 1800, flags = 0, state = ShipSim.pack(s), fit = { "RedLantern", "StormCanvas", "AshBowArms" } })
local function frames(n) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end end end
local x, y, z = ShipSim.toWorld(s, 0, 18.4, 30)
root.CFrame = CFrame.new(x, y, z)
frames(3)
assert(Client.aboard() == 1, "aboard")
ev:Fire("helm", 1, 7) assert(Client.atHelm(), "helm")
local cas = game:GetService("ContextActionService")
local B, E = Enum.UserInputState.Begin, Enum.UserInputState.End
local key = { UserInputType = Enum.UserInputType.Keyboard }
for _ = 1, 4 do cas.BOUND.ShipSailUp("ShipSailUp", B, key) end
frames(200)
local model = workspace.ClientShips.Ship1
assert((model.SailMain.LocalTransparencyModifier or 0) > 0.7 and (model.MarkMain.LocalTransparencyModifier or 0) > 0.7 and (model.SailTop.LocalTransparencyModifier or 0) == 0, "the sail before the captain turns see-through, the high one stays")
do
	local eye = ShipSim.toShip(s, workspace.CurrentCamera.CFrame.Position.X, workspace.CurrentCamera.CFrame.Position.Y, workspace.CurrentCamera.CFrame.Position.Z)
	print("camera beside the middle by", eye)
end
assert(model:FindFirstChild("Fit_RedLantern") and not model:FindFirstChild("Fit_IronBeak"), "fitted parts")
assert((model.MarkMain.CFrame.Position - model.SailMain.CFrame.Position).Magnitude < 0.01 and model.MarkMain.Size.Y == model.SailMain.Size.Y and not model.MarkMain:FindFirstChild("Pale"), "the mark rides on its sail, undyed")
assert(model.SailMain:FindFirstChild("Pale") and model.RibBow:FindFirstChild("Pale"), "dyed")
folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 1100, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 3, 0, false, 64)
frames(1) assert(model:FindFirstChild("Lantern", true).Parent and model.Fit_RedLanternLight.Material == Enum.Material.Neon, "lit")
L.Client.act("buyShip", { id = "Jaeger" })
L.tell.OnClientEvent:Fire("Tick", 57, 3.4, "Deep water, by night", 23, 17, 9, 6, 4, true, false, nil)
CLOCK += 0.2 frames(2) L.shot("20-at-the-wheel", L.toasts)
cas.BOUND.ShipBook("ShipBook", B, key) frames(1) assert(L.Client.isOpen(), "book opens at the wheel")
assert(uis.MouseBehavior == Enum.MouseBehavior.Default, "mouse is free")
assert(cas.BOUND.ShipFire("ShipFire", B, { UserInputType = Enum.UserInputType.MouseButton1 }) == Enum.ContextActionResult.Pass, "a click belongs to the book")
cas.BOUND.ShipBook("ShipBook", B, key) frames(1) assert(uis.MouseBehavior == Enum.MouseBehavior.LockCenter, "mouse is back at the wheel")
ev:Fire("fitted", 1, { "IronBeak" }) frames(2) assert(model:FindFirstChild("Fit_IronBeak") and not model:FindFirstChild("Fit_RedLantern") and model.SailMain:FindFirstChild("Pale").Color.R == Color3.fromHex(require(storage.ShipConfig).Cloth).R, "refit")
char:SetAttribute("SeaSwim", true) frames(1) assert(Client.aboard() == nil and not Client.atHelm(), "overboard")
frames(120) assert(model.SailMain.LocalTransparencyModifier == 0, "whole again once nobody steers")
char:SetAttribute("SeaSwim", nil) ev:Fire("board", 1, 8.5, 8.1, 0) frames(2) assert(Client.aboard() == 1, "back aboard")
folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 1700, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 1, 0, false, 64 + 128 + 256 * 2) frames(30)
local function planks() local n = 0 for _, p in model:GetChildren() do if p.Name == "SideBoard" then n += 1 end end return n end
assert(planks() == 18, "new planks " .. planks())
ev:Fire("fitted", 1, { "RedLantern" }) frames(2) assert(planks() == 18 and model:FindFirstChild("Fit_RedLantern"), "planks stay through a refit")
folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 1700, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 1, 0, false, 64) frames(30)
assert(planks() == 0, "a yard takes them off")
folder.State.OnClientEvent:Fire(1, ShipSim.pack(s), 0, 700, 0.8, 0, 1, 1, 1, 1, 0, 1, 1, 0.5, 1, 0, false, 64 + 256) frames(2)
assert(planks() == 21, "one plank patch and four holes")
ev:Fire("removed", 1, "moored") frames(1) assert(Client.aboard() == nil, "gone")
print("helm: all ok")
