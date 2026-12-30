"""Turns a fight of the animation thread (animlab's fights.luau, one record per weapon and scene) into a duel this stage can film.
Usage: python3 convert_fight.py <record.json> <out name, e.g. GreatswordChain>. MOMENTS = per blow, frames from 0: pause, go, contact, done, kind."""
import gzip, json, os, sys
MOMENTS = {
    'GreatswordChain': [(48, 60, 63, 70, 'light'), (105, 113, 114, 124, 'light'), (150, 156, 159, 166, 'light'), (198, 208, 211, 223, 'heavy')],
    'KatanaChain': [(41, 51, 52, 60, 'light'), (84, 90, 91, 99, 'light'), (118, 124, 126, 135, 'light'), (153, 159, 160, 166, 'light'), (192, 202, 204, 217, 'heavy')],
    'DaggerChain': [(38, 45, 46, 51, 'light'), (74, 81, 82, 90, 'light'), (108, 115, 118, 122, 'light'), (144, 152, 154, 163, 'heavy')],
}
D = json.load(open(sys.argv[1])); M = MOMENTS[sys.argv[2]]
D.pop('x', None); D['hits'] = [[c + 1, k] for _, _, c, _, k in M]; D['ons'] = [f for _, g, _, d, _ in M for f in range(g, d + 1)]; D['moments'] = M
r = lambda F: [[round(v, 4) for v in f] for f in F]
D['frames'] = r(D['frames']); D['foe']['frames'] = r(D['foe']['frames'])
json.dump(D, gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'duel', sys.argv[2] + '.json.gz'), 'wt'))
