"""python3 test.py <luau> <wedges.luau> <MeadowGround before> <MeadowGround after>: 15 minutes at one place, with the device's room simulated."""
import sys,os,subprocess,tempfile,shutil
luau,wedges,before,after=sys.argv[1:5]; here=os.path.dirname(os.path.abspath(__file__))
q=lambda x:'[====[\n'+x+']====]'
still=open(here+'/StillMesh.lua').read(); mock=open(here+'/tests_mock.luau').read()
d=tempfile.mkdtemp(); shutil.copy(wedges,d+'/wedges.luau')
for name,src,st,mode in (('before',before,'-',''),('after',after,still,''),('after, plain content refused',after,still,'refuse')):
    open(d+'/run.luau','w').write(mock.replace('--SOURCES--','local src, still, mode = %s, %s, "%s"'%(q(open(src).read()),q(st),mode)))
    r=subprocess.run([luau,'-O2','--codegen',d+'/run.luau'],capture_output=True,text=True,timeout=280); print(name+':',(r.stdout+r.stderr)[-700:].strip())
