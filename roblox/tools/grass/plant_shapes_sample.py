"""Cuts a handful of the Elven Wood's shapes out of the model lists for test_plant_layer.py: names, sizes, middles, triangles."""
import json, pathlib, sys
D = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "/mnt/project-files/world-surfaces/woods-v2/elven-shapes")
WANT = {"StarFlower1", "StarFlower2", "LilacFlower1", "LilacFlower2", "PaleCap1", "PaleCap2", "LanternFruit", "FlowerVineHang1", "FlowerVineHang2", "FlowerVineWrap1"}
far = json.loads((D / "far/list.json").read_text())
if __name__ == "__main__":
    print(sorted(far["shapes"]))
    rows = [[p["name"], *p["size"], *far["near_middle"][p["name"]], p["triangles"]] for p in json.loads((D / "list.json").read_text()) if p["shape"] in WANT]
    rows += [[p["name"], *p["size"], *p["middle"], p["triangles"]] for p in far["parts"] if p["shape"] in WANT]
    (pathlib.Path(__file__).parent / "plant_shapes_sample.json").write_text("[\n" + ",\n".join(json.dumps(r) for r in rows) + "\n]\n")
    print(len(rows), sorted({r[0].split("_")[0] for r in rows}))
