// Key pose sheets: draws the game's own pose tables (joint angles in degrees,
// the format of WeaponAnims / Movesets) as figures, so poses can be reviewed
// and corrected before they are animated. Same skeleton maths as Kinematics.lua.
//   node render.js <sheet.js> <out.html>
const fs = require("fs");
const path = require("path");

// ---- small CFrame maths (Roblox conventions: Angles(x, y, z) = Rx * Ry * Rz) ----
const mul3 = (a, b) => {
	const o = new Array(9);
	for (let i = 0; i < 3; i++) for (let j = 0; j < 3; j++) o[i * 3 + j] = a[i * 3] * b[j] + a[i * 3 + 1] * b[3 + j] + a[i * 3 + 2] * b[6 + j];
	return o;
};
const rot = (r, v) => [r[0] * v[0] + r[1] * v[1] + r[2] * v[2], r[3] * v[0] + r[4] * v[1] + r[5] * v[2], r[6] * v[0] + r[7] * v[1] + r[8] * v[2]];
const add = (a, b) => [a[0] + b[0], a[1] + b[1], a[2] + b[2]];
const rx = t => [1, 0, 0, 0, Math.cos(t), -Math.sin(t), 0, Math.sin(t), Math.cos(t)];
const ry = t => [Math.cos(t), 0, Math.sin(t), 0, 1, 0, -Math.sin(t), 0, Math.cos(t)];
const rz = t => [Math.cos(t), -Math.sin(t), 0, Math.sin(t), Math.cos(t), 0, 0, 0, 1];
const ID = [1, 0, 0, 0, 1, 0, 0, 0, 1];
const cf = (r, p) => ({ r, p });
const cmul = (a, b) => cf(mul3(a.r, b.r), add(a.p, rot(a.r, b.p)));
const rad = d => d * Math.PI / 180;

const CHAIN = { R: null, W: "R", N: "W", RS: "W", RE: "RS", RW: "RE", LS: "W", LE: "LS", LW: "LE", RH: "R", RK: "RH", RA: "RK", LH: "R", LK: "LH", LA: "LK" };
const STOCK = {
	R: [[0, -1, 0], [0, -0.2, 0]], W: [[0, 0.2, 0], [0, -0.8, 0]], N: [[0, 0.8, 0], [0, -0.5, 0]],
	RS: [[1, 0.56, 0], [-0.5, 0.39, 0]], RE: [[0, -0.33, 0], [0, 0.26, 0]], RW: [[0, -0.5, 0], [0, 0.125, 0]],
	LS: [[-1, 0.56, 0], [0.5, 0.39, 0]], LE: [[0, -0.33, 0], [0, 0.26, 0]], LW: [[0, -0.5, 0], [0, 0.125, 0]],
	RH: [[0.5, -0.2, 0], [0, 0.42, 0]], RK: [[0, -0.4, 0], [0, 0.38, 0]], RA: [[0, -0.55, 0], [0, 0.1, 0]],
	LH: [[-0.5, -0.2, 0], [0, 0.42, 0]], LK: [[0, -0.4, 0], [0, 0.38, 0]], LA: [[0, -0.55, 0], [0, 0.1, 0]],
};
// part boxes: size, centre offset in the part
const BOX = {
	R: [[1.9, 0.42, 0.95]], W: [[2, 1.6, 1]], N: [[1.15, 1.15, 1.15]],
	RS: [[0.95, 1.2, 0.95]], RE: [[0.9, 1.05, 0.9]], RW: [[0.9, 0.32, 0.9]],
	LS: [[0.95, 1.2, 0.95]], LE: [[0.9, 1.05, 0.9]], LW: [[0.9, 0.32, 0.9]],
	RH: [[0.98, 1.25, 0.98]], RK: [[0.92, 1.2, 0.92]], RA: [[0.95, 0.3, 1.05]],
	LH: [[0.98, 1.25, 0.98]], LK: [[0.92, 1.2, 0.92]], LA: [[0.95, 0.3, 1.05]],
};

function jointRot(key, a) {
	const x = rad(a[0]), y = rad(a[1]), z = rad(a[2]);
	if (key === "RS" || key === "LS") {
		const s = Math.min(1, Math.max(0, Math.sin(x)));
		return mul3(mul3(ry(y - z * s), rx(x)), rz(z * (1 - s)));
	}
	return mul3(mul3(rx(x), ry(y)), rz(z));
}

