"""python3 make_extras.py <out.luau> <body installer.lua> ...   The installers models.luau runs over stand-in bodies."""
import sys,os
def long(s):
    n=0
    while ']'+'='*n+']' in s: n+=1
    return '['+'='*n+'[\n'+s+'\n]'+'='*n+']'
open(sys.argv[1],'w').write('return {\n'+''.join('["%s"]=%s,\n'%(os.path.basename(f),long(open(f).read())) for f in sys.argv[2:])+'}\n')
