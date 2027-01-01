// Applies the smithing minigame changes ("[SmithJuice]") to the live craft scripts.
// usage: node smith-patch.js <inDir> <outDir>
// inDir holds CraftConfig.lua and CraftData.lua (after the mining patch), CraftFramework.lua, ForgeClient.lua, CraftBookClient.lua.
// Every edit is anchored on text that must occur exactly once; a script already carrying the marker is left alone.
const fs = require('fs'), path = require('path');
const [inDir, outDir] = process.argv.slice(2);
const here = __dirname;
const MARK = '[SmithJuice]';
function once(s, a, file) {
	const i = s.indexOf(a);
	if (i < 0) throw new Error(`${file}: anchor not found: ${JSON.stringify(a.slice(0, 80))}`);
	if (s.indexOf(a, i + 1) >= 0) throw new Error(`${file}: anchor not unique: ${JSON.stringify(a.slice(0, 80))}`);
	return i;
}
const rep = (s, a, b, f) => { once(s, a, f); return s.replace(a, () => b); };
const after = (s, a, b, f) => rep(s, a, a + b, f);
const before = (s, a, b, f) => rep(s, a, b + a, f);
function block(s, start, end, b, f) {
	const i = once(s, start, f), j = s.indexOf(end, i);
	if (j < 0) throw new Error(`${f}: end not found after ${start}`);
	return s.slice(0, i) + b + s.slice(j);
}
const lua = n => fs.readFileSync(path.join(here, n), 'utf8').replace(/\r\n/g, '\n');
const P = {};

P['CraftConfig.lua'] = (s, f) => after(s, '\t\tQuench = { SweepSeconds = 1.5, Window = 0.08, GoodWindow = 0.2, Weight = 0.2 },\n',
`		-- [SmithJuice] the hammer act keeps the anvil's time (remove this table for the old marks)
		Rhythm = {
			HeavyEvery = { 3, 4 }, HeavyGap = 1.15, -- a heavy blow every 3rd or 4th beat and on the last; a little more room after one
			Stride = 0.12, -- the beats quicken by this share as the piece takes shape
			HeavyHold = 0.3, HoldFull = 0.6, WeakHeavy = 0.5, -- s held before a heavy release counts; a short hold scores this share
			Cool = 0.07, Dull = 0.25, -- the metal cools this much a second while you hammer; below Dull a strike does nothing
			TemperFrom = 2, TemperStep = 0.02, TemperMax = 1.2, -- perfect strikes in a row: x(1 + step per strike from the 2nd), at most x1.2
			MasterstrokeChance = 0.05, MasterstrokeBonus = 3, MasterstrokeMax = 9, -- chance per beat if there is no mining crit curve; points each, at most
		},
`, f);

P['CraftData.lua'] = (s, f) => {
	s = block(s, '-- plan(seed, hits, jewel) -> the run\'s timeline', '-- heat band centre', lua('forge-data.lua') + '\n', f);
	s = block(s, '-- hits = { {t, x}, ... } one per beat at most; returns score 0..1 and per-beat marks\n', 'function D.quenchScore', lua('forge-hammer.lua'), f);
	s = block(s, '-- total score 0..100 from the recorded inputs\n', '-- grade from score', lua('forge-total.lua') + '\n', f);
	return s;
};

P['CraftFramework.lua'] = (s, f) => {
	s = rep(s, '\t\tlocal jewel = rec.minigame == "jewel"\n\t\trun.plan = D.forgePlan(seed, rec.minigame == "smelt" and 0 or rec.hits, jewel)\n',
		'\t\tlocal jewel = rec.minigame == "jewel"\n\t\tlocal crit = D.masterstrokeChance and D.masterstrokeChance(lvl) or 0 -- [SmithJuice] Masterstroke chance by Smithing level\n\t\tinfo.crit = crit\n\t\trun.plan = D.forgePlan(seed, rec.minigame == "smelt" and 0 or rec.hits, jewel, crit)\n', f);
	return s;
};

