-- Purpose: the boats of class one on the stub: the real client rows and steers them, near, far and with the mast gone, once with meshes and once with stand-ins. Out: pictures 40 to 42.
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
require(storage.ShipView).burst = function() end -- the stub has no particles
local id = 0
for _, real in { true, false } do
	for i, hull in { "Skiff", "Coaster", "BellTender", "StormCutter", "Lifter", "Cog", "Longship" } do
		id += 1
		if real then
			local m = group(hull, { "Hull", "Deck", "Lamp" })
			if hull == "Skiff" then mesh(m, "OarPort") mesh(m, "OarStarboard") else
				if Config.hull(hull).tiller then mesh(m, "Tiller") end if Config.hull(hull).bank then mesh(m, "OarPort") mesh(m, "OarStarboard") end mesh(m, "RopeStay") mesh(m, "MastMain"):SetAttribute("Falls", true)
				local s = mesh(m, "SailMain") s:SetAttribute("OpensFrom", 0) s:SetAttribute("OpensTo", 1) s:SetAttribute("Falls", true) mesh(m, "FurledMain"):SetAttribute("Falls", true)
			end
			group(hull .. "Far", hull == "Skiff" and { "FarHull", "FarLamp" } or { "FarHull", "FarWood", "FarMast", "FarSail", "FarLamp" })
			group(hull .. "Fits", { "Fit_RedLantern", "Fit_RedLanternLight" })
		else
			meshes[hull]:Destroy() meshes[hull .. "Far"]:Destroy()
		end
		local s = ShipSim.new(hull, 0, 0, 0, CLOCK)
		ev:Fire("spawned", { id = id, hull = hull, owner = 7, helm = 0, health = 100, maxHealth = 120, flags = 64, state = ShipSim.pack(s), fit = { "RedLantern" } })
		local w = Deck.wheel(hull)
		local x, y, z = ShipSim.toWorld(s, w.x, w.y + 3, w.z) root.CFrame = CFrame.new(x, y, z) frames(3)
		assert(Client.aboard() == id, hull .. ": aboard")
		ev:Fire("helm", id, 7) assert(Client.atHelm(), hull .. ": helm")
		for _ = 1, 3 do cas.BOUND.ShipSailUp("ShipSailUp", B, K) end
		frames(260)
		local ship = Client.ship()
		local view, sim = ship.view, ship.predict.sim
		local turns = 0
		local before = {} for _, k in view.turning do before[k.index] = view.body.places[view.parts[k.index]] end
		sim.rudder = 0.8 frames(20)
		local moved = 0
		for _, k in view.turning do
			turns += 1
			local a, b = view.body.places[view.parts[k.index]], before[k.index]
			moved += ((a.Position - b.Position).Magnitude > 0.01 or (a.LookVector - b.LookVector).Magnitude > 0.01) and 1 or 0 -- under full sail only the oars on the slow side work
		end
		assert(moved > 0 or turns == 0 or real, hull .. ": something turns with the helm")
		assert(turns == (hull == "Skiff" and 2 or (Config.hull(hull).tiller and 1 or 0) + (Config.hull(hull).bank and 2 * #Config.hull(hull).bank.locks or 0)), hull .. ": oars or tiller")
		if real and i <= 3 then L.shot("4" .. (i - 1) .. "-at-the-helm-" .. hull:lower(), L.toasts) end
		-- the mast
		if hull ~= "Skiff" then
			view:mastDown(1, CLOCK) frames(30)
			if real then assert(view.stays[1].Transparency == 1, hull .. ": the stays part") end
			view:mastUp() if real then assert(view.stays[1].Transparency == 0, hull .. ": and are set up again") end
		end
		-- far away and back
		view:pose(ship.predict.pose, sim, CLOCK, 900) assert(view.isFar == real and (view.model.Parent == nil) == real, hull .. ": the light version")
		view:pose(ship.predict.pose, sim, CLOCK, 650) assert(view.isFar == real, hull .. ": no flicker at the edge")
		view:pose(ship.predict.pose, sim, CLOCK, 100) assert(not view.isFar and view.model.Parent ~= nil, hull .. ": whole again")
		view:planks(2, 2)
		-- the crew: a skiff has one rower, who goes when a player rows
		for f = 1, 6 do ship.crew:pose(CFrame.new(), false, CLOCK + f / 60, 40, false, nil) end
		if hull == "Skiff" then
			assert(#ship.crew.places == 1 and ship.crew.places[1].job == "row", "one rower")
			ship.crew:held({ helm = 7 }) assert(ship.crew.away[1], "who gives up the oars to a player")
		end
		ev:Fire("removed", id, "admin") frames(2)
		print("ok    " .. hull .. (real and " with meshes" or " with stand-ins"))
	end
end
