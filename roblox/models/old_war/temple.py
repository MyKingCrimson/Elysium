import sys;sys.argv=['look.py','x','near','1','1','x'];exec(open('look.py').read().split("if __name__")[0])
T_=[n for n in O if n.startswith('Temple') and n!='TempleCorner1'];V=json.loads('[]') if False else None
def temple(l):
    for n in T_:[put(mesh(n,k,m),(0,0,0)) for k,m in O[n][l].items()]
for f,l,e,t,fv in (('t1.png','near',(34,30,62),(2,17,2),55),('t2.png','near',(-3,19,17),(3,22,-6),75),('t3.png','far',(34,30,62),(2,17,2),55)):start(1100,850);ground();temple(l);cam(e,t,math.radians(fv));shot(f)