function solve(pose) {
	const out = {};
	const get = key => {
		if (out[key]) return out[key];
		const parent = CHAIN[key] ? get(CHAIN[key]) : cf(ID, [0, 0, 0]);
		let r = jointRot(key, pose[key] || [0, 0, 0]);
		if (key === "R" && pose.yaw) r = mul3(ry(rad(pose.yaw)), r);
		const j = STOCK[key];
		let c = cmul(cmul(cmul(parent, cf(ID, j[0])), cf(r, [0, 0, 0])), cf(ID, [-j[1][0], -j[1][1], -j[1][2]]));
		out[key] = c;
		return c;
	};
	for (const k of Object.keys(CHAIN)) get(k);
	return out;
}

const GRIP = cf(rx(-Math.PI / 2), [0, -0.25, 0]);
function weaponOf(parts, hand, w, roll) {
	let g = cmul(parts[hand === "L" ? "LW" : "RW"], GRIP);
	if (roll) g = cmul(g, cf(ry(rad(roll)), [0, 0, 0]));
	const up = rot(g.r, [0, 1, 0]);
	return { g, up, tip: add(g.p, up.map(v => v * w.reach)), butt: add(g.p, up.map(v => -v * w.butt)) };
}

// lowest point of both feet: the figure is stood on the ground by it
function groundOf(parts) {
	let low = 1e9;
	for (const k of Object.keys(BOX)) {
		const c = parts[k], s = BOX[k][0];
		for (const sx of [-1, 1]) for (const sy of [-1, 1]) for (const sz of [-1, 1]) low = Math.min(low, add(c.p, rot(c.r, [sx * s[0] / 2, sy * s[1] / 2, sz * s[2] / 2]))[1]);
	}
	return low;
}

// ---- drawing ----
const HUE = { bg: "#14110F", surface: "#1B1714", surface2: "#221D19", ink: "#E9E3D9", inkSoft: "#A79F94", inkFaint: "#8F877D", rule: "#2F2822", wine: "#C4605A", alarm: "#D9934A", tide: "#8FB0D6", verdigris: "#7FB09A" };
const TONE = { body: [150, 142, 130], right: [196, 96, 90], left: [143, 176, 214], head: [233, 227, 217], steel: [226, 224, 220], dim: [84, 78, 71] };

function camera(yawDeg, pitchDeg) {
	const m = mul3(rx(rad(pitchDeg)), ry(rad(yawDeg)));
	return v => rot(m, v);
}

function boxFaces(c, size, off) {
	const h = size.map(v => v / 2);
	const corner = (sx, sy, sz) => add(c.p, rot(c.r, [sx * h[0] + (off ? off[0] : 0), sy * h[1] + (off ? off[1] : 0), sz * h[2] + (off ? off[2] : 0)]));
	const F = [
		[[1, -1, -1], [1, 1, -1], [1, 1, 1], [1, -1, 1], [1, 0, 0]], [[-1, -1, 1], [-1, 1, 1], [-1, 1, -1], [-1, -1, -1], [-1, 0, 0]],
		[[-1, 1, -1], [-1, 1, 1], [1, 1, 1], [1, 1, -1], [0, 1, 0]], [[-1, -1, 1], [-1, -1, -1], [1, -1, -1], [1, -1, 1], [0, -1, 0]],
		[[-1, -1, 1], [1, -1, 1], [1, 1, 1], [-1, 1, 1], [0, 0, 1]], [[1, -1, -1], [-1, -1, -1], [-1, 1, -1], [1, 1, -1], [0, 0, -1]],
	];
	return F.map(f => ({ pts: f.slice(0, 4).map(k => corner(k[0], k[1], k[2])), n: rot(c.r, f[4]) }));
}

