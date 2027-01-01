-- Purpose: story notices show a word above their title (Quest, Standing ...) instead of an internal id.
--   Studio, EDIT mode, once; safe to run again. In the repo already: the next install_lore.lua brings it too.
-- Dependencies: StarterPlayerScripts.LoreClient. Report: ServerStorage.HeadFixReport.
local RS, report = game:GetService("StarterPlayer").StarterPlayerScripts, {}
local PATCHES = {
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_q_" .. n.title, "New quest: " .. n.title, n.objective, "hope", 6)]=], [=[
replace]=], [=[
		UI.toast("Quest", "New quest: " .. n.title, n.objective, "hope", 6)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_s_" .. n.title, n.title .. ": " .. n.heading, n.objective, nil, 6)]=], [=[
replace]=], [=[
		UI.toast("Quest", n.title .. ": " .. n.heading, n.objective, nil, 6)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_d_" .. n.title, "Quest complete", n.title, "hope", 6)]=], [=[
replace]=], [=[
		UI.toast("Quest", "Quest complete", n.title, "hope", 6)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_r_" .. n.name, n.name, detail, n.delta < 0 and "warn" or nil, 4)]=], [=[
replace]=], [=[
		UI.toast("Standing", n.name, detail, n.delta < 0 and "warn" or nil, 4)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_w_" .. n.name, "Oath sworn", n.name, "hope", 5)]=], [=[
replace]=], [=[
		UI.toast("Oath", "Oath sworn", n.name, "hope", 5)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_gold", (n.amount > 0 and "+" or "") .. n.amount .. " gold", nil, nil, 3)]=], [=[
replace]=], [=[
		UI.toast("Purse", (n.amount > 0 and "+" or "") .. n.amount .. " gold", nil, nil, 3)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_full", "Your pack is full", tostring(n.count) .. " left behind: make room and ask again.", "warn", 5)]=], [=[
replace]=], [=[
		UI.toast("Pack", "Your pack is full", tostring(n.count) .. " left behind: make room and ask again.", "warn", 5)]=] },
	{ [=[
LoreClient]=], [=[
		UI.toast("lore_t_" .. n.text, n.text, nil, n.ok == false and "warn" or nil, 4)]=], [=[
replace]=], [=[
		UI.toast("Notice", n.text, nil, n.ok == false and "warn" or nil, 4)]=] },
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
		module.Source = string.sub(src, 1, if p[3] == "after" then b else a - 1) .. p[4] .. string.sub(src, if p[3] == "before" then a else b + 1)
		table.insert(report, i .. " patched " .. p[1])
	end
end
local out = game:GetService("ServerStorage"):FindFirstChild("HeadFixReport") or Instance.new("StringValue")
out.Name, out.Value, out.Parent = "HeadFixReport", table.concat(report, "\n"), game:GetService("ServerStorage")
