-- args: t -> a line for each wreck: x y z, tilt about x, own turn, tilt about z
local t = tonumber((...))
local Whirl, Sea, SC = require("./ships/ShipWhirl"), require("./run/Sea"), require("./run/SeaConfig")
local C = require("./ships/ShipConfig")
Sea.setClock(0, 1) Sea.setRough(0.5, 0.5, 0, 1)
for i = 1, C.Whirl.Wrecks.Count do
	local x, z, _, no = Whirl.wreck(SC.Whirls.upper, i, t)
	local y = Sea.height(x, z, t)
	print(string.format("%f %f %f %f %f %f", x, y, z, (Sea.height(x, z + 9, t) - y) / 9, t * 0.11 + no, -(Sea.height(x + 9, z, t) - y) / 9 + 0.3 * math.sin(no)))
end
