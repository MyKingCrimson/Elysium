"""Turns a fight of the animation thread (animlab's fights.luau, one record per weapon and scene) into a duel this stage can film.
Usage: python3 convert_fight.py <record.json> <out name, e.g. GreatswordChain>. MOMENTS = per blow, frames from 0: pause, go, contact, done, kind."""
import gzip, json, os, sys
MOMENTS = { # the approved attacks of Dec 31 (animation/struck-from-the-ground): a quick string, a pause to parry, a second string
    'GreatswordChain': [(48, 66, 72, 80, 'light'), (105, 132, 137, 146, 'light'), (156, 174, 179, 192, 'heavy')],
    'KatanaChain': [(41, 64, 69, 76, 'light'), (80, 90, 92, 101, 'light'), (127, 151, 156, 161, 'light'), (166, 176, 179, 189, 'heavy')],
    'DaggerChain': [(38, 53, 55, 60, 'light'), (68, 78, 80, 87, 'light'), (93, 103, 105, 111, 'light'), (136, 157, 161, 165, 'light'), (173, 185, 187, 197, 'heavy')],
}
D = json.load(open(sys.argv[1])); M = MOMENTS[sys.argv[2]]
D.pop('x', None); D['hits'] = [[c + 1, k] for _, _, c, _, k in M]; D['ons'] = [f for _, g, _, d, _ in M for f in range(g, d + 1)]; D['moments'] = M
r = lambda F: [[round(v, 4) for v in f] for f in F]
D['frames'] = r(D['frames']); D['foe']['frames'] = r(D['foe']['frames'])
json.dump(D, gzip.open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'duel', sys.argv[2] + '.json.gz'), 'wt'))
