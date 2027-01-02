-- Purpose: the small works and the light under the roof of ash on the real client: parts come and go with distance and darkness, none doubled. Out: words only, plus one plain picture.
local L = LAB
local storage = game:GetService("ReplicatedStorage")
local ShipSim, Client, Deck, Config = require(storage.ShipSim), require(storage.ShipClient), require(storage.ShipDeck), require(storage.ShipConfig)
local folder = Instance.new("Folder", storage) folder.Name = "ShipRemotes"
local sent = {}
for _, n in { "Ask", "Event", "Input", "State", "Rider" } do
	local r = Instance.new("RemoteEvent", folder) r.Name = n
	rawset(r, "FireServer", function(_, ...) sent[n] = { ... } end)
end
local meshes = storage.ShipMeshes
local function mesh(parent, name, at) local p = Instance.new("MeshPart", parent) p.Name, p.Size, p.CFrame = name, Vector3.new(2, 2, 2), at or CFrame.new() return p end
local function group(name, parts) local m = meshes:FindFirstChild(name) or Instance.new("Model", meshes) m.Name = name for _, n in parts do mesh(m, n) end return m end
local me = game:GetService("Players").LocalPlayer me.UserId = 7
local char = Instance.new("Model", workspace) local root = Instance.new("Part", char) root.Name = "HumanoidRootPart" me.Character = char
Client.company = L.Client
Client.start()
local ev, cas = folder.Event.OnClientEvent, game:GetService("ContextActionService")
local B, K = Enum.UserInputState.Begin, { UserInputType = Enum.UserInputType.Keyboard }
local function frames(n) for _ = 1, n do CLOCK += 1 / 60 for _, fn in BOUND do fn(1 / 60) end end end
local function near(a, b) return math.abs(a - b) < 0.01 end
require(storage.ShipView).burst = function() end
local roof = { light = 0 }
MODS.AshRoof = function() return roof end
Instance.new("ModuleScript", storage).Name = "AshRoof"
local function check(name, ok, note) print((ok and "ok    " or "FAIL  ") .. name, note or "") assert(ok, name) end
group("Jaeger", { "Hull", "Deck", "Lamp", "Glow" }) group("JaegerFar", { "FarHull", "FarLamp" })
group("JaegerFits", { "Fit_SeamLantern", "Fit_SeamLanternLight", "Fit_Work_Grapnels1", "Fit_Work_Grapnels2", "Fit_Work_Grapnels3", "Fit_Work_DeckLamps1", "Fit_Work_DeckLamps1Light", "Fit_Work_RunningGear1", "Fit_Work_RunningGear2", "Fit_Work_RunningGear3" })
local s = ShipSim.new("Jaeger", 0, 0, 0, CLOCK)
ev:Fire("spawned", { id = 1, hull = "Jaeger", owner = 7, helm = 0, health = 100, maxHealth = 120, flags = 64, state = ShipSim.pack(s), fit = { "Work_Grapnels2", "Work_DeckLamps1" } })
local w = Deck.wheel("Jaeger") local x, y, z = ShipSim.toWorld(s, w.x, w.y + 3, w.z) root.CFrame = CFrame.new(x, y, z) frames(3)
local view = Client.ship().view
local function count(name) local n = 0 for _, p in view.parts do if p.Name == name then n += 1 end end return n end
local function lights() local n = 0 for _, p in view.parts do for _, a in p:GetChildren() do if a.Name == "Lantern" then for _, l in a:GetChildren() do if l.Enabled then n += 1 end end end end end return n end
check("step two brings step one along, not step three", count("Fit_Work_Grapnels1") == 1 and count("Fit_Work_Grapnels2") == 1 and count("Fit_Work_Grapnels3") == 0 and #view.small == 2)
check("windows and lantern glass glow amber while she is lit", view.model.Glow.Material == Enum.Material.Neon and view.model.Lamp.Color:ToHex():lower() == "ff8f45")
check("one light under an open sky", lights() == 1 and view.bow == nil)
roof.light = 0.8 frames(3) check("two under the ash", lights() == 2 and count("Fit_SeamLantern") == 1, lights())
for i = 1, 40 do roof.light = 0.5 + 0.5 * math.sin(i) frames(2) end check("never a second one over the bow", count("Fit_SeamLantern") == 1 and #view.parts == #view.rel)
view:planks(3, 2) frames(2) view:planks(0, 0) frames(2) check("planks come and go beside them", #view.parts == #view.rel and count("Fit_SeamLantern") == 1)
view:lantern(false) roof.light = 1 frames(3) check("lantern out: dark bow, dark windows", lights() == 0 and view.model.Glow.Material ~= Enum.Material.Neon) view:lantern(true)
ev:Fire("fitted", 1, { "SeamLantern" }) frames(3) check("the deep-water lantern takes its place and reaches further", lights() == 1 and view.bow == nil and view.lamp.Range > 100 and #view.small == 0, view.lamp.Range)
ev:Fire("fitted", 1, {}) roof.light = 0 frames(3) check("all off again", lights() == 1 and view.lamp.Range == 60)
view:fit({ "Work_Grapnels2" }) view:pose(s, s, CLOCK, 210) local a = view.small[1].Transparency view:pose(s, s, CLOCK, 230) local b = view.small[1].Transparency view:pose(s, s, CLOCK, 210) local c = view.small[1].Transparency view:pose(s, s, CLOCK, 190)
check("small works hidden far off, without flicker at the edge", a == 0 and b == 1 and c == 1 and view.small[1].Transparency == 0)
view:fit({ "Work_Grapnels3", "Work_RunningGear3" }) view:pose(s, s, CLOCK, 230)
local third, gear, held = view.model:FindFirstChild("Fit_Work_Grapnels3"), view.gear, #view.stays
check("third steps stay in sight, first ones not", third.Transparency == 0 and gear.Transparency == 0 and view.model:FindFirstChild("Fit_Work_Grapnels1").Transparency == 1 and #view.small == 4)
view:mastDown(1, 0) check("the gear aloft goes with the mast", gear.Transparency == 1 and third.Transparency == 0)
view:fit({ "Work_RunningGear3" }) check("and stays gone when she is fitted without one", view.gear.Transparency == 1 and #view.stays == held)
view:mastUp() check("a new mast brings it back", view.gear.Transparency == 0) view:fit({}) check("nothing left behind", #view.stays == held - 1 and view.gear == nil)
L.shot("50-dark", L.toasts)
