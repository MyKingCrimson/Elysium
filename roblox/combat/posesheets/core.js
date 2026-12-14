// Pose sheet core: skeleton maths, weapon edge alignment, timing and drawing.
// Runs in node (build, checks) and in the page (playback). Same joint rules as
// Kinematics.lua, so a pose approved on a sheet is a pose the game can play.
const PoseCore = (() => {
	const mul3 = (a, b) => {
		const o = new Array(9);
		for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) o[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
		return o;
	};
	const rot = (r, v) => [r[0] * v[0] + r[1] * v[1] + r[2] * v[2], r[3] * v[0] + r[4] * v[1] + r[5] * v[2], r[6] * v[0] + r[7] * v[1] + r[8] * v[2]];
	const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
	const sub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]];
	const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
	const scl = (a, k) => [a[0] * k, a[1] * k, a[2] * k];
	const len = a => Math.sqrt(dot(a, a));
	const rx = t => [1, 0, 0, 0, Math.cos(t), -Math.sin(t), 0, Math.sin(t), Math.cos(t)];
	const ry = t => [Math.cos(t), 0, Math.sin(t), 0, 1, 0, -Math.sin(t), 0, Math.cos(t)];
	const rz = t => [Math.cos(t), -Math.sin(t), 0, Math.sin(t), Math.cos(t), 0, 0, 0, 1];
	const ID = [1, 0, 0, 0, 1, 0, 0, 0, 1];
	const cf = (r, p) => ({ r, p });
	const cmul = (a, b) => cf(mul3(a.r, b.r), add(a.p, rot(a.r, b.p)));
	const rad = d => d * Math.PI / 180;
	const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

	const CHAIN = { R: null, W: "R", N: "W", RS: "W", RE: "RS", RW: "RE", LS: "W", LE: "LS", LW: "LE", RH: "R", RK: "RH", RA: "RK", LH: "R", LK: "LH", LA: "LK" };
	const KEYS = Object.keys(CHAIN);
	const STOCK = {
		R: [[0, -1, 0], [0, -0.2, 0]], W: [[0, 0.2, 0], [0, -0.8, 0]], N: [[0, 0.8, 0], [0, -0.5, 0]],
		RS: [[1, 0.56, 0], [-0.5, 0.39, 0]], RE: [[0, -0.33, 0], [0, 0.26, 0]], RW: [[0, -0.5, 0], [0, 0.125, 0]],
		LS: [[-1, 0.56, 0], [0.5, 0.39, 0]], LE: [[0, -0.33, 0], [0, 0.26, 0]], LW: [[0, -0.5, 0], [0, 0.125, 0]],
		RH: [[0.5, -0.2, 0], [0, 0.42, 0]], RK: [[0, -0.4, 0], [0, 0.38, 0]], RA: [[0, -0.55, 0], [0, 0.1, 0]],
		LH: [[-0.5, -0.2, 0], [0, 0.42, 0]], LK: [[0, -0.4, 0], [0, 0.38, 0]], LA: [[0, -0.55, 0], [0, 0.1, 0]],
	};
	const BOX = {
		R: [1.9, 0.42, 0.95], W: [2, 1.6, 1], N: [1.15, 1.15, 1.15],
		RS: [0.95, 1.2, 0.95], RE: [0.9, 1.05, 0.9], RW: [0.9, 0.32, 0.9],
		LS: [0.95, 1.2, 0.95], LE: [0.9, 1.05, 0.9], LW: [0.9, 0.32, 0.9],
		RH: [0.98, 1.25, 0.98], RK: [0.92, 1.2, 0.92], RA: [0.95, 0.3, 1.05],
		LH: [0.98, 1.25, 0.98], LK: [0.92, 1.2, 0.92], LA: [0.95, 0.3, 1.05],
	};
	const ZERO = [0, 0, 0];

	function jointRot(key, a) {
		const x = rad(a[0]), y = rad(a[1]), z = rad(a[2]);
		if (key === "RS" || key === "LS") {
			const s = clamp(Math.sin(x), 0, 1);
			return mul3(mul3(ry(y - z * s), rx(x)), rz(z * (1 - s)));
		}
		return mul3(mul3(rx(x), ry(y)), rz(z));
	}
	function link(parent, key, a) {
		const j = STOCK[key];
		return cmul(cmul(cmul(parent, cf(ID, j[0])), cf(jointRot(key, a), ZERO)), cf(ID, [-j[1][0], -j[1][1], -j[1][2]]));
	}
	const GRIP = cf(rx(-Math.PI / 2), [0, -0.25, 0]);
	const gripOf = (parts, hand) => cmul(parts[hand === "L" ? "LW" : "RW"], GRIP);

	// Two-handed weapons: the left hand is put on the haft by a small search over the
	// left shoulder and elbow (the pose only has to say what the right hand does).
	function reachLeft(parts, pose, target, hint) {
		let a = hint ? hint.slice() : [(pose.LS || ZERO)[0], (pose.LS || ZERO)[2], (pose.LE || ZERO)[0]];
		const hand = v => {
			const ls = link(parts.W, "LS", [v[0], 0, v[1]]);
			const le = link(ls, "LE", [v[2], 0, 0]);
			const lw = link(le, "LW", ZERO);
			return { ls, le, lw, d: len(sub(add(lw.p, rot(lw.r, [0, -0.25, 0])), target)) };
		};
		let best = hand(a), step = 24;
		for (let it = 0; it < 40 && best.d > 0.02; it++) {
			let moved = false;
			for (let i = 0; i < 3; i++) for (const s of [step, -step]) {
				const b = a.slice(); b[i] += s;
				if (i === 2) b[2] = clamp(b[2], 0, 150);
				const h = hand(b);
				if (h.d < best.d - 1e-4) { best = h; a = b; moved = true; }
			}
			if (!moved) step *= 0.5;
		}
		parts.LS = best.ls; parts.LE = best.le; parts.LW = best.lw; parts.left = a;
		return best.d;
	}

	// hint: the left arm's solution on the frame before, so it does not jump between
	// two ways of reaching the same place
	function solve(pose, weapon, hint) {
		const out = {};
		const get = key => {
			if (out[key]) return out[key];
			const parent = CHAIN[key] ? get(CHAIN[key]) : cf(ID, ZERO);
			return (out[key] = link(parent, key, pose[key] || ZERO));
		};
		for (const k of KEYS) get(k);
		if (weapon && weapon.hands === 2 && !pose.free) {
			const g = gripOf(out, "R");
			const up = rot(g.r, [0, 1, 0]), lh = weapon.left, save = { LS: out.LS, LE: out.LE, LW: out.LW };
			let best = null;
			for (let i = 0; i <= 4; i++) {
				out.LS = save.LS; out.LE = save.LE; out.LW = save.LW;
				const d = reachLeft(out, pose, add(g.p, scl(up, lh[0] + (lh[1] - lh[0]) * i / 4)), hint);
				if (!best || d < best.d - 0.02) best = { d, LS: out.LS, LE: out.LE, LW: out.LW, left: out.left };
			}
			out.LS = best.LS; out.LE = best.LE; out.LW = best.LW; out.gap = best.d; out.left = best.left;
		}
		return out;
	}

	// Where the weapon is: grip frame, axis, point, and the roll that puts the edge
	// into the direction the point is travelling (vel), if it is moving.
	function weaponAt(parts, hand, weapon, roll) {
		let g = gripOf(parts, hand);
		if (roll) g = cmul(g, cf(ry(rad(roll)), ZERO));
		const up = rot(g.r, [0, 1, 0]);
		return { g, up, tip: add(g.p, scl(up, weapon.reach)), edge: rot(g.r, [1, 0, 0]) };
	}
	const PRESENT = [0, -0.35, -1]; // forward and a little down
	function edgeRoll(parts, hand, vel) {
		const g = gripOf(parts, hand);
		const a = dot(vel, rot(g.r, [1, 0, 0])), b = dot(vel, rot(g.r, [0, 0, 1]));
		return Math.atan2(-b, a) * 180 / Math.PI;
	}

	function groundOf(parts) {
		let low = 1e9;
		for (const k of KEYS) {
			const c = parts[k], s = BOX[k];
			for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) low = Math.min(low, add(c.p, rot(c.r, [sx * s[0] / 2, sy * s[1] / 2, sz * s[2] / 2]))[1]);
		}
		return low;
	}

	// ---- pose blending: the body leads, the arm follows, the wrist comes last ----
	const LEAD = { R: 1, W: 1, RH: 1, RK: 1, RA: 1, LH: 1, LK: 1, LA: 1, N: 0.5, RS: 0, LS: 0, RE: -0.5, LE: -0.5, RW: -1, LW: -1 };
	function blend(a, b, t, overlap) {
		const o = {};
		for (const k of KEYS) {
			const p = a[k] || ZERO, q = b[k] || ZERO;
			let u = t;
			if (overlap) { const l = LEAD[k] * overlap; u = clamp(l > 0 ? t * (1 + l) : (t + l) / (1 + l), 0, 1); }
			o[k] = [p[0] + (q[0] - p[0]) * u, p[1] + (q[1] - p[1]) * u, p[2] + (q[2] - p[2]) * u];
		}
		if (b.free && t > 0.5 || a.free && t <= 0.5) o.free = true;
		return o;
	}
	const easeOut = t => 1 - Math.pow(1 - t, 3);
	const easeIn = t => t * t * t;
	const easeIO = t => t < 0.5 ? 4 * t * t * t : 1 - Math.pow(-2 * t + 2, 3) / 2;

	// The timing of one attack, from its key poses and frame data f = [startup, active, recovery].
	// Returns the pose at frame fr (60 per second), plus how far the body has stepped.
	function attackAt(row, fr) {
		const k = {};
		for (const key of row.keys) k[key.role] = key.pose;
		const [a, b, c] = row.f;
		const start = row.start || k.ready, snap = Math.min(4, Math.max(2, Math.round(a * 0.3)));
		const windEnd = (a - snap) * 0.6;
		let pose, phase, step = 0, mix;
		const move = row.move || 0;
		const bl = (p, q, t, o) => { mix = { a: p, b: q, t, o }; return blend(p, q, t, o); }; // the last blend made is the frame's
		if (fr < windEnd) { const u = fr / windEnd; pose = bl(start, k.anticipation, 0.5 * easeOut(u) + 0.5 * u * u * (3 - 2 * u), 0.25); phase = "anticipation"; } // quick into the wind-up, but not a snap
		else if (fr < a - snap) { // moving hold: the wind-up keeps creeping, never frozen
			const u = (fr - windEnd) / Math.max(1, a - snap - windEnd);
			pose = bl(start, k.anticipation, 1 + 0.06 * u, 0); phase = "anticipation";
		} else if (fr < a) { // the strike: slow out of the wind-up, fastest two thirds through
			const u = (fr - (a - snap)) / snap;
			pose = bl(blend(start, k.anticipation, 1.06, 0), k.contact, easeIn(u) * 0.97 + u * 0.03, 0.45); mix.lin = u; phase = "strike"; step = move * easeIn(u);
		} else if (fr < a + b) { // contact held, drifting a little toward the follow-through
			const u = (fr - a) / b;
			pose = bl(k.contact, k.follow, 0.22 * u, 0); phase = "strike"; step = move;
		} else {
			const r = fr - a - b, f1 = c * 0.38; step = move;
			if (r < f1) { pose = bl(blend(k.contact, k.follow, 0.22, 0), k.follow, easeOut(r / f1), 0.3); phase = "recovery"; }
			else { { const u = clamp((r - f1) / (c - f1), 0, 1); pose = bl(k.follow, k.recovery, u * u * (3 - 2 * u), 0.2); } phase = "recovery"; }
		}
		return { pose, phase, step, mix };
	}
	// Rows without frame data (guards, parries, dodges): each key eased into and held.
	function sequenceAt(row, fr) {
		const per = 16, hold = 12, n = row.keys.length, span = per + hold;
		const i = Math.min(n - 1, Math.floor(fr / span)), r = fr - i * span;
		const from = row.keys[(i + n - 1) % n].pose, to = row.keys[i].pose;
		return { pose: i === 0 ? to : blend(from, to, easeIO(clamp(r / per, 0, 1)), 0.25), phase: "", step: 0 };
	}
	const lengthOf = row => row.f ? row.f[0] + row.f[1] + row.f[2] : row.keys.length * 28;
	const poseAt = (row, fr) => row.f ? attackAt(row, fr) : sequenceAt(row, fr);

	// ---- drawing ----
	const HUE = { bg: "#14110F", ink: "#E9E3D9", inkFaint: "#8F877D", rule: "#2F2822", alarm: "#D9934A" };
	const TONE = { body: [150, 142, 130], right: [196, 96, 90], left: [143, 176, 214], head: [233, 227, 217], steel: [226, 224, 220], wood: [128, 92, 58], iron: [150, 150, 150], edge: [217, 147, 74] };
	const camera = (yawDeg, pitchDeg) => { const m = mul3(rx(rad(pitchDeg)), ry(rad(yawDeg))); return v => rot(m, v); };
	const FACES = [
		[[1, -1, -1], [1, 1, -1], [1, 1, 1], [1, -1, 1], [1, 0, 0]], [[-1, -1, 1], [-1, 1, 1], [-1, 1, -1], [-1, -1, -1], [-1, 0, 0]],
		[[-1, 1, -1], [-1, 1, 1], [1, 1, 1], [1, 1, -1], [0, 1, 0]], [[-1, -1, 1], [-1, -1, -1], [1, -1, -1], [1, -1, 1], [0, -1, 0]],
		[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1], [0, 0, 1]], [[1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1], [0, 0, -1]],
	];

	// opt: weapon, yaw, pitch, scale, ox, oy, sil (silhouette), rolls {R, L}, shiftX (studs forward)
	function figure(pose, opt) {
		const w = opt.weapon;
		const parts = opt.parts || solve(pose, w);
		const lift = -groundOf(parts);
		const cam = camera(opt.yaw, opt.pitch), S = opt.scale;
		const fwd = opt.shift || 0;
		const P = v => { const q = cam([v[0], v[1] + lift, v[2] - fwd]); return [opt.ox + q[0] * S, opt.oy - q[1] * S, q[2]]; };
		const light = cam([0.35, 0.8, 0.5]);
		const items = [];
		const sil = opt.sil;
		const tone = k => sil ? TONE.head : k === "N" ? TONE.head : (k[0] === "R" && k !== "R") ? TONE.right : k[0] === "L" ? TONE.left : TONE.body;
		const box = (c, size, col, off) => {
			const h = [size[0] / 2, size[1] / 2, size[2] / 2], o = off || ZERO;
			for (const f of FACES) {
				const n = cam(rot(c.r, f[4]));
				if (n[2] <= 0.02) continue;
				const pts = [0, 1, 2, 3].map(i => P(add(c.p, rot(c.r, [f[i][0] * h[0] + o[0], f[i][1] * h[1] + o[1], f[i][2] * h[2] + o[2]]))));
				const z = (pts[0][2] + pts[1][2] + pts[2][2] + pts[3][2]) / 4;
				const k = sil ? 1 : 0.55 + 0.45 * Math.max(0, n[0] * light[0] + n[1] * light[1] + n[2] * light[2]);
				const fill = `rgb(${Math.round(col[0] * k)},${Math.round(col[1] * k)},${Math.round(col[2] * k)})`;
				items.push({ z, svg: `<polygon points="${pts.map(p => p[0].toFixed(1) + "," + p[1].toFixed(1)).join(" ")}" fill="${fill}" stroke="${sil ? fill : HUE.bg}" stroke-width="0.8" stroke-linejoin="round"/>` });
			}
		};
		for (const k of KEYS) {
			if (k === "RW" || k === "LW") box(parts[k], [0.9, 0.56, 0.9], tone(k), [0, -0.12, 0]);
			else box(parts[k], BOX[k], tone(k));
		}
		if (!sil) box(parts.N, [0.8, 0.22, 0.06], [30, 26, 23], [0, 0.12, -0.6]);
		const tips = {};
		if (w) {
			const col = c => sil ? TONE.head : c;
			const along = (g, up, from, to, size, c, off) => box(cf(g.r, add(g.p, scl(up, (from + to) / 2))), [size[0], to - from, size[1]], col(c), off);
			const draw = hand => {
				const wp = weaponAt(parts, hand, w, (opt.rolls || {})[hand] || 0);
				const g = wp.g, up = wp.up;
				if (w.kind === "sword") {
					along(g, up, w.guardAt, w.reach, [w.wide, 0.07], TONE.steel);
					if (w.edged && !sil) along(g, up, w.guardAt, w.reach, [0.07, 0.09], TONE.edge, [w.wide / 2, 0, 0]);
					along(g, up, -w.butt, w.guardAt, [0.16, 0.16], TONE.wood);
					box(cf(g.r, add(g.p, scl(up, w.guardAt))), [w.cross, 0.12, 0.16], col(TONE.iron));
				} else if (w.kind === "axe") {
					along(g, up, -w.butt, w.reach, [0.14, 0.14], TONE.wood);
					along(g, up, w.reach - w.head, w.reach, [w.wide, 0.08], TONE.steel, [w.wide / 2, 0, 0]);
					if (!sil) along(g, up, w.reach - w.head, w.reach, [0.08, 0.1], TONE.edge, [w.wide, 0, 0]);
				} else if (w.kind === "spear") {
					along(g, up, -w.butt, w.reach - w.head, [0.13, 0.13], TONE.wood);
					along(g, up, w.reach - w.head, w.reach, [w.wide, 0.07], TONE.steel);
					if (w.edged && !sil) along(g, up, w.reach - w.head, w.reach, [0.07, 0.09], TONE.edge, [w.wide / 2, 0, 0]);
				} else if (w.kind === "mace") {
					along(g, up, -w.butt, w.reach - w.head, [0.14, 0.14], TONE.wood);
					along(g, up, w.reach - w.head, w.reach, [w.wide, w.wide], TONE.iron);
				} else if (w.kind === "staff") {
					along(g, up, -w.butt, w.reach, [0.15, 0.15], TONE.wood);
				}
				tips[hand] = wp.tip;
			};
			if (w.kind !== "fist") { draw("R"); if (w.hands === "dual") draw("L"); }
			else { tips.R = parts.RW.p; tips.L = parts.LW.p; }
			if (w.shield) {
				// strapped to the forearm, but carried upright: the board stays vertical and
				// faces the enemy whatever the forearm's own pitch, as a shield is held
				const z = rot(parts.LE.r, [0, 0, 1]);
				let nx = z[0] * 0.6 - 0.35, nz = z[2] * 0.6 - 1;
				const nl = Math.hypot(nx, nz); nx /= nl; nz /= nl;
				// columns: x = up × n, y = up, z = n
				const r = [nz, 0, nx, 0, 1, 0, -nx, 0, nz];
				box(cf(r, add(parts.LE.p, [nx * 0.5, 0, nz * 0.5])), [w.shield * 0.85, w.shield, 0.16], col(TONE.wood));
			}
		}
		items.sort((a, b) => a.z - b.z);
		const tip = {};
		for (const h in tips) tip[h] = P(tips[h]);
		return { svg: items.map(i => i.svg).join(""), tip, parts, gap: parts.gap || 0 };
	}

	// Every frame of a row: pose, step forward, and the roll that turns the edge into
	// the cut (it follows the travel of the point, quicker the faster the point moves).
	function bake(row, weapon, hook) {
		const n = lengthOf(row), out = [], rolls = { R: 0, L: 0 };
		const hands = weapon && weapon.hands === "dual" ? ["R", "L"] : ["R"];
		const [fa, fb, fc] = row.f || [0, 0, 0];
		const snap = Math.min(4, Math.max(2, Math.round(fa * 0.3))), strike = fa - snap;
		for (let pass = 0; pass < 2; pass++) { // second pass starts from the roll the first one ended on
			// the poses first: the edge needs to know where the blow is going before it starts
			const list = [];
			let lastLeft = null;
			for (let fr = 0; fr < n; fr++) {
				const at = poseAt(row, fr);
				if (hook) at.pose = hook(at.pose, fr, pass);
				const parts = solve(at.pose, weapon, lastLeft);
				if (parts.left) lastLeft = parts.left;
				if (parts.left) at.pose = Object.assign({}, at.pose, { LS: [parts.left[0], 0, parts.left[1]], LE: [parts.left[2], 0, 0], LW: [0, 0, 0], free: true });
				const tips = {};
				if (weapon && weapon.edged) for (const hand of hands) tips[hand] = add(weaponAt(parts, hand, weapon, 0).tip, [0, 0, -at.step]);
				list.push({ at, parts, tips });
			}
			out.length = 0;
			for (let fr = 0; fr < n; fr++) {
				const { at, parts, tips } = list[fr];
				// The edge leads the cut while the blow travels (strike, contact, follow-through).
				// Before that it is presented the way the blow is about to go, so an axe drawn
				// back keeps its bit toward the cut instead of trailing it. Afterwards it comes
				// back to face the enemy, forward and a little down. A thrust never rolls with
				// its travel: its edge stays presented.
				if (weapon && weapon.edged) for (const hand of hands) {
					const cutRow = row.f && row.kind !== "thrust";
					let ref = PRESENT, rate = 0.3;
					if (cutRow && fr < strike) {
						const v = sub(list[Math.min(n - 1, strike + 2)].tips[hand], list[strike].tips[hand]);
						if (len(v) > 0.05) ref = v;
					} else if (cutRow && fr < fa + fb + fc * 0.38 && fr > 0) {
						const v = sub(tips[hand], list[fr - 1].tips[hand]);
						if (len(v) > 0.04) { ref = v; rate = clamp(len(v) * 0.9, 0.1, 0.8); }
						else rate = 0;
					}
					let want = edgeRoll(parts, hand, ref); const cur = rolls[hand], turn = weapon.double ? 180 : 360;
					while (want - cur > turn / 2) want -= turn;
					while (want - cur < -turn / 2) want += turn;
					if (fr === 0 && pass === 0) rolls[hand] = want;
					else rolls[hand] = cur + (want - cur) * rate;
					if (rate > 0.2 && len(ref) > 0.2) rolls[hand] = want; // a fast blow: the edge is on the cut, not catching up with it
				}
				out.push({ pose: at.pose, step: at.step, phase: at.phase, rolls: { R: rolls.R, L: rolls.L }, gap: parts.gap || 0 });
			}
		}
		return out;
	}
	const draw = (b, opt) => figure(b.pose, Object.assign({}, opt, { rolls: b.rolls, shift: opt.still ? 0 : b.step }));
	function keyFrames(row) {
		if (!row.f) return row.keys.map((k, i) => i * 28 + 20);
		const [a, b, c] = row.f, m = { ready: 0, anticipation: a - Math.min(4, Math.max(2, Math.round(a * 0.3))) - 1, contact: a, follow: a + b + Math.round(c * 0.38), recovery: a + b + c - 1 };
		return row.keys.map(k => m[k.role]);
	}

	return { solve, figure, bake, draw, keyFrames, poseAt, lengthOf, blend, weaponAt, gripOf, groundOf, rot, link, jointRot, mul3, STOCK, BOX, HUE, KEYS };
})();
if (typeof module !== "undefined") module.exports = PoseCore;
