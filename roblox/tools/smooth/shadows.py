#!/usr/bin/env python3
"""python3 shadows.py LUAU_AST FILE... : a local that hides another of the same name, and is then asked for a field only the hidden one has.
In the wheel of the ships `local held = Enum...` hid the table `held = { left, right }`; `held.right` then failed in Studio at every key. Text checks and a dry run don't see it: both names exist.
FIX = the inner one is an enum item, a number, a text, a yes or no, or a function: it can't have that field. LOOK = the hidden one alone is ever given that field; read and decide."""
import collections, json, re, subprocess, sys
PLAIN = {"AstExprConstantNumber": "a number", "AstExprConstantString": "a text", "AstExprConstantBool": "yes or no", "AstExprInterpString": "a text", "AstExprFunction": "a function"}
def value(e):
    """what an expression surely is, or None"""
    if not isinstance(e, dict): return None
    t = e.get("type")
    if t in PLAIN: return PLAIN[t]
    if t == "AstExprTable": return "a table"
    if t in ("AstExprGroup", "AstExprTypeAssertion"): return value(e["expr"])
    if t == "AstExprIfElse": return value(e.get("trueExpr")) or value(e.get("falseExpr"))
    if t == "AstExprIndexName" and e["expr"].get("type") == "AstExprIndexName" and e["expr"]["expr"].get("global") == "Enum": return "an enum item"
    if t == "AstExprUnary" : return {"Not": "yes or no", "Len": "a number"}.get(e["op"])
    if t == "AstExprBinary" and e["op"] in ("Concat",): return "a text"
    if t == "AstExprBinary" and e["op"].startswith("Compare"): return "yes or no"
    return None
ENUM = {"Name", "Value", "EnumType"}
bad = looks = files = 0
for f in sys.argv[2:]:
    r = subprocess.run([sys.argv[1], f], capture_output=True, text=True, errors="replace")
    try: root = json.loads(r.stdout)["root"]
    except (ValueError, KeyError): print(f"{f}: can't be read"); bad += 1; continue
    files += 1
    decl = {}  # place -> { name, init, hides, asked: { field: line }, given }
    def key(l): return l["name"] + "@" + l["location"]
    def new(l, init, env):
        d = decl[key(l)] = dict(name=l["name"], at=l["location"], init=init, hides=env.get(l["name"]), asked={}, given=set())
        v = init
        while isinstance(v, dict) and v.get("type") in ("AstExprGroup", "AstExprTypeAssertion"): v = v["expr"]
        if isinstance(v, dict) and v.get("type") == "AstExprTable":
            for i in v["items"]:
                if i.get("kind") == "record": d["given"].add(i["key"].get("value"))
        env[l["name"]] = key(l)
    def walk(n, env):
        if isinstance(n, list):
            for x in n: walk(x, env)
            return
        if not isinstance(n, dict): return
        t = n.get("type")
        if t == "AstStatBlock":
            inner = dict(env)
            for s in n["body"]: walk(s, inner)
            n["_env"] = inner
            return
        if t == "AstStatLocal":
            walk(n["values"], env)
            for i, l in enumerate(n["vars"]): new(l, n["values"][i] if i < len(n["values"]) else None, env)
            return
        if t == "AstStatLocalFunction":
            new(n["name"], n["func"], env); walk(n["func"], env); return
        if t == "AstExprFunction":
            inner = dict(env)
            if n.get("self"): new(n["self"], None, inner)
            for a in n["args"]: new(a, None, inner)
            walk(n["body"], inner); return
        if t == "AstStatFor":
            for k in ("from", "to", "step"): walk(n.get(k), env)
            inner = dict(env); new(n["var"], {"type": "AstExprConstantNumber"}, inner); walk(n["body"], inner); return
        if t == "AstStatForIn":
            walk(n["values"], env); inner = dict(env)
            for v in n["vars"]: new(v, None, inner)
            walk(n["body"], inner); return
        if t == "AstStatRepeat":
            walk(n["body"], env); walk(n["condition"], n["body"].get("_env", env)); return
        if t == "AstStatAssign":
            for v in n["vars"]:
                if v.get("type") == "AstExprIndexName" and v["expr"].get("type") == "AstExprLocal":
                    d = decl.get(key(v["expr"]["local"]))
                    if d: d["given"].add(v["index"])
        if t == "AstExprIndexName" and n["expr"].get("type") == "AstExprLocal":
            d = decl.get(key(n["expr"]["local"]))
            if d: d["asked"].setdefault(n["index"], n["location"])
        for k, v in n.items():
            if k != "_env" and isinstance(v, (dict, list)): walk(v, env)
    walk(root, {})
    short = f.split("/")[-1]
    for d in decl.values():
        line = int(d["at"].split(",")[0]) + 1; what = value(d["init"])
        o, outer = d["hides"], []
        while o: outer.append(decl[o]); o = decl[o]["hides"]
        for field, at in d["asked"].items():
            l = int(at.split(",")[0]) + 1
            if what and what not in ("a table", "a text") and not (what == "an enum item" and field in ENUM) and field not in d["given"]:
                bad += 1; print(f"FIX {short}:{l}: {d['name']}.{field}, but {d['name']} of line {line} is {what}" + (f" and hides the one of line {int(outer[0]['at'].split(',')[0]) + 1}" if outer else ""))
            elif outer and field in outer[0]["given"] and field not in d["given"] and what == "a table":
                looks += 1; print(f"LOOK {short}:{l}: {d['name']}.{field} is asked of the one of line {line}, only the hidden one of line {int(outer[0]['at'].split(',')[0]) + 1} has it")
print(f"shadows: {files} files, {bad} to fix, {looks} to look at")
