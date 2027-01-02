"""Where the deep's corals carry their small lights: prints DiveConfig.Strew.Glints from the kit's own pieces (the widest and tallest of each). python3 glints.py"""
import kit
for kd,most in (('tubes_amber',7),('tubes_sea',7),('lilies',4)):
    kit.TIPS.clear(); kit.make(kd); t=sorted(kit.TIPS,key=lambda q:-q[2])[:most]
    print('\t\t%s = { %s },'%(kd,', '.join('{ %.2f, %.2f, %.2f, %.2f }'%(x,z,-y,w) for x,y,z,w in t)))
