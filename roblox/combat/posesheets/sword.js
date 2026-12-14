// Key pose sheet: arming sword (pilot). Angles are the game's own pose format.
const GUARD = { RS: [60, 0, 30], RE: [80, 0, 0], RW: [-5, 0, 0], LS: [20, 0, -15], LE: [40, 0, 0], R: [0, 15, 0], RH: [15, 0, 0], LH: [-10, 0, 0], RK: [-10, 0, 0], LK: [-15, 0, 0] };
// Poses are written against the target line, then turned into joint angles:
//   yawR / yawW  hips and chest turn (left is positive), lean  chest pitch (forward is negative)
//   arm = { up, fore, blade, left }: pitch of the upper arm, forearm and blade in the
//   plane of the arm (0 down / 90 forward / 180 up for the limbs; 0 forward / 90 up for
//   the blade) and how far left of the target line that plane points.
const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
function P(o) {
	const yaw = (o.yawR || 0) + (o.yawW || 0), lean = o.lean || 0;
	const a = o.arm;
	const pose = {
		R: [0, o.yawR || 0, 0], W: [lean, o.yawW || 0, 0],
		N: [-lean * 0.6 + (o.nod || 0), clamp((o.look || 0) - yaw, -65, 65), 0],
		RS: [a.up - lean, a.y || 0, a.z !== undefined ? a.z : yaw - a.left], RE: [a.fore - a.up, 0, 0], RW: [a.blade - a.fore, 0, 0],
		LS: o.off[0], LE: [o.off[1], 0, 0],
	};
	return Object.assign(pose, o.legs);
}
const COIL = { LH: [30, 0, 0], LK: [-44, 0, 0], RH: [-26, 0, 6], RK: [-34, 0, 0] }; // weight back, left foot leading
const PASS = { RH: [50, 0, 0], RK: [-50, 0, 0], LH: [-35, 0, 0], LK: [-8, 0, 0], LA: [15, 0, 0] }; // right foot passes forward
const DEEP = { RH: [66, 0, 0], RK: [-74, 0, 0], LH: [-48, 0, 0], LK: [-4, 0, 0], LA: [26, 0, 0] };
const STEP = { RH: [34, 0, 0], RK: [-32, 0, 0], LH: [-22, 0, 0], LK: [-10, 0, 0] };
const LEFT = { LH: [40, 0, 0], LK: [-30, 0, 0], RH: [-28, 0, 0], RK: [-8, 0, 0], RA: [20, 0, 0] }; // left foot steps through
const m = (...p) => Object.assign({}, ...p);
const READY = P({ yawR: -20, yawW: -12, arm: { up: 40, fore: 150, blade: 115, left: -25 }, off: [[45, 0, -10], 55], legs: { LH: [28, 0, 0], LK: [-34, 0, 0], RH: [-14, 0, 8], RK: [-24, 0, 0] } });

