// Close-ups of the hands: node close.js <ids> [role]
const fs = require("fs"); const Core = require("./core.js");
const sheets = JSON.parse(fs.readFileSync("out/sheets.json", "utf8"));
const ids = process.argv[2].split(","), role = process.argv[3] || "contact";
let h = "<body style='background:#14110F;color:#ddd;font:11px sans-serif;margin:0'><div style='display:flex;flex-wrap:wrap'>";
for (const sh of sheets) if (ids.includes(sh.id)) {
	const row = sh.rows[0], i = row.keys.findIndex(k => k.role === role), fr = row.frames[Core.keyFrames(row)[i]];
	for (const yaw of [232, 150]) {
		const f = Core.draw(fr, { weapon: sh.weapon, yaw, pitch: 12, scale: 52, ox: 170, oy: 330, still: true });
		h += `<svg width=360 height=340 style='border:1px solid #333'>${f.svg}<text x=4 y=12 fill='#aaa'>${sh.id} ${role} ${yaw}</text></svg>`;
	}
}
fs.writeFileSync("close.html", h + "</div>");
