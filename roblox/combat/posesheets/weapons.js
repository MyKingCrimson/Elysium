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

// Two-handed weapons are not drawn from the right arm: one arm can reach behind the
// head, two hands on one haft cannot. Their keys say where the leading hand is and
// which way the weapon points, and both arms are then solved to hold it there.
// at: the leading (right) hand from the middle of the chest, in studs (x to the
// fighter's right, y up, z behind; the target is straight ahead at -z).
// aim: the way the weapon points, butt to tip.
const HOLDS = {
	// hilt weapons: the left hand sits just below the right, on the pommel or the haft's end
	hilt: {
		downL: { ant: { at: [0.6, 1.05, -0.35], aim: [0.3, 0.8, 0.5] }, con: { at: [0.1, 0.35, -1.45], aim: [-0.25, 0.22, -1] }, fol: { at: [-0.6, -0.7, -0.9], aim: [-0.6, -0.55, -0.6] } },
		downR: { ant: { at: [-0.5, 1.05, -0.15], aim: [-0.3, 0.8, 0.5] }, con: { at: [0, 0.35, -1.45], aim: [0.25, 0.22, -1] }, fol: { at: [0.7, -0.7, -0.85], aim: [0.6, -0.55, -0.6] } },
		riseR: { ant: { at: [-0.65, -0.7, -0.45], aim: [-0.45, -0.6, 0.65] }, con: { at: [0, 0.3, -1.4], aim: [0.2, 0.45, -0.9] }, fol: { at: [0.7, 1.15, -0.5], aim: [0.45, 0.8, 0.35] } },
		riseL: { ant: { at: [0.75, -0.7, -0.3], aim: [0.4, -0.6, 0.7] }, con: { at: [0.05, 0.3, -1.4], aim: [-0.2, 0.45, -0.9] }, fol: { at: [-0.55, 1.15, -0.55], aim: [-0.45, 0.8, 0.35] } },
		flatL: { ant: { at: [0.85, 0.5, -0.2], aim: [0.75, 0.18, 0.65] }, con: { at: [0.1, 0.3, -1.4], aim: [-0.3, 0.03, -1] }, fol: { at: [-0.7, 0.3, -0.8], aim: [-0.9, 0.05, 0.3] } },
		flatR: { ant: { at: [-0.65, 0.5, -0.4], aim: [-0.75, 0.18, 0.65] }, con: { at: [0, 0.3, -1.4], aim: [0.3, 0.03, -1] }, fol: { at: [0.85, 0.3, -0.75], aim: [0.9, 0.05, 0.3] } },
		chop: { ant: { at: [0.15, 1.55, -0.2], aim: [0.05, 0.72, 0.7] }, con: { at: [0.05, 0.3, -1.4], aim: [0, 0.12, -1] }, fol: { at: [0, -0.65, -1.15], aim: [0, -0.6, -0.8] } },
		// both hands on a hilt reach barely a stud ahead of a square chest: the lunge carries the thrust
		thrust: { ant: { at: [0.7, -0.5, -0.2], aim: [-0.12, 0.06, -1] }, con: { at: [0.35, -0.15, -1.15], aim: [-0.06, 0.03, -1], turn: 12 }, fol: { at: [0.35, -0.15, -1.25], aim: [-0.06, 0.03, -1], turn: 14 } },
	},
	// polearms: the right hand is the rear hand and the left holds the shaft 0.6 studs or
	// more ahead of it, sliding as the blow needs (the game's own left-hand solver does
	// the same). at is the rear hand. turn: the chest's own turn at that key: a polearm
	// is struck with the chest near square, because the leading hand's shoulder cannot
	// swing back out of reach the way a one-handed cut lets it.
	// A polearm is gripped well up the shaft, so two or three studs of it run on behind
	// the rear hand. When the point is forward that length has to pass the body: the rear
	// hand sits at the right flank and the chest is turned side-on, left shoulder leading,
	// which is how a spear is carried. In the wind-ups the shaft is swung the other way up
	// (butt forward) and the rear hand comes in front of the chest.
	pole: {
		downL: { ant: { at: [0.36, 0.08, -0.75], aim: [0.2, 0.77, 0.61] }, con: { at: [1.2, -0.35, -0.2], aim: [-0.22, 0.28, -1], turn: -60 }, fol: { at: [1.15, -0.3, -0.25], aim: [-0.4, -0.35, -0.85], turn: -50 } },
		riseR: { ant: { at: [-0.3, -0.2, -0.8], aim: [-0.5, -0.5, 0.7], turn: 35 }, con: { at: [1.2, -0.4, -0.2], aim: [-0.15, 0.45, -0.9], turn: -60 }, fol: { at: [0.25, 0.12, -0.8], aim: [0.45, 0.8, 0.3], turn: -30 } },
		flatL: { ant: { at: [-0.03, 0.24, -0.78], aim: [0.8, 0.1, 0.6] }, con: { at: [1.2, -0.1, -0.2], aim: [-0.25, 0.05, -1], turn: -60 }, fol: { at: [0.3, 0.1, -0.85], aim: [-0.95, 0.02, -0.3], turn: 20 } },
		flatR: { ant: { at: [-0.14, 0.23, -0.74], aim: [-0.8, 0.1, 0.6], turn: 35 }, con: { at: [1.2, -0.1, -0.2], aim: [-0.12, 0.05, -1], turn: -60 }, fol: { at: [1.3, -0.1, -0.2], aim: [0.45, 0.02, -0.9], turn: -70 } },
		chop: { ant: { at: [-0.05, 0.77, -0.82], aim: [0.05, 0.75, 0.65] }, con: { at: [1.2, -0.3, -0.2], aim: [-0.22, 0.2, -1], turn: -60 }, fol: { at: [1.2, -0.25, -0.2], aim: [-0.2, -0.4, -0.9], turn: -55 } },
		thrust: { ant: { at: [1.15, -0.45, 0.3], aim: [-0.2, 0.05, -1] }, con: { at: [1.2, -0.3, -0.45], aim: [-0.2, 0.03, -1], turn: -60 }, fol: { at: [1.2, -0.3, -0.55], aim: [-0.2, 0.03, -1], turn: -60 } },
	},
	// long-hafted axes: the right hand is a third of the way up the haft and the left near
	// its end, so at full reach the haft would run back into the chest. The blow lands
	// with the chest turned left and the haft lying across the front of it, left hand by
	// the left hip. own: at and aim are in the turned chest's own frame.
	haft: {
		downL: { con: { own: true, turn: 37, at: [0.25, 0.15, -1.35], aim: [1, 0.25, -0.9] }, fol: { own: true, turn: 55, at: [0.1, -0.35, -1.45], aim: [0.5, -0.35, -0.8] } },
		flatR: { con: { own: true, turn: 30, at: [0.25, 0.15, -1.35], aim: [1, 0.05, -0.9] } },
		riseR: { con: { own: true, turn: 37, at: [0.25, 0.1, -1.35], aim: [1, 0.5, -0.85] } },
		chop: { con: { own: true, turn: 37, at: [0.25, 0.15, -1.35], aim: [1, 0.2, -0.9] }, fol: { own: true, turn: 50, at: [0.1, -0.3, -1.45], aim: [0.5, -0.3, -0.8] } },
	},
	guard: {
		low: { at: [1.15, -0.5, -0.1], aim: [-0.2, 0.2, -1], turn: -52 }, staff: { at: [1.15, -0.45, -0.15], aim: [-0.15, 0.35, -0.95], turn: -55 },
		shoulder: { at: [0.6, 0.75, -0.55], aim: [0.15, 0.9, 0.4] }, high: { at: [0.65, 0.85, -0.5], aim: [0.2, 0.75, 0.6] },
		middle: { at: [0.3, -0.2, -1.2], aim: [-0.08, 0.55, -0.85] }, plough: { at: [0.6, -0.5, -0.5], aim: [-0.25, 0.45, -0.85] },
	},
};
function holdKey(pose, weapon, cutName, phase) {
	if (weapon.hands !== 2) return pose;
	const fam = weapon.left[1] - weapon.left[0] > 1.2 ? "pole" : "hilt";
	const long = fam === "hilt" && weapon.butt >= 1.8 && phase !== "guard" && (HOLDS.haft[cutName] || {})[phase];
	const h = long || (phase === "guard" ? HOLDS.guard[fam === "pole" && cutName === "middle" ? "staff" : cutName] : ((HOLDS[fam] || {})[cutName] || {})[phase]);
	if (!h) return pose;
	const q = Object.assign({}, pose, { RS: [60, 0, 15], RE: [60, 0, 0], RW: [0, 0, 0] });
	if (h.turn !== undefined) { const was = q.W[1]; q.W = [q.W[0], h.turn - q.R[1], q.W[2]]; q.N = [q.N[0], clamp(q.N[1] + was - q.W[1], -65, 65), q.N[2]]; }
	const chest = Core.solve(Object.assign({}, q, { free: true }), null).W.p;
	// The hand may be turned any way about the weapon's own length. It is turned the way a
	// hand holds a haft: bent at the wrist in one plane only, with no twist, which is also
	// how the one-handed poses are drawn, so the game can blend from any key to any other.
	const own = h.own ? Core.jointRot("W", [0, q.R[1] + q.W[1], 0]) : [1, 0, 0, 0, 1, 0, 0, 0, 1], at = Core.rot(own, h.at);
	const d = unit(Core.rot(own, h.aim)), base = turnTo([0, 1, 0], d), gp = [chest[0] + at[0], chest[1] + at[1], chest[2] + at[2]];
	let best = null;
	for (let k = 0; k < 36; k++) {
		const a = k * 10 / D, cs = Math.cos(a), sn = Math.sin(a), v = 1 - cs;
		const about = [cs + d[0] * d[0] * v, d[0] * d[1] * v - d[2] * sn, d[0] * d[2] * v + d[1] * sn,
			d[1] * d[0] * v + d[2] * sn, cs + d[1] * d[1] * v, d[1] * d[2] * v - d[0] * sn,
			d[2] * d[0] * v - d[1] * sn, d[2] * d[1] * v + d[0] * sn, cs + d[2] * d[2] * v];
		const got = fitFrame(q, weapon, "R", gp, Core.mul3(about, base), true, {}, { keepRoll: true });
		const w = got.RW, cost = w[1] * w[1] + w[2] * w[2] + 0.02 * Math.max(0, Math.abs(w[0] + 45) - 130) ** 2;
		if (!best || cost < best.cost) best = { cost, got };
	}
	if (process.env.HOLDS) { // how far the fit had to move the hold from where it was asked for
		const g = drawnGrip(best.got, weapon, "R"), c2 = Core.solve(Object.assign({}, best.got, { free: true }), null).W.p;
		const moved = Math.hypot(g.p[0] - c2[0] - at[0], g.p[1] - c2[1] - at[1], g.p[2] - c2[2] - at[2]);
		console.log((weapon.kind + " " + fam + " " + cutName + " " + phase).padEnd(28), "moved", moved.toFixed(2), "to", [g.p[0] - c2[0], g.p[1] - c2[1], g.p[2] - c2[2]].map(x => x.toFixed(2)).join(","), "chest turn", (best.got.W[1] - q.W[1]).toFixed(0), "RE", best.got.RE[0].toFixed(0), "LE", best.got.LE[0].toFixed(0), "RW", best.got.RW.map(Math.round).join(","));
	}
	return best.got;
}
function fitTwoHands(pose) { return pose; }

