const fs = require("fs"); const { figure } = require("./render.js");
const sheet = require("./" + (process.argv[3] || "sword.js"));
let h = "<body style='background:#14110F;color:#ddd;font:12px sans-serif;margin:0'>";
const only = (process.argv[2] || "").split(",").filter(Boolean);
sheet.rows.forEach((row, ri) => {
	if (only.length && !only.includes(String(ri))) return;
	h += `<div style='display:flex;flex-wrap:wrap'>`;
	for (const key of row.keys) for (const yaw of [232, 270, 180]) {
		const f = figure(key.pose, { weapon: sheet.weapon, yaw, pitch: 8, scale: 30, ox: 150, oy: 235 });
		h += `<svg width=300 height=250 style='border:1px solid #333'><line x1=0 y1=235 x2=300 y2=235 stroke='#444'/>${f.svg}<text x=6 y=14 fill='#aaa'>${ri} ${key.label} ${yaw}</text></svg>`;
	}
	h += "</div>";
});
fs.writeFileSync("debug.html", h);
