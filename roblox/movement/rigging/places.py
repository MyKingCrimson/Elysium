"""The places in the game's own scripts where climbing, boarding, deck legs and wading hook in: script -> [(what stands there, what shall stand there)].
Each first text must be in the script exactly once, each second one exactly once afterwards; build.py checks both."""
CC, CS = "StarterPlayer.StarterPlayerScripts.CombatClient", "ServerScriptService.CombatServer"
SC, SD = "ReplicatedStorage.Ships.ShipClient", "ReplicatedStorage.Ships.ShipDeck"
PLACES = {
CC: [
("""local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
""", """local FOOTFALL = require(ReplicatedStorage:WaitForChild("Footfall"))
-- [ElysiumRigging] the next two
local STAND = require(ReplicatedStorage:WaitForChild("DeckStand")) -- a ship's planks and the shallows: the walk belongs to the plank, not to the world
local RIGGING = require(ReplicatedStorage:WaitForChild("Rigging")) -- up the shrouds, over to a ship alongside
RIGGING.start()
"""),
("""			pose, drop, weights = LOCO.update(r.loco, dt, root, grounded, opts)
""", """			-- [ElysiumRigging] on a deck the feet are placed in the ship's space
			local tall = standHeight(hum, root)
			local deck = near and STAND.frame(char, root, tall, grounded, dt) or nil
			if deck and (not r.deck or deck.fresh) or r.deck and not deck then LOCO.moved(r.loco) end -- the feet's old places belong to another space
			if deck and r.deck ~= deck then r.deckGround, r.deckFoot = STAND.ground(deck, r.ground), STAND.onFoot(deck, r.onFoot) end
			r.deck = deck
			opts.deck, opts.wade = deck and deck.legs, near and not deck and STAND.wade(char, root, tall) or nil
			if deck then opts.ground, opts.onFoot = r.deckGround, r.deckFoot end
			pose, drop, weights = LOCO.update(r.loco, dt, deck and deck.root or root, grounded, opts) -- [ElysiumRigging] end
"""),
("""		end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
""", """		end

		-- [ElysiumRigging] on a rolling deck a free hand takes the rail or a rope
		if r.deck and root and not riding and hum and hum.Health > 0 and not char:GetAttribute("Traverse") then
			local still = not p and r.guardMode == "off" and relaxed and not LAYERS.casting(char)
			STAND.hands(char, root, r.joints, r.deck, still and not w, still and not (w and (w.LeftHand or w.OffHand)), dt)
		end -- [ElysiumRigging] end

		-- the weapon turns in the fist so the edge leads the cut ------------------------
"""),
("""			end
		end

		if DEBUG.enabled then
			local frame""", """			end
		end
		if root then RIGGING.plant(char, root, r.joints, dt) end -- [ElysiumRigging] last of all: hands and feet on the ropes

		if DEBUG.enabled then
			local frame"""),
("""	if (char:GetAttribute("CombatPhase") or "idle") ~= "idle" or r.play or r.guardMode ~= "off" then return nil end
	local set = r.set
""", """	if (char:GetAttribute("CombatPhase") or "idle") ~= "idle" or r.play or r.guardMode ~= "off" then return nil end
	if RIGGING.busy() then return nil end -- [ElysiumRigging] both hands are on the ropes
	local set = r.set
"""),
],
CS: [
("""	if not f or f.state == "dead" then return end
	if f.state == "knockdown" and""", """	if not f or f.state == "dead" then return end
	if ALOFT[f.char:GetAttribute("Traverse")] and (action == "Light" or action == "Heavy" or action == "Skill" or action == "BlockStart" or action == "Dodge") then return end -- [ElysiumRigging] both hands are on the ropes
	if f.state == "knockdown" and"""),
("""local function handle(player, action, arg, arg2)
	local f =""", """local ALOFT = { rig = true, board = true } -- [ElysiumRigging] TraverseService sets these when it has checked them
local function handle(player, action, arg, arg2)
	local f ="""),
("""	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
""", """	char:GetAttributeChangedSignal("NoSprint"):Connect(function() updateSpeed(f) end)
	char:GetAttributeChangedSignal("WadeMul"):Connect(function() updateSpeed(f) end) -- [ElysiumDeep] slower in deep water, set by DiveService
"""),
("""			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
""", """			- (f.char:GetAttribute("CarrySlow") or 0)) -- set by GameServer when over the carry limit
		speed *= f.char:GetAttribute("WadeMul") or 1 -- [ElysiumDeep] deep water holds the legs
"""),
],
"ReplicatedStorage.TraverseData": [
("Data.States = { swing = true, hang = true, perch = true, reel = true }", "Data.States = { swing = true, hang = true, perch = true, reel = true, rig = \"ship\", board = \"ship\" } -- rig: on a ship's shrouds; board: over to the ship lashed alongside (Rigging)"),
("	Attribute = \"Traverse\", -- on the character: swing, hang, perch, reel or nil.", "	Attribute = \"Traverse\", -- on the character: swing, hang, perch, reel, rig, board or nil."),
],
"ServerScriptService.TraverseService": [
("""local function onState(player: Player, state: any, part: any, point: any)
	local record = recordOf(player)
""", """-- [ElysiumRigging] Up the shrouds or over to another ship: only from the deck of a ship, near ropes that are climbed, or while she is lashed (ShipService knows both).
local function checkShip(player: Player, state: string): boolean
	local module = game:GetService("ServerScriptService"):FindFirstChild("ShipService")
	local ok, Ships = pcall(require :: any, module)
	if not ok or type(Ships) ~= "table" then return false end
	local id, at = Ships.riderAt(player)
	local ship = id and Ships.get(id)
	if not ship or not at or ship.damage.sinkingAt then return false end
	if state == "board" then return ship.lashed ~= nil end
	return (require(ReplicatedStorage:WaitForChild("RigClimb")) :: any).near(ship.hull, at)
end

local function onState(player: Player, state: any, part: any, point: any)
	local record = recordOf(player)
"""),
("""		if held == "swing" or held == "hang" then at = checkPole(root, part) end
	else
""", """		if held == "swing" or held == "hang" then at = checkPole(root, part) end
	elseif Data.States[state] == "ship" then -- [ElysiumRigging]
		if checkShip(player, state) then at = root.Position else reason = "no ship" end
	else
"""),
],
SD: [
("	return plank ~= nil and math.abs(x) <= h.beam / 2 + 4.5", "	return (plank ~= nil or y >= h.deck + 1.5) and math.abs(x) <= h.beam / 2 + 4.5"), # round her shrouds on the outside, on a low hull too
],
SC: [
("""local before = {} -- the pose my ship had in the last frame
""", """-- [ElysiumRigging] Climbing the shrouds and going over to a ship alongside: comes with the same installer, asked for in a thread of its own.
local aloft: any = nil
local function rigging(): any
	if aloft == nil then
		local m = ReplicatedStorage:FindFirstChild("Rigging")
		if m then
			aloft = false
			task.spawn(function()
				local ok, got = pcall(require :: any, m)
				aloft = ok and got or false
			end)
		end
	end
	return aloft or nil
end

local before = {} -- the pose my ship had in the last frame
"""),
("""	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
""", """	local rig = rigging() -- [ElysiumRigging]
	if rig then
		rig.aboard(ship, workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or at)
	end
	if ship then
		local pose = ship.predict.pose
		local _, ry = r.CFrame:ToOrientation()
"""),
("""		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		if pin then -- at work""", """		local px, py, pz = ShipSim.toShip(pose, x, y, z)
		local on, over, way = nil, nil, nil -- [ElysiumRigging] hands and feet on the ropes, or on the way over to her
		if rig then
			on, over, way = rig.move(ship, dt)
		end
		if on then
			pin = nil
			r.CFrame, r.AssemblyLinearVelocity = on, way or Vector3.zero
			local her = over and ships[over]
			local _, turned = on:ToOrientation()
			if her then -- across: her deck carries me from here on
				mine, before = over, table.clone(her.predict.pose)
				px, py, pz = ShipSim.toShip(before, on.X, on.Y, on.Z)
				remotes.Rider:FireServer(over, px, py, pz, turned - before.yaw)
				return
			end
			px, py, pz = ShipSim.toShip(pose, on.X, on.Y, on.Z)
			yaw = turned
		end -- [ElysiumRigging] end
		if pin then -- at work"""),
("		local stand = not pin and deckStand()\n", "		local stand = not pin and not on and deckStand()\n"),
("		if not ShipDeck.aboard(ship.hull, px, py - 3, pz) then\n", "		if not (on and rig.busy()) and not ShipDeck.aboard(ship.hull, px, py - 3, pz) then\n"),
("		if now > riderAt then\n", "		if now > riderAt and not (rig and rig.busy() == \"board\") then\n"),
("""			riders[userId] = nil
		else
			local k =""", """			riders[userId] = nil
		elseif (char :: Model):GetAttribute("Traverse") ~= "board" then -- [ElysiumRigging] (between two ships the body says itself where it is)
			local k ="""),
("			ship.view:clear(id == mine and sightFrom or nil, dt)\n", "			ship.view:clear(id == mine and (sightFrom or aloft and aloft.sight()) or nil, dt)\n"),
("""function on.lashed(a: number, b: number)
	if a == mine""", """function on.unlashed(a: number, b: number?) -- [ElysiumRigging]
	for _, id in { a, b or a } do
		if ships[id] then
			ships[id].lashed = nil
		end
	end
end
function on.lashed(a: number, b: number)
	if ships[a] and ships[b] then
		ships[a].lashed, ships[b].lashed = b, a
	end
	if a == mine"""),
("""function ShipClient.byId(id: number): any
	return ships[id]
end
""", """function ShipClient.byId(id: number): any
	return ships[id]
end
-- [ElysiumRigging] the ship under somebody's feet
function ShipClient.under(char: Model): number?
	local who = Players:GetPlayerFromCharacter(char)
	if who == player then
		return mine
	end
	local a = who and riders[who.UserId]
	return a and a.ship
end
"""),
],
"ServerScriptService.ShipService": [
("""	elseif op == "mend" then
		world:repair(ship.id, 1)
""", """	elseif op == "alongside" then -- [ElysiumRigging] a beaten ship lashed beside mine, to try boarding; again: she is let go
		if ship.lashed then
			world:unlash(ship.id)
			return { ok = true, msg = "The lines are cut." }
		end
		local id = type(args) == "table" and ShipConfig.Hulls[args.id] and args.id or ship.hull
		local x, _, z = ShipSim.toWorld(ship.state, (ShipConfig.hull(ship.hull).beam + ShipConfig.hull(id).beam) / 2 + 9, 0, 0)
		local other = ShipService.spawn(id, Vector3.new(x, 0, z), ship.state.yaw)
		ship.state.u = 0
		ship.lashed, other.lashed = other.id, ship.id
		task.delay(1, function() -- (when everybody near has heard of her)
			if ship.lashed == other.id then
				on.lashed(ship, other)
			end
		end)
		return { ok = true, msg = "She lies to starboard. Run at the rail and jump; over a high bulwark by the steps." }
	elseif op == "mend" then
		world:repair(ship.id, 1)
"""),
],
"ServerScriptService.AdminServer": [
("""handlers.TraverseCourse = function(player)
	local hook =""", """-- [ElysiumDeep] the two rules of the sea that can be switched: sliding down a steep deck (on = true or false), and the share of the speed that the deepest wading costs
handlers.SeaRule = function(_, which, value)
	local RS = game:GetService("ReplicatedStorage")
	if which == "slide" and type(value) == "boolean" then
		RS:SetAttribute("DeckSlide", value)
		return { ok = true, msg = if value then "A steep deck makes you slide." else "Nobody slides on a deck." }
	elseif which == "wade" and type(value) == "number" and value == value then
		RS:SetAttribute("WadeSlow", math.clamp(value, 0, 0.6))
		return { ok = true, msg = ("Deep water costs %d%% of the speed."):format(math.round(RS:GetAttribute("WadeSlow") * 100)) }
	end
	return { ok = false, msg = "Unknown rule." }
end -- [ElysiumDeep] end
handlers.TraverseCourse = function(player)
	local hook ="""),
],
"StarterPlayer.StarterPlayerScripts.AdminClient": [
("""	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl,""", """	-- [ElysiumDeep] rules of the sea, for everybody on this server until it closes
	row(tl, "Sliding on a steep deck", nil, "WITHOUT A HOLD YOU SLIP TO THE RAIL", {
		{ text = "On", width = 64, onClick = function() call("SeaRule", "slide", true) end },
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "slide", false) end },
	}, 33)
	row(tl, "Slower in deep water", nil, "WHAT WADING UP TO THE CHEST COSTS", {
		{ text = "Off", width = 64, onClick = function() call("SeaRule", "wade", 0) end },
		{ text = "20%", width = 64, onClick = function() call("SeaRule", "wade", 0.2) end },
		{ text = "40%", width = 64, onClick = function() call("SeaRule", "wade", 0.4) end },
	}, 34)
	-- [ElysiumRigging] boarding, without a fight first
	row(tl, "Ship lashed alongside", nil, "STAND ON A SHIP; PRESS AGAIN TO CUT THE LINES", {
		{ text = "Same hull", width = 100, onClick = function() call("Ship", "alongside") end },
		{ text = "Longship", width = 100, onClick = function() call("Ship", "alongside", { id = "Longship" }) end },
	}, 35)
	-- [ElysiumTraverse] test course for pole swing and the grappling hook
	row(tl,"""),
],
"ReplicatedStorage.ControlsData": [
("""		{ text = "Climb onto the bar from a hang", kb = { K.Space }, pad = { K.ButtonA } },
	},
""", """		{ text = "Climb onto the bar from a hang", kb = { K.Space }, pad = { K.ButtonA } },
	},
	{ -- [ElysiumRigging]
		name = "On a ship's ropes",
		{ text = "Climb the shrouds, or the steps over a bulwark to a ship alongside", kb = { K.E }, pad = { K.ButtonX } },
		{ text = "Up and down; rest at the masthead to keep a lookout", kb = { K.W, K.S }, pad = { "Left stick" } },
		{ text = "Slide down the ropes; on deck, running at the rail: leap to a ship lashed alongside", kb = { K.Space }, pad = { K.ButtonA } },
		{ text = "Let go", kb = { K.C }, pad = { K.ButtonB } },
	}, -- [ElysiumRigging] end
"""),
],
}
NEW = ["DeckLegs", "DeckStand", "RigClimb", "BoardLeap", "Rigging"] # roblox/src/shared, in the order they need each other
# whole files of this branch against the game's: every difference goes in, but not one that would take away a line with one of these marks
SHARED = {"ReplicatedStorage.Locomotion": "src/shared/Locomotion.lua", "ReplicatedStorage.Footwork": "src/shared/Footwork.lua", "ReplicatedStorage.TravelCam": "parkour/TravelCam.lua"}
KEEP = ("[ElysiumDiving]",)
LIMBS = ("ReplicatedStorage.WeaponAnims", "src/shared/WeaponAnims.lua") # only the two functions armTo and legTo are added