function figure(pose, opt) {
	const w = opt.weapon;
	const parts = solve(pose);
	const lift = -groundOf(parts) + (pose.air || 0); // stand on the ground (air: raised)
	const cam = camera(opt.yaw, opt.pitch);
	const S = opt.scale, ox = opt.ox, oy = opt.oy;
	const P = v => { const q = cam([v[0], v[1] + lift, v[2]]); return [ox + q[0] * S, oy - q[1] * S, q[2]]; };
	const light = cam([0.35, 0.8, 0.5]);
	const items = [];
	const tone = k => opt.sil ? [233, 227, 217] : opt.dim ? TONE.dim : (k === "N" ? TONE.head : (k[0] === "R" && k !== "R") ? TONE.right : (k[0] === "L") ? TONE.left : TONE.body);
	const pushBox = (c, size, col, off) => {
		for (const f of boxFaces(c, size, off)) {
			const n = cam(f.n);
			if (n[2] <= 0.02) continue; // faces turned away
			const pts = f.pts.map(P);
			const z = pts.reduce((a, p) => a + p[2], 0) / 4;
			const l = Math.max(0, n[0] * light[0] + n[1] * light[1] + n[2] * light[2]);
			const k = opt.sil ? 1 : 0.55 + 0.45 * l;
			items.push({ z, svg: `<polygon points="${pts.map(p => p[0].toFixed(1) + "," + p[1].toFixed(1)).join(" ")}" fill="rgb(${col.map(v => Math.round(v * k)).join(",")})" stroke="${opt.sil ? "rgb(233,227,217)" : HUE.bg}" stroke-width="0.8" stroke-linejoin="round"/>` });
		}
	};
	for (const k of Object.keys(BOX)) pushBox(parts[k], BOX[k][0], tone(k));
	// a dark visor on the front of the head, so facing reads at a glance
	if (!opt.sil) pushBox(parts.N, [0.8, 0.22, 0.06], [30, 26, 23], [0, 0.12, -0.6]);
	let tip = null;
	if (w) {
		const hands = w.hands === "dual" ? ["R", "L"] : ["R"];
		for (const hand of hands) {
			const wp = weaponOf(parts, hand, w, pose.roll || 0);
			const bladeC = cf(wp.g.r, add(wp.g.p, wp.up.map(v => v * (w.reach + w.guardAt) / 2)));
			pushBox(bladeC, [w.wide, w.reach - w.guardAt, 0.07], opt.sil ? [233, 227, 217] : opt.dim ? TONE.dim : TONE.steel);
			const hiltC = cf(wp.g.r, add(wp.g.p, wp.up.map(v => v * (w.guardAt - w.butt) / 2)));
			pushBox(hiltC, [0.16, w.guardAt + w.butt, 0.16], opt.sil ? [233, 227, 217] : opt.dim ? TONE.dim : [112, 78, 48]);
			const guardC = cf(wp.g.r, add(wp.g.p, wp.up.map(v => v * w.guardAt)));
			pushBox(guardC, [w.cross, 0.12, 0.16], opt.sil ? [233, 227, 217] : opt.dim ? TONE.dim : [150, 150, 150]);
			if (hand === "R") tip = wp.tip;
		}
	}
	items.sort((a, b) => a.z - b.z);
	return { svg: items.map(i => i.svg).join(""), tip: tip && P(tip), P, lift, parts };
}

const lerpPose = (a, b, t) => {
	const o = {};
	for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) {
		const x = a[k], y = b[k];
		if (typeof x === "number" || typeof y === "number") o[k] = (x || 0) + ((y || 0) - (x || 0)) * t;
		else { const p = x || [0, 0, 0], q = y || [0, 0, 0]; o[k] = [p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t, p[2] + (q[2] - p[2]) * t]; }
	}
	return o;
};

function tipPath(from, to, opt) {
	const pts = [];
	for (let i = 0; i <= 14; i++) {
		const f = figure(lerpPose(from, to, i / 14), opt);
		if (f.tip) pts.push(f.tip[0].toFixed(1) + "," + f.tip[1].toFixed(1));
	}
	return pts.join(" ");
}

function cell(key, prev, opt, W, H) {
	const o = { ...opt, ox: W / 2 + (opt.shift || 0), oy: H - 26, scale: opt.scale };
	const f = figure(key.pose, o);
	let extra = "";
	if (prev && opt.weapon && !opt.dim && !opt.sil && key.path !== false) {
		extra = `<polyline points="${tipPath(prev.pose, key.pose, o)}" fill="none" stroke="${key.hit ? HUE.alarm : HUE.inkFaint}" stroke-width="${key.hit ? 2.4 : 1.4}" stroke-dasharray="${key.hit ? "" : "4 4"}" stroke-linecap="round"/>`;
	}
	const ground = `<line x1="14" y1="${H - 26}" x2="${W - 14}" y2="${H - 26}" stroke="${HUE.rule}" stroke-width="1"/>`;
	return `<svg viewBox="0 0 ${W} ${H}" width="${W}" height="${H}" role="img" aria-label="${key.label}">${ground}${f.svg}${extra}</svg>`;
}

