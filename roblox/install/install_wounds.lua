-- Elysium: Wounds installer.
-- Built by roblox/loot/build_install.py. Run in Edit mode from the command bar. Safe to re-run.
local report = {}
local function log(s) table.insert(report, s) print("[WoundsInstall] " .. s) end
local function find(path)
	local node = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (node == game and game:GetService(part) or node:FindFirstChild(part))
	end
	return node
end
local NEW = {}
local PATCHES = {}
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellData', hunks = { { [=[
--          Marks over armour are lifted onto the covering piece by SpellFX.
--   part   which part of the region it lies on (1 = first of LimbData.Parts[region])
]=], [=[
--          Marks over armour are lifted onto the covering piece by SpellFX.
--          Anatomical marks also use "bare" (no piece, no garment) and "open" (no piece; a garment may cover it).
--   wear   anatomical worn damage: only where a piece of this material covers the spot (plate | mail | leather |
--          cloth; a drawn garment counts as cloth)
--   part   which part of the region it lies on (1 = first of LimbData.Parts[region])
]=] }, { [=[
	draw: string?, variant: number?, single: boolean?, tint: string?, layer: number?, blocks: boolean?,
}
]=], [=[
	draw: string?, variant: number?, single: boolean?, tint: string?, layer: number?, blocks: boolean?,
	-- anatomical marks: wear = only over a piece (or garment) of this material; tint "worn" = that piece's colour
	wear: string?,
}
]=] }, { [=[

local MEND = {
]=], [=[

---------------------------------------------------------------------------
-- Anatomical injuries (Dec 17, approved by the user and the VFX critic): every region group x what made it
-- (cut, pierce, blunt) x tier (1 bruised, 2 wounded, 3 broken) has its own drawings (roblox/tools/injuries_v2,
-- previews wounds-v4 / wounds-v5). One spot per region. What shows depends on what covers the spot:
--   bare skin           the skin drawings (open and closed injuries)
--   drawn garment only  the cloth damage in the garment's colour, the open wounds through it, blood
--   a worn piece        that material's damage in the piece's colour (plate, mail, leather, cloth) and the
--                       wearer's blood on top, never tinted, so a hurt fighter reads as hurt in any armour
-- skin entries:  { drawing, variant, studs wide, across, up (studs), turn, drip }   drip = blood runs from the lower lip
-- worn entries:  { drawing, variant, share of a torso's width, across, up (shares), turn, tinted }   untinted = blood
---------------------------------------------------------------------------
local ANATOMY_SPOTS = { -- face, across, up (shares of the face), part, face width in studs (skin sizes are given in studs)
	Head = { "Front", 0.08, 0.3, 1, 1.2 }, Eyes = { "Front", -0.19, 0.08, 1, 1.2 }, Torso = { "Front", -0.15, 0.05, 1, 2 },
	Core = { "Front", 0.12, 0, 1, 2 }, Arm = { "Front", 0, 0, 1, 1 }, Leg = { "Front", 0, 0, 1, 1 },
}
-- worn damage is drawn for a torso; on other parts it is scaled and turned to lie along the limb
local WORN_FIT = { Head = { 1.3, 0 }, Eyes = { 1.1, 0 }, Torso = { 1, 0 }, Core = { 1, 0 }, Arm = { 1.5, 70 }, Leg = { 1.5, 70 } }
-- closed injuries (under the skin) only show on bare skin; the rest also show through a torn garment
local CLOSED = { Bruise = true, BlackEye = true, Ribs = true, Egg = true, Flank = true, Swollen = true, Closed = true, Graze = true }
-- drawings with one image (no closing and healed stages)
local SINGLE = { Closed = true, Open = true, Drip = true }
local T_WOUND = { 0, 0.25, 0.55, 0.95 } -- fresh, closing (stitched with verdigris), healed line, gone
local T_WORN = { 0, 0.25, 0.6, 0.9 } -- the damage to what is worn goes with the injury under it
local T_BLOOD = { 0, 0.12, 0.3, 0.45 } -- blood is the first thing Mend clears

local function anatomy(group: string, skin: { { any } }, worn: { [string]: { { any } } }): Recipe
	local spot = ANATOMY_SPOTS[group]
	local face, x, y, part, studs = spot[1], spot[2], spot[3], spot[4], spot[5]
	local fit = WORN_FIT[group]
	local marks: { Mark } = {}
	for material, list in worn do
		for index, w in list do
			local blood = not w[7]
			mark(marks, { face = face, at = { x + w[4] * fit[1], y + w[5] * fit[1] }, size = { w[3] * fit[1] }, turn = (w[6] or 0) + fit[2], shade = "Skin",
				draw = w[1], variant = w[2], single = true, tint = if blood then nil else "worn", layer = index - 1, t = if blood then T_BLOOD else T_WORN,
				part = part, wear = material, square = true, min = if blood and w[1] == "Soak" then 2 else 0 })
		end
	end
	for index, k in skin do
		local size = k[3] / studs
		local at = { x + k[4] / studs, y + k[5] / studs }
		mark(marks, { face = face, at = at, size = { size }, turn = k[6], shade = "Skin", draw = k[1], variant = k[2], single = SINGLE[k[1]],
			layer = 3 + index, t = T_WOUND, part = part, on = if CLOSED[k[1]] then "bare" else "open", square = true })
		if k[7] then
			-- two runs of blood hang from the lower lip, one long, one short; quality 1 and up
			for run = 1, 2 do
				local share = if run == 1 then 0.42 else 0.32
				mark(marks, { face = face, at = { at[1] + size * (if run == 1 then -0.1 else 0.14), at[2] - size * 0.04 }, size = { math.max(size * share, 0.07) },
					shade = "Skin", draw = "Drip", variant = (index + run) % 3 + 1, single = true, hang = true, layer = 6 + run, t = T_BLOOD, part = part,
					on = "open", square = true, min = 1 })
			end
		end
	end
	return { Time = 1.6, Marks = marks }
end

local T, B = true, false -- worn entries: tinted with the piece, or blood
-- worn damage by material, cause and tier (identical for every region; scaled by WORN_FIT)
local WORN = {
	cut = {
		{ plate = { { "Scrape", 1, 0.4, 0, 0, 18, T } }, mail = { { "Scrape", 1, 0.35, 0, 0, 18, T } }, leather = { { "Scrape", 1, 0.35, 0, 0, 18, T } }, cloth = { { "Tear", 1, 0.25, 0, 0, 18, T } } },
		{ plate = { { "Rent", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } }, mail = { { "Links", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } },
			leather = { { "Hide", 1, 0.48, 0, 0, 18, T }, { "Seep", 1, 0.48, 0, 0, 18, B } },
			cloth = { { "Soak", 1, 0.38, 0, -0.03, 0, B }, { "Tear", 1, 0.45, 0, 0, 18, T }, { "Seep", 1, 0.45, 0, 0, 18, B } } },
		{ plate = { { "RentWide", 1, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B }, { "Seep", 1, 0.4, 0.05, -0.025, 14, B } },
			mail = { { "Soak", 1, 0.45, 0, -0.04, 0, B }, { "Links", 1, 0.58, 0, 0, 18, T }, { "Seep", 1, 0.55, 0, 0, 18, B } },
			leather = { { "Soak", 1, 0.45, 0, -0.04, 0, B }, { "Hide", 2, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B } },
			cloth = { { "Soak", 2, 0.58, 0, -0.04, 0, B }, { "Tear", 2, 0.52, 0, 0, 18, T }, { "Seep", 1, 0.52, 0, 0, 18, B } } },
	},
	pierce = {
		{ plate = { { "Pock", 1, 0.25, 0, 0, -20, T } }, mail = { { "Pock", 1, 0.22, 0, 0, -20, T } }, leather = { { "HideHole", 1, 0.22, 0, 0, 0, T } }, cloth = { { "TearHole", 1, 0.18, 0, 0, 0, T } } },
		{ plate = { { "Punct", 1, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.01, 0, B } }, mail = { { "Links", 2, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.01, 0, B } },
			leather = { { "HideHole", 1, 0.31, 0, 0, 0, T }, { "Seep", 2, 0.22, 0, -0.005, 0, B } },
			cloth = { { "Soak", 1, 0.3, 0, -0.025, 0, B }, { "TearHole", 1, 0.22, 0, 0, 0, T }, { "Seep", 2, 0.22, 0, -0.005, 0, B } } },
		{ plate = { { "Punct", 2, 0.35, 0, 0, 0, T }, { "Seep", 2, 0.35, 0, -0.01, 0, B } },
			mail = { { "Soak", 1, 0.35, 0, -0.03, 0, B }, { "Links", 2, 0.38, 0, 0, 0, T }, { "Seep", 2, 0.38, 0, -0.01, 0, B } },
			leather = { { "Soak", 1, 0.38, 0, -0.03, 0, B }, { "HideHole", 1, 0.38, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.005, 0, B } },
			cloth = { { "Soak", 2, 0.48, 0, -0.035, 0, B }, { "TearHole", 1, 0.28, 0, 0, 0, T }, { "Seep", 2, 0.28, 0, -0.005, 0, B } } },
	},
	blunt = {
		{ plate = { { "Dent", 1, 0.21, 0, 0, 0, T } }, mail = { { "Dent", 1, 0.2, 0, 0, 0, T } }, leather = { { "Scuff", 1, 0.38, 0, 0, -10, T } }, cloth = { { "Scuff", 1, 0.38, 0, 0, -10, T } } },
		{ plate = { { "Dent", 1, 0.31, 0, 0, 0, T } }, mail = { { "Dent", 1, 0.3, 0, 0, 0, T } }, leather = { { "Crush", 1, 0.38, 0, 0, -10, T } },
			cloth = { { "Crush", 1, 0.38, 0, 0, -10, T }, { "Soak", 1, 0.22, 0.025, 0, 0, B } } },
		{ plate = { { "DentCrack", 1, 0.36, 0, 0, 0, T }, { "Seep", 2, 0.25, -0.025, -0.015, 10, B } },
			mail = { { "Dent", 1, 0.35, 0, 0, 0, T }, { "Links", 2, 0.25, 0.025, 0.01, 0, T }, { "Seep", 2, 0.25, 0.025, 0, 0, B } },
			leather = { { "Crush", 1, 0.43, 0, 0, -10, T }, { "Soak", 1, 0.3, 0, -0.02, 0, B }, { "Hide", 1, 0.25, 0, 0, 30, T }, { "Seep", 1, 0.25, 0, 0, 30, B } },
			cloth = { { "Crush", 1, 0.43, 0, 0, -10, T }, { "Soak", 2, 0.45, 0, -0.025, 0, B } } },
	},
}

-- the skin drawings by region group, cause and tier (wounds-v4 chart)
local SKIN = {
	Head = {
		cut = { { { "Nick", 1, 0.55, 0, 0, -12 } }, { { "Lac", 2, 0.5, 0, 0, -10, true } }, { { "Skull", 1, 0.62, 0, 0, -8, true } } },
		pierce = { { { "Slit", 1, 0.18, 0, 0, 30 } }, { { "Slit", 1, 0.34, 0, 0, 30, true } }, { { "Skull", 2, 0.62, 0, 0, 30, true } } },
		blunt = { { { "Egg", 1, 0.5, 0, 0, 0 } }, { { "Egg", 1, 0.5, 0, 0, 0 }, { "Split", 1, 0.4, 0, 0, -6, true } }, { { "Skull", 3, 0.66, 0, 0, 0, true } } },
	},
	Eyes = {
		cut = { { { "Nick", 1, 0.5, 0, 0.15, -8 } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Lac", 2, 0.3, 0, 0.15, -8, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		pierce = { { { "Slit", 1, 0.14, 0.05, 0.16, 20 } }, { { "BlackEye", 1, 0.48, 0, 0, 0 }, { "Slit", 1, 0.22, 0.05, 0.16, 20, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
		blunt = { { { "BlackEye", 1, 0.48, 0, 0, 0 } }, { { "BlackEye", 2, 0.5, 0, 0, 0 }, { "Split", 1, 0.24, 0, 0.17, 0, true } }, { { "Swollen", 1, 0.55, 0, 0.02, 0 } } },
	},
	Torso = {
		cut = { { { "Nick", 1, 0.6, 0, 0, 24 } }, { { "Lac", 1, 0.95, 0.15, 0, 24, true } }, { { "Ribs", 2, 0.95, 0, -0.1, 8 }, { "Lac", 1, 0.95, 0.15, 0, 24, true } } },
		pierce = { { { "Slit", 1, 0.22, 0, 0, 10 } }, { { "Slit", 1, 0.42, 0, 0, 10, true } }, { { "Ribs", 2, 0.95, 0, -0.1, 8 }, { "Slit", 1, 0.42, 0, 0, 10, true } } },
		blunt = { { { "Ribs", 1, 0.9, 0, -0.05, 8 } }, { { "Ribs", 1, 0.9, 0, -0.05, 8 }, { "Graze", 1, 0.6, 0.05, 0.05, 20 } }, { { "Ribs", 2, 1.0, 0, -0.05, 8 } } },
	},
	Core = {
		cut = { { { "Nick", 1, 0.6, 0, 0, -16 } }, { { "Lac", 1, 0.95, 0, 0, -16, true } }, { { "Flank", 1, 1.1, 0, -0.02, -6 }, { "Lac", 1, 0.95, 0, 0, -16, true } } },
		pierce = { { { "Slit", 1, 0.22, 0, 0, 0 } }, { { "Slit", 1, 0.42, 0, 0, 0, true } }, { { "Flank", 1, 1.1, 0, -0.02, -6 }, { "Slit", 1, 0.42, 0, 0, 0, true } } },
		blunt = { { { "Bruise", 1, 0.6, 0, 0, 0 } }, { { "Flank", 1, 1.0, 0, 0, -6 } }, { { "Flank", 1, 1.15, 0, 0, -6 }, { "Bruise", 2, 0.6, -0.15, 0.05, 0 } } },
	},
	Arm = {
		cut = { { { "Nick", 1, 0.62, 0, 0, 70 } }, { { "Lac", 1, 0.85, 0, 0, 78, true } }, { { "Open", 1, 0.85, 0, 0, 90, true } } },
		pierce = { { { "Slit", 1, 0.2, 0, 0, 80 } }, { { "Slit", 2, 0.4, 0, 0, 80, true } }, { { "Open", 2, 0.9, 0, 0, 90, true } } },
		blunt = { { { "Bruise", 1, 0.55, 0, 0, 0 }, { "Graze", 1, 0.6, 0, 0.05, 80 } }, { { "Split", 1, 0.5, 0, 0, 80, true } }, { { "Closed", 1, 0.95, 0, 0, 90 } } },
	},
}
SKIN.Leg = {
	cut = SKIN.Arm.cut,
	pierce = SKIN.Arm.pierce,
	blunt = { { { "Bruise", 2, 0.55, 0, 0, 0 }, { "Graze", 2, 0.6, 0, 0.05, 80 } }, SKIN.Arm.blunt[2], SKIN.Arm.blunt[3] },
}

local function anatomyAll(): { [string]: { [string]: Recipe } }
	local all: { [string]: { [string]: Recipe } } = {}
	for group, causes in SKIN do
		local byKey: { [string]: Recipe } = {}
		for cause, tiers in causes do
			for tier, skin in tiers do
				byKey[cause .. tier] = anatomy(group, skin, WORN[cause][tier])
			end
		end
		all[group] = byKey
	end
	return all
end

local MEND = {
]=] }, { [=[
	-- shows the sheet mirrored.
	Drawn = { Lift = 0.022, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false },
	Sheets = { 84925186001127, 140609032482441, 86056099052716 }, -- InjurySheet1..3, uploaded Dec 15 2026
	Images = {
]=], [=[
	-- shows the sheet mirrored.
	-- DarkSkin: bare skin below this luminance gets its marks multiplied by Tint (darker, desaturated) so wounds,
	-- bruises and scars darken dark skin instead of reading as pink or bright lines (VFX critic, Dec 17).
	Drawn = { Lift = 0.022, Thick = 0.02, Fade = 0.08, Grid = 4, FlipU = false, FlipV = false,
		DarkSkin = { Below = 0.5, Tint = Color3.fromRGB(150, 128, 124) } },
	-- InjurySheet1..8 (v2 to v5 drawings, Dec 17); 0 until the installer uploads them. Their normal and roughness
	-- maps (InjurySheet<N>_n / _r) wait for the PBR cards.
	Sheets = { 0, 0, 0, 0, 0, 0, 0, 0 },
	Images = {
]=] }, { [=[
		Bruise1_Healed = { 1, 0, 2 }, Bruise2_Closing = { 1, 1, 2 }, Bruise2_Fresh = { 1, 2, 2 }, Bruise2_Healed = { 1, 3, 2 },
		Bruise3_Closing = { 1, 0, 3 }, Bruise3_Fresh = { 1, 1, 3 }, Bruise3_Healed = { 1, 2, 3 }, Crack1_Closing = { 1, 3, 3 },
		Crack1_Fresh = { 2, 0, 0 }, Crack1_Healed = { 2, 1, 0 }, Crack2_Closing = { 2, 2, 0 }, Crack2_Fresh = { 2, 3, 0 },
		Crack2_Healed = { 2, 0, 1 }, Dent1 = { 2, 1, 1 }, Graze1_Closing = { 2, 2, 1 }, Graze1_Fresh = { 2, 3, 1 },
		Graze1_Healed = { 2, 0, 2 }, Graze2_Closing = { 2, 1, 2 }, Graze2_Fresh = { 2, 2, 2 }, Graze2_Healed = { 2, 3, 2 },
		Rent1 = { 2, 0, 3 }, Rent2 = { 2, 1, 3 }, Slash1_Closing = { 2, 2, 3 }, Slash1_Fresh = { 2, 3, 3 },
		Slash1_Healed = { 3, 0, 0 }, Slash2_Closing = { 3, 1, 0 }, Slash2_Fresh = { 3, 2, 0 }, Slash2_Healed = { 3, 3, 0 },
		Slash3_Closing = { 3, 0, 1 }, Slash3_Fresh = { 3, 1, 1 }, Slash3_Healed = { 3, 2, 1 }, Stab1_Closing = { 3, 3, 1 },
		Stab1_Fresh = { 3, 0, 2 }, Stab1_Healed = { 3, 1, 2 }, Stab2_Closing = { 3, 2, 2 }, Stab2_Fresh = { 3, 3, 2 },
		Stab2_Healed = { 3, 0, 3 }, Tear1 = { 3, 1, 3 }, Tear2 = { 3, 2, 3 },
	} :: { [string]: { number } },
]=], [=[
		Bruise1_Healed = { 1, 0, 2 }, Bruise2_Closing = { 1, 1, 2 }, Bruise2_Fresh = { 1, 2, 2 }, Bruise2_Healed = { 1, 3, 2 },
		Bruise3_Closing = { 1, 0, 3 }, Bruise3_Fresh = { 1, 1, 3 }, Bruise3_Healed = { 1, 2, 3 }, Closed1 = { 1, 3, 3 },
		Crack1_Closing = { 2, 0, 0 }, Crack1_Fresh = { 2, 1, 0 }, Crack1_Healed = { 2, 2, 0 }, Crack2_Closing = { 2, 3, 0 },
		Crack2_Fresh = { 2, 0, 1 }, Crack2_Healed = { 2, 1, 1 }, Crush1 = { 2, 2, 1 }, Dent1 = { 2, 3, 1 },
		DentCrack1 = { 2, 0, 2 }, Drip1 = { 2, 1, 2 }, Drip2 = { 2, 2, 2 }, Drip3 = { 2, 3, 2 },
		Egg1_Closing = { 2, 0, 3 }, Egg1_Fresh = { 2, 1, 3 }, Egg1_Healed = { 2, 2, 3 }, Flank1_Closing = { 2, 3, 3 },
		Flank1_Fresh = { 3, 0, 0 }, Flank1_Healed = { 3, 1, 0 }, Graze1_Closing = { 3, 2, 0 }, Graze1_Fresh = { 3, 3, 0 },
		Graze1_Healed = { 3, 0, 1 }, Graze2_Closing = { 3, 1, 1 }, Graze2_Fresh = { 3, 2, 1 }, Graze2_Healed = { 3, 3, 1 },
		Hide1 = { 3, 0, 2 }, Hide2 = { 3, 1, 2 }, HideHole1 = { 3, 2, 2 }, Lac1_Closing = { 3, 3, 2 },
		Lac1_Fresh = { 3, 0, 3 }, Lac1_Healed = { 3, 1, 3 }, Lac2_Closing = { 3, 2, 3 }, Lac2_Fresh = { 3, 3, 3 },
		Lac2_Healed = { 4, 0, 0 }, Links1 = { 4, 1, 0 }, Links2 = { 4, 2, 0 }, Nick1_Closing = { 4, 3, 0 },
		Nick1_Fresh = { 4, 0, 1 }, Nick1_Healed = { 4, 1, 1 }, Open1 = { 4, 2, 1 }, Open2 = { 4, 3, 1 },
		Pock1 = { 4, 0, 2 }, Punct1 = { 4, 1, 2 }, Punct2 = { 4, 2, 2 }, Rent1 = { 4, 3, 2 },
		Rent2 = { 4, 0, 3 }, RentWide1 = { 4, 1, 3 }, Ribs1_Closing = { 4, 2, 3 }, Ribs1_Fresh = { 4, 3, 3 },
		Ribs1_Healed = { 5, 0, 0 }, Ribs2_Closing = { 5, 1, 0 }, Ribs2_Fresh = { 5, 2, 0 }, Ribs2_Healed = { 5, 3, 0 },
		Scrape1 = { 5, 0, 1 }, Scuff1 = { 5, 1, 1 }, Seep1 = { 5, 2, 1 }, Seep2 = { 5, 3, 1 },
		Skull1_Closing = { 5, 0, 2 }, Skull1_Fresh = { 5, 1, 2 }, Skull1_Healed = { 5, 2, 2 }, Skull2_Closing = { 5, 3, 2 },
		Skull2_Fresh = { 5, 0, 3 }, Skull2_Healed = { 5, 1, 3 }, Skull3_Closing = { 5, 2, 3 }, Skull3_Fresh = { 5, 3, 3 },
		Skull3_Healed = { 6, 0, 0 }, Slash1_Closing = { 6, 1, 0 }, Slash1_Fresh = { 6, 2, 0 }, Slash1_Healed = { 6, 3, 0 },
		Slash2_Closing = { 6, 0, 1 }, Slash2_Fresh = { 6, 1, 1 }, Slash2_Healed = { 6, 2, 1 }, Slash3_Closing = { 6, 3, 1 },
		Slash3_Fresh = { 6, 0, 2 }, Slash3_Healed = { 6, 1, 2 }, Slit1_Closing = { 6, 2, 2 }, Slit1_Fresh = { 6, 3, 2 },
		Slit1_Healed = { 6, 0, 3 }, Slit2_Closing = { 6, 1, 3 }, Slit2_Fresh = { 6, 2, 3 }, Slit2_Healed = { 6, 3, 3 },
		Soak1 = { 7, 0, 0 }, Soak2 = { 7, 1, 0 }, Split1_Closing = { 7, 2, 0 }, Split1_Fresh = { 7, 3, 0 },
		Split1_Healed = { 7, 0, 1 }, Stab1_Closing = { 7, 1, 1 }, Stab1_Fresh = { 7, 2, 1 }, Stab1_Healed = { 7, 3, 1 },
		Stab2_Closing = { 7, 0, 2 }, Stab2_Fresh = { 7, 1, 2 }, Stab2_Healed = { 7, 2, 2 }, Swollen1_Closing = { 7, 3, 2 },
		Swollen1_Fresh = { 7, 0, 3 }, Swollen1_Healed = { 7, 1, 3 }, Tear1 = { 7, 2, 3 }, Tear2 = { 7, 3, 3 },
		TearHole1 = { 8, 0, 0 },
	} :: { [string]: { number } },
]=] }, { [=[
		Styles = { cloth = "soft", leather = "soft", mail = "plate", plate = "plate" },
		Slots = { Underarmor = "soft" },
]=], [=[
		Styles = { cloth = "soft", leather = "soft", mail = "plate", plate = "plate" },
		-- what a piece is made of for the anatomical damage drawings (attribute InjuryMaterial overrides): plate | mail | leather | cloth
		Materials = { cloth = "cloth", leather = "leather", mail = "mail", plate = "plate" },
		Slots = { Underarmor = "soft" },
]=] }, { [=[
		Core = brokenCore(),
	},
}

]=], [=[
		Core = brokenCore(),
	},
	-- by region group (Head, Eyes, Torso, Core, Arm, Leg), then "<cause><tier>" (cut1 .. blunt3); InjuryFX wears these
	Anatomy = anatomyAll(),
}

]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.SpellFX', hunks = { { [=[

-- Worn armour pieces of a character, by the name of the body part each is fixed to.
]=], [=[

-- What a worn piece is made of for the anatomical damage drawings: plate | mail | leather | cloth.
local function materialOf(piece: BasePart): string
	local rule = (CFG :: any).Mend.Armour
	local own = piece:GetAttribute("InjuryMaterial")
	if type(own) == "string" then return own end
	local style = piece:GetAttribute("ArmorStyle")
	if type(style) == "string" and rule.Materials[style] then return rule.Materials[style] end
	return if pieceLook(piece) == "plate" then "plate" else "cloth"
end

-- Worn armour pieces of a character, by the name of the body part each is fixed to.
]=] }, { [=[
	end
	place(live, CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, math.rad((def.turn or 0) + live.dturn)))
]=], [=[
	end
	if def.hang then
		-- a run of blood: its card hangs straight down from the spot, whatever the wound's turn (its image runs from the top edge)
		spot -= up * (w / 2)
		place(live, CFrame.fromMatrix(spot, across, up, out))
		return
	end
	place(live, CFrame.fromMatrix(spot, across, up, out) * CFrame.Angles(0, 0, math.rad((def.turn or 0) + live.dturn)))
]=] }, { [=[

local function recipeFor(regionId: string, severity: number): any
	local set = MEND[SEVERITY[severity] or ""]
	local key = if LIMB_REGIONS[regionId] then (if string.find(regionId, "Arm") then "Arm" else "Leg") else regionId
	return set and set[key]
]=], [=[

-- severity: a number (1 bruised .. 5 battered, the old looks) or an anatomical key "<cause><tier>" (cut1 .. blunt3)
local function recipeFor(regionId: string, severity: number | string): any
	local key = if LIMB_REGIONS[regionId] then (if string.find(regionId, "Arm") then "Arm" else "Leg") else regionId
	if type(severity) == "string" then
		local group = MEND.Anatomy and MEND.Anatomy[key]
		return group and group[severity]
	end
	local set = MEND[SEVERITY[severity] or ""]
	return set and set[key]
]=] }, { [=[
	local cloth = if hard then nil elseif piece then piece.Color else clothOver(character, host)
	if def.on == "plate" and not hard then return nil end
]=], [=[
	local cloth = if hard then nil elseif piece then piece.Color else clothOver(character, host)
	-- anatomical marks: what covers the spot decides which drawings show (SpellData: anatomy)
	local garment = if piece then nil else clothOver(character, host)
	if def.wear and def.wear ~= (if piece then materialOf(piece) elseif garment then "cloth" else nil) then return nil end
	if def.on == "bare" and (piece or garment) then return nil end
	if def.on == "open" and piece then return nil end
	if def.on == "plate" and not hard then return nil end
]=] }, { [=[
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		end
]=], [=[
			tint = piece.Color:Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == "worn" and (piece or garment) then
			tint = ((piece and piece.Color) or garment :: Color3):Lerp(Color3.new(1, 1, 1), MEND.Armour.BurrLighten)
		elseif def.tint == nil and not piece then
			-- on dark skin a mark must darken it, never lighten it to pink: the drawing is multiplied down
			local skin = host.Color
			if 0.299 * skin.R + 0.587 * skin.G + 0.114 * skin.B < MEND.Drawn.DarkSkin.Below then tint = MEND.Drawn.DarkSkin.Tint end
		end
]=] }, { [=[

-- One region mends an injury that was not a lost limb. severity: 1 bruised, 2 wounded, 3 broken (head, eyes, trunk).
-- from: the share of the recipe already past, for marks that were being held on the body (see Fx.hold).
]=], [=[

-- One region mends an injury that was not a lost limb. severity: 1 bruised, 2 wounded, 3 broken (head, eyes, trunk),
-- or an anatomical key such as "cut2" (see recipeFor).
-- from: the share of the recipe already past, for marks that were being held on the body (see Fx.hold).
]=] }, { [=[
-- Returns the seconds until it is over, or nil when nothing is played.
function Fx.mend(character: Model, regionId: string, severity: number, delay: number?, from: number?, seed: number?): number?
	local root = rootOf(character)
]=], [=[
-- Returns the seconds until it is over, or nil when nothing is played.
function Fx.mend(character: Model, regionId: string, severity: number | string, delay: number?, from: number?, seed: number?): number?
	local root = rootOf(character)
]=] }, { [=[
-- To heal them in view: call the returned function, then Fx.mend(..., 0, MEND.HoldAt).
function Fx.hold(character: Model, regionId: string, severity: number, seed: number?): (() -> ())?
	local recipe = recipeFor(regionId, severity)
]=], [=[
-- To heal them in view: call the returned function, then Fx.mend(..., 0, MEND.HoldAt).
function Fx.hold(character: Model, regionId: string, severity: number | string, seed: number?): (() -> ())?
	local recipe = recipeFor(regionId, severity)
]=] }, { [=[
						else "default"
					table.insert(lines, string.format("%s on %s: %s (from %s)", piece.Name, body, pieceLook(piece), from))
				end
]=], [=[
						else "default"
					table.insert(lines, string.format("%s on %s: %s (from %s), damage drawn as %s", piece.Name, body, pieceLook(piece), from, materialOf(piece)))
				end
]=] } } })
table.insert(PATCHES, { path = 'ReplicatedStorage.InjuryFX', hunks = { { [=[
	},
	-- regions whose broken state has a look of its own, worn with nothing else
]=], [=[
	},
	-- Anatomical looks (Dec 17): a region wears SpellData.Fx.Mend.Anatomy[group]["<cause><tier>"], one look that
	-- covers bare skin, drawn garments and every armour material. false = the numbered Looks above.
	Anatomy = true,
	-- regions whose broken state has a look of its own, worn with nothing else
]=] }, { [=[
	held: { [string]: { () -> () } },
	looks: { [string]: { number } }, -- what each region wears now, so it closes as what it was
	seed: { [string]: number }, -- sets one injury apart from the next (SpellFX Vary)
]=], [=[
	held: { [string]: { () -> () } },
	looks: { [string]: { number | string } }, -- what each region wears now, so it closes as what it was
	seed: { [string]: number }, -- sets one injury apart from the next (SpellFX Vary)
]=] }, { [=[

local function looksOf(character: Model, regionId: string, tier: number): { number }
	if tier == 3 and CFG.OwnBroken[regionId] then return { 3 } end
	local kind = character:GetAttribute("LimbHurt_" .. regionId)
	local looks = CFG.Looks :: { [string]: { { number } } }
]=], [=[

local function looksOf(character: Model, regionId: string, tier: number): { number | string }
	local kind = character:GetAttribute("LimbHurt_" .. regionId)
	if CFG.Anatomy and tier > 0 then
		local cause = if type(kind) == "string" and (CFG.Looks :: any)[kind] then kind else "cut"
		return { cause .. tostring(tier) }
	end
	if tier == 3 and CFG.OwnBroken[regionId] then return { 3 } end
	local looks = CFG.Looks :: { [string]: { { number } } }
]=] } } })
table.insert(PATCHES, { path = 'ServerScriptService.AdminServer', hunks = { { [=[
local INJURY_BY = { Head = "blunt", Eyes = "cut", Torso = "cut", Core = "pierce", LeftArm = "pierce", RightArm = "cut", LeftLeg = "blunt", RightLeg = "cut" }
handlers.Injure = function(player, kind)
	local hook = ServerStorage:FindFirstChild("DamageLimb")
]=], [=[
local INJURY_BY = { Head = "blunt", Eyes = "cut", Torso = "cut", Core = "pierce", LeftArm = "pierce", RightArm = "cut", LeftLeg = "blunt", RightLeg = "cut" }
-- [ElysiumWounds] optional cause for every region at once, to see each wound on skin, cloth and every armour material
local INJURY_CAUSES = { cut = true, pierce = true, blunt = true }
handlers.Injure = function(player, kind, by)
	if by ~= nil and not INJURY_CAUSES[by] then return { ok = false, msg = "Unknown cause." } end
	local hook = ServerStorage:FindFirstChild("DamageLimb")
]=] }, { [=[
	for region, mixed in pairs(INJURY_MIX) do
		player.Character:SetAttribute("LimbHurt_" .. region, INJURY_BY[region]) -- what made it, as a real hit would say
		hook:Invoke(player.Character, region, INJURY_DAMAGE[kind == "Mix" and mixed or kind])
	end
	return { ok = true, msg = "Injured: " .. string.lower(kind) .. "." }
end
]=], [=[
	for region, mixed in pairs(INJURY_MIX) do
		player.Character:SetAttribute("LimbHurt_" .. region, by or INJURY_BY[region]) -- what made it, as a real hit would say
		hook:Invoke(player.Character, region, INJURY_DAMAGE[kind == "Mix" and mixed or kind])
	end
	return { ok = true, msg = "Injured: " .. string.lower(kind) .. (if by then " by " .. by else "") .. "." }
end
]=] } } })
table.insert(PATCHES, { path = 'StarterPlayer.StarterPlayerScripts.AdminClient', hunks = { { [=[
		}, 31)
	end -- [ElysiumMagic] end
]=], [=[
		}, 31)
		-- [ElysiumWounds] one cause on every region, to check each wound look on skin, cloth and armour
		for i, cause in ipairs({ { "cut", "Cut" }, { "pierce", "Stab" }, { "blunt", "Blunt" } }) do
			local by = cause[1]
			row(tl, "Injure me: " .. string.lower(cause[2]), nil, "EVERY REGION, ONE CAUSE: " .. string.upper(cause[2]) .. " WOUNDS ON SKIN, CLOTH OR ARMOUR", {
				{ text = "Bruise", width = 80, onClick = function() call("Injure", "Bruise", by) end },
				{ text = "Wound", width = 80, onClick = function() call("Injure", "Wound", by) end },
				{ text = "Break", width = 80, onClick = function() call("Injure", "Break", by) end },
			}, 33 + i)
		end
	end -- [ElysiumMagic] end
]=] } } })

