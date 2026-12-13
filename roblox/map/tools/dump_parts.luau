-- Debug helper: build the map and dump every part (class, position, axes, size, colour) as text,
-- for tools/render_preview.py.   lune run roblox/map/tools/dump_parts.luau out.txt
local roblox = require("@lune/roblox")
local fs = require("@lune/fs")
local process = require("@lune/process")
local B = require("../src/MapBuilder")
local D = require("../src/MapData")
local T = require("../src/MapTowns")
local Ci = require("../src/MapCities")
local game = roblox.Instance.new("DataModel")
local root, _, store = B.build(D, { env = { Instance = roblox.Instance, Vector3 = roblox.Vector3, CFrame = roblox.CFrame, Color3 = roblox.Color3, Enum = roblox.Enum, UDim2 = roblox.UDim2, Font = roblox.Font }, towns = T, cities = Ci, parent = game:GetService("Workspace") })
if store then store.Parent = root end
local out = {}
for _, p in ipairs(root:GetDescendants()) do
	if p:IsA("BasePart") and p.Transparency < 0.9 then
		local cf, s, c = p.CFrame, p.Size, p.Color
		local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
		local cls = p.ClassName
		if cls == "Part" and p.Shape == roblox.Enum.PartType.Cylinder then
			cls = "Cylinder"
		elseif cls == "Part" and p.Shape ~= roblox.Enum.PartType.Block then
			cls = "Round"
		end
		local f = p.Material == roblox.Enum.Material.Neon and 1 or 0
		table.insert(out, string.format("%s %s %.2f %.2f %.2f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.4f %.2f %.2f %.2f %d %d %d %d %.2f",
			cls, p.Name, cf.X, cf.Y, cf.Z, r.X, r.Y, r.Z, u.X, u.Y, u.Z, -l.X, -l.Y, -l.Z, s.X, s.Y, s.Z,
			math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5), f, p.Transparency))
	end
end
fs.writeFile(process.args[1] or "parts.txt", table.concat(out, "\n"))
print(#out)
