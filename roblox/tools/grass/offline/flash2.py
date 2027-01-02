"""second part of the flashing repair: on a fast ride new grass waits its turn instead of standing at once. flash2.py DIR"""
import sys
D=sys.argv[1]
def sw(t,a,b):
    assert t.count(a)==1,(t.count(a),a[:90]); return t.replace(a,b)
p=D+'/GrassSystem.lua'; s=open(p).read()
s=sw(s,"Cover.RISE, Cover.MOST = 0.3, 1200 --","Cover.RISE, Cover.MOST, Cover.quick = 0.3, 1400, 1 --")
s=sw(s,"	local r = { b = b, h = b.down, t = os.clock() }","	local r = { b = b, h = b.down, t = os.clock(), s = Cover.RISE * Cover.quick }")
s=sw(s,"t = os.clock(), f = b.fpart, fcf = b.fcf })","t = os.clock(), s = Cover.RISE * Cover.quick, f = b.fpart, fcf = b.fcf })")
s=sw(s,"(now - r.t) / Cover.RISE\n","(now - r.t) / r.s\n")
s=sw(s,"	if #Cover.moving < most then return false end","	if #Cover.moving < most * 1.5 then return false end")
s=sw(s,"	local lead = here + leadVel * CFG.PlanLead *","	Cover.quick = 1 - 0.5 * fastShare -- up and down in half the time at a gallop: more can take their turn\n	if Cover.meadow then Carpet.quick = Cover.quick end\n	local lead = here + leadVel * CFG.PlanLead *")
s=sw(s,"""			if os.clock() >= stopAt then
				pending = true
				break
			end
			local data = cache[k]
""","""			if os.clock() >= stopAt then
				pending = true
				break
			end
			if w.d > 24 and #Cover.moving >= Cover.MOST - 200 then -- no room to come up: it waits its turn, it does not pop up
				pending = true
				continue
			end
			local data = cache[k]
""")
s=sw(s,"elseif goes > 0 and Cover.mayGo(k, now, here) then","elseif goes > 0 and (#Cover.moving < Cover.MOST - 200 or #Cover.drop > 30) and Cover.mayGo(k, now, here) then")
open(p,'w').write(s)
p=D+'/GrassRings.lua'; s=open(p).read()
s=sw(s,"RiseMost = 900,","RiseMost = 1400,")
s=s.replace("t = clockNow }","t = clockNow, s = CFG.Rise * Rings.quick }").replace("t = clockNow, down = true }","t = clockNow, s = CFG.Rise * Rings.quick, down = true }")
assert s.count("/ CFG.Rise\n")==2; s=s.replace("/ CFG.Rise\n","/ r.s\n")
s=sw(s,"local rising = {} --","Rings.quick = 1 -- GrassSystem: shorter at a gallop\nlocal rising = {} --")
s=sw(s,"while ring.workAt <= #ring.work and os.clock() < stopAt do","while ring.workAt <= #ring.work and os.clock() < stopAt and #rising < CFG.RiseMost - 250 do -- the rest waits for room to come up")
open(p,'w').write(s)
