"""Step 3-13, small, after 3-10 (3-12 not needed): whoever stands at a landing of the underground sea stays there, however they came down. Two scripts of other threads, patches only. Usage: python3 rework/build_down.py <scripts> <out> [<where the finished scripts go>]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
t = open(HERE + "/build_harbours.py", encoding="utf-8").read()
def sub(a, b):
    global t
    assert a in t, a; t = t.replace(a, b)
i, j = t.index("BASE ="), t.index("# lines that are not in these sources")
t = t[:i] + 'BASE = ""; NEW = []; LIST = []\nR, S, SS = "ReplicatedStorage.", "ReplicatedStorage.Ships.", "ServerScriptService."\n' + t[j:]
RAW = {
    "ServerScriptService.BelowServer": [
        ("local function put(player: Player, char: Model, at: CFrame)\n", """-- The landing somebody without the mark stands at. A body that fell through the ground above never gets this deep: it is taken at Below.FallAt.
local LANDED = 1500 -- studs from a landing
local function landed(at: Vector3): string?
	for _, place in Below.Islands do
		if (place.arrive - at).Magnitude < LANDED then return place.name end
	end
	return nil
end

local function put(player: Player, char: Model, at: CFrame)
"""),
        ("""				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
""", """				put(player, char, CFrame.lookAt(place.arrive + Vector3.new(0, 5, 0), Vector3.new(place.look.X, place.arrive.Y + 5, place.look.Z)))
				char:SetAttribute("Below", name) -- again: near a mine the watch above ground takes it off while the island loads
"""),
        ("""			local name = char:GetAttribute("Below")
			if not name then""", """			local name = char:GetAttribute("Below") or landed(root.Position)
			if name and not char:GetAttribute("Below") then
				char:SetAttribute("Below", name) -- brought down some other way: they woke at Hearthholm, and their ship was called there
			elseif not name then"""),
    ],
    "ServerScriptService.FallRescue": [
        ("local PLACES = require(", 'local Below = require(ReplicatedStorage:WaitForChild("Below")) :: any\nlocal PLACES = require('),
        ("	local last = w.spots[#w.spots]\n	local stands", """	local newest = w.spots[#w.spots]
	if newest and (newest.Y > Below.FallAt) ~= (root.Position.Y > Below.FallAt) then
		table.clear(w.spots) -- down to the underground sea or up again: a slip there must not end on the other side of the ground
	end
	local last = w.spots[#w.spots]
	local stands"""),
    ],
}
i, j = t.index("RAW = {"), t.index("read = lambda p"); t = t[:i] + "RAW = " + repr(RAW) + "\n" + t[j:]
sub("a ship at every harbour and landing, above and below,", "whoever stands at a landing below stays there,")
sub("After 3-09. The undo of 3-09 needs this one's undo first.", "Any time after 3-10; its undo any time too."); sub("build_harbours.py: do not", "build_down.py: do not")
sub(" and takes the new modules out", ""); sub("ShipHarboursBackup", "ShipDownBackup"); sub("[ShipHarbours]", "[ShipDown]")
for a, b in (("3-10a_install_ship_harbours", "3-13a_install_ship_down"), ("3-10b_install_ship_harbours", "3-13b_install_ship_down"), ("undo_ship_harbours", "undo_ship_down")): sub(a, b)
exec(compile(t, __file__, "exec"))
