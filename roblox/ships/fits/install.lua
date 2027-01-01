-- Elysium: the code of the ship parts and the small works for the PLAYTEST file. Edit mode, command bar. Safe to run twice.
-- After install_ship_crews.lua and 1_setup_ship_parts.lua. MODE "check" changes nothing; "install" writes; "undo" puts every line back.
-- Built by roblox/ships/fits/build_install.py. Small patches only: lines of other installers stay. Either every piece fits or nothing is written.
local MODE = "check"

-- { script, { { old, new } ... } }
local PATCHES: { { any } } = {
	--PATCHES--
}

local function find(path: string): any
	local at: any = game
	for n, part in string.split(path, ".") do
		at = n == 1 and game:GetService(part) or at and at:FindFirstChild(part)
	end
	return at
end
local function count(s: string, what: string): number
	local n, from = 0, 1
	while true do
		local a, b = string.find(s, what, from, true)
		if not a then
			return n
		end
		n, from = n + 1, b + 1
	end
end

local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
local wrong, writes, fresh, stands = {}, {}, 0, 0
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, "no script " .. entry[1])
		continue
	end
	local src = m.Source
	local list = entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		-- what was added holds the old lines too: the longer text tells whether a piece is in
		local there = #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1
		if there then
			stands += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			fresh += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if #src >= 200000 then
		table.insert(wrong, entry[1] .. " would grow past 200,000 characters")
	end
	if src ~= m.Source then
		table.insert(writes, { m, src })
	end
end
if #wrong > 0 then
	for _, w in wrong do
		warn("[ShipPartsInstall] " .. w)
	end
	error(("[ShipPartsInstall] %d pieces do not fit, nothing was changed"):format(#wrong), 0)
end
print(("[ShipPartsInstall] %s: %d pieces to write in %d scripts, %d stand already"):format(MODE, fresh, #writes, stands))
if MODE ~= "check" then
	for _, w in writes do
		w[1].Source = w[2]
	end
	print("[ShipPartsInstall] done")
end
