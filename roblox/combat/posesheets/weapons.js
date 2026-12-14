// Key poses for every weapon, built from one shared vocabulary of cuts so that all
// of them follow the same rules. Poses are written against the target line and
// turned into the game's joint angles by P().
const Core = require("./core.js");
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
const m = (...p) => Object.assign({}, ...p);

// spec: yawR/yawW hips and chest turn (left +), lean chest pitch (forward -),
// arm { up, fore, blade, left } pitch of upper arm, forearm and blade in the arm's
// plane (limbs 0 down / 90 forward / 180 up; blade 0 forward / 90 up) and how far
// left of the target line that plane points. off: left arm [shoulder, elbow, wrist].
function P(o) {
	const yaw = (o.yawR || 0) + (o.yawW || 0), lean = o.lean || 0, a = o.arm;
	const pose = {
		R: [o.sink ? 0 : 0, o.yawR || 0, 0], W: [lean, o.yawW || 0, 0],
		N: [-lean * 0.6, clamp((o.look || 0) - yaw, -65, 65), 0],
		RS: [a.up - lean, a.y || 0, a.z !== undefined ? a.z : yaw - a.left], RE: [a.fore - a.up, 0, 0], RW: [a.blade - a.fore, 0, 0],
		LS: o.off[0], LE: [o.off[1], 0, 0], LW: [o.off[2] || 0, 0, 0],
	};
	if (o.free) pose.free = true;
	return Object.assign(pose, o.legs);
}
const SWAP = { RS: "LS", LS: "RS", RE: "LE", LE: "RE", RW: "LW", LW: "RW", RH: "LH", LH: "RH", RK: "LK", LK: "RK", RA: "LA", LA: "RA" };
function mirror(pose) {
	const o = {};
	for (const k in pose) { const v = pose[k]; o[SWAP[k] || k] = Array.isArray(v) ? [v[0], -v[1], -v[2]] : v; }
	return o;
}

const LEGS = {
	coil: { LH: [30, 0, 0], LK: [-44, 0, 0], RH: [-26, 0, 6], RK: [-34, 0, 0] },
	crouch: { RH: [40, 0, 0], RK: [-66, 0, 0], LH: [12, 0, 0], LK: [-58, 0, 0] },
	knee: { RH: [62, 0, 0], RK: [-84, 0, 0], LH: [-6, 0, 0], LK: [-30, 0, 0] },
	pass: { RH: [50, 0, 0], RK: [-50, 0, 0], LH: [-35, 0, 0], LK: [-8, 0, 0], LA: [15, 0, 0] },
	passFar: { RH: [58, 0, 0], RK: [-64, 0, 0], LH: [-40, 0, 0], LK: [-10, 0, 0], LA: [20, 0, 0] },
	deep: { RH: [66, 0, 0], RK: [-74, 0, 0], LH: [-48, 0, 0], LK: [-4, 0, 0], LA: [26, 0, 0] },
	deepFar: { RH: [76, 0, 0], RK: [-90, 0, 0], LH: [-52, 0, 0], LK: [-8, 0, 0], LA: [32, 0, 0] },
	left: { LH: [40, 0, 0], LK: [-30, 0, 0], RH: [-28, 0, 0], RK: [-8, 0, 0], RA: [20, 0, 0] },
	leftFar: { LH: [40, 0, 0], LK: [-22, 0, 0], RH: [-34, 0, 0], RK: [-10, 0, 0], RA: [28, 0, 0] },
	side: { RH: [42, 0, 12], RK: [-46, 0, 0], LH: [-26, 0, -8], LK: [-8, 0, 0] },
	sideFar: { RH: [44, 0, 12], RK: [-52, 0, 0], LH: [-32, 0, -8], LK: [-14, 0, 0], LA: [22, 0, 0] },
	step: { RH: [34, 0, 0], RK: [-32, 0, 0], LH: [-22, 0, 0], LK: [-10, 0, 0] },
	stance: { LH: [28, 0, 0], LK: [-34, 0, 0], RH: [-14, 0, 8], RK: [-24, 0, 0] },
	wide: { RH: [14, 0, 18], RK: [-34, 0, 0], LH: [14, 0, -18], LK: [-34, 0, 0] },
};
const FAR = { pass: "passFar", deep: "deepFar", left: "leftFar", side: "sideFar" };

// The off hand, by what it holds, in each phase.
const OFF = {
	free: { ant: [[80, 0, -10], 20], con: [[-35, 0, -20], 50], fol: [[-48, 0, -16], 40], guard: [[45, 0, -10], 55] },
	shield: { ant: [[62, 0, 22], 84], con: [[44, 0, 30], 70], fol: [[36, 0, 24], 66], guard: [[58, 0, 20], 88] },
	two: { ant: [[60, 0, 20], 60], con: [[60, 0, 20], 40], fol: [[50, 0, 20], 40], guard: [[50, 0, 20], 70] },
	dual: { ant: [[52, 0, -24], 78, -50], con: [[30, 0, -30], 96, -40], fol: [[24, 0, -34], 90, -40], guard: [[56, 0, -12], 74, -54] },
	fist: { ant: [[58, 0, 4], 112], con: [[50, 0, 8], 124], fol: [[46, 0, 8], 120], guard: [[62, 0, 2], 112] },
};

