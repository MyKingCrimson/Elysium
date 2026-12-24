local Sigils = SigilFX
local fails = 0
local function check(ok, what) if not ok then fails += 1 print("FAIL " .. what) end end
local CFG = SpellData.Fx.Sigil
CFG.Sheet = 0
check(not Sigils.ready("Mend"), "no sheet id: falls back")
CFG.Sheet = 1
check(Sigils.ready("Mend") and not Sigils.ready("Nope") and not Sigils.ready(nil), "ready")
for name, layout in CFG.Layouts do for _, key in { layout.Color, layout.Clay, layout.Settle } do check(ElysiumTheme.Color[key] ~= nil, name .. " colour " .. key) end check(CFG.Cells[layout.Centre.cell] ~= nil and (layout.Centre.frame == nil or CFG.Cells[layout.Centre.frame] ~= nil), name .. " centre") for _, def in layout.Strokes do check(CFG.Cells[def.cell] ~= nil, name .. " cell " .. def.cell) end end

local function visible(root, out)
	out = out or {}
	for _, kid in root._kids do
		if kid.ClassName == "ImageLabel" and kid.Visible then out[kid.Name] = kid end
		visible(kid, out)
	end
	return out
end
local function count(t) local n = 0 for _ in t do n += 1 end return n end

for quality = 0, 3 do
	for _, story in { "self", "nobody lands", "cancel", "lost", "no start", "body gone", "caster gone" } do
		clock += 10
		local world = Instance.new("Folder")
		local here = true
		local began = clock
		local sigil = Sigils.new("Mend", { seconds = 0.9, quality = quality, parent = world, reach = 2, wide = 1.4, at = function() return if here then CFrame.new(2, 1, -1) else nil end })
		local lit, swell = false, false
		local ends = {}
		for i = 1, 8 do ends[i] = function() if story == "body gone" and clock > began + 1 then return nil end return Vector3.new(i * 0.2, 0, 0) end end
		local alive, frames, sawBurst, sawPulse, sawQuarter, sawGlint, most = true, 0, false, false, false, false, 0
		local done = false
		while alive and frames < 600 do
			local t = clock - began
			if not done and (t >= 0.9 or story == "no start") then
				if story == "cancel" then sigil.crumble(clock) elseif story == "nobody lands" then sigil.release(clock, {}) sigil.crumble(clock)
				elseif story ~= "lost" then sigil.release(clock, ends) end
				done = true
			end
			if story == "caster gone" and t > 0.4 then here = false end
			alive = sigil.update(clock)
			local seen = visible(world)
			if t > 0.5 and t < 0.85 and story == "self" then
				local strokes = 0
				for name in seen do if string.sub(name, 1, 6) == "Stroke" then strokes += 1 end end
				check(strokes == (if quality == 0 then 4 else 9), "strokes at level " .. quality .. " = " .. strokes)
				check(seen.Mark ~= nil and seen.Frame ~= nil, "mark at level " .. quality)
				local hoops = 0
				for _, kid in world._kids do if kid.Name == "FxSigilHoop" and visible(kid).Ring then hoops += 1 end end
				check(hoops == (if quality == 0 then 0 else #CFG.Hoops), "hoops at level " .. quality .. " = " .. hoops)
				check((seen.Halo ~= nil) == (quality >= 1), "halo at level " .. quality)
			end
			if seen.Quarter1 then sawQuarter = true check(seen.Stroke1 == nil, "ring and quarters never together") end
			for _, kid in world._kids do if kid.Name == "FxSigilLamp" then local b = kid:FindFirstChild("Light").Brightness if t > 0.5 and t < 0.85 and b > 0 then lit = true end if t > 1.4 and t < 1.7 and b > 0 then swell = true end end end
			if seen.Glint then sawGlint = true end
			if seen.Burst then sawBurst = true end
			for _, kid in world._kids do if kid.Name == "FxSigilPulse" and visible(kid).Ring then sawPulse = true end end
			most = math.max(most, #world._kids)
			clock += 1 / 60
			frames += 1
		end
		check(not alive, story .. " ends")
		local released = story == "self" or story == "no start" or story == "body gone"
		check(sawBurst == released, story .. " burst " .. tostring(sawBurst))
		check(sawPulse == released, story .. " pulse " .. tostring(sawPulse))
		check(sawQuarter == (quality >= 1 and story ~= "caster gone"), story .. " quarters at " .. quality)
		check(sawGlint == (quality >= 2 and released), story .. " glint at " .. quality)
		check(story == "no start" or lit == (quality >= 1 and story ~= "caster gone"), story .. " lights its caster at " .. quality)
		if story == "self" then check(swell == (quality >= 1), "one swell as the wounds close at " .. quality) end
		if released then check(sigil.ended() ~= nil, story .. " tells when it was released") end
		sigil.cleanup()
		check(#world._kids == 0, story .. " leaves nothing behind")
		if story == "self" then print(("level %d: %d parts at most, %.2f s"):format(quality, most, frames / 60)) end
	end
end
local hot, early = Sigils.woundTint("Mend", 0)
local cool, late = Sigils.woundTint("Mend", 1)
check(hot.R > hot.G and not early and cool.G > cool.R and late, "stitches go from gold to green")
local before = made
for _ = 1, 20 do
	local world = Instance.new("Folder")
	local sigil = Sigils.new("Mend", { seconds = 0.9, quality = 3, parent = world, reach = 2, wide = 1.4, at = function() return CFrame.new() end })
	sigil.release(clock, { function() return Vector3.new() end })
	for _ = 1, 80 do sigil.update(clock) clock += 1 / 60 end
	sigil.cleanup()
end
check(made - before == 20, "20 casts reuse the pools (made " .. (made - before - 20) .. " extra)")
-- many at once: only the first few end in full
local world, crowd = Instance.new("Folder"), {}
for i = 1, 8 do crowd[i] = Sigils.new("Mend", { seconds = 0.9, quality = 3, parent = world, reach = 2, wide = 1.4, at = function() return CFrame.new() end }) crowd[i].release(clock, { function() return Vector3.new() end }) end
clock += 0.4
for _, sigil in crowd do sigil.update(clock) end
local waves = 0
for _, kid in world._kids do if visible(kid).Wave then waves += 1 end end
check(waves == CFG.Ending.Full, "full endings at once = " .. waves)
for _, sigil in crowd do sigil.cleanup() end
print(if fails == 0 then "sigil check: 0 failures" else fails .. " failures")
