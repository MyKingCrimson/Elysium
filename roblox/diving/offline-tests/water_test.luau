-- The water's answer to a sea animal (SeaAnimalWater): every kind, every quality level; nothing grows, little hangs in the water at once, each blow is seen, and it all goes again.
CF_X = true
LEVELS = {}
local RS = services.ReplicatedStorage
local set = make("Folder", "Diving", RS)
for _, n in { "DiveConfig", "DivePlaces", "SeaAnimalMoves", "SeaAnimal", "SeaAnimalWill", "SeaAnimalLiving", "SeaAnimalBlows", "SeaAnimalWater" } do place(n, set) end
local LEVEL, TOP = 3, 60
place("Sea", RS, { level = function() return TOP end, height = function() return TOP end, region = function() return "orchard" end })
place("QualityService", RS, { GetLevel = function() return LEVEL end, OnChanged = function() end })
local hex = Color3.fromHex
local theme = { Color = {}, Sea = { foam = hex("#E8F0EE") } }
THEME(theme, hex)
place("ElysiumTheme", RS, theme)
local let = {}
getmetatable(make("Folder", "probe")).m.Emit = function(e, n) let[e] = (let[e] or 0) + n end
local Living, Animal, Wet, Blows = lib("SeaAnimalLiving"), lib("SeaAnimal"), lib("SeaAnimalWater"), lib("SeaAnimalBlows")
local function count(i) local n = 1 for _, c in i:GetChildren() do n += count(c) end return n end
local p = {}
for i = 0, 11 do p[#p + 1] = Vector3.new(math.cos(i / 6 * math.pi) * 90, 8, math.sin(i / 6 * math.pi) * 90) end
for kind, own in Wet.Kinds do
	local worst = {}
	for level = 0, 3 do
		LEVEL = level
		local road = Living.road(p, true)
		road.open, road.top = own.hole ~= nil, function() return TOP end
		local life, folder = Living.new(kind, 3, 1), make("Folder", "Wet")
		local w = Wet.new(kind, 1, folder)
		local many, hit, seen = count(folder), Blows.Kinds[kind], 0
		table.clear(let)
		local alive, most, soft = {}, 0, 0
		for f = 0, 60 * 24 do
			local t = f / 60
			local act = if t > 9 and t < 9 + Animal.seconds(kind) then t - 9 else nil
			life.due, life.ground = 99, 2
			local c, o = life:step(road, t, 1 / 60, c and c.Position, act, Animal)
			if f == 60 * 18 then life.fright = t end
			local had = let[w.burst] or 0
			w:step(life, c, o, t, act, 3, road.open, 2, hex("#7C7660"), true, c.Position + Vector3.new(14, 2, 9))
			if (let[w.burst] or 0) > had then
				seen += 1
				check(act and act > hit.from - 0.1 and act < hit.to + 0.1, kind .. ": bubbles torn loose only while the limb strikes")
			end
			for _, a in { w.mouth, w.tail, w.ground, w.tip, w.heart } do local q = a.WorldPosition if q then check(q.X == q.X and q.Magnitude < 400, kind .. ": a point has a real place") end end
			if f % 30 == 0 then -- what can hang in the water now: each rate for as long as its specks live, and every throw of the last seconds
				local n, big = 0, 0
				for name, e in w do if type(e) == "table" and rawget(e, "d") and e.ClassName == "ParticleEmitter" then
					n += (e.Rate or 0) * e.Lifetime[2]
					alive[e] = alive[e] or {} table.insert(alive[e], { t, let[e] or 0 })
					local first = 0 for _, k in alive[e] do if k[1] < t - e.Lifetime[2] then first = k[2] end end
					n += (let[e] or 0) - first
					if name:match("^wall") or name == "tread" or name == "silt" or name == "ink" or name:match("roth$") or name:match("^swirl") then big += (e.Rate or 0) * e.Lifetime[2] + (let[e] or 0) - first end
				end end
				most, soft = math.max(most, n), math.max(soft, big)
			end
		end
		check(count(folder) == many, kind .. ": nothing new is made while it swims")
		check(seen > 0, kind .. ": its blow tears bubbles loose at level " .. level)
		check(not own.ink or (let[w.ink] or 0) >= 12, kind .. ": the dark cloud is there at every level")
		check(most <= ({ [0] = 180, 400, 640, 860 })[level] and soft <= ({ [0] = 60, 100, 165, 210 })[level], kind .. ": " .. most .. " specks at once, " .. soft .. " of them large, at level " .. level)
		if level == 0 then check((w.wake.Rate or 0) == 0, kind .. ": no drifting specks at the lowest level") end
		worst[level + 1] = string.format("%d (%d large)", most, soft)
		if level == 3 then print(string.format("  %s: at most %s specks (levels 0 to 3), %d instances", kind, table.concat(worst, " / "), many - 1)) end
		w:destroy()
		check(count(folder) == 1, kind .. ": it is gone when the animal is far")
	end
end
-- the painted pictures, once their ids stand on the store
do
	local store = make("Folder", "SeaAnimals", RS)
	store:SetAttribute("Swirl", "rbxassetid://1")
	local folder = make("Folder", "Wet")
	local w = Wet.new("cobbleshark", 1, folder)
	check(w.swirl1.Texture == "rbxassetid://1" and w.silt.Texture ~= "rbxassetid://1" and Wet.Bubble ~= "rbxassetid://1", "a swirl takes its uploaded picture, nothing else does")
	w:destroy()
end
