-- Prints SeaConfig as JSON for the Python tools: luau config_json.luau (run from roblox/sea/tools)
local C = require("../src/shared/SeaConfig")
local function enc(v): string
	if type(v) == "table" then
		local o = {}
		if #v > 0 or next(v) == nil then
			for _, x in ipairs(v) do table.insert(o, enc(x)) end
			return "[" .. table.concat(o, ",") .. "]"
		end
		for k, x in pairs(v) do table.insert(o, string.format("%q:%s", k, enc(x))) end
		return "{" .. table.concat(o, ",") .. "}"
	end
	return if type(v) == "string" then string.format("%q", v) else tostring(v)
end
print(enc(C))
