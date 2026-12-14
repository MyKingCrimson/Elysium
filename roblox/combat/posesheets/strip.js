// Film strips for checking motion by eye: node strip.js <sheet> ["row title part"] [every] [big]
// Every frame of the rows (or every n-th), from the side and from the front quarter.
const fs = require("fs"), path = require("path"), Core = require("./core.js");
const sheets = JSON.parse(fs.readFileSync(path.join(__dirname, "out/sheets.json"), "utf8"));
const [, , id, part, everyArg, bigArg] = process.argv, every = +(everyArg || 2), big = bigArg === "big";
const W = big ? 260 : 195, H = big ? 230 : 180, SC = big ? 24 : 19;
const views = (process.argv[6] || "270,215").split(",").map(Number);
let h = "<body style='background:#14110F;color:#ddd;font:11px sans-serif;margin:0'>";
for (const sh of sheets) {
	if (id && sh.id !== id) continue;
	for (const row of sh.rows) {
		if (part && !row.title.includes(part)) continue;
		if (!row.f) continue;
		const [a, b] = row.f;
		h += `<div style='padding:4px 6px'>${sh.id} / ${row.title} (${row.f.join(", ")})</div>`;
		for (const yaw of views) {
			h += "<div style='display:flex;flex-wrap:wrap'>";
			for (let fr = 0; fr < row.frames.length; fr += every) {
				const f = Core.draw(row.frames[fr], { weapon: sh.weapon, yaw, pitch: 8, scale: SC, ox: W / 2, oy: H - 12, still: true });
				const col = fr >= a && fr < a + b ? "#D9934A" : fr < a ? "#8FB0D6" : "#777";
				h += `<svg width=${W} height=${H} style='border:1px solid #2a2a2a'><line x1=0 y1=${H - 12} x2=${W} y2=${H - 12} stroke='#444'/>${f.svg}<text x=4 y=12 fill='${col}'>${fr} ${row.frames[fr].phase || ""}</text></svg>`;
			}
			h += "</div>";
		}
	}
}
fs.writeFileSync(path.join(__dirname, "out", "strip.html"), h);
