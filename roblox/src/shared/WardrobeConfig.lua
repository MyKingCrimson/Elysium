--!strict
-- Purpose: every number for underarmour as a permanent, wearing, repairable part of the character (the wardrobe).
-- Dependencies: none. Read by Wardrobe (server), EquipmentService, EquipmentData and WardrobeClient.
-- Public API: the returned table (read only).

-- Owner's rules (Dec 17): underarmour is crafted from recipes, never dropped or lost,
-- stays on the character, wears out and must be repaired. Owned pieces wait in the
-- character's wardrobe, outside the pack, and are changed only at a station.
return {
	Slot = "Underarmor", -- the EquipmentData slot this governs
	MaxDurability = 100,
	WearPerDamage = 0.25, -- durability lost per point of health lost (a full piece lasts about 400 damage taken)
	WarnAt = 20, -- durability at which the wearer is told it is wearing thin
	WardrobeSize = 200, -- pieces kept besides the one worn; a craft beyond this goes to the station's collection box
	-- Where the wardrobe opens: a station prompt's Station attribute, or a teacher prompt's Teacher attribute.
	Stations = { Workbench = true },
	Teachers = { HearthholmTailor = true },
	Reach = 12, -- studs from the station part (as SmithingService.atStation)
	-- Repairing costs this share of the piece's recipe, times how worn it is (rounded up, at least one of each).
	RepairShare = 0.5,
	RepairFallback = { { "Comp_ClothWrap", 2 } }, -- for a piece with no recipe (old starter items)
	SyncStep = 5, -- the client hears of wear every this many points, and at once when it breaks
	-- The client's own "Wardrobe" prompt, made beside each station prompt (U and Y are free near stations)
	Prompt = { ActionText = "Wardrobe", KeyboardKeyCode = Enum.KeyCode.U, GamepadKeyCode = Enum.KeyCode.ButtonY, UIOffset = Vector2.new(0, 76) },
	PanelWidth = 470, -- the wardrobe window (pixels before UI scale)
	Remote = "EquipmentRemote", -- actions WardrobeWear / WardrobeRepair ride the equipment remote
}