P['ForgeClient.lua'] = (s, f) => {
	s = after(s, 'local ANIM = require(Craft:WaitForChild("CraftAnim"))\n', 'local SMITH = require(Craft:WaitForChild("SmithJuice")) -- [SmithJuice] the beat track, Temper, Masterstroke\n', f);
	// VFX rules: no Neon, LightEmission at most 0.3
	s = rep(s, '\tp.Material = Enum.Material.Neon\n', '\tp.Material = Enum.Material.Metal\n', f);
	s = rep(s, '\te.LightEmission = 1\n', '\te.LightEmission = 0.3\n', f);
	// the bellows work in the hammer act too: the metal cools while you hammer
	s = rep(s, '\tif ph == "heat" then\n\t\tif down and not run.holding then', '\tif ph == "heat" or (ph == "hammer" and run.plan.rhythm and run.plan.heat) then\n\t\tif down and not run.holding then', f);
	s = rep(s, '\t\tANIM.localPhase("heat", down)\n', '\t\tif ph == "heat" then ANIM.localPhase("heat", down) end\n', f);
	// the plan carries the Masterstroke chance; the beat track is built with it
	s = rep(s, 'local plan = D.forgePlan(info.seed, info.hits, info.jewel)', 'local plan = D.forgePlan(info.seed, info.hits, info.jewel, info.crit)', f);
	s = after(s, '\t\trun.markUI[i] = { mk = mk, ring = ring }\n\tend\n', '\tif plan.rhythm then SMITH.begin(run, part, gField) end\n', f);
	s = after(s, '\tlocal r = run\n\trun = nil\n', '\tSMITH.finish(r)\n', f);
	// mouse and touch on the field: strikes go to the beat track
	s = before(s, '\t\tif ph == "hammer" then\n\t\t\tlocal x = (input.Position.X', '\t\tif ph == "hammer" and run.plan.rhythm then SMITH.key(run, true, t) return end\n', f);
	s = rep(s, 'gField.InputEnded:Connect(function(input)\n\tif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then press(false) end',
		'gField.InputEnded:Connect(function(input)\n\tif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then\n\t\tif run and run.plan.rhythm and phaseOf(runT()) == "hammer" then SMITH.key(run, false, runT()) else press(false) end\n\tend', f);
	// keys: Space / A / R2 strike (hold for a heavy blow), F / X / L2 pump the bellows
	s = before(s, '\t\tif state == Enum.UserInputState.Begin then\n\t\t\tif phaseOf(runT()) == "hammer" then strike(nil)',
		'\t\tif run.plan.rhythm and phaseOf(runT()) == "hammer" then\n\t\t\tif state == Enum.UserInputState.Begin then SMITH.key(run, true, runT()) elseif state == Enum.UserInputState.End then SMITH.key(run, false, runT()) end\n\t\t\treturn Enum.ContextActionResult.Sink\n\t\tend\n', f);
	s = after(s, '\t\tContextActionService:UnbindAction("ForgeInput")\n', '\t\tContextActionService:UnbindAction("ForgeBellows")\n', f);
	s = after(s, 'Enum.KeyCode.Space, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)\n',
		'\tContextActionService:BindActionAtPriority("ForgeBellows", function(_, state) -- [SmithJuice]\n\t\tif not (run and run.plan.rhythm) then return Enum.ContextActionResult.Pass end\n\t\tif state == Enum.UserInputState.Begin then press(true) elseif state == Enum.UserInputState.End then press(false) end\n\t\treturn Enum.ContextActionResult.Sink\n\tend, false, Enum.ContextActionPriority.High.Value + 60, Enum.KeyCode.F, Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonL2)\n', f);
	// every frame
	s = rep(s, 'RunService.RenderStepped:Connect(function()\n\tif not run then return end\n', 'RunService.RenderStepped:Connect(function(dt)\n\tif not run then return end\n', f);
	s = rep(s, '\tbellowsBtn.Visible = ph ~= "hammer"\n', '\tbellowsBtn.Visible = ph ~= "hammer" or (p.rhythm and p.heat ~= nil)\n', f);
	s = rep(s, 'bellowsBtn.Label.Text = ph == "heat" and "BELLOWS" or "LIFT / RELEASE"', 'bellowsBtn.Label.Text = (ph == "heat" or ph == "hammer") and (p.rhythm and "BELLOWS (F)" or "BELLOWS") or "LIFT / RELEASE"', f);
	s = rep(s, '\t\tband.Visible = false\n\t\tneedle.Visible = false\n\t\tfor i, b in ipairs(p.beats) do\n\t\t\tlocal m = run.markUI[i]\n',
		'\t\tband.Visible = false\n\t\tneedle.Visible = false\n\t\tif p.rhythm then\n\t\t\tfor _, m in pairs(run.markUI) do m.mk.Visible = false end\n\t\t\tSMITH.step(run, t, dt, run.holding)\n\t\t\tgHint.Text = run.dullHint and "THE METAL HAS GONE DULL: PUMP THE BELLOWS (F)" or (UI.isGamepad() and "A AS EACH BEAT MEETS THE LINE · HOLD THE BIG ONES, LET GO ON THE LINE" or "STRIKE AS EACH BEAT MEETS THE LINE (CLICK OR SPACE) · HOLD THE BIG ONES, LET GO ON THE LINE")\n\t\t\tgHint.TextColor3 = run.dullHint and UI.Color.Alarm or UI.Color.InkSoft\n\t\tend\n\t\tfor i, b in ipairs(p.beats) do\n\t\t\tif p.rhythm then break end\n\t\t\tlocal m = run.markUI[i]\n', f);
	s = after(s, '\t\tgTitle.Text = "3 · Quench"\n', '\t\tif run.sj then run.sj.track.Visible = false end\n', f);
	return s;
};