// The shared vocabulary. Each cut gives wind-up, contact and follow-through for a
// power p (lights about 0.75, heavies 1.15): more power, more turn and more lean.
const CUTS = {
	// descending from the right shoulder to the low left
	downL: p => ({
		ant: { yawR: -25 * p, yawW: -40 * p, lean: 8 * p, arm: { up: 140, fore: 225, blade: 165, left: -45 }, legs: "coil" },
		con: { yawR: 15 * p, yawW: 32 * p, lean: -15 * p, arm: { up: 80, fore: 90, blade: 20, left: 10 } },
		fol: { yawR: 22 * p, yawW: 50 * p, lean: -28 * p, look: 20, arm: { up: 35, fore: 45, blade: -40, left: 60 }, far: true },
	}),
	// descending backhand from the left shoulder to the low right
	downR: p => ({
		ant: { yawR: 20 * p, yawW: 46 * p, lean: 6 * p, arm: { up: 118, fore: 205, blade: 150, left: 62 }, legs: "coil" },
		con: { yawR: -10 * p, yawW: -30 * p, lean: -14 * p, arm: { up: 80, fore: 90, blade: 20, left: -10 } },
		fol: { yawR: -20 * p, yawW: -48 * p, lean: -26 * p, look: -20, arm: { up: 36, fore: 46, blade: -40, left: -62 }, far: true },
	}),
	// rising from the left hip to above the right shoulder
	riseR: p => ({
		ant: { yawR: 22 * p, yawW: 50 * p, lean: -20 * p, look: 10, arm: { up: 15, fore: 55, blade: -40, left: 80 }, legs: "crouch" },
		con: { yawR: -8 * p, yawW: -22 * p, lean: 2, arm: { up: 95, fore: 100, blade: 40, left: -5 } },
		fol: { yawR: -20 * p, yawW: -42 * p, lean: 10 * p, arm: { up: 150, fore: 175, blade: 120, left: -50 }, far: true },
	}),
	// rising from the right hip to above the left shoulder
	riseL: p => ({
		ant: { yawR: -20 * p, yawW: -42 * p, lean: -18 * p, arm: { up: -24, fore: 18, blade: -52, left: 0, z: 16 }, legs: "crouch" },
		con: { yawR: 12 * p, yawW: 30 * p, lean: 2, arm: { up: 95, fore: 100, blade: 40, left: 8 } },
		fol: { yawR: 20 * p, yawW: 42 * p, lean: 10 * p, arm: { up: 148, fore: 176, blade: 122, left: 52 }, far: true },
	}),
	// flat, from the right
	flatL: p => ({
		ant: { yawR: -25 * p, yawW: -50 * p, lean: 2, arm: { up: 95, fore: 170, blade: 185, left: -85 }, legs: "coil" },
		con: { yawR: 15 * p, yawW: 36 * p, lean: -6 * p, arm: { up: 88, fore: 90, blade: 5, left: 5 } },
		fol: { yawR: 25 * p, yawW: 60 * p, lean: -6 * p, look: 25, arm: { up: 84, fore: 98, blade: 10, left: 80 }, far: true },
	}),
	// flat backhand, from the left
	flatR: p => ({
		ant: { yawR: 22 * p, yawW: 52 * p, lean: 2, arm: { up: 92, fore: 150, blade: 172, left: 78 }, legs: "coil" },
		con: { yawR: -12 * p, yawW: -34 * p, lean: -6 * p, arm: { up: 88, fore: 90, blade: 5, left: -8 } },
		fol: { yawR: -24 * p, yawW: -58 * p, lean: -6 * p, look: -25, arm: { up: 84, fore: 98, blade: 10, left: -82 }, far: true },
	}),
	// straight down the middle
	chop: p => ({
		ant: { yawR: -12 * p, yawW: -16 * p, lean: 14 * p, arm: { up: 165, fore: 250, blade: 232, left: -22 }, legs: "knee" },
		con: { yawR: 14 * p, yawW: 20 * p, lean: -32 * p, arm: { up: 58, fore: 62, blade: 4, left: 6 } },
		fol: { yawR: 18 * p, yawW: 26 * p, lean: -44 * p, look: 10, arm: { up: 22, fore: 28, blade: -38, left: 14 }, far: true },
	}),
	// thrust from the hip
	thrust: p => ({
		ant: { yawR: -25 * p, yawW: -36 * p, lean: -8, arm: { up: -25, fore: 85, blade: 0, left: 0, z: 14, y: 50 * p }, legs: "crouch2" },
		con: { yawR: 25 * p, yawW: 40 * p, lean: -22 * p, arm: { up: 88, fore: 88, blade: 2, left: 0 } },
		fol: { yawR: 25 * p, yawW: 42 * p, lean: -30 * p, arm: { up: 84, fore: 84, blade: 0, left: 0 }, far: true },
	}),
	// overarm stab, the weapon held point-down beside the head
	stab: p => ({
		ant: { yawR: -22 * p, yawW: -38 * p, lean: 10 * p, arm: { up: 120, fore: 215, blade: -20, left: -50 }, legs: "coil" },
		con: { yawR: 16 * p, yawW: 34 * p, lean: -20 * p, arm: { up: 98, fore: 108, blade: -24, left: 4 } },
		fol: { yawR: 20 * p, yawW: 40 * p, lean: -30 * p, arm: { up: 74, fore: 84, blade: -40, left: 10 }, far: true },
	}),
	// short hooking blow, elbow bent (fists, knives, sticks)
	hook: p => ({
		ant: { yawR: -22 * p, yawW: -44 * p, lean: -4, arm: { up: 70, fore: 150, blade: 95, left: -80 }, legs: "coil" },
		con: { yawR: 16 * p, yawW: 44 * p, lean: -8 * p, arm: { up: 86, fore: 150, blade: 70, left: 30 } },
		fol: { yawR: 24 * p, yawW: 62 * p, lean: -8 * p, look: 25, arm: { up: 84, fore: 156, blade: 76, left: 86 }, far: true },
	}),
};
LEGS.crouch2 = { LH: [40, 0, 0], LK: [-60, 0, 0], RH: [-20, 0, 8], RK: [-54, 0, 0] };

