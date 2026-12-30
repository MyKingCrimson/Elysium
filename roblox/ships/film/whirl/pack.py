"""chase.luau's lines -> ride.json (poses, camera, bolts, shots, spray) and splash.json.gz (the torn sheets, corner by corner). Usage: python3 pack.py chase.txt out_folder"""
import gzip, json, sys
src, out = sys.argv[1:]
KEYS = 'x y z yaw pitch roll sail rudder speed port star wash slam dig'.split()
frames, sheets, faces, spray, bolts = [], [[], []], {}, [], []
for l in open(src):
    k, *v = l.split()
    if k == 'F':
        v = list(map(float, v))
        frames.append({'t': v[1], 'camera': dict(zip('x y z yaw pitch roll fov'.split(), v[2:9])), 'jaeger': dict(zip(KEYS, v[9:23])), 'longship': dict(zip(KEYS, v[23:37]))})
    elif k == 'T': faces[v[0]] = list(map(int, v[1:]))
    elif k == 'S': sheets[int(v[1]) - 1].append(list(map(float, v[2:])))
    elif k == 'E': spray.append(dict(zip('ship at x y z vx vy vz share mist'.split(), [['jaeger', 'longship'][int(v[0]) - 1]] + list(map(float, v[1:])))))
    elif k == 'B': bolts.append(dict(zip('from at x y z vx vy vz gravity'.split(), [v[0].lower()] + list(map(float, v[1:])))))
json.dump({'about': 'Sea clock t in seconds (Sea.setClock(0,1), Sea.setRough(.5,.5,0,1), SunlessOurs on), 24 frames a second, world studs. Yaw as CFrame.Angles(0,yaw,0): forward = (-sin yaw, -cos yaw); pitch up and roll in radians, order yaw, pitch, roll (YXZ). Camera the same, looks along its forward; fov is vertical. at = seconds from the first frame. port and star: 0..1 for SeaChurn. A bolt flies x+vx*a, y+vy*a-gravity*a*a/2.',
  'fps': 24, 'start': frames[0]['t'], 'frames': frames, 'bolts': bolts, 'spray': spray}, open(out + '/ride.json', 'w'), separators=(',', ':'))
with gzip.open(out + '/splash.json.gz', 'wt') as f:
    json.dump({'about': 'Per ship: faces (corner indices from 0), frames[f] = x y z u v alpha for each corner, relative to that ship\'s place in the same frame of ride.json. Picture: ShipSplash.paint(512,128), v 0 at the top, repeats along u.', 'jaeger': {'faces': faces['1'], 'frames': sheets[0]}, 'longship': {'faces': faces['2'], 'frames': sheets[1]}}, f, separators=(',', ':'))
print(len(frames), 'frames', len(bolts), 'bolts', len(spray), 'bursts')
