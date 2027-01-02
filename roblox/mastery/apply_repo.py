"""Puts the patches of patches.py into the repo's own copies (skips what is already there)."""
import pathlib, sys
here = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(here))
from patches import PATCHES
for path, hunks in PATCHES:
    name = path.split(".")[-1]
    f = here.parent / {"AdminServer": "src/server/AdminServer.server.lua", "AdminClient": "src/client/AdminClient.client.lua"}.get(name, f"skills/{name}.lua")
    raw = f.read_bytes().decode("utf-8"); src = raw.replace("\r\n", "\n"); n = 0
    for a, r in hunks:
        if r in src: continue
        assert src.count(a) == 1, (path, src.count(a), a[:60])
        src = src.replace(a, r); n += 1
    f.write_bytes((src.replace("\n", "\r\n") if "\r\n" in raw else src).encode("utf-8"))
    print(f.name, n, "of", len(hunks), "applied")