P['CraftBookClient.lua'] = (s, f) => {
	s = after(s, 'local ItemPreview = require(Craft:WaitForChild("ItemPreview"))\n', 'local SMITH = require(Craft:WaitForChild("SmithJuice")) -- [SmithJuice] the forged tally\n', f);
	s = before(s, '\tlocal stats = UI.text("Body", "", { Position = UDim2.fromOffset(24, 70)',
		'\tlocal tallySecs = SMITH.tally(endScreen, res) -- [SmithJuice] the lines count up, the score slams down, the grade flips last\n\tif tallySecs > 0 then lines = {} end\n', f);
	s = rep(s, 'ItemPreview.viewport(endScreen, { position = UDim2.fromOffset(24, 186), size = UDim2.new(1, -48, 0, 200) })',
		'ItemPreview.viewport(endScreen, tallySecs > 0 and { position = UDim2.fromOffset(24, 244), size = UDim2.new(1, -48, 0, 142) } or { position = UDim2.fromOffset(24, 186), size = UDim2.new(1, -48, 0, 200) })', f);
	s = rep(s, '\ttask.delay(0.25 * #lines + 0.4, function()\n', '\ttask.delay(tallySecs > 0 and tallySecs + 0.3 or (0.25 * #lines + 0.4), function()\n', f);
	return s;
};

fs.mkdirSync(outDir, { recursive: true });
let failed = 0;
for (const [file, fn] of Object.entries(P)) {
	const src = path.join(inDir, file);
	if (!fs.existsSync(src)) { console.log(`skip ${file} (missing)`); continue; }
	let s = fs.readFileSync(src, 'utf8').replace(/\r\n/g, '\n');
	if (s.includes(MARK)) { console.log(`${file}: already patched`); fs.writeFileSync(path.join(outDir, file), s); continue; }
	try { s = fn(s, file); fs.writeFileSync(path.join(outDir, file), s); console.log(`${file}: patched`); }
	catch (e) { failed++; console.log(`${file}: FAILED ${e.message}`); }
}
process.exit(failed ? 1 : 0);
