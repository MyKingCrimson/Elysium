import sys,subprocess,os
inst,undo,old,new=sys.argv[1:5]
names=[n[:-4] for n in os.listdir(new) if n.endswith('.lua')]
L=lambda t:'[=======[\n'+t+']=======]'
s='local mt={} mt.__index=function(o,k) return rawget(o,"kids")[k] or mt[k] end\nlocal function I(n) return setmetatable({Name=n,kids={}},mt) end\nfunction mt.FindFirstChild(o,n) return o.kids[n] end function mt.Clone(o) local c=I(o.Name) c.Source=o.Source return c end function mt.Destroy(o) SS.kids[o.Name]=nil end\nmt.__newindex=function(o,k,v) if k=="Parent" then v.kids[o.Name]=o else rawset(o,k,v) end end\nRS,SS=I"RS",I"SS"\nlocal game={Name="Elysium Playtest 24dec",GetService=function(_,n) return n=="ReplicatedStorage" and RS or n=="ServerStorage" and SS or {IsRunning=function() return false end} end}\nlocal Instance={new=function(c) return I(c) end}\n'
for n in names:
    s+=f'do local m=I"{n}" m.Source={L(open(f"{old}/{n}.lua").read())} m.Parent=RS end\n' if os.path.exists(f"{old}/{n}.lua") else ''
ins='(function()\n'+open(inst).read()+'\nend)()'; und='(function()\n'+open(undo).read()+'\nend)()'
s+=f'print(1,{ins})\nprint(2,{ins})\n'
for n in names: s+=f'print("{n}",RS.{n}.Source=={L(open(f"{new}/{n}.lua").read())})\n'
s+=f'print(3,{und})\nprint(4,{und})\n'
for n in names: s+=f'print("{n}",RS.{n}.Source=={L(open(f"{old}/{n}.lua").read())})\n'
s+='RS.GrassSystem.Source="-- x\\n"..RS.GrassSystem.Source\nprint(5,'+ins+')\n'
open('/tmp/q/it.lua','w').write(s); r=subprocess.run(['/tmp/lt/luau','/tmp/q/it.lua'],capture_output=True,text=True); print(r.stdout[-1500:],r.stderr[-600:])
