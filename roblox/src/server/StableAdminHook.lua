-- [ElysiumAdmin] for AdminServer: ServerStorage.StableAdmin:Invoke("give", player, horse) -> true or a reason
local adminHook = ServerStorage:FindFirstChild("StableAdmin") or Instance.new("BindableFunction")
adminHook.Name = "StableAdmin"
adminHook.OnInvoke = function(cmd, player, horse)
	local d = data[player]
	if not d then return "That player's stable has not loaded." end
	if cmd == "give" then
		if type(horse) ~= "table" or not horse.id or not H.Breeds[horse.breed] then return "Not a horse." end
		if #d.horses >= H.MaxHorses then return ("The stable is full (%d). Sell a horse first."):format(H.MaxHorses) end
		table.insert(d.horses, horse)
		if not find(d, d.active) then d.active = horse.id end
		changed(player)
		stableEvent:FireClient(player, "Notice", ("%s is in your stable."):format(horse.name))
		return true
	elseif cmd == "marks" then
		d.marks = math.max(0, d.marks + math.floor(tonumber(horse) or 0))
		changed(player)
		return d.marks
	end
	return "Unknown command."
end
adminHook.Parent = ServerStorage
