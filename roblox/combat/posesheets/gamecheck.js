// What the game will show between the exported poses: it blends wind-up, hit and
// follow-through angle by angle (Clips.lerpPose), so this does the same and looks at
// the weapon on the way.   node export.js && node gamecheck.js
// (The game then lays its own edge, thrust-line, floor and left-hand solvers on top.)
const fs = require("fs"), path = require("path"), Core = require("./core.js"), W = require("./weapons.js");
const keys = JSON.parse(fs.readFileSync(path.join(__dirname, "out/keys.json"), "utf8"));
const lerp = (a, b, t) => { const o = { free: true }; for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) { const u = a[k] || [0, 0, 0], v = b[k] || [0, 0, 0]; if (Array.isArray(u)) o[k] = u.map((x, i) => x + (v[i] - x) * t); } return o; };
const D = 180 / Math.PI, out = [], thrusts = [];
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
	// The game aims a thrusting weapon along the path its hand travels from the wind-up
	// pose to the hit pose (Clips solveThrust), whatever the poses say. So that path is
	// the thrust: it must be the way the weapon already points, and it must not climb.
	if (r.thrust) {
		const world = (pose, step) => { const parts = Core.solve(Object.assign({ free: true }, pose), w), g = Core.groundOf(parts), wa = Core.weaponAt(parts, r.hand, w, 0), h = parts[r.hand + "W"].p; return { h: [h[0], h[1] - g, h[2] - step], up: wa.up }; };
		const a = world(r.wind, 0), b = world(r.hit, r.move || 0), c = world(r.follow, r.move || 0);
		const d = [b.h[0] - a.h[0], b.h[1] - a.h[1], b.h[2] - a.h[2]], L = Math.hypot(d[0], d[1], d[2]) || 1, u = d.map(x => x / L);
		const ang = v => Math.acos(Math.max(-1, Math.min(1, v[0] * u[0] + v[1] * u[1] + v[2] * u[2]))) * D;
		const pitch = Math.asin(u[1]) * D, side = Math.atan2(-u[0], -u[2]) * D, offW = ang(a.up), offH = ang(b.up);
		const tipX = b.h[0] + u[0] * w.reach, tipY = b.h[1] + u[1] * w.reach;
		const e = [c.h[0] - b.h[0], c.h[1] - b.h[1], c.h[2] - b.h[2]], el = Math.hypot(e[0], e[1], e[2]), across = el > 0.15 ? Math.hypot(e[0] - u[0] * (e[0] * u[0] + e[1] * u[1] + e[2] * u[2]), e[1] - u[1] * (e[0] * u[0] + e[1] * u[1] + e[2] * u[2]), e[2] - u[2] * (e[0] * u[0] + e[1] * u[1] + e[2] * u[2])) : 0;
		const down = pitch < -12; // a stab driven down from above is meant to fall
		thrusts.push(`${(r.sheet + " / " + r.title).padEnd(46)} hand line pitch ${pitch.toFixed(0).padStart(4)} side ${side.toFixed(0).padStart(4)} | weapon off it: wind ${offW.toFixed(0).padStart(3)} hit ${offH.toFixed(0).padStart(3)} | point lands x ${tipX.toFixed(1)} y ${tipY.toFixed(1)} | follow strays ${across.toFixed(2)}`);
		if (!down && pitch > 8) out.push([pitch * 3, `${r.sheet} / ${r.title}: the hand climbs ${pitch.toFixed(0)} degrees through the thrust, so the game aims the point up`]);
		if (Math.max(offW, offH) > 15) out.push([Math.max(offW, offH) * 2, `${r.sheet} / ${r.title}: the weapon lies ${Math.max(offW, offH).toFixed(0)} degrees off the path of the hand (wind ${offW.toFixed(0)}, hit ${offH.toFixed(0)}): the game will re-aim it`]);
		if (!down && Math.abs(tipX) > 1.3) out.push([Math.abs(tipX) * 20, `${r.sheet} / ${r.title}: the point lands ${Math.abs(tipX).toFixed(1)} studs ${tipX > 0 ? "right" : "left"} of the centre line`]);
		if (across > 0.6) out.push([across * 30, `${r.sheet} / ${r.title}: the hand leaves the thrust line by ${across.toFixed(2)} studs in the follow-through`]);
	}
	if (through > 1) out.push([through * 10, `${r.sheet} / ${r.title}: weapon inside the body on ${through} of 13 points (${at})`]);
	if (back > 40) out.push([back, `${r.sheet} / ${r.title}: the point is ${back.toFixed(0)} degrees off the line in the second half of the thrust`]);
	if (swing > 75) out.push([swing, `${r.sheet} / ${r.title}: the weapon turns ${swing.toFixed(0)} degrees in one eighth of a blend`]);
}
out.sort((a, b) => b[0] - a[0]);
if (process.argv.includes("--thrusts")) for (const t of thrusts) console.log(t);
console.log("game blend findings:", out.length);
for (const o of out) console.log(" ", o[1]);