function timing(t) {
	const [a, b, c] = t.f, total = a + b + c, W = 760, x = n => (n / total) * W;
	const ms = n => Math.round(n * 1000 / 60);
	const seg = (x0, w, col, label) => `<rect x="${x0.toFixed(1)}" y="16" width="${Math.max(1, w - 2).toFixed(1)}" height="14" fill="${col}"/><text x="${x0.toFixed(1)}" y="11" fill="${HUE.inkSoft}" font-size="11">${label}</text>`;
	let o = seg(0, x(a), HUE.inkFaint, `Anticipation ${a}f (${ms(a)} ms)`) + seg(x(a), x(b), HUE.alarm, `Strike ${b}f`) + seg(x(a + b), x(c), HUE.rule, `Recovery ${c}f (${ms(c)} ms)`);
	const cx = x(a + b + c * (t.cancel || 0.7));
	o += `<line x1="${cx.toFixed(1)}" y1="12" x2="${cx.toFixed(1)}" y2="36" stroke="${HUE.verdigris}" stroke-width="2"/><text x="${(cx + 5).toFixed(1)}" y="46" fill="${HUE.verdigris}" font-size="11">next input accepted</text>`;
	const hx = x(a + 1);
	o += `<text x="${hx.toFixed(1)}" y="46" fill="${HUE.alarm}" font-size="11">on hit: freeze ${t.stop}f</text>`;
	return `<svg class="timing" viewBox="0 0 ${W} 52" width="${W}" height="52" role="img" aria-label="Timing">${o}</svg><p class="spacing">${esc(t.note)}</p>`;
}

