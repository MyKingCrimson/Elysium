-- At the River of Wine's mouth by day: does the sea's surface run clean there, and what does a frame of it cost (compare only)?
local P = require("./player")
local E, w = P.E, P.E.world
local V3 = E.lib.Vector3
P.start()
local cost, calls, held = {}, {}, {}
E.run(function()
	local S = E.require(w:GetService("ReplicatedStorage").SeaSurface)
	for name, f in S do if type(f) == "function" and name ~= "new" then
		S[name] = function(...) local a = os.clock() local r = table.pack(f(...)) cost[name] = (cost[name] or 0) + os.clock() - a calls[name] = (calls[name] or 0) + 1 return table.unpack(r, 1, r.n) end
	end end
end, P.client)
for _, at in { { -9620, 16, 80 }, { -9960, 26, 120 }, { -9300, 16, 500 } } do
	P.go(V3.new(at[1], at[2], at[3])) E.play(3)
	cost, calls = {}, {} E.play(1.5)
	local r = P.root() print("AT", r and r.Position)
	for k, v in cost do print(("COST %-10s %7.3f ms a call, %d calls"):format(k, v / calls[k] * 1000, calls[k])) end
end
E.report()
