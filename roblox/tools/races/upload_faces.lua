-- Elysium races: uploads one batch of face pictures (faces-<n>.bin, made by tools/races/pack_faces.py).
-- Run from the command bar in Edit mode, ONE batch per run, and look for a moderation notice before the next one.
-- It stops at the first refused picture. Ids go to ServerStorage.RaceFaceIds, where install_races.lua reads them;
-- pictures that have an id there are skipped, so a batch can be run again.
local AS = game:GetService("AssetService")
local store = game:GetService("ServerStorage"):FindFirstChild("RaceFaceIds") or Instance.new("StringValue")
store.Name = "RaceFaceIds"
store.Parent = game:GetService("ServerStorage")

local WAIT, TRIES = 20, 6 -- seconds and tries when Studio says there were too many uploads this minute

local function say(text)
	store:SetAttribute("Status", text)
	print("[RaceFaces] " .. text)
end

-- reads one picture at a position in the file: its name, size, pixels, and where the next one starts
local function read(data, at)
	local length = buffer.readu8(data, at)
	local name = buffer.readstring(data, at + 1, length)
	at += 1 + length
	local w, h, runs = buffer.readu16(data, at), buffer.readu16(data, at + 2), buffer.readu32(data, at + 4)
	at += 8
	local pixels, to = buffer.create(w * h * 4), 0
	for _ = 1, runs do
		local bytes, color = buffer.readu16(data, at) * 4, buffer.readu32(data, at + 2)
		at += 6
		local done = math.min(bytes, 64)
		for i = 0, done - 4, 4 do buffer.writeu32(pixels, to + i, color) end
		while done < bytes do -- long runs: copy what is there, twice as much each time
			local more = math.min(done, bytes - done)
			buffer.copy(pixels, to + done, pixels, to, more)
			done += more
		end
		to += bytes
	end
	assert(to == w * h * 4, name .. " is damaged")
	return name, w, h, pixels, at
end

-- Only "slow down" is tried again. ("rate" alone would also match "moderated", which must never be sent twice.)
local function tooFast(why)
	for _, sign in ipairs({ "too many", "ratelimit", "rate limit", "429" }) do
		if string.find(why, sign, 1, true) then return true end
	end
	return false
end

local function upload(w, h, pixels, label)
	local image = AS:CreateEditableImage({ Size = Vector2.new(w, h) })
	image:WritePixelsBuffer(Vector2.zero, Vector2.new(w, h), pixels)
	local id, why
	for _ = 1, TRIES do
		local ok, result, asset = pcall(AS.CreateAssetAsync, AS, image, Enum.AssetType.Image, { Name = label, Description = "Elysium face drawing" })
		if ok and result == Enum.CreateAssetResult.Success then id = asset break end
		why = tostring(result)
		if not tooFast(string.lower(why)) then break end
		task.wait(WAIT)
	end
	image:Destroy()
	return id, why
end

local file = game:GetService("StudioService"):PromptImportFile({ "bin" })
if not file then return say("no file picked") end
local data = buffer.fromstring(file:GetBinaryContents())
assert(buffer.readstring(data, 0, 8) == "ELYFACE1", "not a face batch")
local count, at, added = buffer.readu32(data, 8), 12, 0
for i = 1, count do
	local name, w, h, pixels, after = read(data, at)
	at = after
	if not string.find(store.Value, '["' .. name .. '"]', 1, true) then
		local id, why = upload(w, h, pixels, ("Elysium face %s %d"):format(string.match(file.Name, "%d+") or "", i))
		if not id then return say(("STOPPED at %s, picture %d of %d (%s): %s"):format(file.Name, i, count, name, tostring(why))) end
		store.Value ..= ('["%s"] = %d\n'):format(name, id)
		added += 1
	end
	if i % 5 == 0 then say(("%s: %d of %d"):format(file.Name, i, count)) end
	task.wait()
end
local _, total = string.gsub(store.Value, "\n", "")
say(("%s done: %d new, %d ids in total"):format(file.Name, added, total))
