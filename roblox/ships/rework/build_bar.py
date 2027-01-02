"""Step 3-11, small, on top of 3-10: at a harbour with a sand bar the book says when the bay opens. Patches only. Usage: python3 rework/build_bar.py <scripts after 3-10> <out> [<where the finished scripts go>]"""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
t = open(HERE + "/build_harbours.py", encoding="utf-8").read()
def sub(a, b):
    global t
    assert a in t, a; t = t.replace(a, b)
i, j = t.index("BASE ="), t.index("# lines that are not in these sources")
t = t[:i] + 'BASE = "c5d8a7c6"; NEW = []\nR, S, SS = "ReplicatedStorage.", "ReplicatedStorage.Ships.", "ServerScriptService."\nLIST = [S + "HarbourBerths", S + "CompanyData", SS + "CompanyService"]\n' + t[j:]
i, j = t.index("RAW = {"), t.index("read = lambda p"); t = t[:i] + "RAW = {}\n" + t[j:]
sub("a ship at every harbour and landing, above and below,", "the ship's book says when Hearthholm's bay opens,")
sub("After 3-09. The undo of 3-09 needs", "After 3-10. The undo of 3-10 needs"); sub("build_harbours.py: do not", "build_bar.py: do not")
sub(" and takes the new modules out", ""); sub("ShipHarboursBackup", "ShipBarBackup"); sub("[ShipHarbours]", "[ShipBar]")
for a, b in (("3-10a_install_ship_harbours", "3-11a_install_ship_bar"), ("3-10b_install_ship_harbours", "3-11b_install_ship_bar"), ("undo_ship_harbours", "undo_ship_bar")): sub(a, b)
exec(compile(t, __file__, "exec"))
