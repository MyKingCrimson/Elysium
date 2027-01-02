"""Step 3-12, small, on top of 3-10, with or without 3-11: a first boat, raising and repairs at every landing, and a ship left on the other sea comes when called. Patches only. Usage: python3 rework/build_landings.py <scripts after 3-10 or 3-11> <out> [<where the finished scripts go>]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
t = open(HERE + "/build_harbours.py", encoding="utf-8").read()
def sub(a, b):
    global t
    assert a in t, a; t = t.replace(a, b)
i, j = t.index("BASE ="), t.index("# lines that are not in these sources")
t = t[:i] + 'BASE = "7d9e17a2"; NEW = []\nR, S, SS = "ReplicatedStorage.", "ReplicatedStorage.Ships.", "ServerScriptService."\nLIST = [S + "Company", S + "CompanyData", S + "CompanyClient", SS + "CompanyService"]\n' + t[j:]
i, j = t.index("RAW = {"), t.index("read = lambda p"); t = t[:i] + "RAW = {}\n" + t[j:]
sub("a ship at every harbour and landing, above and below,", "a boat to be had at every landing,")
sub("After 3-09. The undo of 3-09 needs", "After 3-10 (and after 3-11, if that goes in). The undo of 3-10 and 3-11 needs"); sub("build_harbours.py: do not", "build_landings.py: do not")
sub(" and takes the new modules out", ""); sub("ShipHarboursBackup", "ShipLandingsBackup"); sub("[ShipHarbours]", "[ShipLandings]")
for a, b in (("3-10a_install_ship_harbours", "3-12a_install_ship_landings"), ("3-10b_install_ship_harbours", "3-12b_install_ship_landings"), ("undo_ship_harbours", "undo_ship_landings")): sub(a, b)
exec(compile(t, __file__, "exec"))
