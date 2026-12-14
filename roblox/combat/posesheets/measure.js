// Thrust straightness: how far the weapon leaves its line during each thrust.   node measure.js
// Reads out/sheets.json. For each thrust row: the line is the weapon's axis at contact;
// reports that line's pitch and yaw, and over the strike and contact frames the worst
// angle off the line and the worst sideways drift of the hand from it.
const fs = require("fs"), path = require("path");
const Core = require("./core.js");
const sheets = JSON.parse(fs.readFileSync(path.join(__dirname, "out/sheets.json"), "utf8"));
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
const len = a => Math.hypot(a[0], a[1], a[2]), deg = r => r * 180 / Math.PI;
let worstA = 0, worstD = 0;
for (const s of sheets) for (const r of s.rows) {
	if (r.kind !== "thrust" || !r.f) continue;
	const hand = r.hand || "R";
	const at = fr => { const f = r.frames[fr], p = Core.solve(f.pose, s.weapon), w = Core.weaponAt(p, hand, s.weapon, 0); return { g: [w.g.p[0], w.g.p[1], w.g.p[2] - f.step], up: w.up }; };
	const [a, b] = r.f, c = at(a);
	let ang = 0, drift = 0;
	const snap = Math.min(4, Math.max(2, Math.round(a * 0.3)));
	for (let fr = a - snap; fr < a + b; fr++) {
		const x = at(fr);
		ang = Math.max(ang, deg(Math.acos(Math.min(1, dot(x.up, c.up)))));
		const d = sub(x.g, c.g), along = dot(d, c.up);
		drift = Math.max(drift, len(sub(d, c.up.map(v => v * along))));
	}
	worstA = Math.max(worstA, ang); worstD = Math.max(worstD, drift);
	console.log((s.id + " / " + r.title).padEnd(52), "pitch", deg(Math.asin(c.up[1])).toFixed(0).padStart(4), "yaw", deg(Math.atan2(c.up[0], -c.up[2])).toFixed(0).padStart(4), "| off line", ang.toFixed(0).padStart(3) + "°", "hand drift", drift.toFixed(2));
}
console.log("worst angle", worstA.toFixed(1), "worst drift", worstD.toFixed(2));