function esc(s) { return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;"); }

function build(sheet) {
	const W = 270, H = 300;
	const opt = { weapon: sheet.weapon, yaw: sheet.view.yaw, pitch: sheet.view.pitch, scale: sheet.view.scale };
	let html = "";
	for (const row of sheet.rows) {
		html += `<section class="move"><header><h2>${esc(row.title)}</h2><p class="frames">${esc(row.frames || "")}</p><p class="idea">${esc(row.idea || "")}</p></header><div class="strip">`;
		row.keys.forEach((key, i) => {
			html += `<figure class="${key.hit ? "hit" : ""}">${cell(key, i > 0 ? row.keys[i - 1] : null, { ...opt, ...(row.view || {}) }, W, H)}<figcaption><b>${esc(key.label)}</b><span>${esc(key.note || "")}</span></figcaption></figure>`;
		});
		html += `</div>`;
		if (row.t) html += timing(row.t);
		if (row.sil !== false) {
			html += `<div class="now"><p>Silhouette test</p><div class="strip small">`;
			row.keys.forEach(key => { html += `<figure>${cell(key, null, { ...opt, ...(row.view || {}), scale: opt.scale * 0.62, sil: true }, 150, 180)}<figcaption><span>${esc(key.label)}</span></figcaption></figure>`; });
			html += `</div></div>`;
		}
		if (row.now) {
			html += `<div class="now"><p>As it is now</p><div class="strip small">`;
			row.now.forEach((key, i) => {
				html += `<figure>${cell(key, i > 0 ? row.now[i - 1] : null, { ...opt, ...(row.view || {}), scale: opt.scale * 0.62, dim: true }, 150, 180)}<figcaption><span>${esc(key.label)}</span></figcaption></figure>`;
			});
			html += `</div></div>`;
		}
		html += `</section>`;
	}
	return `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>${esc(sheet.title)}</title>
<meta name="claude:search" content="${esc(sheet.search || sheet.lede)}">
<style>
:root { color-scheme: dark; }
* { box-sizing: border-box; }
body { margin: 0; background: ${HUE.bg}; color: ${HUE.ink}; font: 15px/1.5 Georgia, "Times New Roman", serif; }
main { max-width: 1180px; margin: 0 auto; padding: 40px 24px 80px; }
h1 { font: 600 28px/1.2 Georgia, serif; letter-spacing: 0.06em; text-transform: uppercase; margin: 0 0 8px; }
.lede { color: ${HUE.inkSoft}; max-width: 68ch; margin: 0 0 12px; }
.key { display: flex; flex-wrap: wrap; gap: 18px; color: ${HUE.inkSoft}; font-size: 13px; margin: 18px 0 8px; padding: 12px 0; border-top: 1px solid ${HUE.rule}; border-bottom: 1px solid ${HUE.rule}; }
.key i { display: inline-block; width: 12px; height: 12px; margin-right: 6px; vertical-align: -1px; }
.move { margin-top: 44px; }
.move header { border-top: 2px solid ${HUE.wine}; padding-top: 12px; }
h2 { font: 600 19px/1.3 Georgia, serif; letter-spacing: 0.04em; margin: 0; }
.frames { color: ${HUE.inkFaint}; font-size: 12px; letter-spacing: 0.12em; text-transform: uppercase; margin: 2px 0 6px; }
.idea { color: ${HUE.inkSoft}; margin: 0 0 12px; max-width: 80ch; }
.strip { display: flex; gap: 10px; overflow-x: auto; padding-bottom: 6px; }
figure { margin: 0; flex: 0 0 270px; background: ${HUE.surface}; border: 1px solid ${HUE.rule}; }
figure.hit { border-color: ${HUE.alarm}; }
figure svg { display: block; width: 100%; height: auto; }
figcaption { padding: 8px 10px 10px; border-top: 1px solid ${HUE.rule}; font-size: 13px; color: ${HUE.inkSoft}; }
figcaption b { display: block; color: ${HUE.ink}; font-weight: 600; letter-spacing: 0.04em; }
.now { margin-top: 10px; }
.now p { color: ${HUE.inkFaint}; font-size: 12px; letter-spacing: 0.12em; text-transform: uppercase; margin: 0 0 6px; }
.strip.small figure { flex: 0 0 150px; background: ${HUE.surface2}; }
.timing { display: block; max-width: 100%; height: auto; margin: 14px 0 2px; }
.spacing { color: ${HUE.inkSoft}; font-size: 13px; margin: 0 0 6px; max-width: 80ch; }
.rules { margin: 28px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(300px, 1fr)); gap: 10px; }
.rules div { background: ${HUE.surface}; border: 1px solid ${HUE.rule}; padding: 12px 14px; }
.rules b { display: block; letter-spacing: 0.04em; margin-bottom: 4px; }
.rules span { color: ${HUE.inkSoft}; font-size: 13px; }
.src { color: ${HUE.inkFaint}; font-size: 12px; margin-top: 10px; }
.src a { color: ${HUE.inkSoft}; }
.ask { margin-top: 56px; border: 1px solid ${HUE.rule}; background: ${HUE.surface}; padding: 18px 20px; }
.ask h2 { margin-bottom: 8px; }
.ask li { margin: 4px 0; color: ${HUE.inkSoft}; }
</style></head><body><main>
<h1>${esc(sheet.title)}</h1>
<p class="lede">${esc(sheet.lede)}</p>
<div class="key"><span><i style="background:${HUE.wine}"></i>Right arm and leg (weapon side)</span><span><i style="background:${HUE.tide}"></i>Left arm and leg</span><span><i style="background:${HUE.alarm}"></i>Path of the point through the strike</span><span><i style="background:${HUE.inkFaint}"></i>Path of the point between other poses</span></div>
${sheet.rules ? `<section><h2 style="margin-top:36px">The rules these poses are built on</h2><div class="rules">${sheet.rules.map(r => `<div><b>${esc(r[0])}</b><span>${esc(r[1])}</span></div>`).join("")}</div><p class="src">Sources: ${sheet.sources.map(x => `<a href="${x[1]}">${esc(x[0])}</a>`).join(" · ")}</p></section>` : ""}
${html}
<section class="ask"><h2>What I need from you</h2><ul>${sheet.asks.map(a => `<li>${esc(a)}</li>`).join("")}</ul></section>
</main></body></html>`;
}

if (require.main === module) {
	const sheet = require(path.resolve(process.argv[2]));
	fs.writeFileSync(process.argv[3], build(sheet));
	console.log("wrote", process.argv[3]);
}
module.exports = { build, solve, figure };
