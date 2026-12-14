// Scores every frame of every move on the baked sheets and lists what is wrong.
//   node audit.js            the summary and the worst rows
//   node audit.js spear      every finding for the sheets named
// Checks: the weapon passing through the body or the floor, joints popping between
// frames, joints bent past what a body can do, the left hand off a two-handed
// weapon, the edge not leading a cut, the point not out in front at contact, the
// head turned away from the enemy at contact, thrusts leaving their line.
const fs = require("fs"), path = require("path");
const Core = require("./core.js");
const sheets = JSON.parse(fs.readFileSync(path.join(__dirname, "out/sheets.json"), "utf8"));
const only = (process.argv[2] || "").split(",").filter(Boolean);
const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], scl = (a, k) => [a[0] * k, a[1] * k, a[2] * k], len = a => Math.hypot(a[0], a[1], a[2]);
const deg = r => r * 180 / Math.PI;
const inv = (r, v) => [r[0] * v[0] + r[3] * v[1] + r[6] * v[2], r[1] * v[0] + r[4] * v[1] + r[7] * v[2], r[2] * v[0] + r[5] * v[1] + r[8] * v[2]];
const inside = (part, size, p, slack) => { const q = inv(part.r, sub(p, part.p)); return Math.abs(q[0]) < size[0] / 2 - slack && Math.abs(q[1]) < size[1] / 2 - slack && Math.abs(q[2]) < size[2] / 2 - slack; };
const LIMITS = { RE: [-5, 155], LE: [-5, 155], RK: [-150, 6], LK: [-150, 6], RH: [-60, 125], LH: [-60, 125] };
const BODY = ["N", "W", "R", "RH", "LH", "RK", "LK"];
const findings = [];
const note = (sh, row, kind, value, text) => findings.push({ sheet: sh.id, row: row.title, kind, value, text });

