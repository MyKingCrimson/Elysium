-- Checks the data, the saved fields, who may wear what, what hides under what, and the meshes on a body.
local storage = game:GetService("ReplicatedStorage")
local function module(name) return require(storage:FindFirstChild(name)) end
local Face, Race, Visuals, Armour, Npc, Lore = module("FaceItems"), module("RaceBodies"), module("FaceItemVisuals"), module("ArmorVisuals"), module("NpcWorld"), module("LoreConfig")
local function same(list, text) assert(table.concat(list, ",") == text, table.concat(list, ",") .. " is not " .. text) end

-- data
assert(#Face.Beards == 16 and #Face.Wears == 16)
local free = 0
for _, w in ipairs(Face.Wears) do
	assert(w.line ~= "", "no caption for " .. w.id)
	assert(w.tris <= 1600 and #w.meshes > 0 and #w.meshes <= 3, w.id)
	if w.free then free += 1 end
end
assert(free == 5)
for _, b in ipairs(Face.Beards) do assert(b.tris <= 3200 and #b.meshes > 0 and Face.InGroup[b.group], b.id) end
local given = {}
for faction, reward in pairs(Lore.FaceRewards) do
	assert(Face.WearById[reward.item] and not Face.WearById[reward.item].free and not given[reward.item], faction)
	given[reward.item] = true
end
for _, w in ipairs(Face.Wears) do assert(w.free or given[w.id], "nobody gives " .. w.id) end
for _, list in ipairs({ Npc.spawns, Npc.extras }) do
	for _, s in ipairs(list) do
		local look = s.look or {}
		assert(look.beard == nil or Face.BeardById[look.beard], s.id)
		for _, id in ipairs(look.wears or {}) do assert(Face.WearById[id], s.id .. " " .. id) end
	end
end

-- looks: a client can only bring free items, and earned ones only count from the server
local function clean(look, trusted) return Race.cleanLook("Human", look, trusted) end
same(clean({ wears = { "DuskVeil", "RoadCoin" }, earned = { "DuskVeil" } }).wears, "RoadCoin")
assert(#clean({ earned = { "DuskVeil" } }).earned == 0)
same(clean({ wears = { "DuskVeil", "RoadCoin" }, earned = { "DuskVeil", "DuskVeil", "Nope", "RoadCoin", 4 } }, true).wears, "DuskVeil,RoadCoin")
same(clean({ earned = { "DuskVeil", "DuskVeil", "Nope", "RoadCoin", 4 } }, true).earned, "DuskVeil")
for _, bad in { "NoSuch", 12, {}, true } do
	local l = clean({ beard = bad, beardDye = if bad == 12 then nil else bad, wears = bad, earned = bad }, true)
	assert(l.beard == nil and l.beardDye == 1 and #l.wears == 0 and #l.earned == 0)
end
assert(clean(nil).beard == nil and #clean(nil).wears == 0, "old saves stay as they were")
for _, dye in { 0, 21, 1.5, 0 / 0, math.huge } do assert(clean({ beardDye = dye }).beardDye == 1) end

-- one item a place; a mask takes eyes and mouth; three at most
local all = { earned = {}, wears = {} }
for _, w in ipairs(Face.Wears) do Face.earn(all, w.id) end
assert(#all.earned == 11 and Face.earn(all, "DuskVeil") == false)
local function click(id) all.wears = Face.toggle(all, id) return all.wears end
click("RoseGlasses") same(click("DuskVeil"), "RoseGlasses,DuskVeil")
same(click("PhysicianMask"), "PhysicianMask")
same(click("Loupe"), "Loupe")
same(click("Loupe"), "")
click("RoadCoin") click("TitanHook") click("GrownBand") same(click("Loupe"), "TitanHook,GrownBand,Loupe")
same(click("TabletBand"), "TitanHook,Loupe,TabletBand")
same(clean({ wears = { "RoseGlasses", "StormPatch", "RoadCoin", "GrownBand" } }).wears, "StormPatch,RoadCoin")

-- what shows
local function shows(beard, ...) return Face.shows({ beard = beard, wears = { ... } }) end
assert(shows("Boxed").beard and shows("Boxed").lip)
assert(shows("Boxed", "WallGuard").beard and not shows("Boxed", "WallGuard").lip)
assert(not shows("Boxed", "DuskVeil").beard and shows("Smith", "DuskVeil").beard)
same(shows(nil, "TitanHook", "BreathCloth").wears, "BreathCloth")

-- on a body: templates for every mesh, counts, shape over a chestpiece, hiding, no leftovers
local folder = Instance.new("Folder", storage)
folder.Name = Face.CFG.MeshFolder
local function template(name) local p = Instance.new("MeshPart", folder) p.Name = name end
for _, b in ipairs(Face.Beards) do
	for _, m in ipairs(b.meshes) do template("Beard_" .. b.id .. "_" .. m.channel) end
	for _, m in ipairs(b.plate or {}) do template("Beard_" .. b.id .. "_" .. m.channel .. "Plate") end
end
for _, w in ipairs(Face.Wears) do
	for _, m in ipairs(w.meshes) do template("Wear_" .. w.id .. "_" .. m.channel) end
end
local char = Instance.new("Model")
for _, name in { "Head", "UpperTorso", "LowerTorso" } do
	local p = Instance.new("MeshPart", char)
	p.Name, p.Size, p.CFrame = name, Vector3.new(1.2, 1.2, 1.2), CFrame.new(0, 4, 0)
end
local function names()
	local model, out = char:FindFirstChild(Face.CFG.ModelName), {}
	for _, p in ipairs(model and model:GetChildren() or {}) do table.insert(out, p.Name) end
	return table.concat(out, ",")
end
local function dress(look) Race.wearFace(char, "Human", Race.cleanLook("Human", look, true)) end
for _, b in ipairs(Face.Beards) do
	dress({ beard = b.id })
	local plain = names()
	assert(plain ~= "" and not plain:find("Plate"), b.id)
	Visuals.fit(char, true, false)
	assert((names():find("Plate") ~= nil) == (b.plate ~= nil), b.id .. " over a chestpiece")
	dress({ beard = b.id }) -- a new look keeps the shape
	assert((names():find("Plate") ~= nil) == (b.plate ~= nil))
	Visuals.fit(char, false, false)
	assert(names() == plain, b.id .. " back over a shirt")
end
dress({ beard = "Smith", wears = { "RoseGlasses", "PhysicianMask" }, earned = { "PhysicianMask" } })
assert(not names():find("Lip") and not names():find("RoseGlasses"), names())
dress({ wears = { "RoseGlasses" } })
local model = char:FindFirstChild(Face.CFG.ModelName)
local function glass() return model:FindFirstChild("Wear_RoseGlasses_Glass").Transparency end
assert(glass() == Face.CFG.GlassClear)
Visuals.fit(char, false, true)
for _, p in ipairs(model:GetChildren()) do assert(p.Transparency == 1) end
Visuals.fit(char, false, false)
assert(glass() == Face.CFG.GlassClear)

-- an open helm hides what lies on the brow and nothing else
dress({ wears = { "RoseGlasses", "GrownBand" } })
model = char:FindFirstChild(Face.CFG.ModelName)
Visuals.fit(char, false, false, true)
assert(glass() == Face.CFG.GlassClear and model:FindFirstChild("Wear_GrownBand_Matte").Transparency == 1)
Visuals.fit(char, false, false)
assert(model:FindFirstChild("Wear_GrownBand_Matte").Transparency == 0)

-- the circlet of a people goes under a brow item and comes back
local parts = Instance.new("Model", char)
parts.Name = Face.CFG.RaceParts
local circlet = Instance.new("MeshPart", parts)
circlet:SetAttribute("RaceSlot", "Circlet")
circlet.Transparency = 0
dress({ wears = { "GrownBand" } })
assert(circlet.Transparency == 1)
dress({})
assert(circlet.Transparency == 0 and names() == "")
dress({ wears = { "GrownBand" } })
char:SetAttribute(Face.CFG.HeadCoveredAttr, true)
dress({})
assert(circlet.Transparency == 1, "a circlet stays under the helm when the brow item comes off")
char:SetAttribute(Face.CFG.HeadCoveredAttr, false)

-- armour: any chestpiece lifts the beard, a hood leaves the face, a helm closes it
dress({ beard = "Wild" })
local function wear(helmet, chest) Armour.apply(char, { Helmet = helmet and { id = helmet }, Chest = chest and { id = chest } }, {}, {}) end
local function hidden() return char:FindFirstChild(Face.CFG.ModelName):GetChildren()[1].Transparency == 1 end
wear(nil, "WayfarerJerkin") assert(names():find("Plate") and not hidden())
wear("WayfarerHood", nil) assert(not names():find("Plate") and not hidden())
wear("VanguardHelm", nil) assert(hidden())
wear(nil, nil) assert(not hidden())

-- the list in the equipment menu: owned items are sent to the server, the others are not
local remote = Instance.new("RemoteEvent", storage)
remote.Name = "EquipmentRemote"
local sent = {}
rawset(remote, "FireServer", function(_, action, id) table.insert(sent, action .. " " .. id) end)
local box = Instance.new("Frame")
local panel = module("FaceItemPanel").new(box)
panel:show(clean({ wears = { "RoadCoin" } }))
panel.rows.RoadCoin.button.Activated:Fire()
panel.rows.DuskVeil.button.Activated:Fire()
settle()
same(sent, "FaceItem RoadCoin")
assert(panel.rows.RoadCoin.line.Text:find("Worn") and panel.rows.DuskVeil.line.Text:find("earned"))
panel:setVisible(false)
assert(not panel.box.Visible and not panel.button.Visible)
-- hair on the same body: an open helm swaps the high tail for the low one, and taking it off brings it back
do
	local Hair, HairData, HairCaps = module("HairVisuals"), module("HairData"), module("HairCaps")
	local dye = Color3.new(1, 1, 1)
	local meshes = Instance.new("Folder", storage)
	meshes.Name = HairData.CFG.MeshFolder
	local function mesh(name) local p = Instance.new("MeshPart", meshes) p.Name = name end
	for _, style in ipairs(HairData.Styles) do
		for _, m in ipairs(style.meshes) do mesh("Hair_" .. style.id .. "_" .. m.channel) end
		if HairCaps[style.id] and HairCaps[style.id].size then mesh("HairCap_" .. style.id) end
		if HairCaps[style.id] and type(HairCaps[style.id].deep) == "table" then mesh("HairCap_" .. style.id .. "Deep") end
	end
	local function shown()
		local out = {}
		for _, p in ipairs(char:FindFirstChild(HairData.CFG.ModelName):GetChildren()) do
			if p.Transparency == 0 then table.insert(out, p.Name) end
		end
		table.sort(out)
		return table.concat(out, " ")
	end
	Hair.wear(char, "HighTail", dye, dye)
	local whole = shown()
	assert(whole:find("Hair_HighTail_Swing"), whole)
	char:SetAttribute("ElysiumHairCap", "cap")
	for _ = 1, 2 do Hair.setHidden(char, false) end
	assert(shown() == "HairCap_LowTail Hair_LowTail_Swing Hair_LowTail_Tie", shown())
	Hair.setHidden(char, true)
	assert(shown() == "", "hidden: " .. shown())
	char:SetAttribute("ElysiumHairCap", nil)
	Hair.setHidden(char, false)
	assert(shown() == whole, shown())
	char:SetAttribute("ElysiumHairCap", "cap")
	for _, style in ipairs(HairData.Styles) do
		Hair.wear(char, style.id, dye, dye)
		assert(HairCaps[style.id] == nil or not shown():find("Hair_" .. style.id .. "_Hair"), style.id .. " shows its whole hair under a helm")
	end
	-- a helm down to the nape: long hair is tied, short hair is pressed close, a tucked-in bob is gone
	char:SetAttribute("ElysiumHairCap", "deep")
	for id, want in pairs({ BobBangs = "HairCap_BobBangsDeep", LongWaves = "HairCap_NapeTailDeep", NapeTail = "HairCap_NapeTailDeep", ChinBob = "" }) do
		Hair.wear(char, id, dye, dye)
		local s = shown()
		assert(if want == "" then s == "" else s:find(want, 1, true), id .. " under a deep helm: " .. s)
	end
	for _, style in ipairs(HairData.Styles) do
		Hair.wear(char, style.id, dye, dye)
		local s = shown()
		assert(not s:find("HairCap_") or s:find("HairCap_%w+Deep"), style.id .. " is not pressed close under a deep helm: " .. s)
	end
	char:SetAttribute("ElysiumHairCap", nil)
	Hair.clear(char)
end
print("face item tests passed")
