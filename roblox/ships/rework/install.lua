--HEAD--
local MODE = "check"
assert(MODE == "check" or MODE == "install" or MODE == "undo", "MODE is check, install or undo")
local KEEP = "ShipReworkBackup" -- in ServerStorage: the old text of what is written whole

-- { name in ReplicatedStorage.Ships, length and sum of the text it replaces (0 = a new module), new text }
local WHOLE: { { any } } = {
	--WHOLE--
}
-- { script, { { old, new } ... } }: here others have lines of their own, they stay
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
local function sum(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 4294967296
	end
	return h
end

local wrong, todo, there, steps = {}, 0, 0, {}
local ships, store = find("ReplicatedStorage.Ships"), game:GetService("ServerStorage")
local keep = store:FindFirstChild(KEEP)
if not ships then
	error("[ShipRework] no ReplicatedStorage.Ships: the ships are not in this file", 0)
end
for _, w in WHOLE do
	local name, long, check, text = w[1], w[2], w[3], w[4]
	local m = ships:FindFirstChild(name)
	local old = keep and keep:FindFirstChild(name)
	if MODE == "undo" then
		if long == 0 then
			if m then
				todo += 1
				table.insert(steps, function()
					m:Destroy()
				end)
			end
		elseif m and old then
			todo += 1
			table.insert(steps, function()
				m.Source = old.Source
			end)
		else
			table.insert(wrong, name .. ": no kept text to go back to")
		end
	elseif m and m.Source == text then
		there += 1
	elseif long == 0 then
		if m then
			table.insert(wrong, name .. ": a module of that name is there already, with another text")
		else
			todo += 1
			table.insert(steps, function()
				local new = Instance.new("ModuleScript")
				new.Name, new.Source, new.Parent = name, text, ships
			end)
		end
	elseif not m then
		table.insert(wrong, name .. ": not there")
	elseif #m.Source ~= long or sum(m.Source) ~= check then
		table.insert(wrong, ("%s: has changed since this was made (%d characters, expected %d)"):format(name, #m.Source, long))
	else
		todo += 1
		table.insert(steps, function()
			local box = store:FindFirstChild(KEEP) or Instance.new("Folder")
			box.Name, box.Parent = KEEP, store
			local copy = box:FindFirstChild(name) or Instance.new("ModuleScript")
			copy.Name, copy.Source, copy.Parent = name, m.Source, box
			m.Source = text
		end)
	end
end
local from, to = 1, 2
if MODE == "undo" then
	from, to = 2, 1
end
for _, entry in PATCHES do
	local m = find(entry[1])
	if not m then
		table.insert(wrong, entry[1] .. ": not there")
		continue
	end
	local src, list = m.Source, entry[2]
	for n = 1, #list do
		local p = list[MODE == "undo" and #list + 1 - n or n]
		local old, new = p[from], p[to]
		if #new >= #old and count(src, new) == 1 or #new < #old and count(src, old) == 0 and count(src, new) >= 1 then
			there += 1
		elseif count(src, old) == 1 then
			local a, b = string.find(src, old, 1, true)
			src = string.sub(src, 1, (a :: number) - 1) .. new .. string.sub(src, (b :: number) + 1)
			todo += 1
		else
			table.insert(wrong, ("%s, piece %d: stands there %d times: %s"):format(entry[1], n, count(src, old), string.sub(old, 1, 90)))
		end
	end
	if src ~= m.Source then
		table.insert(steps, function()
			m.Source = src
		end)
	end
end
for _, w in wrong do
	warn("[ShipRework] " .. w)
end
print(("[ShipRework] %s: %d to do, %d already done, %d don't fit"):format(MODE, todo, there, #wrong))
if MODE ~= "check" then
	if #wrong > 0 then
		error("[ShipRework] nothing was changed", 0)
	end
	for _, step in steps do
		step()
	end
	if MODE == "undo" and keep then
		keep:Destroy()
	end
	print("[ShipRework] done: " .. MODE)
end