for (const sh of sheets) {
	if (only.length && !only.includes(sh.id)) continue;
	const w = sh.weapon;
	for (const row of sh.rows) {
		if (!row.f || !row.frames) continue;
		const [a, b, c] = row.f, hand = row.hand || "R";
		const snap = Math.min(4, Math.max(2, Math.round(a * 0.3))), strike = a - snap, followEnd = a + b + c * 0.38;
		let through = 0, throughAt = "", floor = 0, pop = 0, popAt = "", limit = 0, limitAt = "", gap = 0, edge = 0, prevTip = null, prev = null;
		const tips = [];
		row.frames.forEach((f, fr) => {
			const parts = Core.solve(f.pose, w);
			const ground = Core.groundOf(parts);
			const hands = w.kind === "fist" ? [] : w.hands === "dual" ? ["R", "L"] : ["R"];
			for (const h of hands) {
				const wp = Core.weaponAt(parts, h, w, f.rolls[h] || 0);
				if (h === hand) tips.push(add(wp.tip, [0, 0, -f.step]));
				// weapon against the body: points along it, clear of the hand
				for (let i = 0; i <= 14; i++) {
					const t = -w.butt + (w.reach + w.butt) * i / 14;
					if (Math.abs(t) < 0.55) continue;
					const p = add(wp.g.p, scl(wp.up, t));
					for (const k of BODY) if (inside(parts[k], Core.BOX[k], p, 0.12)) { through++; if (!throughAt) throughAt = k + " f" + fr; break; }
					if (p[1] < ground - 0.15) floor = Math.max(floor, ground - p[1]);
				}
				if (h === hand && row.kind !== "thrust" && w.edged && prevTip && fr >= strike + 1 && fr < a + b) {
					const v = sub(tips[tips.length - 1], prevTip);
					const across = sub(v, scl(wp.up, dot(v, wp.up))); // travel along the blade says nothing about the edge
					if (len(across) > 0.25) { const u = scl(across, 1 / len(across)), e = dot(wp.edge, u); edge = Math.max(edge, deg(Math.acos(Math.max(-1, Math.min(1, w.double ? Math.abs(e) : e))))); }
				}
				if (h === hand) prevTip = tips[tips.length - 1];
			}
			if (w.hands === 2 && w.kind !== "fist") {
				const g = Core.gripOf(parts, "R"), up = Core.rot(g.r, [0, 1, 0]), l = Core.gripOf(parts, "L").p;
				const t = Math.max(w.left[0], Math.min(w.left[1], dot(sub(l, g.p), up)));
				gap = Math.max(gap, len(sub(l, add(g.p, scl(up, t)))));
			}
			for (const k in LIMITS) { const x = (f.pose[k] || [0])[0]; const over = Math.max(LIMITS[k][0] - x, x - LIMITS[k][1]); if (over > limit) { limit = over; limitAt = k + " " + x.toFixed(0) + " f" + fr; } }
			if (prev) for (const k of Core.KEYS) {
				const p0 = prev[k] || [0, 0, 0], p1 = f.pose[k] || [0, 0, 0];
				// compared as rotations: angles far apart can be nearly the same pose
				const r0 = Core.jointRot(k, p0), r1 = Core.jointRot(k, p1);
				let trc = 0; for (let i = 0; i < 9; i++) trc += r0[i] * r1[i];
				const d = deg(Math.acos(Math.max(-1, Math.min(1, (trc - 1) / 2))));
				const fast = (fr >= strike && fr <= a + 1) || (strike * 0.6 < 6 && fr <= strike * 0.6 + 1); // a wind-up of a few frames is as quick as a blow
				const score = d / (fast ? 95 : 30);
				if (score > pop) { pop = score; popAt = k + " " + d.toFixed(0) + "° f" + fr + (fast ? " (strike)" : ""); }
			}
			prev = f.pose;
			if (fr === a) {
				const tip = tips[tips.length - 1], g = Core.gripOf(parts, hand === "L" ? "L" : "R");
				if (w.kind !== "fist") {
					const reach = -(tip ? tip[2] : 0) - (-0);
					if (tip && -tip[2] < 1.2 + f.step * 0 && row.kind !== "blunt") note(sh, row, "contact reach", 3 - (-tip[2]), "at contact the point is only " + (-tip[2]).toFixed(1) + " studs in front");
					if (tip && Math.abs(tip[0]) > 2.6) note(sh, row, "contact aim", Math.abs(tip[0]), "at contact the point is " + tip[0].toFixed(1) + " studs to the side");
				}
				const look = Core.rot(parts.N.r, [0, 0, -1]);
				const off = deg(Math.acos(Math.max(-1, Math.min(1, -look[2]))));
				if (off > 50) note(sh, row, "head", off, "at contact the head is turned " + off.toFixed(0) + "° away from the enemy");
			}
		});
		if (through > 2) note(sh, row, "through body", through, "the weapon passes through the body on " + through + " samples (first " + throughAt + ")");
		if (floor > 0.25) note(sh, row, "through floor", floor * 10, "the weapon dips " + floor.toFixed(2) + " studs below the floor");
		if (pop > 1) note(sh, row, "pop", pop * 10, "a joint jumps: " + popAt);
		if (limit > 4) note(sh, row, "joint limit", limit, "a joint is bent past its range: " + limitAt);
		if (gap > 0.3) note(sh, row, "left hand", gap * 20, "the left hand is " + gap.toFixed(2) + " studs off the weapon");
		if (edge > 35) note(sh, row, "edge", edge / 3, "the edge is " + edge.toFixed(0) + "° off the cut during the strike");
		// the point should be furthest forward at contact, not before or long after
		if (tips.length && w.kind !== "fist") {
			// judged up to the end of the follow-through: later the point may lead again only because the body has moved up
			let best = 0; tips.forEach((t, i) => { if (i <= followEnd && t[2] < tips[best][2]) best = i; });
			if (row.kind === "thrust" && best < a - 1) note(sh, row, "timing", Math.abs(best - a), "the point is furthest forward on frame " + best + ", contact is frame " + a);
		}
	}
}
const by = {};
for (const f of findings) by[f.kind] = (by[f.kind] || 0) + 1;
console.log("findings:", findings.length, JSON.stringify(by));
findings.sort((x, y) => y.value - x.value);
for (const f of (only.length ? findings : findings.slice(0, 60))) console.log((f.sheet + " / " + f.row).padEnd(48).slice(0, 48), f.kind.padEnd(14), f.text);
