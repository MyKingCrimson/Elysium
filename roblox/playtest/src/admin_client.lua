	-- [ElysiumTravel] every place TravelService finds on the map is listed here by itself
	local travel = call("Travel", "list")
	if travel and travel.groups then
		local vl = scroller(addTab("Travel", 1), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		for _, group in ipairs(travel.groups) do
			order += 1
			label(string.upper(group.name), 13, C.WineOnSurface, UI.Font.LabelBold, vl, { LayoutOrder = order, Size = UDim2.new(1, 0, 0, 24) })
			for _, place in ipairs(group.places) do
				order += 1
				row(vl, place.name, nil, place.note, { { text = "Go", variant = "primary", onClick = function() call("Travel", "go", place.id) end } }, order)
			end
		end
	end -- [ElysiumTravel] end
	-- [ElysiumStats] every skill of SkillConfig and CraftConfig and every weapon of the mastery list is here by itself
	local okStats, skillData = pcall(function() return require(game:GetService("ReplicatedStorage"):FindFirstChild("Skills").SkillData) end)
	if okStats then
		local K = skillData.K
		local sl = scroller(addTab("Stats", 2), { Size = UDim2.fromScale(1, 1) })
		local order = 0
		local function nextO() order += 1 return order end
		local function heading(text) label(string.upper(text), 13, C.WineOnSurface, UI.Font.LabelBold, sl, { LayoutOrder = nextO(), Size = UDim2.new(1, 0, 0, 24) }) end
		row(sl, "All skills", nil, "SKILLS, WEAPONS, CRAFTS AND VIGOR AT ONCE", {
			{ text = "Back to start", width = 120, onClick = function() call("Stats", "all", { max = false }) end },
			{ text = "All to max", width = 104, variant = "primary", onClick = function() call("Stats", "all", { max = true }) end },
		}, nextO())
		heading("Mini games: brings you to a station with a recipe and what it takes")
		for _, m in ipairs({ { "forge", "Anvil", "SMITHING · HEAT, HAMMER, QUENCH" }, { "jewel", "Jeweller's bench", "SMITHING · FINE HAMMERING" }, { "rhythm", "Workbench", "CRAFTING · RHYTHM, HARDER AS YOUR LEVEL RISES" } }) do
			row(sl, m[2], nil, m[3], {
				{ text = "Easy", width = 70, onClick = function() call("Stats", "craft", { id = m[1] }) end },
				{ text = "Hard", width = 70, variant = "primary", onClick = function() call("Stats", "craft", { id = m[1], hard = true }) end },
			}, nextO())
		end
		local function levelRow(kind, id, name, attr, read)
			local function now() return read(player:GetAttribute(attr) or 0) end
			local box
			local function set(n) call("Stats", "set", { kind = kind, id = id, level = n }) end
			local buttons = {}
			for _, step in ipairs({ -10, -1, 1, 10 }) do
				table.insert(buttons, { text = (step > 0 and "+" or "") .. step, width = 48, onClick = function() set(math.clamp(now() + step, 1, 99)) end })
			end
			local r = row(sl, name, nil, "LEVEL 1 TO 99, TYPE OR STEP", buttons, nextO())
			box = textBox(r, "1", 60, tostring(now()))
			box.AnchorPoint = Vector2.new(1, 0.5)
			box.Position = UDim2.new(1, -228, 0.5, 0)
			box.FocusLost:Connect(function()
				local n = tonumber(box.Text)
				if n and math.floor(n) ~= now() then set(n) end
				box.Text = tostring(now())
			end)
			player:GetAttributeChangedSignal(attr):Connect(function() if not box:IsFocused() then box.Text = tostring(now()) end end)
		end
		local function same(v) return math.max(1, v) end
		heading("Skills")
		for _, id in ipairs(K.Skills.Order) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
		local vigor = {}
		for _, n in ipairs({ 0, 25, 50, 99 }) do table.insert(vigor, { text = tostring(n), width = 48, onClick = function() call("Stats", "vigor", { level = n }) end }) end
		row(sl, "Vigor", nil, "CARRY WEIGHT AND BREATH UNDER WATER", vigor, nextO())
		heading("Crafts")
		for _, id in ipairs(K.Skills.Others) do levelRow("craft", id, id, id .. "Level", same) end
		heading("Weapon classes")
		for _, id in ipairs(K.Skills.Weapons) do levelRow("skill", id, K.Skills.Names[id] or id, id .. "Level", same) end
		heading("Single weapons")
		local weapons = {}
		for id in pairs(K.Mastery.Class) do table.insert(weapons, id) end
		table.sort(weapons)
		for _, id in ipairs(weapons) do levelRow("weapon", id, (id:gsub("(%l)(%u)", "%1 %2")), "WeaponXP_" .. id, function(xp) return skillData.levelForXp("Weapon", xp) end) end
	end -- [ElysiumStats] end
