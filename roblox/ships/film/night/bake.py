"""The hands of a film scene, moved by the game's own SailorPose.lua. python3 bake.py <scene.json> <out.bin>
scene.json: { frames, from, times? (seconds per frame), sway: [[side, fore] per frame, in the ship's space], crew: [{ who, yaw, job, ph, at, hold, to: job to change to, when }] }
out.bin: float32, for each frame, hand and piece: position, then the three axes (x, y, z), relative to the hand's own place on deck."""
import json, os, struct, subprocess, sys, tempfile
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); SHIPS = os.path.dirname(os.path.dirname(HERE))
read = lambda p: open(p, encoding='utf-8').read().replace('--!strict', '')
def lua(v):
    if isinstance(v, dict): return '{' + ','.join('[%r]=%s' % (str(k), lua(x)) for k, x in v.items()) + '}'
    if isinstance(v, list): return '{' + ','.join(map(lua, v)) + '}'
    return repr(v) if isinstance(v, str) else 'nil' if v is None else str(v).lower() if isinstance(v, bool) else repr(v)
def bake(scene):
    src = 'local DECK = require("./ShipDeck")\n' + read(SHIPS + '/ui-lab/roblox_stub.luau')
    src += '\nlocal DATA = (function()\n' + read(SHIPS + '/SailorData.lua') + '\nend)()\nlocal POSE = (function() local script = { Parent = { WaitForChild = function() return "d" end } } local function require() return DATA end\n' + read(SHIPS + '/SailorPose.lua') + '\nend)()\nlocal S = ' + lua(scene) + '''
for f = 0, S.frames - 1 do
	local t, line, tilt = S.times and S.times[f + 1] or S.from + f / 24, {}, S.sway[math.min(f + 1, #S.sway)]
	for _, c in S.crew do
		local h = c.hold local d = DATA[c.who] -- hold: { hull, sail, rudder }: a rower or whoever has the tiller, hands where ShipDeck.grip puts them
		local pose = POSE.at(c.job, t, c.ph, h and DECK.grip(h.hull, { x = c.at[1], y = c.at[2], z = c.at[3], yaw = c.yaw, oar = h.oar }, d.h, d.w, t + (h.at or 0), h.sail, h.rudder))
		if c.to and t > c.when then local k = math.clamp((t - c.when) / 0.45, 0, 1) pose = POSE.mix(pose, POSE.at(c.to, t, c.ph), k * k * (3 - 2 * k)) end
		if c.brace then local k = math.clamp((t - c.brace[1]) / 0.16, 0, 1) * (1 - math.clamp((t - c.brace[2]) / 0.6, 0, 1)) if k > 0 then pose = POSE.mix(pose, POSE.at("brace", t, c.ph), k * k * (3 - 2 * k)) end end
		local co, si = math.cos(c.yaw), math.sin(c.yaw)
		local out = {}
		POSE.place(c.who, pose, CFrame.new(), out, 0, tilt[1] * co - tilt[2] * si, tilt[1] * si + tilt[2] * co)
		for _, cf in out do
			for _, v in { cf.Position, cf.RightVector, cf.UpVector, -cf.LookVector } do table.insert(line, ("%.4f %.4f %.4f"):format(v.X, v.Y, v.Z)) end
		end
	end
	print(table.concat(line, " "))
end'''
    d = tempfile.mkdtemp(); p = os.path.join(d, 'bake.luau'); open(p, 'w').write(src)
    for n in ('ShipConfig', 'ShipSim', 'ShipDeck'): open(os.path.join(d, n + '.lua'), 'w').write(read(SHIPS + '/' + n + '.lua'))
    r = subprocess.run(['luau', p], capture_output=True, text=True)
    if r.returncode: sys.exit(r.stdout[-1500:] + r.stderr[-1500:])
    return np.array(r.stdout.split(), dtype=np.float32)
if __name__ == '__main__': bake(json.load(open(sys.argv[1]))).tofile(sys.argv[2])
