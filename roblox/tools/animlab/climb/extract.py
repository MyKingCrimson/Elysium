"""python3 extract.py PLACE.rbxl OUT_DIR : every script of a saved place as one file, named by its path (what build.py and dryrun.py call LIVE_DIR)"""
import sys,pathlib;sys.path.insert(0,str(pathlib.Path(__file__).resolve().parent))
import rbx
p=rbx.Place(sys.argv[1]);out=pathlib.Path(sys.argv[2]);out.mkdir(parents=True,exist_ok=True);n=0
for cls in('Script','LocalScript','ModuleScript'):
    if cls not in p.refs: continue
    for r,s in zip(p.refs[cls].tolist(),p.arr(cls,'Source')):
        if isinstance(s,bytes): s=s.decode('utf8','replace')
        try:(out/(p.path(r).replace('/','_')+'.lua')).write_text(s.replace('\r\n','\n'));n+=1
        except OSError as e:print(p.path(r)[:80],e)
print(n,'scripts')
