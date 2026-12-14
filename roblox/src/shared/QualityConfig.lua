-- Purpose: data for QualityService and its consumers (no logic).
-- Dependencies: none.  Public: the table below.
return {
	Levels = { [0] = "Lowest", [1] = "Low", [2] = "Medium", [3] = "High" },
	DefaultPhone = 1,   -- touch-only devices
	DefaultOther = 3,   -- PC, console
	-- Materials: at or below this level, MaterialService.Elysium variants are swapped for their
	-- MaterialService.ElysiumLow "<name>Lo" twins (512 px colour + normal, no roughness map).
	MaterialLowAtOrBelow = 1,
	-- base materials overridden map-wide: { material, high variant name }
	MaterialOverrides = {
		{ Enum.Material.ClayRoofTiles, "ElyRoofTiles" },
		{ Enum.Material.Cobblestone, "ElyCobbles" },
		{ Enum.Material.Grass, "ElyGrass" },
		{ Enum.Material.Ground, "ElyDirt" },
		{ Enum.Material.Limestone, "ElyStone" },
		{ Enum.Material.Plaster, "ElyPlaster" },
		{ Enum.Material.Rock, "ElyRock" },
		{ Enum.Material.RoofShingles, "ElyShingles" },
		{ Enum.Material.Sand, "ElySand" },
		{ Enum.Material.Snow, "ElySnow" },
		{ Enum.Material.WoodPlanks, "ElyPlanks" },
	},
	-- variants set part by part (swapped on each part this client has streamed in)
	MaterialPerPart = {
		ElyAsh = true,
		ElyBark = true,
		ElyBasalt = true,
		ElyCopper = true,
		ElyCrops = true,
		ElyGilded = true,
		ElyStoneDark = true,
		ElyStonePale = true,
		ElyThatch = true,
		ElyTurf = true,
	},
}
