-- Purpose: puts the drawn head one level deeper, so the engine no longer stretches it with a wide or slim body (hair disappeared into dwarf heads).
--   Studio, EDIT mode, once; safe to run again. Same patches as the last six in install_hair.lua, without its other steps.
-- Dependencies: ReplicatedStorage.RaceBodies, SpellFX. Report: ServerStorage.HeadFixReport.
local RS, report = game:GetService("ReplicatedStorage"), {}
local PATCHES = {
	{ [=[
RaceBodies]=], [=[
	local w = Instance.new("WeldConstraint")
	w.Part0 = target
	w.Part1 = p
	w.Parent = p
]=], [=[
replace]=], [=[
	local w = Instance.new("Weld") -- [ElysiumHead] fixed offset: a WeldConstraint takes its offset later, when the rig has already moved the head
	w.Part0, w.Part1, w.C0 = target, p, target.CFrame:ToObjectSpace(cf)
	w.Parent = p
]=] },
	{ [=[
RaceBodies]=], [=[
	mesh.Scale = Vector3.one * H.MeshScale * s
]=], [=[
replace]=], [=[
	mesh.Scale = Vector3.one * H.MeshScale -- [ElysiumHead] a Head mesh grows with its part already; times s drew it s twice
]=] },
	{ [=[
RaceBodies]=], [=[
		Name = "ElysiumHeadShell",
]=], [=[
after]=], [=[
		Holder = "ElysiumHead", -- [ElysiumHead] a model around it: the engine stretches loose parts right under a scaled body when it enters the world
]=] },
	{ [=[
RaceBodies]=], [=[
ipairs({ "ElysiumFace", CFG.HeadShell.Name })]=], [=[
replace]=], [=[
ipairs({ "ElysiumFace", CFG.HeadShell.Holder, CFG.HeadShell.Name })]=] },
	{ [=[
RaceBodies]=], [=[
	weld(shell, head, head.CFrame, char)
	shell.CastShadow = true
	shell.Parent = char
]=], [=[
replace]=], [=[
	local holder = Instance.new("Model") -- [ElysiumHead]
	holder.Name = H.Holder
	weld(shell, head, head.CFrame, holder)
	shell.CastShadow = true
	holder.Parent = char
]=] },
	{ [=[
SpellFX]=], [=[
(shell and character:FindFirstChild(shell))]=], [=[
replace]=], [=[
(shell and character:FindFirstChild(shell, true))]=] },
}
for i, p in ipairs(PATCHES) do
	local module = RS:FindFirstChild(p[1])
	local src = module and module.Source or ""
	local a, b = string.find(src, p[2], 1, true)
	if string.find(src, p[4], 1, true) then
		table.insert(report, i .. " already in")
	elseif not a then
		table.insert(report, i .. " ANCHOR NOT FOUND in " .. p[1])
	else
		module.Source = string.sub(src, 1, if p[3] == "after" then b else a - 1) .. p[4] .. string.sub(src, b + 1)
		table.insert(report, i .. " patched " .. p[1])
	end
end
local out = game:GetService("ServerStorage"):FindFirstChild("HeadFixReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HeadFixReport", table.concat(report, "\n"), game:GetService("ServerStorage")
