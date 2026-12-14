// Browser side of the pose sheets: weapon tabs, moving playback, key strips.
(() => {
	const C = PoseCore, HUE = { inkFaint: "#8F877D", inkSoft: "#A79F94", rule: "#2F2822", alarm: "#D9934A", verdigris: "#7FB09A" };
	const $ = (s, el) => (el || document).querySelector(s);
	const esc = s => String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;");
	const VIEWS = { "Three-quarter": 232, Side: 270, Front: 180 };
	const state = { speed: 1, playing: !matchMedia("(prefers-reduced-motion: reduce)").matches, yaw: 232, sheet: null };
	const baked = new Map();
	const bakeOf = (sh, row) => { let b = baked.get(row); if (!b) baked.set(row, b = C.bake(row, sh.weapon)); return b; };
	const ms = n => Math.round(n * 1000 / 60);

	function timing(row) {
		const [a, b, c] = row.f, total = a + b + c, W = 720, x = n => n / total * W;
		const seg = (x0, w, col, label, id) => `<rect x="${x0.toFixed(1)}" y="18" width="${Math.max(1, w - 2).toFixed(1)}" height="14" fill="${col}"/><text x="${x0.toFixed(1)}" y="12" fill="${HUE.inkSoft}" font-size="11">${label}</text>`;
		const cx = x(a + b + c * row.cancel);
		return `<svg class="timing" viewBox="0 0 ${W} 54" role="img" aria-label="Timing of ${esc(row.title)}">` +
			seg(0, x(a), HUE.inkFaint, `Anticipation ${a}f · ${ms(a)} ms`) + seg(x(a), x(b), HUE.alarm, `Strike ${b}f`) + seg(x(a + b), x(c), HUE.rule, `Recovery ${c}f · ${ms(c)} ms`) +
			`<line x1="${cx.toFixed(1)}" y1="14" x2="${cx.toFixed(1)}" y2="38" stroke="${HUE.verdigris}" stroke-width="2"/><text x="${(cx + 5).toFixed(1)}" y="48" fill="${HUE.verdigris}" font-size="11">next input</text>` +
			`<text x="${x(a).toFixed(1)}" y="48" fill="${HUE.alarm}" font-size="11">on hit: freeze ${row.stop}f${row.heavy ? " + camera kick" : ""}</text>` +
			`<line class="head" x1="0" y1="14" x2="0" y2="38" stroke="#E9E3D9" stroke-width="1.5"/></svg>`;
	}

	function cellSvg(sh, row, i, sil, W, H, scale) {
		const b = bakeOf(sh, row), kf = C.keyFrames(row);
		const f = C.draw(b[Math.min(b.length - 1, kf[i])], { weapon: sh.weapon, yaw: state.yaw, pitch: 9, scale, ox: W / 2, oy: H - 18, sil, still: true });
		return `<svg viewBox="0 0 ${W} ${H}" role="img" aria-label="${esc(row.keys[i].label)}"><line x1="10" y1="${H - 18}" x2="${W - 10}" y2="${H - 18}" stroke="${HUE.rule}"/>${f.svg}</svg>`;
	}

	const players = [];
	function renderSheet() {
		const sh = state.sheet, main = $("#sheet");
		players.length = 0;
		let h = `<h2 class="wname">${esc(sh.name)}</h2><p class="covers">Covers: ${esc(sh.list)}</p><p class="style">${esc(sh.style)}</p>`;
		sh.rows.forEach((row, ri) => {
			h += `<section class="move"><header><h3>${esc(row.title)}</h3><p class="idea">${esc(row.idea)}</p></header>
<div class="stage"><div class="player" data-row="${ri}"><svg viewBox="0 0 460 300" role="img" aria-label="Playback of ${esc(row.title)}"></svg><p class="phase"></p></div>
<div class="side">${timing(row)}<p class="kind">${row.kind === "cut" ? "Edge: the orange edge turns to lead the cut on every frame." : row.kind === "thrust" ? "Point: the weapon stays on the line of the thrust." : "No edge: the head of the weapon leads."}</p>
<div class="strip sil">${row.keys.map((k, i) => `<figure>${cellSvg(sh, row, i, true, 120, 150, 14)}</figure>`).join("")}</div><p class="cap">Silhouette test</p></div></div>
<div class="strip keys">${row.keys.map((k, i) => `<figure class="${k.role === "contact" ? "hit" : ""}">${cellSvg(sh, row, i, false, 230, 250, 24)}<figcaption><b>${esc(k.label)}</b><span>${esc(k.note)}</span></figcaption></figure>`).join("")}</div></section>`;
		});
		main.innerHTML = h;
		main.querySelectorAll(".player").forEach(el => {
			const row = sh.rows[+el.dataset.row];
			players.push({ el, svg: $("svg", el), label: $(".phase", el), head: $(".timing .head", el.parentNode), row, b: bakeOf(sh, row), t: 0, trail: [], seen: true });
		});
		players.forEach(p => { io.observe(p.el); drawPlayer(p); });
	}
	const io = new IntersectionObserver(es => es.forEach(e => { const p = players.find(q => q.el === e.target); if (p) p.seen = e.isIntersecting; }));

	// playback clock per row: frames, with the freeze on hit and a pause before looping
	function clock(p) {
		const row = p.row, n = p.b.length, stop = row.f ? row.stop : 0, a = row.f ? row.f[0] : -1, tail = 26;
		let t = p.t % (n + stop + tail), hit = false;
		let fr;
		if (row.f && t >= a + 1 && t < a + 1 + stop) { fr = a + 1; hit = true; }
		else if (row.f && t >= a + 1 + stop) fr = t - stop;
		else fr = t;
		return { fr: Math.min(n - 1, Math.floor(fr)), hit, wrapped: t < 1 };
	}
	function drawPlayer(p) {
		const sh = state.sheet, c = clock(p), b = p.b[c.fr];
		const f = C.draw(b, { weapon: sh.weapon, yaw: state.yaw, pitch: 9, scale: 26, ox: 150, oy: 270 });
		const tip = f.tip[p.row.hand];
		if (c.fr === 0) p.trail.length = 0;
		if (tip && b.phase === "strike" && !c.hit) p.trail.push(tip); else if (b.phase !== "strike" && p.trail.length) p.trail.shift();
		if (p.trail.length > 9) p.trail.shift();
		let trail = "";
		for (let i = 1; i < p.trail.length; i++) trail += `<line x1="${p.trail[i - 1][0].toFixed(1)}" y1="${p.trail[i - 1][1].toFixed(1)}" x2="${p.trail[i][0].toFixed(1)}" y2="${p.trail[i][1].toFixed(1)}" stroke="${HUE.alarm}" stroke-width="${(1 + 3 * i / p.trail.length).toFixed(1)}" stroke-opacity="${(0.25 + 0.75 * i / p.trail.length).toFixed(2)}" stroke-linecap="round"/>`;
		p.svg.innerHTML = `<line x1="10" y1="270" x2="450" y2="270" stroke="${c.hit ? HUE.alarm : HUE.rule}" stroke-width="${c.hit ? 2 : 1}"/>${f.svg}${trail}`;
		p.label.textContent = (c.hit ? "Hit: frozen" : b.phase ? b.phase[0].toUpperCase() + b.phase.slice(1) : "") + (p.row.f ? ` · frame ${c.fr + 1} of ${p.b.length}` : "");
		if (p.head) { const x = (c.fr / p.b.length * 720).toFixed(1); p.head.setAttribute("x1", x); p.head.setAttribute("x2", x); }
	}
	let last = 0;
	function tick(now) {
		const dt = Math.min(0.1, (now - last) / 1000); last = now;
		if (state.playing) for (const p of players) if (p.seen) { p.t += dt * 60 * state.speed; drawPlayer(p); }
		requestAnimationFrame(tick);
	}

	function pick(id) {
		state.sheet = SHEETS.find(s => s.id === id) || SHEETS[0];
		document.querySelectorAll("#tabs button").forEach(b => b.setAttribute("aria-pressed", b.dataset.id === state.sheet.id));
		renderSheet();
	}
	$("#tabs").innerHTML = SHEETS.map(s => `<button type="button" data-id="${s.id}">${esc(s.name)}</button>`).join("");
	$("#tabs").addEventListener("click", e => { const b = e.target.closest("button"); if (b) { location.hash = b.dataset.id; pick(b.dataset.id); } });
	const group = (id, items, cur, on) => {
		$(id).innerHTML = items.map(k => `<button type="button" data-k="${k}" aria-pressed="${k === cur}">${k}</button>`).join("");
		$(id).addEventListener("click", e => { const b = e.target.closest("button"); if (!b) return; $(id).querySelectorAll("button").forEach(x => x.setAttribute("aria-pressed", x === b)); on(b.dataset.k); });
	};
	group("#speed", ["Full speed", "Half", "Quarter"], "Full speed", k => state.speed = k === "Half" ? 0.5 : k === "Quarter" ? 0.25 : 1);
	group("#view", Object.keys(VIEWS), "Three-quarter", k => { state.yaw = VIEWS[k]; renderSheet(); });
	const pp = $("#play");
	const setPlay = () => pp.textContent = state.playing ? "Pause" : "Play";
	pp.addEventListener("click", () => { state.playing = !state.playing; setPlay(); });
	setPlay();
	addEventListener("hashchange", () => pick(location.hash.slice(1)));
	pick(location.hash.slice(1));
	requestAnimationFrame(t => { last = t; tick(t); });
})();