// weapon: drawing and grip. moves: [title, cut, step, power, [startup, active, recovery], idea, options]
function sheet(def) {
	const w = def.weapon, offKind = def.off || (w.hands === 2 ? "two" : w.hands === "dual" ? "dual" : w.shield ? "shield" : w.kind === "fist" ? "fist" : "free");
	const off = OFF[offKind];
	const guard = holdKey(build(GUARDS[def.guard], off.guard, def.stance || "stance"), w, def.guard, "guard");
	const made = def.moves.map(mv => {
		const [title, cutName, step, p, f, idea, opt] = mv, o = opt || {};
		const c = CUTS[cutName](p);
		const left = o.hand === "L";
		const fin = (pose, phase) => left ? mirror(pose) : holdKey(pose, w, cutName, phase);
		const antLegs = o.legs || c.ant.legs;
		const set = {
			ant: fin(build(c.ant, off.ant, antLegs), "ant"),
			con: fin(build(c.con, off.con, step), "con"),
			fol: fin(build(c.fol, off.fol, FAR[step] || step), "fol"),
		};
		return { title, cutName, f, idea, o, set, p, left };
	});
	const rows = made.map((mv, i) => {
		const next = made[i + 1] && !made[i + 1].o.opener && !mv.o.last ? made[i + 1].set.ant : guard;
		let rec = w.kind === "fist" ? Core.blend(mv.set.fol, next, 0.6, 0) : keyBetween(mv.set.fol, next, 0.6, w, w.hands === "dual" ? ["R", "L"] : [mv.left ? "L" : "R"]);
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
// How much of the weapon is inside the trunk, head or thighs (0 = clear). The fits
// below pay for it, so a long haft is carried beside the body, not through it.
const TRUNK = ["W", "R", "N", "RH", "LH"];
function inBody(parts, hand, weapon) {
	const wp = Core.weaponAt(parts, hand, weapon, 0);
	let hits = 0;
	for (let i = 0; i <= 12; i++) {
		const t = -weapon.butt + (weapon.reach + weapon.butt) * i / 12;
		if (Math.abs(t) < 0.55) continue;
		const p = [wp.g.p[0] + wp.up[0] * t, wp.g.p[1] + wp.up[1] * t, wp.g.p[2] + wp.up[2] * t];
		for (const k of TRUNK) {
			const c = parts[k], r = c.r, d = [p[0] - c.p[0], p[1] - c.p[1], p[2] - c.p[2]], b = Core.BOX[k];
			const q = [r[0] * d[0] + r[3] * d[1] + r[6] * d[2], r[1] * d[0] + r[4] * d[1] + r[7] * d[2], r[2] * d[0] + r[5] * d[1] + r[8] * d[2]];
			if (Math.abs(q[0]) < b[0] / 2 - 0.05 && Math.abs(q[1]) < b[1] / 2 - 0.05 && Math.abs(q[2]) < b[2] / 2 - 0.05) { hits++; break; }
		}
	}
	return hits;
}
const vsub = (a, b) => [a[0] - b[0], a[1] - b[1], a[2] - b[2]], vdot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

// ---- placing the weapon exactly ------------------------------------------------
// The weapon's pose (where the grip is, which way it points) is decided first; the
// arms are then solved to hold it. Shoulder and elbow carry the wrist to its place by
// Newton steps from where the arm was on the frame before, so the arm never jumps to
// another way of reaching; the wrist's three angles are then read off directly.
const tr = r => [r[0], r[3], r[6], r[1], r[4], r[7], r[2], r[5], r[8]];
const RX90 = [1, 0, 0, 0, 0, -1, 0, 1, 0];
const D = 180 / Math.PI;
function turnTo(from, to) { // the smallest rotation taking unit vector `from` to `to`
	const ax = [from[1] * to[2] - from[2] * to[1], from[2] * to[0] - from[0] * to[2], from[0] * to[1] - from[1] * to[0]];
	const sn = Math.hypot(ax[0], ax[1], ax[2]), cs = vdot(from, to);
	if (sn < 1e-6) return [1, 0, 0, 0, 1, 0, 0, 0, 1];
	const k = [ax[0] / sn, ax[1] / sn, ax[2] / sn], v = 1 - cs;
	return [cs + k[0] * k[0] * v, k[0] * k[1] * v - k[2] * sn, k[0] * k[2] * v + k[1] * sn,
		k[1] * k[0] * v + k[2] * sn, cs + k[1] * k[1] * v, k[1] * k[2] * v - k[0] * sn,
		k[2] * k[0] * v - k[1] * sn, k[2] * k[1] * v + k[0] * sn, cs + k[2] * k[2] * v];
}
// The arm, solved outright. The point `off` on the forearm is to land on `target`.
// How far the target is from the shoulder fixes the elbow's bend; the shoulder then
// swings the arm onto it (x lifts it, y turns it). The shoulder's third angle, z, is
// kept as given: it says how far the elbow is carried out to the side, which is the
// arm's style, not its aim. One answer for one input, so nothing can hop.
// ref: [x, y, z] the shoulder as drawn (or as it was); eyz: the forearm's twist.
function solveArm(chest, hand, ref, off, target, eyz, was) {
	eyz = eyz || [0, 0];
	was = was || ref; // which of the two ways to take: the one nearer this (the arm on the frame before)
	const ST = Core.STOCK, S = hand + "S", E = hand + "E";
	const j = Core.rot(chest.r, ST[S][0]), sj = [chest.p[0] + j[0], chest.p[1] + j[1], chest.p[2] + j[2]];
	const g = vsub(target, sj), cr = chest.r;
	let v = [cr[0] * g[0] + cr[3] * g[1] + cr[6] * g[2], cr[1] * g[0] + cr[4] * g[1] + cr[7] * g[2], cr[2] * g[0] + cr[5] * g[1] + cr[8] * g[2]]; // in the chest's frame
	const u = vsub(ST[E][0], ST[S][1]);
	const tw = Core.jointRot(E, [0, eyz[0], eyz[1]]), f = Core.rot(tw, vsub(off, ST[E][1]));
	// |u + Rx(e) f|^2 = uu + ff + 2 (K0 + P cos e + Q sin e)
	const uu = vdot(u, u), ff = vdot(f, f), K0 = u[0] * f[0], Pc = u[1] * f[1] + u[2] * f[2], Qs = u[2] * f[1] - u[1] * f[2], H = Math.hypot(Pc, Qs), ph = Math.atan2(Qs, Pc);
	const distAt = e => Math.sqrt(Math.max(0, uu + ff + 2 * (K0 + H * Math.cos(e / D - ph))));
	const far = distAt(3), near = distAt(150);
	let dist = Math.hypot(v[0], v[1], v[2]) || 1e-6, pulled = 0;
	const to = clamp(dist, near + 0.005, far - 0.005);
	if (to !== dist) { pulled = Math.abs(dist - to); v = [v[0] / dist * to, v[1] / dist * to, v[2] / dist * to]; dist = to; }
	const k = clamp((dist * dist - uu - ff) / 2 - K0, -H, H) / H;
	let e = (ph + Math.acos(k)) * D; // the bend between 3 and 150 degrees
	if (e < 3 || e > 150) e = (ph - Math.acos(k)) * D;
	e = clamp(e, 3, 150);
	const fe = Core.rot(Core.jointRot(E, [e, 0, 0]), f), w = [u[0] + fe[0], u[1] + fe[1], u[2] + fe[2]];
	const wrap = (x, r) => { while (x - r > 180) x -= 360; while (x - r < -180) x += 360; return x; };
	const z = ref[2];
	// there are two ways to swing the arm onto the target (lifted to the front and turned,
	// or lifted over and turned the other way); the one nearer the arm as drawn is taken
	const way = sign => {
		let x = was[0], a = 0;
		for (let it = 0; it < 6; it++) {
			const c = z * (1 - clamp(Math.sin(x / D), 0, 1)) / D, cc = Math.cos(c), sc = Math.sin(c);
			const w1 = [cc * w[0] - sc * w[1], sc * w[0] + cc * w[1], w[2]];
			// Rx(x) w1 has height  cos x * w1y - sin x * w1z, which must be v's
			const R = Math.hypot(w1[1], w1[2]) || 1e-6, phi = Math.atan2(w1[2], w1[1]), q = Math.acos(clamp(v[1] / R, -1, 1));
			x = wrap((-phi + sign * q) * D, was[0]);
			const cx = Math.cos(x / D), sx = Math.sin(x / D), r = [w1[0], cx * w1[1] - sx * w1[2], sx * w1[1] + cx * w1[2]];
			a = (Math.atan2(v[0], v[2]) - Math.atan2(r[0], r[2])) * D;
		}
		const y = wrap(a + z * clamp(Math.sin(x / D), 0, 1), was[1]);
		return { sh: [x, y, z], far: Math.abs(x - was[0]) + Math.abs(y - was[1]) };
	};
	// a way that does not land on the target is no answer; between two that do, the nearer
	const land = o => { o.le = Core.link(Core.link(chest, S, o.sh), E, [e, eyz[0], eyz[1]]); const at = Core.rot(o.le.r, off); o.slip = Math.hypot(o.le.p[0] + at[0] - target[0], o.le.p[1] + at[1] - target[1], o.le.p[2] + at[2] - target[2]); return o; };
	// Which way: the one nearer the arm as drawn (by the true angle between the shoulder
	// rotations, not by their numbers), so every key keeps the drawn arm's way of
	// reaching and the game can blend between keys. The way of the frame before is kept
	// until the other is clearly nearer, so the arm does not flicker between the two.
	const angleTo = R => o => { const M = Core.mul3(tr(R), Core.jointRot(S, o.sh)); return Math.acos(clamp((M[0] + M[4] + M[8] - 1) / 2, -1, 1)) * D; };
	const toDrawn = angleTo(Core.jointRot(S, ref)), toWas = angleTo(Core.jointRot(S, was));
	const turned = o => { o.far = toDrawn(o); o.step = toWas(o); return o; };
	const w1 = turned(land(way(1))), w2 = turned(land(way(-1)));
	if (was !== ref) { const kept = w1.step <= w2.step ? w1 : w2; kept.far -= 25; }
	const nearer = w1.far <= w2.far ? w1 : w2, other = nearer === w1 ? w2 : w1;
	const best = nearer.slip > 0.03 && other.slip < nearer.slip - 0.03 ? other : nearer;
	return { s: best.sh, e, le: best.le, miss: best.slip + 0 * pulled };
}
// The weapon hand. gp, gr: where the grip should be and how it is turned (the blade
// along gr's Y). p: a pose to write the arm into; its body joints are used as they
// are, and its arm as drawn says which way the arm is carried. prev: the wrist on the
// frame before.
function armMain(p, chest, hand, gp, gr, prev, keepRoll) {
	const S = hand + "S", E = hand + "E", Wr = hand + "W", ST = Core.STOCK;
	const d = [gr[1], gr[4], gr[7]];
	const eyz = [p[E][1] || 0, p[E][2] || 0]; // the drawn twist of the forearm is kept
	const drawn = p[S].slice();
	let wr = Core.mul3(gr, RX90);
	// The weapon's place and direction are given; how the hand is turned about the
	// weapon's own axis is not (the edge is set separately). It is turned to be as near
	// as it can to the hand as drawn on this frame, so the arm stays the drawn arm.
	// (keepRoll: the caller has chosen the turn itself.)
	if (!keepRoll) {
		const M = Core.link(Core.link(Core.link(chest, S, p[S]), E, p[E]), Wr, p[Wr]).r;
		const N = Core.mul3(M, tr(wr));
		const dNd = d[0] * (N[0] * d[0] + N[1] * d[1] + N[2] * d[2]) + d[1] * (N[3] * d[0] + N[4] * d[1] + N[5] * d[2]) + d[2] * (N[6] * d[0] + N[7] * d[1] + N[8] * d[2]);
		const cc = N[0] + N[4] + N[8] - dNd, sc = -d[2] * N[1] + d[1] * N[2] + d[2] * N[3] - d[0] * N[5] - d[1] * N[6] + d[0] * N[7];
		const phi = Math.atan2(sc, cc), cs = Math.cos(phi), sn = Math.sin(phi), v = 1 - cs;
		wr = Core.mul3([cs + d[0] * d[0] * v, d[0] * d[1] * v - d[2] * sn, d[0] * d[2] * v + d[1] * sn,
			d[1] * d[0] * v + d[2] * sn, cs + d[1] * d[1] * v, d[1] * d[2] * v - d[0] * sn,
			d[2] * d[0] * v - d[1] * sn, d[2] * d[1] * v + d[0] * sn, cs + d[2] * d[2] * v], wr);
	}
	const q = Core.rot(wr, [0, -0.25, 0]), j1 = Core.rot(wr, ST[Wr][1]);
	const A = solveArm(chest, hand, drawn, ST[Wr][0], [gp[0] - q[0] + j1[0], gp[1] - q[1] + j1[1], gp[2] - q[2] + j1[2]], eyz, prev && prev.s);
	const jr = Core.mul3(tr(A.le.r), wr); // the wrist's own rotation: Rx . Ry . Rz
	// two sets of angles give the same rotation; take the one nearest the frame before
	// (or the drawn wrist), each angle unwound so it never jumps a full turn
	const b1 = Math.asin(clamp(jr[2], -1, 1));
	const ref = prev && prev.w ? prev.w : p[Wr];
	const near = (x, r) => { while (x - r > 180) x -= 360; while (x - r < -180) x += 360; return x; };
	const sets = [[Math.atan2(-jr[5], jr[8]) * D, b1 * D, Math.atan2(-jr[1], jr[0]) * D],
		[Math.atan2(jr[5], -jr[8]) * D, 180 - b1 * D, Math.atan2(jr[1], -jr[0]) * D]]
		.map(e => [near(e[0], ref[0]), near(e[1], ref[1]), near(e[2], ref[2])]);
	const far = e => Math.abs(e[0] - ref[0]) + Math.abs(e[1] - ref[1]) + Math.abs(e[2] - ref[2]);
	const we = far(sets[0]) <= far(sets[1]) ? sets[0] : sets[1];
	p[S] = A.s; p[E] = [A.e, eyz[0], eyz[1]]; p[Wr] = we;
	return { miss: A.miss, w: we, s: A.s };
}
// The other hand of a two-handed weapon: on the haft at `spot`, the wrist turned so
// the fingers close round it (less so the more the haft runs along the forearm).
function armOff(p, chest, hand, spot, d, prev) {
	const OS = hand + "S", OE = hand + "E", OW = hand + "W", ST = Core.STOCK;
	const off = [ST[OW][0][0] - ST[OW][1][0], ST[OW][0][1] - ST[OW][1][1] - 0.25, ST[OW][0][2] - ST[OW][1][2]];
	const ref = prev || (hand === "L" ? [50, 0, -15] : [50, 0, 15]); // an arm held easily in front, elbow a little out
	let B = solveArm(chest, hand, ref, off, spot, null);
	let lw = [0, 0, 0];
	const handR = Core.link(B.le, OW, [0, 0, 0]).r;
	const gy = Core.rot(Core.mul3(handR, tr(RX90)), [0, 1, 0]); // the hand's grip axis in the world
	const sgn = vdot(gy, d) >= 0 ? 1 : -1, want = [d[0] * sgn, d[1] * sgn, d[2] * sgn];
	const ang = Math.acos(clamp(vdot(gy, want), -1, 1)) * D;
	const turn = ang * clamp((90 - ang) / 35, 0, 1);
	if (turn > 0.5) {
		const wr2 = Core.mul3(turnTo(gy, arc(gy, want, turn / ang)), handR);
		const q2 = Core.rot(wr2, [0, -0.25, 0]), j2 = Core.rot(wr2, ST[OW][1]);
		const B2 = solveArm(chest, hand, B.s, ST[OW][0], [spot[0] - q2[0] + j2[0], spot[1] - q2[1] + j2[1], spot[2] - q2[2] + j2[2]], null);
		const jl = Core.mul3(tr(B2.le.r), wr2);
		lw = [Math.atan2(-jl[5], jl[8]) * D, Math.asin(clamp(jl[2], -1, 1)) * D, Math.atan2(-jl[1], jl[0]) * D];
		B = B2;
	}
	p[OS] = B.s; p[OE] = [B.e, 0, 0]; p[OW] = lw; p.free = true;
	return { miss: B.miss, b: B.s };
}
const bodyCopy = pose => { const p = {}; for (const k in pose) p[k] = Array.isArray(pose[k]) ? pose[k].slice() : pose[k]; if (!p.N) p.N = [0, 0, 0]; return p; };
const drawnGrip = (pose, weapon, hand) => Core.weaponAt(Core.solve(Object.assign({}, pose, { free: true }), weapon), hand, weapon, 0).g;

// A small search over a few numbers (hand offsets, chest turn): fn(v) -> cost.
function search(v0, steps, fn, rounds) {
	let v = v0.slice(), best = fn(v), step = steps.slice();
	for (let it = 0; it < (rounds || 14); it++) {
		let moved = false;
		for (let k = 0; k < v.length; k++) for (const sg of [1, -1]) {
			const t = v.slice(); t[k] += sg * step[k];
			const c = fn(t);
			if (c < best - 1e-5) { best = c; v = t; moved = true; }
		}
		if (!moved) { step = step.map(x => x * 0.5); if (step[0] < 0.04) break; }
	}
	fn(v);
	return v;
}

function liftOffFloor(pose, weapon, gp, gr) {
	const ground = Core.groundOf(Core.solve(Object.assign({}, pose, { free: true }), null)) + 0.06;
	for (let it = 0; it < 3; it++) {
		const up = [gr[1], gr[4], gr[7]];
		const tipY = gp[1] + up[1] * weapon.reach, buttY = gp[1] - up[1] * weapon.butt;
		const low = Math.min(tipY, buttY);
		if (low >= ground) break;
		// tip the low end up: turn the axis toward the vertical by the angle that clears it
		const len = tipY < buttY ? weapon.reach : weapon.butt, sgn = tipY < buttY ? 1 : -1;
		const want = clamp((ground - gp[1]) / len, -1, 1) * sgn; // the axis's new height component
		const flat = Math.hypot(up[0], up[2]) || 1e-6, nf = Math.sqrt(Math.max(0, 1 - want * want));
		const to = [up[0] / flat * nf, want, up[2] / flat * nf];
		gr = Core.mul3(turnTo(up, to), gr);
	}
	return gr;
}

// ---- the weapon is animated in space, the arms follow ---------------------------
// Between two key poses the weapon's axis swings on the shortest arc from one to the
// other (a clean cutting plane), lagging the body the way the wrist does. Blending
// joint angles instead can send the blade the long way round, through the back.
function rotBetween(Ra, Rb, t) { // Ra turned t of the way to Rb
	const M = Core.mul3(tr(Ra), Rb);
	const ang = Math.acos(clamp((M[0] + M[4] + M[8] - 1) / 2, -1, 1));
	if (ang < 1e-5) return Ra;
	let ax;
	if (Math.PI - ang > 1e-3) { const k = 2 * Math.sin(ang); ax = [(M[7] - M[5]) / k, (M[2] - M[6]) / k, (M[3] - M[1]) / k]; }
	else { // half a turn: the axis is read from the diagonal
		const x = Math.sqrt(Math.max(0, (M[0] + 1) / 2)), y = Math.sqrt(Math.max(0, (M[4] + 1) / 2)), z = Math.sqrt(Math.max(0, (M[8] + 1) / 2));
		ax = x >= y && x >= z ? [x, (M[1] + M[3]) / (4 * x), (M[2] + M[6]) / (4 * x)] : y >= z ? [(M[1] + M[3]) / (4 * y), y, (M[5] + M[7]) / (4 * y)] : [(M[2] + M[6]) / (4 * z), (M[5] + M[7]) / (4 * z), z];
	}
	const l = Math.hypot(ax[0], ax[1], ax[2]) || 1; ax = [ax[0] / l, ax[1] / l, ax[2] / l];
	const a = ang * t, cs = Math.cos(a), sn = Math.sin(a), v = 1 - cs;
	const R = [cs + ax[0] * ax[0] * v, ax[0] * ax[1] * v - ax[2] * sn, ax[0] * ax[2] * v + ax[1] * sn,
		ax[1] * ax[0] * v + ax[2] * sn, cs + ax[1] * ax[1] * v, ax[1] * ax[2] * v - ax[0] * sn,
		ax[2] * ax[0] * v - ax[1] * sn, ax[2] * ax[1] * v + ax[0] * sn, cs + ax[2] * ax[2] * v];
	return Core.mul3(Ra, R);
}
const unit = v => { const l = Math.hypot(v[0], v[1], v[2]) || 1; return [v[0] / l, v[1] / l, v[2] / l]; };
function arc(a, b, t) { // unit vector a swung t of the way to b
	const ang = Math.acos(clamp(vdot(a, b), -1, 1));
	if (ang < 1e-4) return a;
	const s = Math.sin(ang), k0 = Math.sin((1 - t) * ang) / s, k1 = Math.sin(t * ang) / s;
	return unit([a[0] * k0 + b[0] * k1, a[1] * k0 + b[1] * k1, a[2] * k0 + b[2] * k1]);
}
// Where the weapon should be on a frame: the hand where the blended arm puts it, the
// axis on the arc between the two keys the frame lies between.
function weaponTarget(at, weapon, hand) {
	const g = drawnGrip(at.pose, weapon, hand), m = at.mix;
	if (!m) return g;
	const ga = drawnGrip(m.a, weapon, hand), gb = drawnGrip(m.b, weapon, hand);
	// The hand goes from its place in one key to its place in the next round the shoulder,
	// measured in the chest's own frame, so it is carried by the body as the body turns.
	// If the short way would take it in across the body it goes out past the arm's own side.
	const frame = pose => { const c = Core.solve(Object.assign({}, pose, { free: true }), null).W, j = Core.rot(c.r, Core.STOCK[hand + "S"][0]); return { c, sj: [c.p[0] + j[0], c.p[1] + j[1], c.p[2] + j[2]] }; };
	const local = (pose, pt) => { const f = frame(pose), q = vsub(pt, f.sj), r = f.c.r; return [r[0] * q[0] + r[3] * q[1] + r[6] * q[2], r[1] * q[0] + r[4] * q[1] + r[7] * q[2], r[2] * q[0] + r[5] * q[1] + r[8] * q[2]]; };
	{
		const la = local(m.a, ga.p), lb = local(m.b, gb.p), ra = Math.hypot(la[0], la[1], la[2]) || 1e-6, rb = Math.hypot(lb[0], lb[1], lb[2]) || 1e-6;
		const da = [la[0] / ra, la[1] / ra, la[2] / ra], db = [lb[0] / rb, lb[1] / rb, lb[2] / rb];
		const oh = (m.o || 0) * 0.5, up = m.lin !== undefined ? 0.8 * m.t + 0.2 * m.lin : oh ? clamp((m.t - oh) / (1 - oh), 0, 1) : m.t; // the arm's share of the blend
		// Three ways to go: round the shoulder (a swing), straight across (a short move in
		// front of the chest), or round the shoulder by the arm's own side. The first that
		// keeps the hand out of the trunk and off its own shoulder all the way is taken.
		const sd = hand === "R" ? 1 : -1, via = unit([sd, -0.3, -0.3]);
		const a1 = Math.acos(clamp(vdot(da, via), -1, 1)), a2 = Math.acos(clamp(vdot(via, db), -1, 1)), cutAt = a1 / Math.max(1e-6, a1 + a2);
		const ways = [
			x => { const dd = arc(da, db, x), l = ra + (rb - ra) * x; return [dd[0] * l, dd[1] * l, dd[2] * l]; },
			x => [la[0] + (lb[0] - la[0]) * x, la[1] + (lb[1] - la[1]) * x, la[2] + (lb[2] - la[2]) * x],
			x => { const dd = x < cutAt ? arc(da, via, x / Math.max(1e-6, cutAt)) : arc(via, db, (x - cutAt) / Math.max(1e-6, 1 - cutAt)), l = ra + (rb - ra) * x; return [dd[0] * l, dd[1] * l, dd[2] * l]; },
		];
		// each is marked on how much of it lies in the trunk or jammed against the shoulder,
		// then on its length
		const cost = way => {
			let k = 0, far = 0, was = way(0);
			for (let q = 1; q <= 10; q++) {
				const l = way(q / 10), cx = l[0] + sd, cy = l[1] + 0.56, cz = l[2];
				far += Math.hypot(l[0] - was[0], l[1] - was[1], l[2] - was[2]); was = l;
				if (q === 10) break;
				if (Math.abs(cx) < 1.0 && Math.abs(cz) < 0.55 && cy < 1.1 && cy > -1.5) k += 2; // in the trunk
				else if (Math.hypot(l[0], l[1], l[2]) < 0.6) k++; // jammed against the shoulder
			}
			return k * 10 + far;
		};
		// a swing goes round the shoulder unless that is much the longer or the dirtier way
		let pick = ways[0], least = cost(ways[0]) - 1.5;
		for (const q of [1, 2]) { const b = cost(ways[q]); if (b < least) { least = b; pick = ways[q]; } }
		const f = frame(at.pose), w = Core.rot(f.c.r, pick(up));
		g.p = [f.sj[0] + w[0], f.sj[1] + w[1], f.sj[2] + w[2]];
	}
	// the weapon turns late, as the wrist does, but a blow of three or four frames still
	// has to show its arc: in the strike the turn is spread over every frame of it
	const o = (m.o || 0) * 0.35;
	const u = m.lin !== undefined ? 0.6 * m.t + 0.4 * m.lin : o ? clamp((m.t - o) / (1 - o), 0, 1) : m.t;
	const ua = [ga.r[1], ga.r[4], ga.r[7]], ub = [gb.r[1], gb.r[4], gb.r[7]];
	const ang = Math.acos(clamp(vdot(ua, ub), -1, 1)) * D;
	let d;
	// Which way round is decided by the arm: mid-swing a weapon carries on the line of
	// the arm, out from the chest through the hand. If the short way would point it back
	// in at the body instead (a mace hanging behind the back does not swing down through
	// the legs to come forward, it goes over the top), it goes round by the arm's line.
	const mid = Core.blend(m.a, m.b, 0.5, 0), parts = Core.solve(Object.assign({}, mid, { free: true }), null);
	const hp = Core.gripOf(parts, hand).p, via = unit([hp[0] - parts.W.p[0], hp[1] - parts.W.p[1] + 0.4, hp[2] - parts.W.p[2]]);
	if (ang < 150 && (ang < 60 || vdot(arc(ua, ub, 0.5), via) > -0.1)) d = arc(ua, ub, u);
	else {
		const a1 = Math.acos(clamp(vdot(ua, via), -1, 1)), a2 = Math.acos(clamp(vdot(via, ub), -1, 1)), cut = a1 / Math.max(1e-6, a1 + a2);
		d = u < cut ? arc(ua, via, u / Math.max(1e-6, cut)) : arc(via, ub, (u - cut) / Math.max(1e-6, 1 - cut));
	}
	const R = rotBetween(ga.r, gb.r, u);
	return { p: g.p, r: Core.mul3(turnTo([R[1], R[4], R[7]], d), R) };
}

// A key pose part of the way from one key to another, made the same way: the body
// blends, the weapon swings on its arc, and the weapon arm is set to hold it.
function keyBetween(a, b, t, weapon, hands) {
	const body = bodyCopy(Core.blend(a, b, t, 0));
	for (const h of hands) {
		const g = weaponTarget({ pose: body, mix: { a, b, t, o: 0 } }, weapon, h);
		const chest = Core.solve(Object.assign({}, body, { free: true }), null).W;
		armMain(body, chest, h, g.p, g.r, null);
	}
	delete body.free;
	return body;
}

// Keeps a weapon, and the hand on it, out of the body. The trunk is taken as an
// upright oval column in the chest's own frame (wider than it is deep, hips to
// shoulders), the head as a ball. Returns how far, and which way, the weapon has to
// move to clear them: sideways out of the trunk, straight away from the head (so a
// hand that would be inside the head goes over it).
function clearOfBody(parts, gp, d, weapon, side) {
	const c = parts.W, HX = 1.08, HZ = 0.62, hd = parts.N.p, HR = 0.74;
	const loc = v => { const q = vsub(v, c.p); return [c.r[0] * q[0] + c.r[3] * q[1] + c.r[6] * q[2], c.r[1] * q[0] + c.r[4] * q[1] + c.r[7] * q[2], c.r[2] * q[0] + c.r[5] * q[1] + c.r[8] * q[2]]; };
	// every point that is inside pushes its own way, weighted by how deep it is: the
	// answer changes smoothly as the weapon moves, it does not switch from point to point
	let worst = 0, sum = [0, 0, 0], wt = 0;
	const add = (pen, v) => { if (pen <= 0) return; worst = Math.max(worst, pen); sum[0] += v[0] * pen; sum[1] += v[1] * pen; sum[2] += v[2] * pen; wt += pen; };
	for (const seg of [[0, 0], [-weapon.butt, -0.55], [0.55, weapon.reach]]) {
		const fist = seg[0] === 0 && seg[1] === 0 ? 0.12 : 0; // the hand is thicker than the haft
		if (!fist && seg[1] <= seg[0]) continue;
		for (let i = 0; i <= (fist ? 0 : 8); i++) {
			const t = seg[0] + (seg[1] - seg[0]) * i / 8;
			const pt = [gp[0] + d[0] * t, gp[1] + d[1] * t, gp[2] + d[2] * t];
			// the head
			const hv = vsub(pt, hd), hl = Math.hypot(hv[0], hv[1], hv[2]), hpen = HR + fist - hl;
			if (hpen > 0) {
				const up = hl < 0.1 ? [0, 1, 0] : [hv[0] / hl, hv[1] / hl, hv[2] / hl];
				add(hpen, [up[0] * hpen, up[1] * hpen, up[2] * hpen]);
			}
			// the trunk; the column fades out over its ends, so the push fades in instead of switching on
			const q = loc(pt);
			const fade = clamp((q[1] + 2.4) / 0.5, 0, 1) * clamp((1.15 - q[1]) / 0.4, 0, 1);
			if (fade <= 0) continue;
			let x = q[0] / (HX + fist), z = q[2] / (HZ + fist);
			const r = Math.hypot(x, z), pen = (1 - r) * fade;
			if (pen > 0) {
				// straight out from the column; near dead centre, leaning out to the weapon hand's side and forward
				const k = clamp(1 - r / 0.3, 0, 1); x += side * 0.25 * k; z -= 0.12 * k;
				const l = Math.hypot(x, z) || 1;
				add(pen, Core.rot(c.r, [x / l * (HX + fist) * pen, 0, z / l * (HZ + fist) * pen]));
			}
		}
	}
	return { pen: worst, push: wt ? [sum[0] / wt, sum[1] / wt, sum[2] / wt] : sum };
}
// Fits one frame: the weapon is wanted at gp, turned gr. It is moved only as far as
// it must be: out of the trunk, to within the weapon arm's reach, and (two hands) to
// where the other hand can reach the haft. Every step is a plain projection, the same
// for the same input, so a smooth course in gives a smooth course out.
// opt.line: a thrust's direction; on it the weapon may only slide along the line.
function fitFrame(pose, weapon, hand, gp, gr, two, state, opt) {
	opt = opt || {};
	const p = bodyCopy(pose), other = hand === "R" ? "L" : "R", side = hand === "R" ? 1 : -1, ST = Core.STOCK, line = opt.line, REACH = 1.74;
	const w0 = p.W[1], n0 = p.N[1];
	let parts, chest, sj, so;
	const body = yaw => { // the chest turned by yaw from where it was drawn; the head keeps looking where it looked
		p.W[1] = w0 + yaw; p.N[1] = n0 - yaw;
		parts = Core.solve(Object.assign({}, p, { free: true }), null); chest = parts.W;
		const joint = h => { const j = Core.rot(chest.r, ST[h + "S"][0]); return [chest.p[0] + j[0], chest.p[1] + j[1], chest.p[2] + j[2]]; };
		sj = joint(hand); so = joint(other);
	};
	body(0);
	gr = liftOffFloor(p, weapon, gp, gr);
	const d = [gr[1], gr[4], gr[7]];
	gp = gp.slice();
	const move = (v, k) => { // along the line only, if there is one
		if (line) { const al = vdot(v, line); v = [line[0] * al, line[1] * al, line[2] * al]; }
		gp[0] += v[0] * k; gp[1] += v[1] * k; gp[2] += v[2] * k;
	};
	// where on the haft the other hand goes: a place it reaches with the elbow easy (an
	// arm's comfortable length from its shoulder, not jammed against it), and near where
	// it held on the frame before, so the hand slides along the haft and never hops
	const haft = () => {
		const lo = weapon.left[0], hi = weapon.left[1];
		let best = null;
		for (let i = 0; i <= 24; i++) {
			const t = lo + (hi - lo) * i / 24, q = [gp[0] + d[0] * t, gp[1] + d[1] * t, gp[2] + d[2] * t];
			const dist = Math.hypot(q[0] - so[0], q[1] - so[1], q[2] - so[2]);
			const over = Math.max(0, dist - REACH), cost = (dist - 1.25) ** 2 + 30 * over * over + (state.t !== undefined ? 0.5 * (t - state.t) ** 2 : 0);
			if (!best || cost < best.cost) best = { t, p: q, cost, dist };
		}
		return best;
	};
	const offDist = () => haft().dist;
	let yaw = 0;
	for (let round = 0; round < 14; round++) {
		if (two) {
			// The other hand must reach the haft. The chest turns toward it first (up to 40
			// degrees), as a body does to get both hands on a weapon held out to one side.
			const far = offDist() - REACH;
			if (far > 0 && Math.abs(yaw) < 40) {
				body(yaw + 2); const up = offDist(); body(yaw - 2); const dn = offDist();
				const g = (up - dn) / 4; // studs per degree
				yaw = clamp(yaw - clamp(far * g / (g * g + 0.00004), -10, 10), -40, 40);
				body(yaw);
			}
		}
		if (!line) {
			const c = clearOfBody(parts, gp, d, weapon, side); // out of the body
			if (c.pen > 0) move(c.push, 0.8);
			const v = vsub(gp, sj), dist = Math.hypot(v[0], v[1], v[2]) || 1e-6; // within the weapon arm's reach, and not jammed against its shoulder
			if (dist > 1.75) move([-v[0] / dist, -v[1] / dist, -v[2] / dist], dist - 1.75);
			else if (dist < 0.8) move([v[0] / dist, v[1] / dist, v[2] / dist], 0.8 - dist);
		}
		if (two) {
			// What the turn could not do: the weapon comes toward that hand's shoulder, by
			// the least it has to (the nearest place on the haft's grip is brought into reach).
			const h = haft().p, v = vsub(so, h), dist = Math.hypot(v[0], v[1], v[2]) || 1e-6;
			if (dist > REACH) move([v[0] / dist, v[1] / dist, v[2] / dist], (dist - REACH) * (line ? 1.5 : 1));
		}
	}
	let A = armMain(p, chest, hand, gp, gr, state.main, opt.keepRoll);
	// on a thrust's line a hand that cannot reach its place slides along the line to where it can
	for (let k = 0; line && k < 6 && A.miss > 0.02; k++) {
		// toward the place on the line nearest the shoulder, never past it
		const foot = vdot(vsub(sj, gp), line), sl = Math.sign(foot) * Math.min(Math.abs(foot), A.miss * 1.4);
		if (Math.abs(sl) < 0.01) break;
		gp = [gp[0] + line[0] * sl, gp[1] + line[1] * sl, gp[2] + line[2] * sl];
		Object.assign(p, { [hand + "S"]: pose[hand + "S"].slice(), [hand + "E"]: pose[hand + "E"].slice(), [hand + "W"]: pose[hand + "W"].slice() });
		A = armMain(p, chest, hand, gp, gr, state.main, opt.keepRoll);
	}
	state.main = { w: A.w, s: A.s };
	if (two) {
		gp = drawnGrip(p, weapon, hand).p; // the haft is where the weapon hand really is
		const at = haft();
		const B = armOff(p, chest, other, at.p, d, state.off);
		state.off = B.b; state.t = at.t;
	}
	return p;
}

// Every weapon row: the weapon is placed, then the arms are solved to hold it.
// A thrust travels on a line: the weapon's axis at contact, aimed straight ahead (a
// drawn pitch within a few degrees of level is kept; a point-down stab keeps its
// angle). The chamber pulls straight back along it, the strike goes straight out, the
// recovery comes straight home, and only then does the weapon leave the line.
const CHEST_Y = (() => { const p = Core.solve({ free: true }, null); return p.W.p[1] - Core.groundOf(p); })(); // a standing chest, from the ground
function weaponRow(row, weapon) {
	const main = row.hand === "L" ? "L" : "R", two = weapon.hands === 2;
	const hands = weapon.hands === "dual" ? ["R", "L"] : [main];
	const [a, b, c] = row.f;
	const snap = Math.min(4, Math.max(2, Math.round(a * 0.3))), windEnd = (a - snap) * 0.6, f1 = c * 0.38;
	const thrust = row.kind === "thrust";
	let dir = null, anchor = null, chamberOnLine = false;
	if (thrust) {
		const rc = Core.poseAt(row, a), gc = drawnGrip(rc.pose, weapon, main), upc = [gc.r[1], gc.r[4], gc.r[7]];
		const drawnPitch = Math.asin(clamp(upc[1], -1, 1)) * D;
		const pitch = (drawnPitch < -12 ? drawnPitch : clamp(drawnPitch, -6, 4)) / D;
		// a shaft carried at the flank is aimed in at the centre line, where the target is
		const inward = two && weapon.left[1] - weapon.left[0] > 1.2 ? -(gc.p[0] - Core.solve(Object.assign({}, rc.pose, { free: true }), null).W.p[0]) / (weapon.reach + 1) : 0;
		dir = unit([inward * Math.cos(pitch), Math.sin(pitch), -Math.cos(pitch)]);
		// contact first: it fixes where the line runs
		const gx = gc.p[0];
		const pc = fitFrame(rc.pose, weapon, main, [gx, gc.p[1], gc.p[2]], Core.mul3(turnTo(upc, dir), gc.r), two, {});
		const g0 = drawnGrip(pc, weapon, main).p;
		// in the world: the body has stepped, and it stands on the ground however it is crouched
		anchor = [g0[0], g0[1] - Core.groundOf(Core.solve(Object.assign({}, pc, { free: true }), null)), g0[2] - rc.step];
		// Two kinds of chamber. Drawn close beside the line (a hilt at the hip): the hand
		// keeps its drawn place and only the point is laid on the line. Drawn far from it
		// (a stab cocked beside the head): the whole weapon is brought onto the line in the
		// wind-up and driven straight down it.
		const ra = Core.poseAt(row, Math.round(windEnd)), ga = drawnGrip(ra.pose, weapon, main).p;
		const org = [anchor[0], anchor[1] + Core.groundOf(Core.solve(Object.assign({}, ra.pose, { free: true }), null)), anchor[2] + ra.step];
		const v = vsub(ga, org), al = vdot(v, dir);
		chamberOnLine = Math.hypot(v[0] - dir[0] * al, v[1] - dir[1] * al, v[2] - dir[2] * al) > 0.8;
		// The game aims a thrusting weapon along the path its hand travels from the wind-up
		// pose to the hit pose, so a chamber drawn beside the line must itself be the start
		// of the line: from where the hand is chambered, straight at the middle of the
		// target's chest, and the hand goes out along it. Never more than a few degrees
		// up: a thrust from the hip lands in the belly, it does not climb.
		if (!chamberOnLine && drawnPitch >= -12) {
			const kf = a - snap - 1, rk = Core.poseAt(row, kf), gk = drawnGrip(rk.pose, weapon, main).p;
			const G = [gk[0], gk[1] - Core.groundOf(Core.solve(Object.assign({}, rk.pose, { free: true }), null)), gk[2] - rk.step];
			const T = [0, CHEST_Y, anchor[2] - weapon.reach];
			const flat = Math.hypot(T[0] - G[0], T[2] - G[2]), rise = clamp(Math.atan2(T[1] - G[1], flat) * D, -10, 5) / D;
			dir = unit([(T[0] - G[0]) / flat * Math.cos(rise), Math.sin(rise), (T[2] - G[2]) / flat * Math.cos(rise)]);
			anchor = G;
			chamberOnLine = true;
		}
	}
	const states = { R: {}, L: {} }, memo = [], n = a + b + c;
	for (let fr = 0; fr < n; fr++) {
		const at = Core.poseAt(row, fr), r = fr - a - b;
		let p = at.pose;
		for (const h of hands) {
			const g = weaponTarget(Object.assign({}, at, { pose: p }), weapon, h);
			let gp = g.p, gr = g.r, opt = null;
			if (thrust && h === main) {
				const u = fr / windEnd;
				const w = fr < windEnd ? u * u * (3 - 2 * u) : r < f1 ? 1 : 1 - Math.min(1, (r - f1) / Math.max(1, (c - f1) * 0.8));
				if (w > 0.001) {
					const up = [gr[1], gr[4], gr[7]], org = [anchor[0], anchor[1] + Core.groundOf(Core.solve(Object.assign({}, p, { free: true }), null)), anchor[2] + at.step];
					const along = vdot(vsub(gp, org), dir);
					const on = [org[0] + dir[0] * along, org[1] + dir[1] * along, org[2] + dir[2] * along];
					// The point goes onto the line first and stays there: through the wind-up the
					// hand keeps its drawn place (the chamber at the hip is the pose the game is
					// given) and the weapon is turned about the hand until its point is on the
					// line. The hand itself joins the line as the blow goes out, and from contact
					// until the weapon is drawn back it may only slide along it.
					const s0 = a - snap, hu = clamp((fr - s0) / Math.max(1, a - s0), 0, 1);
					const wh = chamberOnLine ? w : fr < a ? hu * hu * (3 - 2 * hu) : w, eh = wh * wh * (3 - 2 * wh), e = w * w * (3 - 2 * w);
					gp = [gp[0] + (on[0] - gp[0]) * eh, gp[1] + (on[1] - gp[1]) * eh, gp[2] + (on[2] - gp[2]) * eh];
					const off = vsub(gp, on), perp = Math.hypot(off[0], off[1], off[2]), ahead = along + Math.sqrt(Math.max(0.01, weapon.reach * weapon.reach - perp * perp));
					const toPoint = chamberOnLine ? dir : unit(vsub([org[0] + dir[0] * ahead, org[1] + dir[1] * ahead, org[2] + dir[2] * ahead], gp));
					gr = Core.mul3(turnTo(up, arc(up, toPoint, e)), gr);
					if (wh >= 0.999) opt = { line: dir }; // on the line the hand may only slide along it
				}
			}
			p = fitFrame(p, weapon, h, gp, gr, two, states[h], opt);
		}
		memo[fr] = p;
	}
	return Core.bake(row, weapon, (pose, fr) => memo[fr]);
}
function bakeRow(row, weapon) {
	if (weapon.kind === "fist" || !row.f) return Core.bake(row, weapon);
	return weaponRow(row, weapon);
}
const sheets = DEFS.map(sheet);
const ONLY = (process.env.SHEETS || "").split(",").filter(Boolean);
for (const sh of sheets) if (!ONLY.length || ONLY.includes(sh.id)) for (const row of sh.rows) row.frames = bakeRow(row, sh.weapon);
module.exports = { sheets, P, LEGS, mirror, _dbg: { fitFrame, clearOfBody, weaponTarget, drawnGrip, inBody } };