const GUARDS = {
	shoulder: { yawR: -20, yawW: -12, arm: { up: 40, fore: 150, blade: 115, left: -25 } }, // vom Tag
	point: { yawR: -28, yawW: -14, lean: -4, arm: { up: 62, fore: 84, blade: 12, left: 0 } }, // point on line
	plough: { yawR: -22, yawW: -14, arm: { up: 8, fore: 82, blade: 28, left: 0, z: 10, y: 30 } }, // hilt at the hip, point up at the face
	middle: { yawR: -8, yawW: -6, arm: { up: 34, fore: 92, blade: 36, left: -8 } }, // hilt at the navel, point at the throat
	low: { yawR: -30, yawW: -16, lean: -6, arm: { up: 4, fore: 70, blade: 12, left: 0, z: 10, y: 38 } }, // spear: rear hand at the hip
	high: { yawR: -18, yawW: -14, lean: 2, arm: { up: 96, fore: 196, blade: 150, left: -30 } }, // weapon resting back over the shoulder
	knife: { yawR: -14, yawW: -10, lean: -10, arm: { up: 26, fore: 106, blade: 24, left: -14 } },
	fists: { yawR: -22, yawW: -10, lean: -6, arm: { up: 56, fore: 168, blade: 90, left: -18 } },
	overarm: { yawR: -24, yawW: -14, arm: { up: 110, fore: 205, blade: -8, left: -40 } },
};

function build(spec, off, legs, opts) {
	const o = m(spec, { off, legs: typeof legs === "string" ? LEGS[legs] : legs }, opts || {});
	return P(o);
}

// Two-handed weapons: a pose written for the right arm is pulled in until the left
// hand can actually close on the haft, turning the blade as little as possible.
function fitTwoHands(pose, weapon) {
	if (weapon.hands !== 2) return pose;
	const p = Object.assign({}, pose, { RS: pose.RS.slice(), RE: pose.RE.slice(), RW: pose.RW.slice(), W: pose.W.slice() });
	const base = [p.RS[0], p.RS[2], p.RE[0], p.W[1]], sum = p.RS[0] + p.RE[0] + p.RW[0];
	const cost = v => {
		p.RS[0] = v[0]; p.RS[2] = v[1]; p.RE[0] = v[2]; p.RW[0] = sum - v[0] - v[2]; p.W[1] = v[3]; // blade pitch kept
		const gap = Core.solve(p, weapon).gap;
		return gap * gap + 0.00002 * ((v[0] - base[0]) ** 2 + (v[1] - base[1]) ** 2 + (v[2] - base[2]) ** 2 + 2 * (v[3] - base[3]) ** 2) + (gap > 0.06 ? 0.01 : 0);
	};
	let v = base.slice(), best = cost(v), step = 16;
	for (let it = 0; it < 30 && step > 1.5; it++) {
		let moved = false;
		for (let i = 0; i < 4; i++) for (const s of [step, -step]) {
			const t = v.slice(); t[i] += s; if (i === 2) t[2] = clamp(t[2], 0, 150);
			const c = cost(t);
			if (c < best - 1e-5) { best = c; v = t; moved = true; }
		}
		if (!moved) step *= 0.5;
	}
	cost(v);
	return p;
}

// weapon: drawing and grip. moves: [title, cut, step, power, [startup, active, recovery], idea, options]
function sheet(def) {
	const w = def.weapon, offKind = def.off || (w.hands === 2 ? "two" : w.hands === "dual" ? "dual" : w.shield ? "shield" : w.kind === "fist" ? "fist" : "free");
	const off = OFF[offKind];
	const guard = fitTwoHands(build(GUARDS[def.guard], off.guard, def.stance || "stance"), w);
	const made = def.moves.map(mv => {
		const [title, cutName, step, p, f, idea, opt] = mv, o = opt || {};
		const c = CUTS[cutName](p);
		const left = o.hand === "L";
		const fin = pose => left ? mirror(pose) : fitTwoHands(pose, w);
		const antLegs = o.legs || c.ant.legs;
		const set = {
			ant: fin(build(c.ant, off.ant, antLegs)),
			con: fin(build(c.con, off.con, step)),
			fol: fin(build(c.fol, off.fol, FAR[step] || step)),
		};
		return { title, cutName, f, idea, o, set, p, left };
	});
	const rows = made.map((mv, i) => {
		const next = made[i + 1] && !made[i + 1].o.opener && !mv.o.last ? made[i + 1].set.ant : guard;
		let rec = Core.blend(mv.set.fol, next, 0.6, 0);
		Object.assign(rec, LEGS.step); if (mv.left) Object.assign(rec, mirror(LEGS.step));
		for (const k of ["RH", "RK", "RA", "LH", "LK", "LA"]) rec[k] = Core.blend({ [k]: mv.set.fol[k] || [0, 0, 0] }, { [k]: (mv.left ? mirror(LEGS.step) : LEGS.step)[k] || [0, 0, 0] }, 0.7, 0)[k];
		rec = fitTwoHands(rec, w);
		const start = i > 0 && !mv.o.opener && !made[i - 1].o.last ? null : guard;
		const kind = mv.o.kind || (mv.cutName === "thrust" || mv.cutName === "stab" ? "thrust" : w.edged ? "cut" : "blunt");
		const N = mv.o.notes || [];
		const keys = [];
		if (start) keys.push({ role: "ready", label: "Ready", note: def.guardNote || "", pose: guard });
		keys.push({ role: "anticipation", label: "Anticipation", note: N[0] || NOTES[mv.cutName][0], pose: mv.set.ant });
		keys.push({ role: "contact", label: "Contact", note: N[1] || NOTES[mv.cutName][1], pose: mv.set.con });
		keys.push({ role: "follow", label: "Follow-through", note: N[2] || NOTES[mv.cutName][2], pose: mv.set.fol });
		keys.push({ role: "recovery", label: "Recovery", note: made[i + 1] && next !== guard ? "Already loading the next blow." : "Back to guard. This is the opening.", pose: rec });
		return { title: mv.title, idea: mv.idea, f: mv.f, kind, hand: mv.left ? "L" : "R", move: mv.o.move !== undefined ? mv.o.move : 1.2 + mv.p * 1.3, stop: mv.o.stop || Math.round(2 + mv.p * 3), cancel: mv.o.cancel || (mv.p > 1 ? 0.82 : 0.7), heavy: mv.p > 1, keys, _rec: rec };
	});
	rows.forEach((r, i) => { if (!r.keys.find(k => k.role === "ready")) r.start = rows[i - 1]._rec; });
	rows.forEach(r => delete r._rec);
	return { id: def.id, name: def.name, style: def.style, weapon: w, rows, list: def.list };
}

