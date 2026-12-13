#!/usr/bin/env python3
"""Builds ../install/install_craft.lua from the sources in this folder (same as build.ps1)."""
import pathlib, re
d = pathlib.Path(__file__).resolve().parent
t = (d / "install-template.lua").read_text(encoding="utf-8")
names = re.search(r"\$names = (.+)", (d / "build.ps1").read_text()).group(1)
for n in re.findall(r"'(\w+)'", names):
    src = (d / f"{n}.lua").read_text(encoding="utf-8").lstrip("﻿")
    if "]==========]" in src:
        raise SystemExit(f"{n} contains the long-string closer")
    t = t.replace(f"__{n}__", src)
m = re.search(r"__[A-Z][A-Za-z]+__", t)
if m:
    raise SystemExit(f"unreplaced placeholder {m.group(0)}")
out = d.parent / "install" / "install_craft.lua"
out.write_text(t, encoding="utf-8", newline="\n")
print(f"built install_craft.lua ({len(t)} chars)")
