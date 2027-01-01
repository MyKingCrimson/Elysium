#!/usr/bin/env node
// run.py for machines without Python: node run.cjs RUNTIME SRC_ROOT SCRIPT.luau [args...] > out
// RUNTIME is a `luau` binary or a `lune` one (its name says which). Covers the scenes that need no --warm.
const fs = require("fs"), path = require("path"), os = require("os"), cp = require("child_process");
const here = __dirname, [rt, rootArg, script, ...args] = process.argv.slice(2);
const root = path.resolve(rootArg), has = p => fs.existsSync(path.join(root, p));
const mods = {};
for (const n of ["AnimConfig", "Kinematics", "Clips", "Tech", "SheetPoses", "Movesets", "Reactions", "LowStances", "WeaponModels", "OrientationAudit"]) mods[n] = `combat/${n}.lua`;
for (const n of ["WeaponAnims", "WeaponData", "Locomotion", "HitReactions", "CharacterLayers", "FightingStyles"]) mods[n] = `src/shared/${n}.lua`;
for (const n of ["Footwork", "DeckLegs", "WaterEdge", "DeckStand", "RigClimb", "BoardLeap", "MoveBank"]) if (has(`src/shared/${n}.lua`)) mods[n] = `src/shared/${n}.lua`;
if (has("parkour/TravelCam.lua")) mods.TravelCam = "parkour/TravelCam.lua";
if (has("parkour/Parkour.lua")) mods.Parkour = "parkour/Parkour.lua";
for (const n of ["HitboxData", "Hitbox", "Motion"]) if (has(`combat/${n}.lua`)) mods[n] = `combat/${n}.lua`;
if (has("stable/RidingAnim.lua")) for (const n of ["RidingAnim", "RideStyles", "HorseGait", "HorseData"]) mods[n] = `stable/${n}.lua`;
const name = path.basename(script);
if (has("combat/StancePoses.lua") && name !== "stances.luau") mods.StancePoses = "combat/StancePoses.lua";
const ls = (d, f) => has(d) ? fs.readdirSync(path.join(root, d)).filter(x => x.endsWith(".lua")).sort().map(x => f(x.slice(0, -4))) : [];
if (has("combat/clipbank")) {
  mods.ClipBank = null;
  ls("combat/clipbank", s => mods["ClipBank." + s] = `combat/clipbank/${s}.lua`);
  for (const g of ["adept", "master"]) ls(`combat/clipbank/${g}`, s => mods["ClipBank." + s + g[0].toUpperCase() + g.slice(1)] = `combat/clipbank/${g}/${s}.lua`);
}
if (has("combat/weaponstyles")) { mods.WeaponStyles = null; ls("combat/weaponstyles", s => mods["WeaponStyles." + s] = `combat/weaponstyles/${s}.lua`); }
const kids = ls("combat/movesets", s => (mods[s] = `combat/movesets/${s}.lua`, s));
const read = p => fs.readFileSync(p, "utf8").replace(/^\uFEFF/, "");
let s = read(path.join(here, "shim.luau"));
for (const [n, p] of Object.entries(mods)) {
  if (p === null) { s += `\nMODS["${n}"] = function() return true end\n`; continue; }
  if (!has(p)) continue;
  s += `\nMODS["${n}"] = function(script)\n${read(path.join(root, p))}\nend\n`;
}
s += "\nCHILDREN.Movesets = {" + kids.map(k => `"${k}"`).join(",") + "}\n";
s += "\nARGS = {" + args.map(a => JSON.stringify(a)).join(",") + "}\n";
if (name === "audit.luau" || name === "animate.luau") s += read(path.join(here, "score.luau"));
if (fs.existsSync(path.join(here, "body.luau"))) s += read(path.join(here, "body.luau"));
if (name === "fights.luau") s += "\n" + read(path.join(here, "choreo.luau"));
if (name === "moves_author.luau") s += "\n" + read(path.join(here, "moveplan.luau"));
s += "\n" + read(fs.existsSync(script) ? script : path.join(here, script));
const lune = /lune/i.test(path.basename(rt));
const tmp = path.join(os.tmpdir(), `animlab-${process.pid}.luau`);
fs.writeFileSync(tmp, lune ? "--!nocheck\n--!optimize 2\n--!native\n" + s.replace(/^--!.*$/gm, "") : s);
const r = cp.spawnSync(rt, lune ? ["run", tmp] : ["-O2", "--codegen", tmp], { stdio: "inherit" });
fs.unlinkSync(tmp);
process.exit(r.status === null ? 1 : r.status);
