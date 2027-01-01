-- Purpose: puts the 21 uploaded pictures on the sea animals and into their water (Jan 1). Run in Edit mode after the upload, with the ids filled in. Safe to run twice.
-- Nothing is touched while an id is missing or belongs to another picture. What stood there before is kept as attributes Was... on each mesh; to go back set BACK = true.
local BACK = false
local IDS = { -- picture name without .png = its number
	bubble = 81755644165622, swirl = 135977513583261, ring = 104695951830258,
	caskbreaker_skin_v2 = 104253316252505, caskbreaker_rough = 126246368785832, cobbleshark_skin_v2 = 108273677120405, cobbleshark_rough = 86366565550903, kraken_skin_v2 = 126492181620032, kraken_rough = 87364560365509,
	ray_skin_v2 = 95851078231734, ray_rough = 122669023162506, saltdrake_skin_v2 = 113961710827183, saltdrake_rough = 124542968803996, seal_skin_v2 = 106052043217811, seal_rough = 101063930436152,
	thresher_skin_v2 = 136493458171288, thresher_rough = 107403850052626, viper_skin_v2 = 90338179463015, viper_rough = 125500170481653, whale_skin_v2 = 118300662696182, whale_rough = 130717247209055,
}
local KINDS = { "caskbreaker", "cobbleshark", "kraken", "ray", "saltdrake", "seal", "thresher", "viper", "whale" }
local Market = game:GetService("MarketplaceService")
local store = game:GetService("ReplicatedStorage"):FindFirstChild("SeaAnimals")
assert(store, "no ReplicatedStorage.SeaAnimals")
local uri = function(id) return "rbxassetid://" .. tostring(id) end

if not BACK then -- every id must be there, once, and carry the name of its picture
	local seen, wrong = {}, {}
	for name, id in pairs(IDS) do
		local ok, info = pcall(function() return Market:GetProductInfo(id) end)
		local called = ok and info and string.lower((string.gsub(info.Name, "[%s_]", ""))) or "?"
		if id == 0 or seen[id] or string.gsub(called, "%.png$", "") ~= string.gsub(name, "_", "") then
			table.insert(wrong, ("%s = %s is called %s"):format(name, tostring(id), called))
		end
		seen[id] = true
	end
	assert(#wrong == 0, "nothing changed, look at:\n" .. table.concat(wrong, "\n"))
end

local done = 0
for _, kind in ipairs(KINDS) do
	local mesh = store:FindFirstChild("Sea_" .. kind)
	assert(mesh and mesh:IsA("MeshPart"), "no mesh Sea_" .. kind)
	local skin = mesh:FindFirstChildOfClass("SurfaceAppearance")
	if BACK then
		if mesh:GetAttribute("WasTexture") then
			mesh.TextureID = mesh:GetAttribute("WasTexture")
			if mesh:GetAttribute("WasBare") then
				if skin then skin.Parent = nil end
			elseif skin then
				skin.ColorMap, skin.RoughnessMap = mesh:GetAttribute("WasColour"), mesh:GetAttribute("WasRough")
			end
			done += 1
		end
	else
		if not mesh:GetAttribute("WasTexture") then
			mesh:SetAttribute("WasTexture", mesh.TextureID)
			if skin then
				mesh:SetAttribute("WasColour", skin.ColorMap)
				mesh:SetAttribute("WasRough", skin.RoughnessMap)
			else
				mesh:SetAttribute("WasBare", true) -- the cask-breaker glows nowhere and had no SurfaceAppearance
			end
		end
		if not skin then
			skin = Instance.new("SurfaceAppearance")
			skin.Parent = mesh
		end
		mesh.TextureID = uri(IDS[kind .. "_skin_v2"])
		skin.ColorMap, skin.RoughnessMap = uri(IDS[kind .. "_skin_v2"]), uri(IDS[kind .. "_rough"]) -- its glow stays as it is
		done += 1
	end
end
for name, part in pairs({ Bubble = "bubble", Swirl = "swirl", Ring = "ring" }) do
	store:SetAttribute(name, if BACK then nil else uri(IDS[part])) -- SeaAnimalWater reads them there, so a later installer does not lose them
end
print(("[SeaPictures] %s: %d animals, 3 pictures for the water"):format(if BACK then "put back" else "done", done))
return done