const NOTES = {
	downL: ["Hips and chest wind right, the weapon drops behind the head, eyes stay on the target.", "Step through, arm at full reach, shoulders past square.", "The cut carries past the left knee and the chest folds over the front leg."],
	downR: ["Wound across the body, hand over the left shoulder, chin tucked behind the arm.", "The back of the hand leads, hips snap to the right.", "The arm opens wide to the right, body unwinds after it."],
	riseR: ["Deep crouch, the weapon trailing low behind the left hip.", "The legs drive up and the weapon rips across the body.", "The arm sweeps on over the right shoulder, the body opens and lifts."],
	riseL: ["Sunk low, the weapon dragging behind the right heel.", "The legs straighten and the weapon tears upward through the centre line.", "It finishes high over the left shoulder with the chest open."],
	flatL: ["Cocked flat behind the right shoulder, off hand marking the target.", "Hips square, arm straight, the weapon level.", "The cut wraps round the body and the back heel lifts."],
	flatR: ["Folded across the chest, the weapon over the left shoulder.", "The elbow leads and the weapon whips out level.", "The arm flies open to the right and the chest follows."],
	chop: ["Front knee lifts, the weapon hangs behind the shoulder. Held so it can be read.", "Stomp. Arm straight, chest driven down behind the blow.", "The weapon bites down in front of the feet, head low."],
	thrust: ["Coiled low, the hilt at the hip, the chest turned away.", "Lunge. Weapon arm, shoulders and back leg make one straight line.", "Sinks onto the front knee as the point drives through."],
	stab: ["The weapon raised point-down beside the head, elbow high.", "Driven down and forward, the shoulder dropping behind it.", "The hand punches through to the hip line."],
	hook: ["Elbow cocked out to the side, weight on the back foot.", "The hips whip round and the bent arm comes with them.", "The blow swings through past the far shoulder."],
};

