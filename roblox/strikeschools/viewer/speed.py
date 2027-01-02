"""How fast the weapon's point moves round every blow, and which part of it the trail draws (StrikeFX cutOf: from 0.25 of its top speed).
Usage: python3 speed.py [weapon records, e.g. GreatswordChain ...]. Studs a frame from 9 frames before the touch to 6 after it; [ ] = trail switched on, * = drawn."""
import glob, gzip, json, math, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); SRC = open(os.path.join(HERE, 'duel.py'), encoding='utf-8').read()
BLADE = eval(re.search(r"^BLADE = (\{.*?\})\[", SRC, re.M)[1]); BUTT = eval(re.search(r"^BUTT = (\{.*?\})\.get", SRC, re.M)[1])
def rot(F, y):
    w, x, j, z = F[108:112]; return (F[105] + y * 2 * (x * j - z * w), F[106] + y * (1 - 2 * (x * x + z * z)), F[107] + y * 2 * (j * z + x * w))
def speeds(D, tip): P = [rot(F, tip) for F in D['frames']]; return [0] + [math.dist(a, b) for a, b in zip(P, P[1:])]
def name(n): return re.sub('(Chain|Heavy|Crit|Parry|Block|Break|Dodge)$', '', n)
def smooth(D, n, build=6, lead=10):
    """The same blows with their speed built over `build` frames, top speed at the touch: how strikes look on softer curves (duel.py --smooth)."""
    old = [list(f) for f in D['frames']]; src = D.get('src') or [None] * 99; stop = 0
    def mix(F, G, k):
        out = []
        for j in range(0, len(F), 7):
            a, b = F[j + 3:j + 7], G[j + 3:j + 7]; d = sum(x * y for x, y in zip(a, b))
            if d < 0: b, d = [-x for x in b], -d
            th = math.acos(min(1, d)); wa, wb = (1 - k, k) if th < 1e-3 else (math.sin((1 - k) * th) / math.sin(th), math.sin(k * th) / math.sin(th))
            out += [x + (y - x) * k for x, y in zip(F[j:j + 3], G[j:j + 3])] + [x * wa + y * wb for x, y in zip(a, b)]
        return out
    for (hold, on, c, off, kind), sc in zip(D['moments'], src):
        s = speeds(D, BUTT[name(n)][1] if sc == 'Butt' else BLADE[name(n)][1]); last = c
        while last + 1 < len(s) and s[last + 1] > .3 and last < c + 2: last += 1
        first = max(stop, last - lead, 1); way = [0]
        for f in range(first + 1, last + 1): way.append(way[-1] + s[f] + 1e-4)
        m = last - first; w = [.06 + .94 * (lambda x: x * x * (3 - 2 * x))(max(0, min(1, (k - m + build) / build))) for k in range(1, m + 1)]; now = 0
        for k in range(1, m):
            now += w[k - 1] * way[-1] / sum(w); i = max(j for j in range(m + 1) if way[j] <= now); i = min(i, m - 1); D['frames'][first + k] = mix(old[first + i], old[first + i + 1], (now - way[i]) / (way[i + 1] - way[i]))
        stop = last
if __name__ == '__main__':
    soft = '--smooth' in sys.argv; names = [x for x in sys.argv[1:] if x != '--smooth']
    for n in names or sorted(os.path.basename(f)[:-8] for f in glob.glob(os.path.join(HERE, 'duel', '*.gz')) if re.search('(Chain|Crit)\\.', f)):
        D = json.load(gzip.open(os.path.join(HERE, 'duel', n + '.json.gz')))
        if soft: smooth(D, n)
        print(n)
        for (hold, on, c, off, kind), src in zip(D['moments'], D.get('src') or [None] * 99):
            s = speeds(D, BUTT[name(n)][1] if src == 'Butt' else BLADE[name(n)][1]); a, b = max(1, c - 10), min(len(s), c + 6); peak = max(s[max(1, on - 4):off + 1]); out = []
            for f in range(a, b): out.append(('[' if f == on else ' ') + '%.1f' % s[f] + ('*' if on <= f <= off and s[f] > .25 * peak else ' ') + (']' if f == off else '') + ('|' if f == c - 1 else ''))
            early = [f for f in range(a, on) if s[f] > .25 * peak]; print('  %-5s %s  build %d  not drawn before %d' % (kind, ''.join(out), sum(1 for f in range(a, c + 1) if .15 * peak < s[f] < .9 * peak), len(early)))