const now = (w, h, f) => [{ label: "guard", pose: GUARD }, { label: "wind-up", pose: m(GUARD, w) }, { label: "contact", pose: h, hit: true }, { label: "follow", pose: f }];
const A = {
	Sword1: [{ RS: [150, 0, 40], RE: [40, 0, 0], RW: [0, 0, 0], LS: [30, 0, -20], LE: [40, 0, 0], W: [5, -30, 0] },
		{ RS: [60, 0, -40], RE: [0, 0, 0], RW: [-40, 0, 0], LS: [15, 0, -25], LE: [30, 0, 0], W: [-10, 30, 0], RH: [25, 0, 0], RK: [-15, 0, 0], LH: [-10, 0, 0] },
		{ RS: [35, 0, -60], RE: [0, 0, 0], RW: [-45, 0, 0], LS: [10, 0, -30], LE: [30, 0, 0], W: [-14, 40, 0], RH: [25, 0, 0], RK: [-15, 0, 0], LH: [-10, 0, 0] }],
	Sword2: [{ RS: [20, 0, -50], RE: [30, 0, 0], RW: [-40, 0, 0], LS: [20, 0, -30], LE: [30, 0, 0], W: [-10, 35, 0], RK: [-25, 0, 0], LK: [-25, 0, 0] },
		{ RS: [100, 0, 35], RE: [0, 0, 0], RW: [-60, 0, 0], LS: [20, 0, -30], LE: [30, 0, 0], W: [0, -25, 0] },
		{ RS: [120, 0, 45], RE: [10, 0, 0], RW: [-50, 0, 0], LS: [20, 0, -30], LE: [30, 0, 0], W: [5, -32, 0] }],
	Sword3: [{ RS: [90, 0, 90], RE: [60, 0, 0], RW: [-20, 0, 0], LS: [40, 0, -20], LE: [40, 0, 0], W: [0, -40, 0] },
		{ RS: [85, 0, -30], RE: [0, 0, 0], RW: [-80, 0, 0], LS: [15, 0, -35], LE: [30, 0, 0], W: [-5, 35, 0], RH: [20, 0, 0], RK: [-15, 0, 0] },
		{ RS: [80, 0, -55], RE: [0, 0, 0], RW: [-80, 0, 0], LS: [10, 0, -40], LE: [30, 0, 0], W: [-5, 45, 0], RH: [20, 0, 0], RK: [-15, 0, 0] }],
	Shove: [{ RS: [40, 0, 10], RE: [120, 0, 0], RW: [-30, 0, 0], LS: [50, 0, 30], LE: [90, 0, 0], W: [0, -40, 0], R: [0, 10, 0], RK: [-25, 0, 0], LK: [-25, 0, 0] },
		{ RS: [95, 0, -10], RE: [20, 0, 0], RW: [60, 0, 0], LS: [90, 0, 20], LE: [20, 0, 0], W: [-15, 20, 0], R: [-10, 0, 0], RH: [35, 0, 0], RK: [-30, 0, 0] },
		{ RS: [98, 0, -10], RE: [15, 0, 0], RW: [60, 0, 0], LS: [92, 0, 20], LE: [15, 0, 0], W: [-18, 22, 0], R: [-10, 0, 0], RH: [35, 0, 0], RK: [-30, 0, 0] }],
	Heavy: [{ RS: [170, 0, 20], RE: [60, 0, 0], RW: [20, 0, 0], LS: [120, 0, -30], LE: [30, 0, 0], W: [15, -35, 0], R: [0, 15, 0], RK: [-15, 0, 0] },
		{ RS: [50, 0, -25], RE: [0, 0, 0], RW: [-45, 0, 0], LS: [30, 0, -10], LE: [20, 0, 0], W: [-25, 25, 0], RH: [40, 0, 0], RK: [-35, 0, 0], LH: [-25, 0, 0] },
		{ RS: [30, 0, -45], RE: [0, 0, 0], RW: [-45, 0, 0], LS: [25, 0, -15], LE: [20, 0, 0], W: [-30, 32, 0], RH: [40, 0, 0], RK: [-35, 0, 0], LH: [-25, 0, 0] }],
};

