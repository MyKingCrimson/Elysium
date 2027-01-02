"""Works out how to pull flickering layers apart, tries it, scans again, and writes a Studio installer.
Usage: python3 layers_fix.py game.rbxl --under Workspace.ElysiumMap --out fix.lua [--skip NAME ...]
Nothing is removed. Each part grows or moves by a few hundredths of a stud on the shared face only."""
import argparse, collections, json, os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from rbx import Place
from place_check import CFG, Shapes, flicker, under

APART = 0.06      # studs between two layers afterwards
MOST = 0.3        # studs a part may change in all
ROUNDS = 5
GROUND = 'ElysiumMap.Ground.'      # neighbouring ground pieces must stay closed: they only ever go up or down

def plan(p, sh, skip, log=print):
    path = [p.path(int(r)) for r in sh.ref]
    ground = np.array([GROUND in x for x in path]); held = np.array([any(s in x for s in skip) for x in path]) | ~sh.anchored
    vol = sh.size.prod(1); size0, pos0 = sh.size.copy(), sh.pos.copy(); counts = []; rows, touched = [], None
    for turn in range(ROUNDS + 1):
        new, _ = flicker(sh, focus=touched)
        if touched is not None: new += [r for r in rows if not (touched[r[0]] or touched[r[1]])]      # unchanged since the last scan
        rows = new; counts.append(len(rows)); log(f'round {turn}: {len(rows)} pairs')
        if turn == ROUNDS or not rows or (touched is not None and not touched.any()): break
        push = {}
        for a, b, area, gap, mid, n, off in sorted(rows, key=lambda r: -r[2]):
            # the layer that already lies outside stays outside; at a tie the smaller part goes out
            up, low = (a, b) if off > 0.002 or (off >= -0.002 and vol[a] <= vol[b]) else (b, a)
            pick = None
            for part, sign in ((up, 1), (low, -1)):
                if held[part] or (ground[part] and abs(n[1]) < 0.7): continue
                if ground[part] and not ground[low if part == up else up]: continue
                pick = (part, sign); break
            if not pick: continue
            part, sign = pick
            want = (APART - abs(off)) * sign
            key = (part, tuple(np.round(n, 2)))
            if key not in push or abs(want) > abs(push[key][0]): push[key] = (want, n)
        touched = np.zeros(len(sh.ref), bool)
        for (part, _), (d, n) in push.items():
            if np.abs(sh.pos[part] + n * d - pos0[part]).max() > MOST: continue
            touched[part] = True; local = sh.rot[part].T @ n; ax = int(np.abs(local).argmax())
            if (sh.kind[part] == 0 or ax == 0) and abs(local[ax]) > 0.9999 and sh.size[part][ax] + d > 0.05:
                sh.size[part][ax] += d; sh.pos[part] = sh.pos[part] + n * d / 2       # grows on that side only; a wedge can do so across its width
            else: sh.pos[part] = sh.pos[part] + n * d
    changed = np.flatnonzero((np.abs(sh.size - size0).max(1) > 1e-5) | (np.abs(sh.pos - pos0).max(1) > 1e-5))
    return changed, size0, pos0, path, rows, counts

LUA = '''-- Pulls flickering layers apart (made by roblox/tools/smooth/layers_fix.py from __PLACE__).
-- Edit mode, command bar. __N__ parts grow or move by at most __MOST__ studs; nothing is removed.
-- A part that is no longer where the scan saw it is left alone. One undo step; _G.LAYERS_UNDO() also takes it back.
local HS, CH = game:GetService("HttpService"), game:GetService("ChangeHistoryService")
local ROWS = HS:JSONDecode([==[__DATA__]==])
local function root(path)
	local at: any = game
	for name in string.gmatch(path, "[^/]+") do at = at and at:FindFirstChild(name) end
	return at
end
local function key(name, x, z) return name .. math.floor(x) .. "," .. math.floor(z) end
local rec = CH:TryBeginRecording("Layers apart")
local undo, done, missing = {}, 0, 0
for path, rows in ROWS do
	local folder, here = root(path), {}
	for _, d in folder and folder:GetDescendants() or {} do
		if d:IsA("BasePart") then
			local k = key(d.Name, d.Position.X, d.Position.Z)
			here[k] = here[k] or {}
			table.insert(here[k], d)
		end
	end
	for i, r in rows do
		if i % 5000 == 0 then task.wait() end
		local was, size = Vector3.new(r[1], r[2], r[3]), Vector3.new(r[4], r[5], r[6])
		local part
		for _, dx in { 0, -0.01, 0.01 } do
			for _, dz in { 0, -0.01, 0.01 } do -- a part on the line between two squares can be filed in either
				for _, d in part == nil and here[key(r[13], was.X + dx, was.Z + dz)] or {} do
					if not undo[d] and d.Anchored and (d.Position - was).Magnitude < 0.01 and (d.Size - size).Magnitude < 0.01 then part = d break end
				end
			end
		end
		if part then
			undo[part] = { part.Size, part.CFrame }
			part.Size += Vector3.new(r[7], r[8], r[9])
			part.CFrame = part.CFrame.Rotation + undo[part][2].Position + Vector3.new(r[10], r[11], r[12])
			done += 1
		else
			missing += 1
		end
	end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
_G.LAYERS_UNDO = function() for part, old in undo do part.Size = old[1] part.CFrame = old[2] end end
print(string.format("LAYERS moved=%d not found=%d", done, missing))
'''

def write(out, place, p, sh, changed, size0, pos0):
    rows = collections.defaultdict(list)
    f = lambda v: [round(float(x), 4) for x in v]
    for i in changed.tolist():
        r = int(sh.ref[i]); names = []
        while r in p.name: names.append(p.name[r]); r = p.parent.get(r, -1)
        names.reverse()
        rows['/'.join(names[:3])].append(f(pos0[i]) + f(size0[i]) + f(sh.size[i] - size0[i]) + f(sh.pos[i] - pos0[i]) + [names[-1]])
    text = LUA.replace('__PLACE__', os.path.basename(place)).replace('__N__', str(len(changed))).replace('__MOST__', str(MOST))
    open(out, 'w').write(text.replace('__DATA__', json.dumps(rows, separators=(',', ':'))))

if __name__ == '__main__':
    ap = argparse.ArgumentParser(); ap.add_argument('place'); ap.add_argument('--under', default='Workspace')
    ap.add_argument('--out', required=True); ap.add_argument('--skip', nargs='*', default=[]); a = ap.parse_args()
    p = Place(a.place); sh = Shapes(p, under(p, a.under))
    changed, size0, pos0, path, left, counts = plan(p, sh, a.skip)
    write(a.out, a.place, p, sh, changed, size0, pos0)
    print(f'{counts[0]} pairs before, {len(left)} after; {len(changed)} of {len(sh.ref)} parts change, most {np.abs(sh.pos-pos0).max():.3f} studs')
    for k, v in collections.Counter(' x '.join(sorted({p.path(int(sh.ref[r[0]]), 4), p.path(int(sh.ref[r[1]]), 4)})) for r in left).most_common(12): print(f'{v:6d} left  {k}')
