// node build.js  ->  out/index.html (one self-contained page with every weapon)
const fs = require("fs"), path = require("path");
// baking takes a couple of minutes (two-handed fitting): node build.js --fresh to redo it
const cache = path.join(__dirname, "out", "sheets.json");
let sheets;
const onlyArg = process.argv.find(a => a.startsWith("--only="));
if (!process.argv.includes("--fresh") && !onlyArg && fs.existsSync(cache)) sheets = JSON.parse(fs.readFileSync(cache, "utf8"));
else {
	// node build.js --only=spear,bo   rebakes those sheets, the rest come from the cache
	const old = onlyArg && fs.existsSync(cache) ? JSON.parse(fs.readFileSync(cache, "utf8")) : null;
	if (onlyArg) process.env.SHEETS = onlyArg.slice(7);
	sheets = require("./weapons.js").sheets;
	const picked = onlyArg ? onlyArg.slice(7).split(",") : null;
	if (picked) sheets = sheets.map(sh => picked.includes(sh.id) ? sh : (old && old.find(o => o.id === sh.id)) || sh);
	for (const sh of sheets) for (const row of sh.rows) { for (const k of row.keys) delete k.pose; delete row.start; for (const f of row.frames) { delete f.gap; delete f.pose.free; f.pose.free = true; } }
	fs.mkdirSync(path.join(__dirname, "out"), { recursive: true });
	fs.writeFileSync(cache, JSON.stringify(sheets));
}
const round = v => Array.isArray(v) ? v.map(round) : typeof v === "number" ? Math.round(v * 10) / 10 : v && typeof v === "object" ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k, round(x)])) : v;
const H = { bg: "#14110F", surface: "#1B1714", surface2: "#221D19", ink: "#E9E3D9", inkSoft: "#A79F94", inkFaint: "#8F877D", rule: "#2F2822", wine: "#C4605A", alarm: "#D9934A", tide: "#8FB0D6" };
const RULES = [
	["Feel comes first", "The character answers the button within about 100 ms. Light wind-ups stay short; the weight is shown in the recovery, where it costs the player nothing."],
	["Anticipation is the tell", "The bigger the hit, the longer and clearer the wind-up. A heavy can be read from its first pose alone."],
	["Silhouette", "Every key pose must read as a plain shape, weapon clear of the body. Each move has that test beside it."],
	["Fast in, slow out", "The strike takes 2 to 4 frames, fastest two thirds of the way through, then eases out so the eye can catch the pose."],
	["Hold the contact pose, freeze on hit", "The strongest pose sits on the hit frame. A hit that lands freezes both fighters for a few frames, longer for heavier blows."],
	["The body leads, the weapon follows", "Hips and legs first, then the chest, the arm, and the wrist last. The weapon lags, then snaps."],
	["The weapon is never still", "A wind-up keeps creeping instead of freezing, the contact pose drifts on into the follow-through, and the wrist always turns the weapon."],
	["The edge leads the cut", "On every frame of a cut the edge is turned into the direction the point is travelling. Thrusts keep the point on the line instead."],
	["Every recovery is the next wind-up", "Each move ends where the next one starts, so a string flows without returning to guard, and each hit is bigger than the last."],
	["Commitment", "No cancelling before the hit except by feint. The next input is taken about 70% through the recovery, later on heavy blows."],
];
const SOURCES = [
	["Cooper, The 12 principles of animation in video games", "https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games"],
	["Cooper, Game animation fundamentals", "https://www.gameanim.com/2024/05/07/game-animation-fundamentals-for-everyone/"],
	["Zhang, Anatomy of an enemy attack in Dark Souls 3", "https://www.gamedeveloper.com/game-platforms/anatomy-of-an-enemy-attack-in-dark-souls-3"],
	["Cartwright via 80.lv, Fluid and powerful animations", "https://80.lv/articles/tips-on-making-fluid-and-powerful-animations"],
	["Williams, Combat canceled", "https://www.gamedeveloper.com/game-platforms/combat-canceled-i-god-of-war-i-action-game-design"],
	["MoCap Online, Sword and melee animation guide", "https://mocaponline.com/blogs/mocap-news/sword-melee-animation-guide"],
];
const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;");
const html = `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Key poses: all weapons</title>
<meta name="claude:search" content="Key pose sheets for the melee weapons of a fantasy fighting game. Pick a weapon, then watch each attack play as a blocky figure with its wind-up, strike and recovery, beside the key poses, a timing bar and a silhouette test. A reviewer uses it to approve or correct poses before they are animated. Dark storyboard-style page.">
<style>
:root { color-scheme: dark; }
* { box-sizing: border-box; }
body { margin: 0; background: ${H.bg}; color: ${H.ink}; font: 15px/1.5 Georgia, "Times New Roman", serif; }
main { max-width: 1240px; margin: 0 auto; padding: 36px 24px 80px; }
h1 { font: 600 28px/1.2 Georgia, serif; letter-spacing: 0.06em; text-transform: uppercase; margin: 0 0 8px; }
.lede { color: ${H.inkSoft}; max-width: 72ch; margin: 0 0 16px; }
details { border-top: 1px solid ${H.rule}; border-bottom: 1px solid ${H.rule}; padding: 10px 0; margin-bottom: 18px; }
summary { cursor: pointer; letter-spacing: 0.04em; font-weight: 600; }
.rules { margin: 14px 0 0; display: grid; grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); gap: 10px; }
.rules div { background: ${H.surface}; border: 1px solid ${H.rule}; padding: 12px 14px; }
.rules b { display: block; letter-spacing: 0.04em; margin-bottom: 4px; }
.rules span, .src { color: ${H.inkSoft}; font-size: 13px; }
.src a { color: ${H.inkSoft}; }
.bar { position: sticky; top: 0; z-index: 2; background: ${H.bg}; padding: 10px 0; border-bottom: 1px solid ${H.rule}; display: flex; flex-wrap: wrap; gap: 8px 18px; align-items: center; }
.bar .grp { display: flex; flex-wrap: wrap; gap: 4px; }
button { font: 13px/1 Georgia, serif; letter-spacing: 0.04em; color: ${H.inkSoft}; background: ${H.surface}; border: 1px solid ${H.rule}; padding: 8px 10px; cursor: pointer; min-height: 32px; }
button:hover { color: ${H.ink}; }
button[aria-pressed="true"] { color: ${H.bg}; background: ${H.ink}; border-color: ${H.ink}; }
button:focus-visible { outline: 2px solid ${H.alarm}; outline-offset: 2px; }
#tabs { display: flex; flex-wrap: wrap; gap: 4px; margin: 0 0 6px; }
.wname { font: 600 24px/1.2 Georgia, serif; letter-spacing: 0.05em; margin: 28px 0 0; }
.covers { color: ${H.inkFaint}; font-size: 12px; letter-spacing: 0.12em; text-transform: uppercase; margin: 2px 0 6px; }
.style { color: ${H.inkSoft}; max-width: 80ch; margin: 0; }
.move { margin-top: 36px; }
.move header { border-top: 2px solid ${H.wine}; padding-top: 12px; }
h3 { font: 600 19px/1.3 Georgia, serif; letter-spacing: 0.04em; margin: 0; }
.idea { color: ${H.inkSoft}; margin: 2px 0 12px; max-width: 80ch; }
.stage { display: grid; grid-template-columns: minmax(0, 460px) minmax(0, 1fr); gap: 16px; align-items: start; }
@media (max-width: 860px) { .stage { grid-template-columns: 1fr; } }
.player { background: ${H.surface}; border: 1px solid ${H.rule}; }
.player svg, figure svg, .timing { display: block; width: 100%; height: auto; }
.phase { margin: 0; padding: 6px 10px; border-top: 1px solid ${H.rule}; color: ${H.inkSoft}; font-size: 12px; letter-spacing: 0.1em; text-transform: uppercase; font-variant-numeric: tabular-nums; }
.kind, .cap { color: ${H.inkFaint}; font-size: 12px; letter-spacing: 0.08em; margin: 6px 0; }
.strip { display: flex; gap: 8px; overflow-x: auto; }
.strip.keys { margin-top: 12px; padding-bottom: 6px; }
figure { margin: 0; background: ${H.surface}; border: 1px solid ${H.rule}; }
.keys figure { flex: 0 0 230px; }
.sil figure { flex: 0 0 104px; background: ${H.surface2}; }
figure.hit { border-color: ${H.alarm}; }
figcaption { padding: 8px 10px 10px; border-top: 1px solid ${H.rule}; font-size: 13px; color: ${H.inkSoft}; }
figcaption b { display: block; color: ${H.ink}; font-weight: 600; letter-spacing: 0.04em; }
.ask { margin-top: 56px; border: 1px solid ${H.rule}; background: ${H.surface}; padding: 18px 20px; }
.ask h2 { font: 600 19px/1.3 Georgia, serif; margin: 0 0 8px; }
.ask li { margin: 4px 0; color: ${H.inkSoft}; }
.legend { display: flex; flex-wrap: wrap; gap: 16px; color: ${H.inkSoft}; font-size: 13px; margin: 10px 0 0; }
.legend i { display: inline-block; width: 12px; height: 12px; margin-right: 6px; vertical-align: -1px; }
</style></head><body><main>
<h1>Key poses: all weapons</h1>
<p class="lede">Every weapon is built from one shared set of cuts, so they all follow the same rules. Each weapon is drawn at its real length, held at the game's own grip point, with the left hand on the haft where the game allows it. Pick a weapon. Each move plays on the left with its real timing, the freeze on a hit, and the path of the point; its key poses are underneath. Nothing here is in the game yet: this is for you to mark up first.</p>
<details><summary>The ten rules every move follows</summary><div class="rules">${RULES.map(r => `<div><b>${esc(r[0])}</b><span>${esc(r[1])}</span></div>`).join("")}</div><p class="src">Sources: ${SOURCES.map(x => `<a href="${x[1]}">${esc(x[0])}</a>`).join(" · ")}</p></details>
<div id="tabs" role="group" aria-label="Weapon"></div>
<div class="bar"><button type="button" id="play">Pause</button><div class="grp" id="speed" role="group" aria-label="Speed"></div><div class="grp" id="view" role="group" aria-label="View"></div></div>
<div class="legend"><span><i style="background:${H.wine}"></i>Right arm and leg</span><span><i style="background:${H.tide}"></i>Left arm and leg</span><span><i style="background:${H.alarm}"></i>Leading edge, and the path of the point through the strike</span></div>
<div id="sheet"></div>
<section class="ask"><h2>What I need from you</h2><ul>
<li>Is the overall feel right at full speed: the wind-up, the snap, the freeze, the slow recovery?</li>
<li>Name any move that is wrong or weak, by weapon and move, and say what you want instead.</li>
<li>Timings are my proposal per weapon class. Say if a weapon should be faster or slower.</li>
<li>Guards, parries, blocks and the dodge roll come next, once the attacks are right.</li>
</ul></section>
</main>
<script>${fs.readFileSync(path.join(__dirname, "core.js"), "utf8")}</script>
<script>const SHEETS = ${JSON.stringify(round(sheets))};</script>
<script>${fs.readFileSync(path.join(__dirname, "page.js"), "utf8")}</script>
</body></html>`;
fs.mkdirSync(path.join(__dirname, "out"), { recursive: true });
fs.writeFileSync(path.join(__dirname, "out", "index.html"), html);
console.log("wrote out/index.html", html.length);
