// Contact sheet for checking poses by eye: node check.js <ids,comma> [yaw]
const fs = require("fs"); const Core = require("./core.js"); // reads the baked sheets (node build.js --fresh first), so it is quick
const sheets = JSON.parse(fs.readFileSync(require("path").join(__dirname, "out/sheets.json"), "utf8"));
const ids = (process.argv[2] || "").split(",").filter(Boolean), yaw = +(process.argv[3] || 232);
let h = "<body style='background:#14110F;color:#ddd;font:11px sans-serif;margin:0'>";
for (const sh of sheets) {
	if (ids.length && !ids.includes(sh.id)) continue;
	for (const row of sh.rows) {
		const baked = row.frames, kf = Core.keyFrames(row);
		h += `<div style='display:flex'>`;
		row.keys.forEach((key, i) => {
			const f = Core.draw(baked[Math.min(baked.length - 1, kf[i])], { weapon: sh.weapon, yaw, pitch: 8, scale: 14, ox: 78, oy: 108, still: true });
			h += `<svg width=156 height=116 style='border:1px solid #333'><line x1=0 y1=108 x2=156 y2=108 stroke='#444'/>${f.svg}<text x=4 y=12 fill='#aaa'>${row.title.slice(0, 14)} ${key.role.slice(0, 5)}</text></svg>`;
		});
		h += "</div>";
	}
}
fs.writeFileSync(require("path").join(__dirname, "out", "check.html"), h);
