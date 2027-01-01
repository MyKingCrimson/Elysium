"""python3 test_rest.py REST_PACK   The sizes of the files of "to rest" against AmariaRestMotion.Stages: the two are written down in two places."""
import json, pathlib, re, sys
text = (pathlib.Path(__file__).resolve().parents[2] / "src/shared/AmariaRestMotion.lua").read_text()
for stage, line in enumerate([l for l in text.split("\n") if l.startswith("	{ long")], 1):
    long = float(re.search(r"long = ([\d.]+)", line)[1]); sleeper = re.search(r"sleeper = \{ long = ([\d.]+)", line); M = json.load(open(f"{sys.argv[1]}/Rest_{stage}.json"))["meshes"]
    for name, m in M.items():
        want = long if m["shape"] in ("", "Strip") else float(sleeper[1]) if m["shape"] == "Sleep" else None
        if want: got = m["size"][1 if m["shape"] == "" else 2]; assert .98 < got / want < 1.14, (name, got, want)
    print("stage", stage, "fits")