module.exports = {
	title: "Key poses: arming sword",
	search: "A key pose sheet for a sword fighting moveset in a game. Each row shows one attack or defence as a strip of blocky figures: anticipation, contact, follow-through and recovery, with the path of the sword point drawn in. A reviewer reads it to approve or correct poses before they are animated. Dark page, storyboard style.",
	lede: "A pilot sheet for one weapon. Each row is one move, drawn from the game's own skeleton so that an approved pose goes straight into the animation. The large figures are what I propose. Under each row are its timing, the same poses as plain silhouettes, and a small grey strip of the move as it plays today. Nothing here is animated yet.",
	weapon: { reach: 3.45, butt: 1.0, guardAt: 0.25, wide: 0.3, cross: 0.9 },
	view: { yaw: 232, pitch: 10, scale: 27 },
	rules: [
		["Feel comes first", "The character must answer the button within about 100 ms. So wind-ups stay short on lights, and the weight is shown in the recovery instead, where it costs the player nothing."],
		["Anticipation is the tell", "The bigger the hit, the longer and clearer the wind-up. A heavy is readable from its first pose alone. Light wind-ups are a few frames: felt more than seen."],
		["Silhouette", "Every key pose must read as a black shape: weapon clear of the body, limbs not overlapping. The white strip under each move is that test."],
		["Fast in, slow out", "A weapon that moves at an even speed looks weightless. The strike takes 3 to 5 frames, then the pose is held and eases out so the eye can catch it."],
		["Hold the contact pose, freeze on hit", "The strongest pose of the move sits on the hit frame and is held. A hit that lands freezes both fighters for a few frames, longer for heavier blows."],
		["The body leads, the weapon follows", "Hips, then chest, then arm, then blade, each a frame or two behind the last. The follow-through carries past the target and the head settles last."],
		["Exaggerate", "Poses are pushed past what is realistic, because the camera is far away: deeper lunges, more twist, a bigger arc."],
		["Every recovery is the next wind-up", "Each move ends where the next one starts, so a string flows without popping back to the guard. The string escalates: each hit is bigger and slower than the last."],
		["Commitment", "No cancelling before the hit except by feint. The next input is accepted about 70% of the way through the recovery. Earlier feels automatic, later feels stuck."],
		["One line of action", "Each key pose is built on a single curve from the back foot through the spine to the weapon point."],
	],
	sources: [
		["Cooper, The 12 principles of animation in video games", "https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games"],
		["Cooper, Game Anim: the five fundamentals", "https://www.gameanim.com/2024/05/07/game-animation-fundamentals-for-everyone/"],
		["Zhang, Anatomy of an enemy attack in Dark Souls 3", "https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3"],
		["Cartwright via 80.lv, Fluid and powerful animations", "https://80.lv/articles/tips-on-making-fluid-and-powerful-animations"],
		["Williams, Combat canceled", "https://www.gamedeveloper.com/game-platforms/combat-canceled-i-god-of-war-i-action-game-design"],
		["MoCap Online, Sword and melee animation guide", "https://mocaponline.com/blogs/mocap-news/sword-melee-animation-guide"],
	],
	rows: [
		{ title: "Light 1 · Oberhau, the descending cut", frames: "Startup 12 · active 4 · recovery 14", t: { f: [12, 4, 14], stop: 3, note: "Spacing: the blade barely moves for the first 8 frames, then covers the whole arc in 4. Fastest two thirds of the way through, not at the end. One frame of overshoot past the contact pose, then it settles back." }, idea: "The whole body throws the cut: weight loads onto the back leg, the right foot passes forward as the blade falls, and the off hand whips back to counter it.",
			keys: [
				{ label: "Ready", note: "Sunk into the legs, off hand out as a feeler.", pose: READY },
				{ label: "Anticipation", note: "Hips and chest wind right, blade drops behind the head, eyes stay on the target.", pose: P({ yawR: -25, yawW: -40, lean: 8, arm: { up: 140, fore: 225, blade: 165, left: -45 }, off: [[80, 0, -10], 20], legs: COIL }) },
				{ label: "Contact", note: "Passing step, arm at full reach, shoulders past square. Held 3 frames.", hit: true, pose: P({ yawR: 15, yawW: 32, lean: -15, arm: { up: 80, fore: 90, blade: 20, left: 10 }, off: [[-35, 0, -20], 50], legs: PASS }) },
				{ label: "Follow-through", note: "Blade carries past the left knee, chest folds over the front leg.", pose: P({ yawR: 22, yawW: 50, lean: -28, look: 20, arm: { up: 35, fore: 45, blade: -40, left: 60 }, off: [[-48, 0, -16], 40], legs: m(PASS, { RH: [58, 0, 0], RK: [-64, 0, 0], LA: [20, 0, 0] }) }) },
				{ label: "Recovery", note: "Rises into a low left guard, the start of light 2.", pose: P({ yawR: 15, yawW: 22, lean: -8, arm: { up: 30, fore: 80, blade: 10, left: 35 }, off: [[25, 0, -25], 50], legs: STEP }) },
			], now: now(...A.Sword1) },
		{ title: "Light 2 · Unterhau, the rising cut", frames: "Startup 11 · active 4 · recovery 14", t: { f: [11, 4, 14], stop: 3, note: "Spacing: the legs sink first (frames 1 to 7), the hips rise, and the blade leaves last. The arm trails the body by two frames." }, idea: "Starts where light 1 ended. The legs sink, then drive the blade up from the left hip to above the right shoulder.",
			keys: [
				{ label: "Anticipation", note: "Deep crouch, blade trailing low behind the left hip.", pose: P({ yawR: 22, yawW: 50, lean: -20, look: 10, arm: { up: 15, fore: 55, blade: -40, left: 80 }, off: [[40, 0, -35], 70], legs: { RH: [40, 0, 0], RK: [-66, 0, 0], LH: [12, 0, 0], LK: [-58, 0, 0] } }) },
				{ label: "Contact", note: "Legs straighten, left foot steps through, blade rips up across the body.", hit: true, pose: P({ yawR: -8, yawW: -22, lean: 2, arm: { up: 95, fore: 100, blade: 40, left: -5 }, off: [[-26, 0, -28], 36], legs: LEFT }) },
				{ label: "Follow-through", note: "Arm sweeps on over the right shoulder, body opens and lifts onto the toes.", pose: P({ yawR: -20, yawW: -42, lean: 10, arm: { up: 150, fore: 175, blade: 120, left: -50 }, off: [[-40, 0, -32], 24], legs: m(LEFT, { RA: [28, 0, 0] }) }) },
				{ label: "Recovery", note: "Settles with the blade high on the right: loaded for light 3.", pose: P({ yawR: -25, yawW: -42, lean: 2, arm: { up: 95, fore: 165, blade: 175, left: -80 }, off: [[80, 0, -8], 14], legs: COIL }) },
			], now: now(...A.Sword2) },
		{ title: "Light 3 · Mittelhau, the flat cut", frames: "Startup 12 · active 5 · recovery 16", t: { f: [12, 5, 16], stop: 4, note: "Spacing: hips turn on frame 8, shoulders on 10, the arm on 12. The biggest swing of the string, so the longest recovery." }, idea: "A wide horizontal cut at chest height. The hips lead, the shoulders follow, the arm comes last.",
			keys: [
				{ label: "Anticipation", note: "Blade cocked flat behind the right shoulder, off hand points at the target.", pose: P({ yawR: -25, yawW: -50, lean: 2, arm: { up: 95, fore: 170, blade: 185, left: -85 }, off: [[84, 0, -8], 14], legs: COIL }) },
				{ label: "Contact", note: "Hips square, arm straight, blade level. Side step with the right foot.", hit: true, pose: P({ yawR: 15, yawW: 36, lean: -6, arm: { up: 88, fore: 90, blade: 5, left: 5 }, off: [[10, 0, -44], 70], legs: { RH: [42, 0, 12], RK: [-46, 0, 0], LH: [-26, 0, -8], LK: [-8, 0, 0] } }) },
				{ label: "Follow-through", note: "The cut wraps round the body; the back heel lifts.", pose: P({ yawR: 25, yawW: 60, lean: -6, look: 25, arm: { up: 84, fore: 98, blade: 10, left: 80 }, off: [[-10, 0, -50], 60], legs: { RH: [44, 0, 12], RK: [-52, 0, 0], LH: [-32, 0, -8], LK: [-14, 0, 0], LA: [22, 0, 0] } }) },
				{ label: "Recovery", note: "Unwinds, blade drawn back to the right hip: the chamber for the finisher.", pose: P({ yawR: -15, yawW: -16, lean: -4, arm: { up: -15, fore: 95, blade: 5, left: 0, z: 12, y: 28 }, off: [[60, 0, -15], 35], legs: COIL }) },
			], now: now(...A.Sword3) },
		{ title: "Finisher · the long thrust", frames: "Startup 16 · active 5 · recovery 36 (the punish window)", t: { f: [16, 5, 36], stop: 5, cancel: 0.85, note: "Spacing: a long, still coil, then the whole lunge in 3 frames. The slow withdrawal is the price: on a whiff the enemy has over half a second." }, idea: "Replaces the pommel shove. One long line from the back heel to the point, then a slow, heavy withdrawal that can be punished.",
			keys: [
				{ label: "Anticipation", note: "Coiled low, hilt at the hip, off hand measuring the distance.", pose: P({ yawR: -25, yawW: -36, lean: -8, arm: { up: -25, fore: 85, blade: 0, left: 0, z: 14, y: 50 }, off: [[85, 0, -4], 8], legs: { LH: [40, 0, 0], LK: [-60, 0, 0], RH: [-20, 0, 8], RK: [-54, 0, 0] } }) },
				{ label: "Contact", note: "Explosive lunge. Sword arm, shoulders and back leg make one straight line.", hit: true, pose: P({ yawR: 25, yawW: 40, lean: -22, arm: { up: 88, fore: 88, blade: 2, left: 0 }, off: [[-70, 0, -10], 4], legs: DEEP }) },
				{ label: "Follow-through", note: "Sinks onto the front knee as the point drives through.", pose: P({ yawR: 25, yawW: 42, lean: -30, arm: { up: 84, fore: 84, blade: 0, left: 0 }, off: [[-76, 0, -10], 4], legs: m(DEEP, { RH: [76, 0, 0], RK: [-90, 0, 0], LA: [32, 0, 0] }) }) },
				{ label: "Recovery", note: "Blade dragged out, body rises late and upright. Wide open on a whiff.", pose: P({ yawR: 12, yawW: 18, lean: -6, arm: { up: 40, fore: 100, blade: 50, left: 20 }, off: [[-10, 0, -24], 40], legs: STEP }) },
			], now: now(...A.Shove) },
		{ title: "Heavy · Zornhau, the wrath cut", frames: "Startup 26 (hold to charge) · active 5 · recovery 30", t: { f: [26, 5, 30], stop: 6, cancel: 0.8, note: "Spacing: the raised knee and the hanging blade are held nearly still so the defender can read them. The stomp and the cut land on the same frame. The only move with a camera kick." }, idea: "The telegraph is the raised front knee and the blade hanging down the back. It lands as a stomp with the body folding over it.",
			keys: [
				{ label: "Anticipation", note: "Front knee lifts, blade drops behind the shoulder, off arm guards the face. Held while charging.", pose: P({ yawR: -25, yawW: -30, lean: 14, arm: { up: 165, fore: 250, blade: 232, left: -40 }, off: [[112, 0, 36], 78], legs: { RH: [62, 0, 0], RK: [-84, 0, 0], LH: [-6, 0, 0], LK: [-30, 0, 0] } }) },
				{ label: "Contact", note: "Stomp. Arm straight, chest driven down behind the edge. Held 6 frames.", hit: true, pose: P({ yawR: 30, yawW: 34, lean: -38, arm: { up: 55, fore: 58, blade: 0, left: 15 }, off: [[-50, 0, -18], 30], legs: DEEP }) },
				{ label: "Follow-through", note: "Blade bites down beside the left foot, head low.", pose: P({ yawR: 34, yawW: 48, lean: -42, look: 30, arm: { up: 22, fore: 28, blade: -38, left: 70 }, off: [[-60, 0, -14], 20], legs: m(DEEP, { RH: [74, 0, 0], RK: [-90, 0, 0], LA: [30, 0, 0] }) }) },
				{ label: "Recovery", note: "Hauls the blade up from the ground, shoulders still turned.", pose: P({ yawR: 22, yawW: 26, lean: -18, arm: { up: 30, fore: 80, blade: -20, left: 40 }, off: [[10, 0, -26], 50], legs: STEP }) },
			], now: now(...A.Heavy) },
		{ title: "Parry · the beat", frames: "Active from frame 1 for 8 frames · 34 frame clip", idea: "One sharp motion across the body, not a held block. On success it ends cocked for the riposte.",
			keys: [
				{ label: "Ready", note: "From guard.", pose: READY },
				{ label: "Deflect", note: "Blade snaps across to the left, point up; weight rocks onto the back foot.", hit: true, pose: P({ yawR: 18, yawW: 24, lean: 6, arm: { up: 70, fore: 165, blade: 95, left: 50 }, off: [[10, 0, -30], 84], legs: { LH: [26, 0, 0], LK: [-30, 0, 0], RH: [-26, 0, 6], RK: [-44, 0, 0] } }) },
				{ label: "Riposte chamber", note: "On success: blade whips back over the right shoulder, weight already forward.", pose: P({ yawR: -22, yawW: -30, lean: 6, arm: { up: 140, fore: 235, blade: 205, left: -40 }, off: [[70, 0, -20], 34], legs: STEP }) },
				{ label: "Whiff", note: "On a miss: the blade overswings wide left and the chest is open.", pose: P({ yawR: 30, yawW: 40, lean: -6, look: 20, arm: { up: 70, fore: 110, blade: 60, left: 100 }, off: [[-20, 0, -40], 40], legs: { LH: [20, 0, 0], LK: [-24, 0, 0], RH: [-16, 0, 6], RK: [-30, 0, 0] } }) },
			] },
		{ sil: true, title: "Block, feint and dodge", frames: "Block: guard up in 6 frames · Feint: first 70% of a light's startup · Roll: 26 frames, invulnerable 2 to 15", idea: "The three answers. The feint must look exactly like light 1 until the blade is checked.",
			keys: [
				{ label: "Block", note: "Hilt at the chest, blade upright on the centre line, off hand braced behind it.", pose: P({ yawR: -10, yawW: -6, lean: -4, arm: { up: 50, fore: 130, blade: 100, left: 12 }, off: [[62, 0, 26], 92], legs: { LH: [30, 0, 0], LK: [-44, 0, 0], RH: [-20, 0, 8], RK: [-40, 0, 0] } }), path: false },
				{ label: "Feint: the check", note: "Light 1's wind-up, then the cut stops dead at the shoulder and the weight never leaves the back leg.", pose: P({ yawR: -20, yawW: -22, lean: -4, arm: { up: 100, fore: 200, blade: 130, left: -30 }, off: [[60, 0, -20], 50], legs: COIL }), path: false },
				{ label: "Roll: dive", note: "Drops the shoulder, blade tucked along the forearm.", pose: { R: [-42, 0, 0], W: [-28, 12, 0], N: [34, 0, 0], RS: [60, 0, 30], RE: [96, 0, 0], RW: [-40, 0, 0], LS: [128, 0, -10], LE: [24, 0, 0], RH: [104, 0, 0], RK: [-118, 0, 0], LH: [28, 0, 0], LK: [-36, 0, 0], LA: [30, 0, 0] }, path: false },
				{ label: "Roll: tuck", note: "Over the shoulder, knees to chest.", pose: { R: [-150, 0, 0], W: [-42, 0, 0], N: [-40, 0, 0], RS: [70, 0, 24], RE: [124, 0, 0], RW: [-30, 0, 0], LS: [80, 0, -10], LE: [118, 0, 0], RH: [118, 0, 0], RK: [-128, 0, 0], LH: [104, 0, 0], LK: [-124, 0, 0] }, path: false },
				{ label: "Roll: rise", note: "Comes up on one knee already facing the enemy, blade forward.", pose: { R: [-6, -14, 0], W: [-14, -8, 0], N: [8, 22, 0], RS: [36, 0, 14], RE: [84, 0, 0], RW: [-56, 0, 0], LS: [50, 0, -16], LE: [50, 0, 0], LH: [86, 0, 0], LK: [-94, 0, 0], RH: [-4, 0, 0], RK: [-98, 0, 0], RA: [44, 0, 0] }, path: false },
			] },
	],
	asks: [
		"Is this the direction: bigger wind-ups, deep passing steps, the off hand and head acting, a clear held contact pose?",
		"Mark any pose that is wrong or weak, by move and pose name, and say what you want instead (for example: heavy anticipation, less knee, more twist).",
		"The finisher: keep the old pommel shove, take this long thrust, or something else?",
		"Once the sword is right I will draw the same sheet for each other weapon before animating any of them.",
	],
};
