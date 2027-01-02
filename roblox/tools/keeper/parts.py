"""load(path): a creature's JSON from the models work with everything the motion needs written onto the piece it belongs to:
eye / most / looks and light / rise (EyeCluster), shut (studs a fold slides when nobody is under it), axis / open / at (a half of the shell: it turns about the line through `at`, or through its pivot)."""
import json

KEYS = ("parent", "pivot", "centre", "along", "hinge", "eye", "most", "looks", "light", "rise", "shut", "axis", "open", "at")

# The way the shell opens, as passed by the critic on Dec 24: about upright axes, the halves lie along the shoulders. It counts instead of the model's own.
HALVES = {"HalfRight": dict(axis=[0, 1, 0], open=88, at=[-0.75, 3, -0.46]), "HalfLeft": dict(axis=[0, -1, 0], open=88, at=[0.75, 3, -0.46])}

def load(path):
    rig = json.load(open(path))
    if "parts" not in rig: rig = {"parts": rig}
    parts, head = rig["parts"], rig.get("head", {})
    for n, e in (rig.get("eyes") or head.get("eyes") or {}).items():
        for joint, most in zip(e["joints"], e["most"]): parts[joint].update(eye=int(n), most=most, looks=e["looks"])
        parts[e["light"]].update(light=int(n), rise=e["lightRise"])
    for name, f in head.get("foldsShut", {}).items(): parts[name]["shut"] = f["slide"]  # its turn is under 0.1 degrees
    for name in head.get("halves", {}): parts[name].update(HALVES[name])
    return rig

def keep(part): return {k: part[k] for k in KEYS if part.get(k) is not None}

def lua(v):
    if not isinstance(v, (list, dict)): return json.dumps(v)
    return "{" + ",".join((f'["{k}"]=' if isinstance(v, dict) else "") + lua(x) for k, x in (v.items() if isinstance(v, dict) else enumerate(v))) + "}"

def skin(path):
    """All near meshes of a GEO.json as one: v, sw, si, i, bones."""
    out, bones = dict(v=[], sw=[], si=[], i=[]), []
    for name, g in json.load(open(path)).items():
        if name.endswith(("Mid", "Far")): continue
        at = len(out["v"]) // 3
        for b in g["bones"]:
            if b not in bones: bones.append(b)
        out["v"] += g["v"]; out["sw"] += g["sw"]; out["i"] += [at + k for k in g["i"]]
        out["si"] += [bones.index(g["bones"][k]) for k in g["si"]]
    return {**out, "bones": bones}
