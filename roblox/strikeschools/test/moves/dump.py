"""Writes moves.json: the way every weapon's blade (or fist, foot, butt) really goes while its trail is on, in the attacker's own space
(x right, y up from the ground, z backwards), 360 samples a second. Baked by the combat code itself (SwingWay), outside Studio.
Usage: python3 dump.py <luau> <roblox folder of the branch with the newest combat/ and WeaponData> [weapon ...]"""
import glob,json,os,re,subprocess,sys,tempfile
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..'); LUAU,SRC=sys.argv[1:3]; C=os.path.join(SRC,'combat'); D=tempfile.mkdtemp()
read=lambda p:open(p,encoding='utf-8').read()
def q(s):
    n=1
    while ']'+'='*n+']' in s:n+=1
    return '[%s[\n%s]%s]'%('='*n,s,'='*n)
mock=read(R+'/strikeschools/test/mock.luau')
mock=mock.replace('	if k == "PointToObjectSpace"','	if k == "X" or k == "Y" or k == "Z" then return a.Position[k] end\n	if k == "PointToWorldSpace" then return function(c, v) return c * v end end\n	if k == "VectorToWorldSpace" then return function(c, v) return c.Rotation * v end end\n	if k == "VectorToObjectSpace" then return function(c, v) return c.Rotation:Inverse() * v end end\n	if k == "PointToObjectSpace"',1)
o=['local M=(function()\n'+mock+'\nend)()','local env=setmetatable(M.env,{__index=getfenv()})','local storage=M.service("ReplicatedStorage")','local loaded,src={},{}',
'env.warn=print',
'env.Random={new=function() return {NextNumber=function() return .5 end} end}',
'env.require=function(m) local n=m.Name if m.Parent and m.Parent.Name=="ClipBank" then n="bank/"..n end if loaded[n]==nil then local f=assert(loadstring(src[n],"="..n)) loaded[n]=setfenv(f,setmetatable({script=m},{__index=env}))() end return loaded[n] end']
def mod(n,p,par='storage',key=None): o.append('do local m=M.new("ModuleScript") m.Name=%r m.Parent=%s src[%r]=%s end'%(n,par,key or n,q(read(p))))
mod('WeaponAnims',SRC+'/src/shared/WeaponAnims.lua'); mod('Tech',C+'/Tech.lua')
for n in ('AnimConfig','Kinematics','Clips','Movesets'): mod(n,C+'/%s.lua'%n)
mod('SwingWay',R+'/combat/SwingWay.lua')
for f in sorted(os.listdir(C+'/movesets')): mod(f[:-4],C+'/movesets/'+f,'storage:FindFirstChild("Movesets")')
# the finished motion the game really plays; without it every move is the rough one it was made from
mod('ClipBank',C+'/ClipBank.lua')
for f in sorted(os.listdir(C+'/clipbank')):
    if f.endswith('.lua'): mod(f[:-4],C+'/clipbank/'+f,'storage:FindFirstChild("ClipBank")','bank/'+f[:-4])
mod('WeaponData',SRC+'/src/shared/WeaponData.lua')
o.append('''
local g=function(n) return env.require(storage:FindFirstChild(n)) end
local W,Mv,Way,CFG=g"WeaponData",g"Movesets",g"SwingWay",g"AnimConfig"
local names={} for n,d in W do if type(d)=="table" and d.Moveset then table.insert(names,n) end end table.sort(names)
for _,n in names do if n~=ONLY then continue end local def=W[n] local set=Mv.forWeapon(def) local me={GetScale=function() return 1 end}
 for _,mv in Mv.moves(set) do local ok,e=pcall(function()
  local clip=Mv.clip(n,def,set,mv) local a,b=clip.marks.HitStart-2,clip.marks.HitEnd+CFG.Keying.FollowFrames
  local T=CFG.Trail[mv.kind] or CFG.Trail.light
  local out={}
  Way.note(me,clip,mv,def,a)
  for i=0,(b-a)*6 do local base,tip=Way.at(me,a+i/6)
   table.insert(out,string.format("[%.2f,%.2f,%.2f,%.2f,%.2f,%.2f]",base.X,base.Y+3,base.Z,tip.X,tip.Y+3,tip.Z)) end
  print(string.format('P{"w":"%s","id":"%s","kind":"%s","motion":"%s","src":"%s","hs":%g,"he":%g,"life":%g,"p":[%s]}',n,tostring(mv.id),tostring(mv.kind),tostring(mv.motion or mv.path or ""),tostring(mv.src),clip.marks.HitStart,clip.marks.HitEnd,T.life,table.concat(out,",")))
 end) if not ok then print("ERR",n,mv.id,e) end end end''')
open('/tmp/cb/d.luau','w').write('\n'.join(o))
from concurrent.futures import ThreadPoolExecutor
def go(w):
    f='%s/%s.luau'%(D,w); open(f,'w').write('local ONLY=%r\n'%w+'\n'.join(o))
    r=subprocess.run(['timeout','170',LUAU,'--codegen','-O2',f],capture_output=True,text=True)
    e=[l for l in r.stdout.splitlines() if l.startswith('ERR')]
    return [l[1:] for l in r.stdout.splitlines() if l.startswith('P{')],e[:2],r.stderr[-200:]
names=sys.argv[3:] or re.findall(r'^\t(\w+) = \{ Name =',read(SRC+'/src/shared/WeaponData.lua'),re.M)
with ThreadPoolExecutor(4) as ex: rows=list(ex.map(go,names))
out=[]
for w,(l,e,x) in zip(names,rows): print(w,len(l),e,x); out+=l
open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'moves.json'),'w').write('[\n'+',\n'.join(out)+'\n]\n')
