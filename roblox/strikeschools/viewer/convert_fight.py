"""Turns a fight of the animation thread (animlab's fights.luau, one record per weapon and scene) into a duel this stage can film.
Usage: python3 convert_fight.py <record.json> <out name, e.g. GreatswordChain>. MOMENTS = per blow, frames from 0: pause, go, contact, done, kind."""
import gzip, json, os, sys
MOMENTS = {
    'GreatswordChain': [(48, 60, 63, 70, 'light'), (105, 113, 114, 124, 'light'), (150, 156, 159, 166, 'light'), (198, 208, 211, 223, 'heavy')],
}
D = json.load(open(sys.argv[1])); M = MOMENTS[sys.argv[2]]
D.pop('x', None); D['hits'] = [[c + 1, k] for _, _, c, _, k in M]; D['ons'] = [f for _, g, _, d, _ in M for f in range(g, d + 1)]; D['moments'] = M
r = lambda F: [[round(v, 4) for v in f] for f in F]
D['frames'] = r(D['frames']); D['foe']['frames'] = r(D['foe']['frames'])
json.dump(D, gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'duel', sys.argv[2] + '.json.gz'), 'wt'))
