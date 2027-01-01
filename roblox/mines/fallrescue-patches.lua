-- Three texts for mine_faults.lua (table PATCHES) in place of its four for FallRescue, which no longer fit: the playtest file has a new FallRescue since Jan 1 21:54.
	{ "ServerScriptService.FallRescue", [==[
-- Public: start(); hopeless(root, char) -> true when nothing lies under them; wedged(root, char) -> true when no way is open; hollow(feet) -> the known hollow; count (rescues so far)
]==], [==[
-- Public: start(); hopeless(root, char) -> true when nothing lies under them; wedged(root, char) -> true when no way is open; hollow(feet) -> the known hollow; pit(at) -> where one stands again after a pit in a mine; count (rescues so far)
]==] },
	{ "ServerScriptService.FallRescue", [==[
-- solid ground that stays where it is, flat enough to stand on
]==], [==[
-- in a pit of MineConfig.Fall.Pits: the place beside it to stand on again, else nil. Their mines stand in workspace.Mines and say where their mouth is
function R.pit(at: Vector3): Vector3?
	local mines = workspace:FindFirstChild("Mines")
	for _, b in F.Pits or {} do
		local mine = mines and mines:FindFirstChild(b[1])
		local origin = mine and mine:GetAttribute("Origin")
		if typeof(origin) == "CFrame" then
			local p = origin:PointToObjectSpace(at)
			if p.X > b[2] and p.Y > b[3] and p.Z > b[4] and p.X < b[5] and p.Y < b[6] and p.Z < b[7] then return origin * Vector3.new(b[8], b[9], b[10]) end
		end
	end
	return nil
end

-- solid ground that stays where it is, flat enough to stand on
]==] },
	{ "ServerScriptService.FallRescue", [==[
	local hollow = if cave then nil else R.hollow(root.Position - Vector3.new(0, CFG.Hip, 0))
	if hollow then
		w.hollowAt = w.hollowAt or now
		if calm and now - (w.hollowAt :: number) >= CFG.Hollow then
			put(player, w, root, back(w, char) or hollow.out + Vector3.new(0, CFG.Hip, 0), "was in a hollow without a way out")
]==], [==[
	local hollow = if cave then nil else R.hollow(root.Position - Vector3.new(0, CFG.Hip, 0))
	local pit = if cave then R.pit(root.Position) else nil
	if hollow or pit then
		w.hollowAt = w.hollowAt or now
		if calm and now - (w.hollowAt :: number) >= CFG.Hollow then
			put(player, w, root, pit or back(w, char) or hollow.out + Vector3.new(0, CFG.Hip, 0), "was in a hollow without a way out")
]==] },
