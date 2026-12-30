-- Purpose: leather and cloth armour sets wear their own sculpted legs (before, they were skipped and drawn trousers showed).
-- Dependencies: ReplicatedStorage.BodyCloth, with or without the drawn outfits. Run once in edit mode from the command bar.
-- Report: prints one line; "applied" or "already in place" is right.
local m = game:GetService("ReplicatedStorage"):FindFirstChild("BodyCloth", true)
local CHANGES = {
	{ [==[
		setLayer(char, layer, legs or sheet, if legs then nil else tint)
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
]==], [==[
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if look and base and slotType == "Pants" and look.set and not look.sheet and not overlay then
			-- every set has its own sculpted legs, leather and cloth ones too: they go on over plain hose (a set's colour is its glow, not a dye)
			overlay, sheet, tint = true, if uploaded(base.sheet) then base.sheet else sheet, base.color
		end
		setLayer(char, layer, legs or sheet, if legs then nil else tint)
]==] },
	{ [==[
		setLayer(char, layer, sheet, tint)
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
]==], [==[
		local look = def and def.look
		local overlay = look and not look.sheet and look.style and CFG.Overlay[slotType] and CFG.Overlay[slotType][look.style]
		if look and base and slotType == "Pants" and look.set and not look.sheet and not overlay then
			-- every set has its own sculpted legs, leather and cloth ones too: they go on over plain hose (a set's colour is its glow, not a dye)
			overlay, sheet, tint = true, if (CFG.Sheets[base.sheet] or 0) ~= 0 then base.sheet else sheet, base.color
		end
		setLayer(char, layer, sheet, tint)
]==] },
}
local src = m.Source:gsub("\r", "")
for _, change in ipairs(CHANGES) do
	local old, new = change[1], change[2]
	if src:find(new, 1, true) then print("[SetLegs] BodyCloth: already in place") return end
	local at, to = src:find(old, 1, true)
	if at and not src:find(old, to + 1, true) then
		m.Source = src:sub(1, at - 1) .. new .. src:sub(to + 1)
		print("[SetLegs] BodyCloth: applied")
		return
	end
end
warn("[SetLegs] BodyCloth: NOT APPLIED")
