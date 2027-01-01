-- NOT NEEDED since 1 Jan 2027: the playtest CombatClient already has forTheRock() ([ElysiumCraft]), which skips
-- clicks while CraftAction is MineActive/MineStatic and on a close vein. Kept only for files older than that.
-- [MiningJuice] CombatClient: paste at the top of UserInputService.InputBegan, right after `if processed then return end`.
-- While the mining minigame runs (player attribute Mining, set by MiningJuice.hud) left click strikes the rock
-- and right drag looks round it, so the drawn weapon must not swing or feint. A click on a vein close by
-- starts mining instead of swinging (a swing sets CombatState and the server answers "Not while fighting.").
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.MouseButton2 then
		if player:GetAttribute("Mining") then return end
		local world = workspace:FindFirstChild("CraftWorld")
		local veins = world and world:FindFirstChild("Veins")
		local target = veins and input.UserInputType == Enum.UserInputType.MouseButton1 and player:GetMouse().Target
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if target and root and target:IsDescendantOf(veins) and (target.Position - root.Position).Magnitude < 24 then return end
	end
