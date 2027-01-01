"""The lines the sea adds to scripts other systems own. (place, name, label, find, put, how)
how: "after" = new lines below the found line, "before" = above it, "replace" = instead of the found text."""

ADMIN_SERVER = '''-- [ElysiumSea] tide, finds, disturbances and beaches go through the sea's own service
handlers.Sea = function(player, op, arg)
	local hook = ServerStorage:FindFirstChild("SeaAdmin")
	if not hook then return { ok = false, msg = "The sea is not installed." } end
	local ok, msg = hook:Invoke(op, player, arg)
	return { ok = ok, msg = msg }
end

'''

ADMIN_CLIENT = '''	-- [ElysiumSea] the tide, what the sea leaves behind, disturbances and the tidal beaches
	do
		local function seaRow(order, title, caption, op, picks)
			local buttons = {}
			for _, p in ipairs(picks) do
				table.insert(buttons, { text = p[2], width = p[3] or 80, onClick = function() call("Sea", op, p[1]) end })
			end
			row(tl, title, nil, caption, buttons, order)
		end
		seaRow(60, "Tide", "SETS THE HOUR, THE SEA FOLLOWS", "tide", { { "low", "Low" }, { "flood", "Rising" }, { "high", "High" }, { "ebb", "Falling" } })
		local seaConfig = game:GetService("ReplicatedStorage"):FindFirstChild("SeaConfig")
		local sea = seaConfig and require(seaConfig)
		if sea then
			local order = 61
			for _, kind in ipairs(sea.Finds.Kinds) do
				seaRow(order, "Sea find: " .. kind.name, "LIES ON THE GROUND AHEAD OF YOU", "find", { { kind.id, "Spawn" } })
				order += 1
			end
			for _, beach in ipairs(sea.Beaches) do
				seaRow(order, "Beach: " .. beach.name, "TAKES YOU THERE", "beach", { { beach.id, "Go" } })
				order += 1
			end
			seaRow(order, "Stir the sea", "500 STUDS AHEAD OF YOU, 40 SECONDS", "disturb", { { "swell", "Swell" }, { "hollow", "Whirl" }, { "hush", "Hush" } })
		end
	end
'''

ITEMS = '''	-- [ElysiumSea] what the sea leaves on the reef at low water
	SeaCoral = {
		name = "Reef Coral", kind = "material", rarity = "common", stack = 20,
		icon = "roll", weight = 0.4, iconColor = Color3.fromHex("#c98f86"),
		caption = "Material",
		desc = "A rose-grey branch, broken off by the last big wave. It was alive this morning.",
	},
	SeaPearl = {
		name = "Tide Pearl", kind = "material", rarity = "rare", stack = 10,
		icon = "coin", weight = 0.1, iconColor = Color3.fromHex("#f0eae0"),
		caption = "Material",
		desc = "Clams close on whatever hurts them and make it smooth. Sailors of Siren's End throw every tenth one back.",
	},
'''

LOAD = 'local SeaFloat = require(game:GetService("ReplicatedStorage"):WaitForChild("SeaFloat")) -- [ElysiumSea]\n'

PATCHES = [
    ("ServerScriptService", "AdminServer", "F2 menu, server side", "local lastCall = {}", ADMIN_SERVER, "before"),
    ("StarterPlayerScripts", "AdminClient", "F2 menu, rows", '	row(tl, "Loot bag", nil,', ADMIN_CLIENT, "after"),
    ("ReplicatedStorage", "ItemData", "coral and pearl", "local Items = {", ITEMS, "after"),
    ("ReplicatedStorage", "WaterSystem", "no wading shelf in the open sea", "	local S = Q.Spacing\n	local key = floor(p.X / S + 0.5)",
     '''	if seaCovers(p.X, p.Z) then -- [ElysiumSea] the new sea carries its own swimmers
		if shelf then
			shelf.Parent = nil
		end
		return
	end
''', "before"),
    ("ReplicatedStorage", "WaterSystem", "asks the new sea", "local shelf\nlocal function updateWading",
     '''local function seaCovers(x, z) -- [ElysiumSea] open sea: rivers, falls and the Sunless Sea stay with this module
	local sea = game:GetService("ReplicatedStorage"):FindFirstChild("Sea")
	return sea ~= nil and require(sea).covers(x, z)
end
''', "before"),
    ("ReplicatedStorage", "HorseGait", "legs paddle in the sea", "	local pos = root.Position - Vector3.new(0, 0.6 * size, 0)",
     "	if SeaFloat.wet(pos) then return true end -- [ElysiumSea]\n", "after"),
    ("ReplicatedStorage", "HorseGait", "asks the new sea", "local function inWater(root, size)", LOAD, "before"),
    ("StarterPlayerScripts", "MountClient", "horses float", "	local ws = ride.speed",
     '	SeaFloat.horse(hh, hroot) -- [ElysiumSea] lifts the horse in deep water; it then swims at the pace below\n', "after"),
    ("StarterPlayerScripts", "MountClient", "asks the new sea", "local function steer(", LOAD, "before"),
    ("ServerScriptService", "CraftWorld", "nothing grows under the high-water line", "	if hit.Material == Enum.Material.Water then return nil end",
     "	if SeaFloat.drowned(hit.Position) then return nil end -- [ElysiumSea]\n", "after"),
    ("ServerScriptService", "CraftWorld", "asks the new sea", "local function dropTo(x, z, fromY)", LOAD, "before"),
    ("ServerScriptService", "HuntingService", "no game under the high-water line", "	if hit.Material == Enum.Material.Water then return nil end",
     "	if SeaFloat.drowned(hit.Position) then return nil end -- [ElysiumSea]\n", "after"),
    ("ServerScriptService", "HuntingService", "asks the new sea", "local function dropTo(x, z)", LOAD, "before"),
    ("ReplicatedStorage", "WeatherFX", "no puddles under the sea",
     "hit.Normal.Y > 0.97 and math.abs(hit.Position.Y - feetY) < 12 and hit.Material ~= Enum.Material.Water then",
     "hit.Normal.Y > 0.97 and math.abs(hit.Position.Y - feetY) < 12 and hit.Material ~= Enum.Material.Water and not SeaFloat.wet(hit.Position) then -- [ElysiumSea]", "replace"),
    ("ReplicatedStorage", "GroundMist", "mist lies on the water, not on the sea floor", "			local y = hit.Position.Y",
     "			local y = SeaFloat.surface(x, z, hit.Position.Y) -- [ElysiumSea]", "replace"),
    ("ReplicatedStorage", "GroundMist", "the sea counts as water",
     "			local onWater = hit.Material == Enum.Material.Water or waterNear(hit.Position)",
     "			local onWater = hit.Material == Enum.Material.Water or y > hit.Position.Y or waterNear(hit.Position) -- [ElysiumSea]", "replace"),
    ("ReplicatedStorage", "WeatherFX", "asks the new sea", "local FX = {}", LOAD, "before"),
    ("ReplicatedStorage", "GroundMist", "asks the new sea", "local GroundMist = {}", LOAD, "before"),
]