-- 1. work out every patched source first; any missing anchor stops the whole install
local planned = {}
for _, p in ipairs(PATCHES) do
	local s = find(p.path)
	assert(s and s:IsA("LuaSourceContainer"), "missing script " .. p.path)
	local src = s.Source:gsub("\r\n", "\n")
	-- each hunk on its own: one already in place is skipped, so a newer
	-- installer adds only what is missing
	local applied = 0
	for i, h in ipairs(p.hunks) do
		local a, r = h[1], h[2]
		if not string.find(src, r, 1, true) then
			local at = string.find(src, a, 1, true)
			assert(at, ("anchor %d not found in %s"):format(i, p.path))
			assert(not string.find(src, a, at + 1, true), ("anchor %d twice in %s"):format(i, p.path))
			src = src:sub(1, at - 1) .. r .. src:sub(at + #a)
			applied += 1
		end
	end
	if applied > 0 then
		table.insert(planned, { script = s, source = src, path = p.path, hunks = applied })
	else
		log("already patched: " .. p.path)
	end
end
-- 2. back up what will change
local ServerStorage = game:GetService("ServerStorage")
local backup = ServerStorage:FindFirstChild("WoundsInstallBackup") or Instance.new("Folder")
backup.Name = "WoundsInstallBackup"
backup.Parent = ServerStorage
for _, p in ipairs(planned) do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
end
-- 3. new scripts (replaced whole: they belong to this feature only)
for _, n in ipairs(NEW) do
	local parentPath, name = n.path:match("^(.*)%.([^%.]+)$")
	local parent = find(parentPath)
	assert(parent, "missing " .. parentPath)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= n.class then s.Parent = nil s = nil end
	if not s then
		s = Instance.new(n.class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = n.source
	log(("wrote %s (%d chars)"):format(n.path, #n.source))
end
-- 4. patches
for _, p in ipairs(planned) do
	p.script.Source = p.source
	log(("patched %s: %d hunks (%d chars)"):format(p.path, p.hunks, #p.source))
end
local rv = ServerStorage:FindFirstChild("WoundsInstallReport") or Instance.new("StringValue")
rv.Name = "WoundsInstallReport"
rv.Value = os.date("%Y-%m-%d %H:%M") .. "\n" .. table.concat(report, "\n")
rv.Parent = ServerStorage
print("[WoundsInstall] done: " .. #planned .. " patched, " .. #NEW .. " written")