// ---- the weapons ----
const SW = (reach, butt, wide, cross, extra) => m({ kind: "sword", reach, butt, guardAt: 0.25, wide, cross, edged: true, double: true, hands: 1 }, extra || {});
const L = (s, a, r) => [s, a, r];
const DEFS = [
	{ id: "sword", name: "Arming sword", list: "Arming Sword", style: "German school cuts: three cuts that each end where the next begins, then a thrust.", weapon: SW(3.45, 1.01, 0.3, 0.9), guard: "shoulder", guardNote: "Sword at the right shoulder, off hand out as a feeler.", moves: [
		["Light 1 · Oberhau, the descending cut", "downL", "pass", 0.8, L(12, 4, 14), "The whole body throws the cut: weight loads onto the back leg, the right foot passes forward as the blade falls."],
		["Light 2 · Unterhau, the rising cut", "riseR", "left", 0.8, L(11, 4, 14), "Starts where light 1 ended. The legs sink, then drive the blade up from the left hip."],
		["Light 3 · Mittelhau, the flat cut", "flatL", "side", 0.9, L(12, 5, 16), "A wide level cut at chest height. The hips lead, the shoulders follow, the arm comes last."],
		["Finisher · the long thrust", "thrust", "deep", 1.0, L(16, 5, 36), "One long line from the back heel to the point, then a slow withdrawal that can be punished.", { last: true }],
		["Heavy · Zornhau, the wrath cut", "downL", "deep", 1.2, L(26, 5, 30), "The tell is the raised knee and the blade behind the head. It lands as a stomp with the body folding over it.", { opener: true, legs: "knee" }],
	] },
	{ id: "longsword", name: "Longsword", list: "Longsword", style: "Two hands on the hilt: the left hand steers the pommel, so every cut is a lever.", weapon: SW(4.2, 1.0, 0.32, 1.1, { hands: 2, left: [-0.85, -0.4] }), guard: "shoulder", moves: [
		["Light 1 · Zornhau", "downL", "pass", 0.85, L(13, 4, 16), "The diagonal cut from the shoulder. Both arms extend only at the last moment."],
		["Light 2 · Unterhau", "riseR", "left", 0.85, L(13, 4, 16), "The pommel hand pulls down as the point whips up."],
		["Light 3 · Zwerchhau", "flatL", "side", 0.9, L(14, 5, 18), "The high level cut with the hilt above the head, covering as it strikes."],
		["Finisher · thrust from the plough", "thrust", "deep", 1.0, L(17, 5, 36), "Both hands drive the point home from the hip.", { last: true }],
		["Heavy · Scheitelhau", "chop", "deep", 1.2, L(28, 5, 32), "The parting cut, straight down from the crown of the head.", { opener: true }],
	] },
	{ id: "greatsword", name: "Greatsword", list: "Greatsword", style: "Too heavy to stop, so it is never stopped: every cut is steered into the next in one unbroken figure.", weapon: SW(5.2, 1.4, 0.42, 1.4, { hands: 2, left: [-1.15, -0.45] }), guard: "high", moves: [
		["Light 1 · the mowing cut", "flatL", "side", 1.0, L(17, 6, 20), "A full-width level sweep. The hips start it a long time before the blade moves."],
		["Light 2 · the return sweep", "flatR", "left", 1.0, L(16, 6, 20), "The blade is not stopped: it is carried round the head and comes back the other way."],
		["Finisher · the rising hew", "riseR", "left", 1.1, L(20, 6, 34), "From the ground up, lifting the wielder onto the toes.", { last: true }],
		["Heavy · the cleaver", "chop", "deep", 1.3, L(34, 6, 38), "The slowest and plainest tell in the game: blade hanging down the back, knee raised.", { opener: true }],
	] },
	{ id: "katana", name: "Katana", list: "Katana", style: "Kenjutsu: two hands, small wind-ups, and a hard stop at the end of each cut.", weapon: SW(3.6, 0.8, 0.26, 0.5, { hands: 2, left: [-0.7, -0.35], double: false }), guard: "middle", stance: "stance", moves: [
		["Light 1 · kesagiri", "downL", "pass", 0.75, L(11, 4, 13), "The diagonal cut through the collar. The blade stops dead at hip height: no overswing."],
		["Light 2 · gyaku kesa", "riseL", "left", 0.75, L(11, 4, 13), "Straight back up the same line with the edge turned over."],
		["Light 3 · yoko giri", "flatL", "side", 0.85, L(12, 4, 15), "The level cut across the body."],
		["Finisher · tsuki", "thrust", "deep", 0.95, L(15, 4, 32), "Both hands push the point through the centre line.", { last: true }],
		["Heavy · kirioroshi", "chop", "deep", 1.15, L(25, 5, 30), "The blade lifts straight overhead and falls straight down.", { opener: true }],
	] },
	{ id: "sabre", name: "Cavalry sabre", list: "Cavalry Sabre", style: "Military sabre: the cuts turn about the wrist in moulinets, so the blade never stops circling.", weapon: SW(3.4, 0.5, 0.28, 0.7, { double: false }), guard: "point", moves: [
		["Light 1 · cut one", "downL", "pass", 0.75, L(11, 4, 13), "A moulinet from the right, the wrist circling the blade behind the shoulder."],
		["Light 2 · cut two", "downR", "left", 0.75, L(11, 4, 13), "The circle carries on and comes down from the left."],
		["Light 3 · cut five", "flatL", "side", 0.85, L(12, 4, 15), "The level cut at the flank."],
		["Finisher · the point", "thrust", "deep", 0.95, L(15, 4, 32), "Arm straight, edge up, the body thrown behind it.", { last: true }],
		["Heavy · the downright cut", "chop", "deep", 1.15, L(25, 5, 30), "Straight down at the head.", { opener: true }],
	] },
	{ id: "rapier", name: "Rapier", list: "Rapier", style: "Italian rapier: the point never leaves the line. The arm goes first, then the body, then the foot.", weapon: SW(4.0, 0.55, 0.12, 0.9), guard: "point", guardNote: "Side on, point at the face, off hand by the cheek.", moves: [
		["Light 1 · stoccata", "thrust", "pass", 0.7, L(10, 3, 13), "A quick thrust: the arm extends before anything else moves.", { legs: "stance" }],
		["Light 2 · imbroccata", "thrust", "left", 0.85, L(11, 3, 14), "A second thrust on the pass, the back foot coming through."],
		["Light 3 · stramazzone", "downR", "left", 0.75, L(11, 4, 14), "A flick of the tip from the wrist: the only cut."],
		["Finisher · the lunge", "thrust", "deep", 1.05, L(16, 4, 36), "The full lunge. Off arm thrown straight back as a counterweight.", { last: true }],
		["Heavy · passata sotto", "thrust", "deep", 1.2, L(24, 4, 32), "The body drops under the enemy's blade and the point rises from below.", { opener: true }],
	] },
	{ id: "gladius", name: "Gladius and scutum", list: "Gladius and Scutum", style: "Legionary drill: the shield does the work, the short sword stabs round its edge.", weapon: SW(2.4, 0.45, 0.34, 0.6, { shield: 2.6 }), guard: "plough", guardNote: "Behind the shield, sword low at the hip.", moves: [
		["Light 1 · thrust under the rim", "thrust", "pass", 0.7, L(10, 3, 13), "A short stab from the hip past the edge of the shield."],
		["Light 2 · the high stab", "stab", "pass", 0.75, L(11, 3, 14), "Over the top of the shield, down at the collar.", { kind: "thrust" }],
		["Light 3 · the hamstring cut", "flatL", "side", 0.8, L(12, 4, 15), "A low flat cut as the shield lifts."],
		["Finisher · shield punch", "hook", "deep", 1.0, L(15, 5, 32), "The boss of the shield driven into the face.", { last: true, hand: "L", kind: "blunt" }],
		["Heavy · the downward stab", "stab", "deep", 1.15, L(24, 5, 30), "Sword raised point-down, then driven through.", { opener: true, kind: "thrust" }],
	] },
	{ id: "dagger", name: "Dagger", list: "Dagger", style: "Knife fighting: small, fast and close. The free hand checks and the knife follows it in.", weapon: SW(1.4, 0.62, 0.2, 0.4), guard: "knife", stance: "crouch2", guardNote: "Crouched, free hand out to check, knife chambered.", moves: [
		["Light 1 · the slash", "flatL", "pass", 0.65, L(8, 3, 10), "A tight level slash at the forearm or throat."],
		["Light 2 · the backhand", "flatR", "left", 0.65, L(8, 3, 10), "Straight back across without re-chambering."],
		["Light 3 · the rip", "riseR", "left", 0.7, L(9, 3, 11), "Low to high, from the belt upward."],
		["Finisher · the plunge", "stab", "deep", 0.95, L(13, 4, 28), "Point-down grip, driven home with the whole body.", { last: true, kind: "thrust" }],
		["Heavy · the lunge", "thrust", "deep", 1.1, L(20, 4, 28), "A long committed thrust from a deep crouch.", { opener: true }],
	] },
	{ id: "karambit", name: "Karambit", list: "Karambit", style: "Silat: hooking cuts thrown like punches from a low, weaving stance.", weapon: SW(1.0, 0.66, 0.24, 0.2, { double: false }), guard: "fists", stance: "crouch2", moves: [
		["Light 1 · the hook", "hook", "pass", 0.7, L(8, 3, 10), "A hooking slash thrown like a short punch."],
		["Light 2 · the back hook", "flatR", "left", 0.7, L(8, 3, 10), "The claw rakes back the other way."],
		["Light 3 · the uppercut rip", "riseL", "left", 0.75, L(9, 3, 11), "Up through the centre line from the hip."],
		["Finisher · the hammer", "stab", "deep", 0.95, L(13, 4, 28), "Fist down like a hammer with the claw leading.", { last: true }],
		["Heavy · the spinning hook", "hook", "deep", 1.2, L(21, 4, 28), "A full-body hook from the back foot.", { opener: true }],
	] },
	{ id: "spear", name: "Infantry spear", list: "Infantry Spear", style: "The rear hand drives, the front hand aims. Thrusts are long and straight; the shaft sweeps when the point is passed.", weapon: { kind: "spear", reach: 5.1, butt: 3.5, head: 0.9, wide: 0.26, edged: true, double: true, hands: 2, left: [0.6, 2.6] }, guard: "low", guardNote: "Rear hand at the hip, point at the face.", moves: [
		["Light 1 · the thrust", "thrust", "pass", 0.75, L(12, 4, 15), "The rear hand slides the shaft through the front hand."],
		["Light 2 · the cutting stroke", "downL", "left", 0.8, L(13, 4, 16), "The hands lift and the spearhead slashes down across the guard."],
		["Light 3 · the sweep", "flatL", "side", 0.9, L(14, 5, 18), "The whole shaft swings level at the legs and flank."],
		["Finisher · the long thrust", "thrust", "deep", 1.05, L(18, 5, 36), "A full lunge with the rear hand punching through to the front hand.", { last: true }],
		["Heavy · the overhead smash", "chop", "deep", 1.2, L(28, 5, 34), "The spear raised high and brought down like a flail.", { opener: true }],
	] },
	{ id: "hoplite", name: "Dory and aspis", list: "Dory and Aspis", style: "Phalanx fighting: the big shield stays between you and the enemy, the spear strikes overarm above its rim.", weapon: { kind: "spear", reach: 4.4, butt: 2.8, head: 0.8, wide: 0.24, edged: true, double: true, hands: 1, shield: 3.0 }, guard: "overarm", guardNote: "Shield forward, spear held overarm at the ear.", moves: [
		["Light 1 · the overarm thrust", "stab", "pass", 0.75, L(12, 4, 15), "A short stab down over the shield rim.", { kind: "thrust" }],
		["Light 2 · the underarm thrust", "thrust", "pass", 0.8, L(13, 4, 16), "The spear drops to the hip and drives in low."],
		["Light 3 · the shield shove", "hook", "side", 0.85, L(13, 5, 17), "The shield slams forward to break the enemy's footing.", { hand: "L", kind: "blunt" }],
		["Finisher · the long cast", "stab", "deep", 1.05, L(18, 5, 36), "The whole body thrown behind an overarm thrust.", { last: true, kind: "thrust" }],
		["Heavy · the breaking thrust", "thrust", "deep", 1.2, L(27, 5, 32), "A charge behind the shield ending in a low thrust.", { opener: true }],
	] },
	{ id: "glaive", name: "Moonphase glaive", list: "Moonphase Glaive", style: "A blade on a pole: wide wheeling cuts that use the full length of the shaft.", weapon: { kind: "spear", reach: 5.6, butt: 2.6, head: 1.7, wide: 0.5, edged: true, double: false, hands: 2, left: [0.7, 2.4] }, guard: "low", moves: [
		["Light 1 · the crescent", "flatL", "side", 0.95, L(15, 5, 18), "A level sweep at full reach."],
		["Light 2 · the waning cut", "flatR", "left", 0.95, L(15, 5, 18), "The blade wheels round the head and returns."],
		["Light 3 · the rising moon", "riseR", "left", 1.0, L(15, 5, 19), "From the ground upward through the centre line."],
		["Finisher · the full moon", "downL", "deep", 1.1, L(19, 6, 36), "A great descending cut that buries the blade.", { last: true }],
		["Heavy · the eclipse", "chop", "deep", 1.25, L(30, 6, 36), "The glaive raised to its full height and dropped.", { opener: true }],
	] },
	{ id: "bo", name: "Bo staff", list: "Bo Staff", style: "Both ends strike. The hands slide along the staff so one blow becomes the wind-up for the other end.", weapon: { kind: "staff", reach: 3.2, butt: 3.2, hands: 2, left: [0.9, 2.4] }, guard: "middle", moves: [
		["Light 1 · the high strike", "downL", "pass", 0.8, L(11, 4, 13), "The front end comes down on the collar."],
		["Light 2 · the rising butt", "riseR", "left", 0.8, L(11, 4, 13), "The other end whips up from below."],
		["Light 3 · the level strike", "flatL", "side", 0.85, L(12, 4, 15), "A level blow at the ribs."],
		["Finisher · the poke", "thrust", "deep", 1.0, L(15, 4, 30), "The end of the staff thrust into the chest like a spear.", { last: true }],
		["Heavy · the overhead smash", "chop", "deep", 1.2, L(26, 5, 30), "Both hands slide to one end for the full length of the staff.", { opener: true }],
	] },
	{ id: "daneaxe", name: "Dane axe", list: "Dane Axe", style: "A long two-handed axe: slow to start, then nothing stops it. The hands slide together as it falls for extra reach.", weapon: { kind: "axe", reach: 3.45, butt: 2.0, head: 0.9, wide: 0.75, edged: true, double: false, hands: 2, left: [-1.5, -0.6] }, guard: "high", guardNote: "Axe resting back on the shoulder.", moves: [
		["Light 1 · the hewing cut", "downL", "pass", 0.95, L(16, 5, 20), "Off the shoulder and down across the body."],
		["Light 2 · the back cut", "flatR", "left", 0.95, L(16, 5, 20), "The axe is carried round and returns level."],
		["Finisher · the hook and haul", "riseR", "left", 1.1, L(20, 6, 34), "The beard of the axe rips upward.", { last: true }],
		["Heavy · the splitting blow", "chop", "deep", 1.3, L(34, 6, 38), "Raised to full height, hands sliding together, then dropped with a stomp.", { opener: true }],
	] },
	{ id: "vikingaxe", name: "Bearded axe and shield", list: "Bearded Axe and Shield", style: "Shield wall fighting: short chopping blows from behind a round shield, and the axe's beard to hook the enemy's guard away.", weapon: { kind: "axe", reach: 2.0, butt: 0.6, head: 0.7, wide: 0.6, edged: true, double: false, hands: 1, shield: 2.6 }, guard: "shoulder", moves: [
		["Light 1 · the chop", "downL", "pass", 0.8, L(12, 4, 15), "A short chop from the shoulder past the shield."],
		["Light 2 · the backhand", "downR", "left", 0.8, L(12, 4, 15), "Back down from the left."],
		["Light 3 · the hook", "flatL", "side", 0.85, L(13, 4, 16), "A level blow that drags the enemy's shield aside."],
		["Finisher · the shield bash", "hook", "deep", 1.0, L(15, 5, 32), "The rim of the shield driven in.", { last: true, hand: "L", kind: "blunt" }],
		["Heavy · the overhead chop", "chop", "deep", 1.2, L(27, 5, 32), "Straight down over the top of the shield.", { opener: true }],
	] },
	{ id: "mace", name: "Flanged mace", list: "Flanged Mace", style: "No edge to align: the weight does the work. Big circular swings that are let fall, not pushed.", weapon: { kind: "mace", reach: 2.4, butt: 0.5, head: 0.6, wide: 0.5, hands: 1 }, guard: "shoulder", moves: [
		["Light 1 · the crushing blow", "downL", "pass", 0.85, L(13, 4, 16), "Dropped from the shoulder onto the collar."],
		["Light 2 · the backswing", "downR", "left", 0.85, L(13, 4, 16), "The head swings on round and falls from the left."],
		["Light 3 · the rib breaker", "flatL", "side", 0.9, L(14, 5, 18), "A level swing at the body."],
		["Finisher · the upswing", "riseL", "left", 1.05, L(17, 5, 34), "Up under the chin from the hip.", { last: true }],
		["Heavy · the hammer fall", "chop", "deep", 1.25, L(30, 5, 34), "Raised high and brought straight down.", { opener: true }],
	] },
	{ id: "kali", name: "Kali sticks", list: "Kali Sticks", style: "Two weapons, never both still: as one lands the other is already chambered. The hands weave in figure eights.", weapon: { kind: "staff", reach: 2.0, butt: 0.4, hands: "dual" }, guard: "fists", moves: [
		["Light 1 · angle one", "downL", "pass", 0.7, L(8, 3, 10), "Right hand, down from the shoulder."],
		["Light 2 · angle two", "downL", "left", 0.7, L(8, 3, 10), "The left hand answers with the mirror of it.", { hand: "L" }],
		["Light 3 · the fan", "flatR", "pass", 0.75, L(9, 3, 11), "The right comes back level across the face."],
		["Light 4 · the rising left", "riseR", "left", 0.75, L(9, 3, 11), "The left rips upward as the right withdraws.", { hand: "L" }],
		["Finisher · the double fall", "chop", "deep", 1.0, L(14, 4, 30), "The lead weapon drops straight down with the body behind it.", { last: true }],
		["Heavy · the cross cut", "flatL", "deep", 1.2, L(22, 5, 28), "A full level blow from far behind the shoulder.", { opener: true }],
	] },
	{ id: "fists", name: "Fists", list: "Fists", style: "Boxing: the punch starts in the back foot. The hand that is not punching guards the chin.", weapon: { kind: "fist", reach: 0, butt: 0, hands: 1 }, guard: "fists", guardNote: "Hands high, chin down, lead shoulder forward.", moves: [
		["Light 1 · the jab", "thrust", "pass", 0.6, L(7, 3, 9), "A straight lead-hand punch with a small step.", { hand: "L", legs: "stance", move: 0.9 }],
		["Light 2 · the cross", "thrust", "pass", 0.85, L(9, 3, 11), "The rear hand, driven by the turning hip and the lifted back heel.", { legs: "stance" }],
		["Light 3 · the hook", "hook", "side", 0.85, L(9, 3, 12), "Lead hook: elbow level with the fist, the hips whip round.", { hand: "L" }],
		["Finisher · the uppercut", "riseL", "left", 1.0, L(12, 4, 28), "Legs sink, then drive the fist up under the chin.", { last: true }],
		["Heavy · the overhand", "downL", "deep", 1.2, L(22, 4, 28), "A looping punch from behind the ear with the whole body thrown after it.", { opener: true }],
	] },
];

