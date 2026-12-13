-- Elysium admin menu installer. Run in Studio (Edit mode) via the command bar or MCP.
-- Installs ServerScriptService.AdminServer, StarterPlayerScripts.AdminClient and
-- patches CombatServer with a ServerStorage.SpawnDummy hook (idempotent).
-- Rerun after anything reinstalls CombatServer.

local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):WaitForChild("StarterPlayerScripts")
local report = {}

local function put(parent, class, name, source)
	local s = parent:FindFirstChild(name)
	if s and s.ClassName ~= class then s:Destroy() s = nil end
	if not s then
		s = Instance.new(class)
		s.Name = name
		s.Parent = parent
	end
	s.Source = source
	table.insert(report, "wrote " .. s:GetFullName() .. " (" .. #source .. ")")
end

put(SSS, "Script", "AdminServer", [==========[__ADMIN_SERVER__]==========])
put(SPS, "LocalScript", "AdminClient", [==========[__ADMIN_CLIENT__]==========])

-- CombatServer: spawnDummy(position, opts) + SpawnDummy bindable
local cs = SSS:FindFirstChild("CombatServer")
if not cs then
	table.insert(report, "CombatServer missing: NPC spawning disabled")
elseif cs.Source:find("[ElysiumAdmin]", 1, true) then
	table.insert(report, "CombatServer already patched")
else
	local src = cs.Source:gsub("\r\n", "\n")
	local edits = {
		{
			"local function spawnDummy(position)\n\tlocal ok, model = pcall(function()\n\t\treturn Players:CreateHumanoidModelFromDescription(Instance.new(\"HumanoidDescription\"), Enum.HumanoidRigType.R15)",
			[[-- [ElysiumAdmin] NPC looks for admin-spawned modes
local SKIN = { "#f3d4b5", "#e0b48c", "#c68c5f", "#9a643f", "#6b4228", "#4a2e1d" }
local CLOTH = {
	wanderer = { "#6b5a40", "#4f5d3a", "#7a6a52", "#5a4632", "#3f4a52" },
	bandit = { "#3a1f1c", "#2a2420", "#4a2a20", "#1f1b18" },
}
local function npcLook(mode)
	local d = Instance.new("HumanoidDescription")
	local cloth = CLOTH[mode]
	if not cloth then return d end
	local skin = Color3.fromHex(SKIN[math.random(#SKIN)])
	local top = Color3.fromHex(cloth[math.random(#cloth)])
	local legs = Color3.fromHex(cloth[math.random(#cloth)])
	d.HeadColor, d.LeftArmColor, d.RightArmColor = skin, skin, skin
	d.TorsoColor, d.LeftLegColor, d.RightLegColor = top, legs, legs
	return d
end
local function spawnDummy(position, opts) -- [ElysiumAdmin] opts: mode (training|passive|wanderer|bandit), weapon, respawn
	opts = opts or {}
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(npcLook(opts.mode), Enum.HumanoidRigType.R15)]],
		},
		{
			"\tdummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1\n\tf.weapon = WEAPONS.Order[dummyWeaponIndex]\n\tgiveWeapon(model, f.weapon)\n\tupdateSpeed(f)\n\tf.hum.DisplayName = \"Training Dummy (\" .. f.weapon .. \")\"",
			[[	if opts.weapon and WEAPONS[opts.weapon] then
		f.weapon = opts.weapon
	else
		dummyWeaponIndex = dummyWeaponIndex % #WEAPONS.Order + 1
		f.weapon = WEAPONS.Order[dummyWeaponIndex]
	end
	giveWeapon(model, f.weapon)
	updateSpeed(f)
	local title = ({ passive = "Punching Bag", wanderer = "Wanderer", bandit = "Bandit" })[opts.mode] or "Training Dummy"
	model.Name = title
	model:SetAttribute("NpcMode", opts.mode or "training")
	f.hum.DisplayName = title .. " (" .. f.weapon .. ")"]],
		},
		{
			"\t\ttask.wait(3)\n\t\tmodel:Destroy()\n\t\tspawnDummy(position)",
			"\t\ttask.wait(3)\n\t\tmodel:Destroy()\n\t\tif opts.respawn ~= false then spawnDummy(position, opts) end",
		},
		{
			"\ttask.spawn(function()\n\t\twhile model.Parent and f.state ~= \"dead\" do\n\t\t\ttask.wait(0.25)\n\t\t\tlocal nearest, dist\n\t\t\tlocal t = now()\n",
			[[	if opts.mode == "passive" then
		f.hum.WalkSpeed = 0
		f.hum.JumpPower = 0
		f.hum.JumpHeight = 0
		f.hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
			if f.hum.WalkSpeed ~= 0 then f.hum.WalkSpeed = 0 end
		end)
		return model
	end
	local wanderAt = 0
	task.spawn(function()
		while model.Parent and f.state ~= "dead" do
			task.wait(0.25)
			local nearest, dist
			local t = now()
			if opts.mode == "bandit" then
				-- hostile: anyone close enough is fair game
				for _, pl in ipairs(Players:GetPlayers()) do
					local pf = pl.Character and fighters[pl.Character]
					if pf and pf.state ~= "dead" and pf.state ~= "downed"
						and (pf.root.Position - f.root.Position).Magnitude < 30 then
						f.provoked[pf] = t + CFG.DummyEngageTime
					end
				end
			end
]],
		},
		{
			"\t\t\t\tif Vector3.new(off.X, 0, off.Z).Magnitude > 3 then\n\t\t\t\t\tf.hum:MoveTo(position)\n\t\t\t\tend",
			[[				if opts.mode == "wanderer" then
					if t >= wanderAt then
						wanderAt = t + 3 + math.random() * 5
						local a = math.random() * math.pi * 2
						local r = 4 + math.random() * 16
						f.hum:MoveTo(position + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r))
					end
				elseif Vector3.new(off.X, 0, off.Z).Magnitude > 3 then
					f.hum:MoveTo(position)
				end]],
		},
		{
			"\tend)\nend\n\nlocal spawnPoint",
			"\tend)\n\treturn model\nend\n\nlocal spawnPoint",
		},
	}
	local okAll = true
	for i, e in ipairs(edits) do
		local s, f = src:find(e[1], 1, true)
		if not s then
			okAll = false
			table.insert(report, "CombatServer patch " .. i .. " did not match: NOT patched")
			break
		end
		src = src:sub(1, s - 1) .. e[2] .. src:sub(f + 1)
	end
	if okAll then
		src ..= [[

-- [ElysiumAdmin] for AdminServer and other scripts:
--   ServerStorage.SpawnDummy:Invoke(position, { mode = "training"|"passive"|"wanderer"|"bandit", weapon = "Sword", respawn = false }) -> model
local dummyHook = game:GetService("ServerStorage"):FindFirstChild("SpawnDummy") or Instance.new("BindableFunction")
dummyHook.Name = "SpawnDummy"
dummyHook.OnInvoke = function(position, opts) return spawnDummy(position, opts) end
dummyHook.Parent = game:GetService("ServerStorage")
]]
		cs.Source = src
		table.insert(report, "patched CombatServer (" .. #src .. ")")
	end
end

-- MountServer: ServerStorage.StableAdmin hook ("give" a horse, "marks" add/take Silver Marks)
local ms = SSS:FindFirstChild("MountServer")
if not ms then
	table.insert(report, "MountServer missing: stable features disabled")
else
	local src = ms.Source
	local s = src:find("\n-- [ElysiumAdmin]", 1, true)
	local hook = [==========[__STABLE_HOOK__]==========]
	if s then
		if src:sub(s + 1) == hook then
			table.insert(report, "MountServer hook already current")
		else
			ms.Source = src:sub(1, s) .. hook
			table.insert(report, "updated MountServer hook")
		end
	else
		ms.Source = src:gsub("%s+$", "") .. "\n\n" .. hook
		table.insert(report, "added MountServer hook")
	end
end

return table.concat(report, "\n")
