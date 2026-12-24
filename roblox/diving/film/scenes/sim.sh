python3 /home/user/dive/roblox/diving/film/run.py /tmp/luau/bin/luau /tmp/mv/roblox $1.luau > $1.json; python3 -c "
import json;d=json.load(open('$1.json'));print(d['marks'],len(d['frames']))
for i in range(0,len(d['frames']),24): f=d['frames'][i]; print(i//24,[round(x,1) for x in f['b'][:3]],f['m'],f['br'],end=' | ')"