const VARIANTS = [
	["spear", { id: "qiang", name: "Qiang", list: "Qiang" }, { reach: 5.8, butt: 3.0, left: [0.6, 2.8] }],
	["daneaxe", { id: "battleaxe", name: "Battleaxe", list: "Battleaxe" }, {}],
	["greatsword", { id: "twinsun", name: "Twinsun cleaver", list: "Twinsun Cleaver" }, { reach: 5.4, wide: 0.6 }],
	["kali", { id: "twinblades", name: "Twin willow blades", list: "Twin Willow Blades" }, { kind: "sword", reach: 2.7, butt: 0.95, guardAt: 0.2, wide: 0.22, cross: 0.4, edged: true, double: true }],
];
for (const [base, head, wpn] of VARIANTS) {
	const i = DEFS.findIndex(d => d.id === base), d = DEFS[i];
	DEFS.splice(i + 1, 0, Object.assign({}, d, head, { weapon: Object.assign({}, d.weapon, wpn) }));
}
// Every frame of every move, baked here so the page only draws. On two-handed
// weapons each frame is fitted like the keys, starting from the frame before it.
// Thrusts travel on a line. The line is the weapon's axis at contact, aimed straight
// ahead (a drawn pitch within a few degrees of level is kept; a point-down stab keeps
// its angle). On every frame the weapon is turned onto that line and the hand is put
// on it, at the distance along it the drawn pose had: the chamber pulls straight back,
// the strike goes straight out, the recovery comes straight home. The arm (shoulder,
// elbow, wrist) and, for two hands, the turn of the chest are what move to make it so;
// the left hand then takes the haft as before.
const vsub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], vdot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
function thrustRow(row, weapon) {
	const h = row.hand === "L" ? "L" : "R", two = weapon.hands === 2;
	const S = h + "S", E = h + "E", Wr = h + "W";
	const [a, b, c] = row.f, n = a + b + c;
	const snap = Math.min(4, Math.max(2, Math.round(a * 0.3))), windEnd = (a - snap) * 0.6, f1 = c * 0.38;
	const grip = (pose) => { const parts = Core.solve(pose, weapon), w = Core.weaponAt(parts, h, weapon, 0); return { p: w.g.p, up: w.up, gap: parts.gap || 0 }; };
	const vars = (p) => [p[S][0], p[S][1], p[S][2], p[E][0], p[Wr][0], p[Wr][2], p.W[1]];
	const put = (p, b0, v) => {
		p[S][0] = b0[0] + v[0]; p[S][1] = b0[1] + v[1]; p[S][2] = b0[2] + v[2]; p[E][0] = clamp(b0[3] + v[3], 0, 150);
		p[Wr][0] = b0[4] + v[4]; p[Wr][2] = b0[5] + v[5]; p.W[1] = b0[6] + (two ? v[6] : 0);
	};
	const copy = (pose) => Object.assign({}, pose, { [S]: pose[S].slice(), [E]: pose[E].slice(), [Wr]: pose[Wr].slice(), W: pose.W.slice() });
	// fit one pose: the axis onto dir, the hand onto the point `want` (or held where it is)
	const fit = (pose, dir, want, start) => {
		const p = copy(pose), b0 = vars(p);
		const cost = (v) => {
			put(p, b0, v);
			const g = grip(p), d = vsub(g.p, want);
			let reg = 0; for (let i = 0; i < 7; i++) reg += v[i] * v[i];
			return 12 * (1 - vdot(g.up, dir)) + 1.5 * vdot(d, d) + (two ? 2 * g.gap * g.gap : 0) + 0.00002 * reg;
		};
		let v = start ? start.map(x => x * 0.95) : [0, 0, 0, 0, 0, 0, 0], best = cost(v), step = 12;
		const nv = two ? 7 : 6;
		for (let it = 0; it < 60 && step > 0.4; it++) {
			let moved = false;
			for (let i = 0; i < nv; i++) for (const sg of [step, -step]) {
				const t = v.slice(); t[i] += sg;
				const k = cost(t);
				if (k < best - 1e-6) { best = k; v = t; moved = true; }
			}
			if (!moved) step *= 0.5;
		}
		put(p, b0, v);
		return { pose: p, v };
	};
	// the line, from the drawn contact pose
	const raw = fr => Core.poseAt(row, fr);
	const rc = raw(a), gc = grip(rc.pose);
	const drawn = Math.asin(clamp(gc.up[1], -1, 1)) * 180 / Math.PI;
	const pitch = (drawn < -12 ? drawn : clamp(drawn, -6, 4)) * Math.PI / 180;
	const dir = [0, Math.sin(pitch), -Math.cos(pitch)];
	// the hand at contact: where it was drawn, but in front of its own shoulder side, not across the body
	const first = fit(rc.pose, dir, gc.p, null);
	const g0 = grip(first.pose), anchor = [g0.p[0], g0.p[1], g0.p[2] - rc.step]; // world: the body has stepped
	let warm = first.v;
	const memo = [];
	return Core.bake(row, weapon, (pose, fr, pass) => {
		if (pass === 1) return memo[fr];
		const r = fr - a - b;
		const w = fr < windEnd ? (fr / windEnd) * (fr / windEnd) * (3 - 2 * fr / windEnd)
			: r < f1 ? 1 : 1 - Math.min(1, (r - f1) / Math.max(1, (c - f1) * 0.8));
		if (w <= 0.001) return (memo[fr] = pose);
		const st = raw(fr).step, g = grip(pose);
		// the line in the body's space this frame, and the drawn hand's place along it
		const org = [anchor[0], anchor[1], anchor[2] + st];
		const along = vdot(vsub(g.p, org), dir);
		const want = [org[0] + dir[0] * along, org[1] + dir[1] * along, org[2] + dir[2] * along];
		const f = fit(pose, dir, want, warm);
		warm = f.v;
		if (w < 0.999) {
			const p = copy(pose), b0 = vars(p);
			put(p, b0, f.v.map(x => x * w));
			return (memo[fr] = p);
		}
		return (memo[fr] = f.pose);
	});
}
function bakeRow(row, weapon) {
	if (row.kind === "thrust" && row.f && weapon.kind !== "fist") return thrustRow(row, weapon);
	if (weapon.hands !== 2) return Core.bake(row, weapon);
	let d = [0, 0, 0, 0];
	const memo = [];
	return Core.bake(row, weapon, (pose, fr, pass) => {
		if (pass === 1) return memo[fr];
		const p = Object.assign({}, pose, { RS: pose.RS.slice(), RE: pose.RE.slice(), RW: pose.RW.slice(), W: pose.W.slice() });
		const b = [p.RS[0], p.RS[2], p.RE[0], p.W[1]], sum = p.RS[0] + p.RE[0] + p.RW[0];
		const cost = v => {
			p.RS[0] = b[0] + v[0]; p.RS[2] = b[1] + v[1]; p.RE[0] = clamp(b[2] + v[2], 0, 150); p.RW[0] = sum - p.RS[0] - p.RE[0]; p.W[1] = b[3] + v[3];
			const gap = Core.solve(p, weapon).gap;
			return gap * gap + 0.00002 * (v[0] * v[0] + v[1] * v[1] + v[2] * v[2] + 2 * v[3] * v[3]) + (gap > 0.06 ? 0.01 : 0);
		};
		let v = d.map(x => x * 0.9), best = cost(v), step = 10;
		for (let it = 0; it < 16 && step > 1.2; it++) {
			let moved = false;
			for (let i = 0; i < 4; i++) for (const s of [step, -step]) {
				const t = v.slice(); t[i] += s;
				const c = cost(t);
				if (c < best - 1e-5) { best = c; v = t; moved = true; }
			}
			if (!moved) step *= 0.5;
		}
		cost(v); d = v;
		return (memo[fr] = p);
	});
}
const sheets = DEFS.map(sheet);
for (const sh of sheets) for (const row of sh.rows) row.frames = bakeRow(row, sh.weapon);
module.exports = { sheets, P, LEGS, mirror };
