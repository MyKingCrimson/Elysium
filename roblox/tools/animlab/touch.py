#!/usr/bin/env python3
"""Where your own blow stops on your own screen, for every weapon and move at a ping of 40, 120 and 200 ms: python3 touch.py LUAU
Runs CombatClient's own freezing (frameOf to hitStop) with TouchGuess against a standing body 3 and 4 studs away, a body that slips the blow, and
bodies out of reach (none of those may stop it)."""
import pathlib, subprocess, sys, tempfile
here = pathlib.Path(__file__).resolve().parent; root = here.parent.parent
s = open(root/'src/client/CombatClient.client.lua').read()
seg=s[s.index("local function frameOf(p, t)"):s.index("local function stopPlay(r, blendFrames)")]
t='''
MODS["TouchGuess"]=function(script)
'''+open(root/'combat/TouchGuess.lua').read()+'''
end
local R_ = function(n) return require({ __mod = n }) end
local KIN, CLIPS, MOVESETS, WEAPONS, ACFG = R_("Kinematics"), R_("Clips"), R_("Movesets"), R_("WeaponData"), R_("AnimConfig")
local RIG = KIN.stockRig(1)
local GUESS = R_("TouchGuess")
local FPS = 60
local Players = { GetPlayerFromCharacter = function() return nil end }
local rigs = {}
local NEW = (function()
local KIN = setmetatable({ rigOf = function() return RIG end }, { __index = KIN })
'''+seg+'''
return { frameOf = frameOf, foresee = foresee, stop = hitStop } end)()
local function man(z) local m = { attr = { CombatPhase = "idle" } } m.root = { Position = Vector3.new(0, 0, -z), CFrame = CFrame.new(0, 0, -z) }
 function m:GetAttribute(k) return self.attr[k] end function m:GetScale() return 1 end function m:FindFirstChild() return self.root end return m end
local function gap(nm, move, path, f, D)
 local pose, roll, yaw = CLIPS.sample(path, f, {}) pose.yaw = yaw
 local b, t, bl = KIN.striker(RIG, pose, WEAPONS[nm], move.src, roll)
 if not b then return 9 end
 if path.type == "thrust" and bl and bl.grip and move.src ~= "Butt" then b = bl.grip.Position + bl.axis * math.min(0.5, (t - bl.grip.Position).Magnitude) end
 return R_("HitboxData").bodyGap(KIN.segDist, CFrame.new(0, 0, -D), 1, "stand", b, t)
end
local sum = {}
local function add(k, x) sum[k] = sum[k] or { 0, 0, 0 } local q = sum[k] q[1] += 1 q[2] += x q[3] = math.max(q[3], x) end
local function play(M, nm, set, move, grade, D, L, tag, dodge)
 local clip = MOVESETS.clip(nm, WEAPONS[nm], set, move, grade)
 local path = clip.hit or clip
 -- the server: begins L later, sees the touch in 1/8 frames, at its own 60 a second
 local touch
 for f = clip.marks.HitStart, clip.marks.HitEnd, 0.125 do if gap(nm, move, path, f, D) <= 0 then touch = f break end end
 if not touch then return end
 local me, foe = man(0), man(D)
 local r = { char = me, wdef = WEAPONS[nm], play = { clip = clip, kind = "attack", move = move, t0 = 0, rate = 1 }, guardMode = "off" }
 for k in pairs(rigs) do rigs[k] = nil end rigs[me] = r rigs[foe] = { guardMode = "off" }
 local p, stop = r.play, ACFG.Feel.HitStop[move.kind] or ACFG.Feel.HitStop.light
 local at = L + math.ceil(touch) / 60 + L
 local told, shown, prev, still, best, done = false, nil, 0, 0, 9, nil
 for i = 1, 200 do local t = i / 60 + 0.003
  if not told and t >= at and not dodge then told = true M.stop(r, foe, stop, t, touch) end
  local f = M.frameOf(p, t)
  f = M.foresee(r, p, f, t)
  if f < prev - 0.02 then add(tag .. " goes back", prev - f) end
  if f == prev and f > 1 then still += 1 shown = shown or f end
  if f >= clip.len then done = t break end
  prev = f
 end
 add(tag .. " frames from the server's touch", shown and shown - touch or 0)
 add(tag .. " stands (frames short)", stop - still)
 if tag == "120 ms" and shown and gap(nm, move, clip, shown, D) > 0.6 then print("off the body:", nm, move.id, grade, D, "touch", touch, "shown", shown, string.format("%.2f", gap(nm, move, clip, shown, D)), move.rehit) end
 if shown then add(tag .. " gap", math.max(0, gap(nm, move, clip, shown, D))) add(tag .. " off the body", gap(nm, move, clip, shown, D) > 0.3 and 1 or 0) end
 local want = clip.len / 60 + (dodge and 0 or stop / 60)
 add(tag .. " ends late (frames)", math.abs((done or 9) - want) * 60)
end
local function miss(nm, set, move, grade, D)
 local clip = MOVESETS.clip(nm, WEAPONS[nm], set, move, grade) local path = clip.hit or clip
 for f = clip.marks.HitStart, clip.marks.HitEnd, 0.125 do if gap(nm, move, path, f, D) <= 0 then return end end
 local p = { clip = clip, kind = "attack", move = move, met = {} } local foe = man(D)
 local aim = { root = CFrame.new(), rig = RIG, wdef = WEAPONS[nm] } local stopped = 0
 for f = 1, clip.len do if GUESS.sweep(p, f, aim, { GUESS.body(foe, foe.root) }) then stopped = 1 end end
 add("misses that stop", stopped)
end
local function one(nm, set) for grade = 1, 3, 2 do for _, move in ipairs(MOVESETS.moves(set)) do for _, D in ipairs({ 3, 4 }) do
 for _, L in ipairs({ 0.02, 0.06, 0.1 }) do local tag = string.format("%3d ms", L * 2000)
  play(NEW, nm, set, move, grade, D, L, tag) end
 play(NEW, nm, set, move, grade, D, 0.05, "slipped", true) for _, far in ipairs({ 5, 6, 7, 8, 9 }) do miss(nm, set, move, grade, far) end
end end end end
for _, nm in ipairs(WEAPONS.All) do if nm ~= "Fists" then one(nm, MOVESETS.forWeapon(WEAPONS[nm])) end end
for _, id in ipairs(MOVESETS.Order) do if MOVESETS.Sets[id].fists then one("Fists", MOVESETS.Sets[id]) end end
local l = {} for k in pairs(sum) do table.insert(l, k) end table.sort(l)
for _, k in ipairs(l) do local q = sum[k] print(string.format("%-42s n %5d  mean %.2f  most %.2f", k, q[1], q[2] / q[1], q[3])) end
'''
with tempfile.NamedTemporaryFile("w", suffix=".luau", delete=False) as f: f.write(t)
sys.exit(subprocess.call([sys.executable, str(here / "run.py"), sys.argv[1], str(root), f.name]))
