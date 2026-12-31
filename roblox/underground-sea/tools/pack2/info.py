import sys,json; n=sys.argv[1]; sys.argv=['x']; sys.path[:0]=['/tmp/k']
import importlib
M=importlib.import_module(n); from isle import light
light(); I=M.I; I.make(); W=I.ways()
W={k:[[round(float(c),1) for c in p] for p in v] for k,v in W.items()}
json.dump(dict(folder=I.folder,ways=W,winch=[p['pos'] for p in I.PL if p['piece'] in('WinchStage','CargoFloor')]),open(f'/tmp/pk2/info_{n}.json','w')); print(n,{k:(v[0],len(v)) for k,v in W.items()})
