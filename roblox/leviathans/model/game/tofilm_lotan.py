"""Lotan's game meshes back into the film engine, to compare: out/g_lotan"""
import json,numpy as np,shutil
exec(open('/tmp/L/game/tofilm.py').read().split('g=np.load')[0])
P=[]
for i,p in enumerate(('front','back')):
    d=dict(np.load(f'/tmp/L/game/lotan_{p}.npz',allow_pickle=True));d['glow']=d['glow']*0;P.append((d,lambda v:v,0,i));P.append((np.load(f'/tmp/L/game/lotan_{p}_glow.npz',allow_pickle=True),lambda v:v,0,i));d=dict(np.load(f'/tmp/L/game/lotan_{p}_line.npz',allow_pickle=True));d['glow']=d['glow']*0+95;P.append((d,lambda v:v,0,i))
write('g_lotan',P,json.load(open('/tmp/L/out/lotan.json')))
for a,b in (('front','g_lotan'),('back','g_lotanB')):
    for s in 'cn': shutil.copy(f'/tmp/L/game/lotan_{a}_{s}.png',f'/tmp/L/out/{b}_{s}.png')
