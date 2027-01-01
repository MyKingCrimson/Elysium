"""Runs SeaAnimalLiving (the game's own code) outside Roblox and records it.
from living import record; rec=record(luau,kind,road [(x,y,z)..],closed,fps,seconds,start=0,eye=None,act=None,seed=3,size=1) -> dict(turns (T,bones,3) degrees, at (T,3), rot (T,3,3)) in the game's axes (x ahead, y up)
python3 living.py LUAU : every kind for 120 s: no bend beyond its limit, no jump, milliseconds a picture"""
import json,os,re,subprocess,sys,tempfile
import numpy as np
HERE=os.path.dirname(os.path.abspath(__file__)); DIVE=os.path.dirname(HERE)
STUB=open(os.path.join(DIVE,'offline-tests','stubs.luau')).read()
def mod(n): return 'MODS["%s"] = function(script, require)\n%s\nend\n'%(n,open(os.path.join(DIVE,n+'.lua')).read().replace('--!strict\n','\n'))
MAIN=r'''
CF_X = true
local function road(list) local p = {} for i = 1, #list, 3 do p[#p + 1] = Vector3.new(list[i], list[i + 1], list[i + 2]) end return p end
script = { Parent = { WaitForChild = function(_, n) return n end } }
local cache = {}
local function need(n) if cache[n] == nil then cache[n] = MODS[n](script, need_) end return cache[n] end
need_ = function(n) return need(n) end
game = { GetService = function() return { FindFirstChild = function() return nil end } end }
local Living, Animal = need("SeaAnimalLiving"), need("SeaAnimal")
local out = {}
for _, j in JOBS do
	local r = Living.road(road(j.road), j.closed)
	local life = Living.new(j.kind, j.seed, j.size)
	life.ground = j.ground
	local t0, rows = os.clock(), {}
	local long = Animal.seconds(j.kind)
	for f = 0, j.n - 1 do
		local t = j.start + f / j.fps
		local act = j.act and t - j.act or nil
		if act and (act <= 0 or act >= long) then act = nil end
		local eye = j.eye and Vector3.new(j.eye[1], j.eye[2], j.eye[3]) or nil
		local w, o = life:step(r, t, 1 / j.fps, eye, act, Animal)
		if j.keep then
			local p, a, b, c = w.Position, w.RightVector, w.UpVector, w.back
			local row = { p.X, p.Y, p.Z, a.X, a.Y, a.Z, b.X, b.Y, b.Z, c.X, c.Y, c.Z, life.drive, life.slide, life.speed }
			for _, q in o do for k = 1, 3 do row[#row + 1] = q[k] end end
			for i, x in row do row[i] = string.format("%.4f", x) end
			rows[#rows + 1] = table.concat(row, " ")
		end
	end
	local ms = (os.clock() - t0) * 1000 / j.n
	print("JOB " .. j.kind .. " " .. ms)
	for _, x in rows do print(x) end
end
'''
def record(luau,jobs):
    L=lambda v:'nil' if v is None else '{%s}'%','.join('%.4f'%x for x in np.ravel(v))
    J='JOBS = {\n'+''.join('{ kind="%s", road=%s, closed=%s, fps=%g, n=%d, start=%g, eye=%s, act=%s, seed=%g, size=%g, ground=%s, keep=%s },\n'%(j['kind'],L(j['road']),str(j.get('closed',True)).lower(),j.get('fps',30),round(j['seconds']*j.get('fps',30)),j.get('start',0),L(j.get('eye')),j.get('act') if j.get('act') is not None else 'nil',j.get('seed',3),j.get('size',1),'nil' if j.get('ground') is None else '%g'%j['ground'],str(j.get('keep',True)).lower()) for j in jobs)+'}\n'
    with tempfile.NamedTemporaryFile('w',suffix='.luau',delete=False) as f: f.write('MODS = {}\n'+STUB+''.join(mod(n) for n in ('SeaAnimalWill','SeaAnimalMoves','SeaAnimalLiving','SeaAnimal'))+J+MAIN)
    r=subprocess.run([luau,f.name],capture_output=True,text=True); os.unlink(f.name)
    if r.returncode: raise SystemExit(r.stderr[-1500:]+r.stdout[-300:])
    out=[]
    for part in r.stdout.split('JOB ')[1:]:
        h,_,b=part.partition('\n'); k,ms=h.split(); d=dict(kind=k,ms=float(ms))
        if b.strip(): a=np.array([x.split() for x in b.strip().split('\n')],float); d.update(at=a[:,:3],rot=a[:,3:12].reshape(-1,3,3).transpose(0,2,1),drive=a[:,12],slide=a[:,13],speed=a[:,14],turns=a[:,15:].reshape(len(a),-1,3))
        out.append(d)
    return out
def ring(r,n=14,wob=.22,h=3): t=np.arange(n)/n*2*np.pi; q=r*(1+wob*np.sin(2*t+.7)+wob*.5*np.sin(3*t)); return np.c_[q*np.cos(t),h*np.sin(t+.4),-q*np.sin(t)]
LONG=dict(cobbleshark=28.6,seal=29.5,ray=40.3,thresher=38.7,saltdrake=41.5,viper=49.6,whale=65.3,kraken=35.9,caskbreaker=27.3)
if __name__=='__main__':
    R=record(sys.argv[1],[dict(kind=k,road=ring(l*.9),seconds=90,fps=60,eye=None) for k,l in LONG.items()])
    for d in R:
        a=d['turns']; v=np.abs(np.diff(a,axis=0)).max((0,2)); acc=np.abs(np.diff(a,n=2,axis=0)).max()
        print(f"{d['kind']:12s} {d['ms']:.3f} ms, most turned {np.abs(a).max():5.1f} deg at bone {np.abs(a).max((0,2)).argmax()}, most in one picture {v.max():.2f}, jerk {acc:.2f}, drive {d['drive'].min():.2f}..{d['drive'].max():.2f} gliding {100*(d['slide']>.6).mean():.0f}%, speed {d['speed'].min():.1f}..{d['speed'].max():.1f}")
