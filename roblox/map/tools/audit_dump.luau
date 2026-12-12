-- Audit helper: build the map and dump every BasePart (path, class, shape, CFrame axes, size,
-- collide/anchor/transparency, material) as tab-separated text for an offline scale/bug check.
--   lune run roblox/map/tools/audit_dump.luau parts.tsv
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local B = require("../src/MapBuilder")
local D = require("../src/MapData")
local T = require("../src/MapTowns")
local Ci = require("../src/MapCities")
local game = roblox.Instance.new("DataModel")
local root, stats, store = B.build(D, { env = { Instance = roblox.Instance, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, Font = roblox.Font }, towns = T, cities = Ci, parent = game:GetService("Workspace"), lighting = game:GetService("Lighting"), workspace = game:GetService("Workspace") })
local out = {}
local function walk(inst, path, scope)
	for _, c in ipairs(inst:GetChildren()) do
		local p = path .. "/" .. c.Name
		if c:IsA("BasePart") then
			local cf, s = c.CFrame, c.Size
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local shape = c.ClassName == "Part" and tostring(c.Shape):match("%.(%w+)$") or c.ClassName
			table.insert(out, table.concat({ scope, p, shape,
				string.format("%.2f\t%.2f\t%.2f", cf.X, cf.Y, cf.Z),
				string.format("%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f", r.X, r.Y, r.Z, u.X, u.Y, u.Z, -l.X, -l.Y, -l.Z),
				string.format("%.3f\t%.3f\t%.3f", s.X, s.Y, s.Z),
				c.CanCollide and "1" or "0", c.Anchored and "1" or "0", string.format("%.2f", c.Transparency),
				tostring(c.Material):match("%.(%w+)$") or "?", tostring(c:GetAttribute("Kind") or "") }, "\t"))
		end
		walk(c, p, scope)
	end
end
walk(root, "", "world")
if store then walk(store, "", "city") end
fs.writeFile(process.args[1] or "parts.tsv", table.concat(out, "\n"))
print(#out, stats.parts)
