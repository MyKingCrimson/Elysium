// What the game will show between the exported poses: it blends wind-up, hit and
// follow-through angle by angle (Clips.lerpPose), so this does the same and looks at
// the weapon on the way.   node export.js && node gamecheck.js
// (The game then lays its own edge, thrust-line, floor and left-hand solvers on top.)
const fs = require("fs"), path = require("path"), Core = require("./core.js"), W = require("./weapons.js");
const keys = JSON.parse(fs.readFileSync(path.join(__dirname, "out/keys.json"), "utf8"));
const lerp = (a, b, t) => { const o = { free: true }; for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) { const u = a[k] || [0, 0, 0], v = b[k] || [0, 0, 0]; if (Array.isArray(u)) o[k] = u.map((x, i) => x + (v[i] - x) * t); } return o; };
const D = 180 / Math.PI, out = [];
for (const r of keys) {
	const sh = W.sheets.find(s => s.id === r.sheet), w = sh.weapon;
	if (w.kind === "fist") continue;
	let through = 0, at = "", back = 0, swing = 0, prevUp = null;
	for (const [a, b, name] of [[r.wind, r.hit, "wind>hit"], [r.hit, r.follow, "hit>follow"]]) for (let i = 0; i <= 8; i++) {
		const parts = Core.solve(lerp(a, b, i / 8), w), hits = W._dbg.inBody(parts, r.hand, w);
		if (hits > through) { through = hits; at = name + " " + i + "/8"; }
		const up = Core.weaponAt(parts, r.hand, w, 0).up;
		if (prevUp) swing = Math.max(swing, Math.acos(Math.max(-1, Math.min(1, up[0] * prevUp[0] + up[1] * prevUp[1] + up[2] * prevUp[2]))) * D);
		prevUp = up;
		if (name === "wind>hit" && r.thrust && i >= 4) back = Math.max(back, Math.acos(Math.max(-1, Math.min(1, -up[2]))) * D); // off the line late in a thrust
	}
	if (through > 1) out.push([through * 10, `${r.sheet} / ${r.title}: weapon inside the body on ${through} of 13 points (${at})`]);
	if (back > 40) out.push([back, `${r.sheet} / ${r.title}: the point is ${back.toFixed(0)} degrees off the line in the second half of the thrust`]);
	if (swing > 75) out.push([swing, `${r.sheet} / ${r.title}: the weapon turns ${swing.toFixed(0)} degrees in one eighth of a blend`]);
}
out.sort((a, b) => b[0] - a[0]);
console.log("game blend findings:", out.length);
for (const o of out) console.log(" ", o[1]);
