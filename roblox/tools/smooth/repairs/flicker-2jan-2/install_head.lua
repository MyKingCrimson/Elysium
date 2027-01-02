local MODE = "check" -- "check" changes nothing; "install"; "undo" takes exactly these places out again
-- Elysium: things that flashed in and out, second part. Built by roblox/tools/smooth/repairs/flicker-2jan-2/build_install.py. Edit mode, playtest file, after steps 1-26 and 4-33.
-- The eye gets used to light without jumps, rivers and painted land come in softly, walls are painted as they arrive, trees change more slowly, the water round a ship stays when the sea skips a beat. No uploads, nothing looks plainer.
if game:GetService("RunService"):IsRunning() then return "stopped, end Play first" end
local PLACES = {
--PLACES--
}
local function find(path: string): any
	local node: any = game
	for part in string.gmatch(path, "[^%.]+") do
		node = node and (if node == game then game:GetService(part :: any) else node:FindFirstChild(part))
	end
	return node
end
local function count(text: string, what: string): number
	local n, at = 0, 1
	while true do
		local a, b = string.find(text, what, at, true)
		if not a then return n end
		n, at = n + 1, (b :: number) + 1
	end
end
local function swap(text: string, a: string, b: string): string
	local from, to = string.find(text, a, 1, true)
	return string.sub(text, 1, (from :: number) - 1) .. b .. string.sub(text, (to :: number) + 1)
end
local text: { [string]: string }, order, todo, done, wrong, absent = {}, {}, 0, 0, {}, {}
local from, to, step = 1, #PLACES, 1
if MODE == "undo" then from, to, step = #PLACES, 1, -1 end
for i = from, to, step do
	local path, old, new = PLACES[i][1], PLACES[i][2], PLACES[i][3]
	local script = find(path)
	if not script then absent[path] = true continue end -- a part of the game that is not in this file (the whale oil, say)
	if not text[path] then text[path] = script.Source table.insert(order, path) end
	if MODE == "undo" then old, new = new, old end
	local has, is = count(text[path], new), count(text[path], old)
	local inside = string.find(new, old, 1, true) ~= nil -- the new text may hold the old one, and the other way round
	local already = if inside then has == 1 else has == 1 and is == 0
	if MODE == "undo" and is == 0 then already = true elseif MODE == "undo" then already = false end
	if already then
		done += 1
	elseif is == 1 then
		text[path] = swap(text[path], old, new)
		todo += 1
	else
		table.insert(wrong, path .. ", place " .. i .. " (found " .. is .. " times)")
	end
end
local names = {}
for path in absent do table.insert(names, path) end
local say = ("%s: %d places to change, %d already done, %d don't fit%s"):format(MODE, todo, done, #wrong, if #names > 0 then ", not in this file: " .. table.concat(names, ", ") else "")
if #wrong > 0 then return say .. "\nDOES NOT FIT, nothing was changed:\n" .. table.concat(wrong, "\n") end
if MODE ~= "install" and MODE ~= "undo" then return say .. "\neverything fits, nothing was changed" end
for _, path in order do
	local script = find(path)
	if script.Source ~= text[path] then script.Source = text[path] end
end
for _, path in order do
	if find(path).Source ~= text[path] then return say .. "\nSTOPPED: " .. path .. " does not read back" end
end
return say .. "\n" .. (if MODE == "undo" then "taken out" else "installed") .. " and read back"
