"""Ink and wash sketches of armour on the game's block body, front view.
Units are studs: x to the wearer's left is +x (right in the picture), z up, feet at 0. Body: legs x .02-1, z 0-2.7; torso half 1, z 2.7-4.7;
arms x 1.05-2.05, z 2.15-4.7; head half .6, z 4.7-5.9. Paint from back to front. pair=True mirrors a shape to the other side.
F.shape(points, colour, mat, pair, tex=[...]) ; a point is (x, z) or (x, z, corner radius); F.line, F.disc, F.folds ; textures: rows of functions below.
render([(title, note, Fig), ...], out.png, per_row)  makes a sheet, black=True adds the outline in black under each figure."""
import math, random, subprocess, json, html
S = 100
def hexmix(a, b, t):
    A = [int(a[i:i+2], 16) for i in (1, 3, 5)]; B = [int(b[i:i+2], 16) for i in (1, 3, 5)]
    return '#%02x%02x%02x' % tuple(round(x + (y - x) * t) for x, y in zip(A, B))
def P(x, z): return f'{x*S:.1f},{-z*S:.1f}'
def poly(pts):
    n = len(pts); d = ''
    for i in range(n):
        x, z, *r = pts[i]; r = r[0] if r else 0.03
        (ax, az), (bx, bz) = pts[i-1][:2], pts[(i+1) % n][:2]
        la, lb = math.hypot(ax-x, az-z) or 1, math.hypot(bx-x, bz-z) or 1
        ra, rb = min(r, la*.5), min(r, lb*.5)
        d += ('M' if not i else 'L') + P(x+(ax-x)*ra/la, z+(az-z)*ra/la) + f' Q{P(x, z)} ' + P(x+(bx-x)*rb/lb, z+(bz-z)*rb/lb) + ' '
    return d + 'Z'
def curve(pts, closed=False):
    n = len(pts); g = (lambda i: pts[i % n]) if closed else (lambda i: pts[max(0, min(n-1, i))])
    d = 'M' + P(*pts[0]) + ' '
    for i in range(n if closed else n-1):
        a, b, c, e = g(i-1), g(i), g(i+1), g(i+2)
        d += f'C{P(b[0]+(c[0]-a[0])/6, b[1]+(c[1]-a[1])/6)} {P(c[0]-(e[0]-b[0])/6, c[1]-(e[1]-b[1])/6)} {P(*c)} '
    return d + ('Z' if closed else '')
def circle(x, z, r, rz=None):
    rz = rz or r
    return f'M{P(x-r, z)} A{r*S:.1f},{rz*S:.1f} 0 1 1 {P(x+r, z)} A{r*S:.1f},{rz*S:.1f} 0 1 1 {P(x-r, z)} Z'
flip = lambda pts: [(-p[0], *p[1:]) for p in pts]
_id = [0]
class Fig:
    def __init__(self): self.o = []; self.rng = random.Random(4)
    def path(self, d, col, mat='metal', tex=(), ink=.028, box=None, mirror=False, dark=None):
        _id[0] += 1; k = f'c{_id[0]}'
        t = ' transform="scale(-1,1)"' if mirror else ''
        inner = ''.join(tex); base = f'<path d="{d}" fill="{col}"/>'
        if inner: base = f'<clipPath id="{k}"><path d="{d}"/></clipPath><g><path d="{d}" fill="{col}"/><g clip-path="url(#{k})">{inner}</g></g>'
        # light falls the same way on both sides, so the filter sits outside the mirror
        self.o.append(f'<g filter="url(#{mat})"><g{t}>{base}</g></g><g{t} filter="url(#hand)"><path d="{d}" fill="none" stroke="{dark or "#1d1a20"}" stroke-width="{ink*S:.1f}" stroke-linejoin="round"/></g>')
    def shape(self, pts, col, mat='metal', pair=False, tex=(), ink=.028, smooth=False):
        d = curve(pts, True) if smooth else poly(pts)
        if pair: self.path(d, col, mat, tex, ink, mirror=True)
        self.path(d, col, mat, tex, ink)
    def disc(self, x, z, r, col, mat='metal', pair=False, tex=(), ink=.03, rz=None):
        d = circle(x, z, r, rz)
        if pair: self.path(d, col, mat, tex, ink, mirror=True)
        self.path(d, col, mat, tex, ink)
    def line(self, pts, w=.03, col='#1d1a20', pair=False, op=1, straight=False):
        d = ('M' + ' L'.join(P(*p) for p in pts)) if straight else curve(pts)
        for m in ((True, False) if pair else (False,)):
            self.o.append(f'<path{" transform=%sscale(-1,1)%s" % (chr(34), chr(34)) if m else ""} d="{d}" fill="none" stroke="{col}" stroke-width="{w*S:.1f}" stroke-linecap="round" opacity="{op}" filter="url(#hand)"/>')
    def tube(self, pts, w, col, mat='cloth', pair=False, twist=False):
        """A strap, rope or roll of cloth along a line."""
        d = curve(pts)
        for m in ((True, False) if pair else (False,)):
            t = ' transform="scale(-1,1)"' if m else ''
            tw = f'<path d="{d}" fill="none" stroke="#000" stroke-opacity=".45" stroke-width="{w*S*.9:.1f}" stroke-dasharray="{w*S*.22:.1f},{w*S*.5:.1f}"/>' if twist else ''
            self.o.append(f'<g{t}><path d="{d}" fill="none" stroke="#1d1a20" stroke-width="{w*S+5:.1f}" stroke-linecap="round" filter="url(#hand)"/></g><g filter="url(#{mat})"><g{t}><path d="{d}" fill="none" stroke="{col}" stroke-width="{w*S:.1f}" stroke-linecap="round"/>{tw}</g></g>')
    def body(self, skin='#b98a68', under='#4a4650', face=True, female=False):
        w = .80 if female else 1.0
        self.shape([(.03, .02), (.98, .02), (.98, 2.75), (.03, 2.75)], under, 'cloth', True)
        self.shape([(1.07, 2.42), (2.03, 2.42), (2.03, 4.7, .14), (1.07, 4.7)], under, 'cloth', True)
        self.shape([(1.10, 2.12, .08), (2.0, 2.12, .08), (2.0, 2.5), (1.10, 2.5)], skin, 'cloth', True)
        self.shape([(-1, 2.7), (-1, 3.0), (-w, 3.5, .3), (-1, 4.2, .3), (-1, 4.7), (1, 4.7), (1, 4.2, .3), (w, 3.5, .3), (1, 3.0), (1, 2.7)], under, 'cloth')
        self.head(skin, face)
    def head(self, skin='#b98a68', face=True):
        self.shape([(-.6, 4.72, .22), (.6, 4.72, .22), (.6, 5.92, .22), (-.6, 5.92, .22)], skin, 'cloth')
        if face: self.eyes()
    def eyes(self, z=5.32, mouth=True):
        for s in (-1, 1):
            self.line([(s*.13, z+.17), (s*.25, z+.20), (s*.36, z+.16)], .045, '#3a2820')
            self.o.append(f'<ellipse cx="{s*.24*S}" cy="{-z*S}" rx="7" ry="9.5" fill="#fff"/><ellipse cx="{s*.24*S}" cy="{-z*S+1}" rx="5" ry="7" fill="#2b2226"/>')
        if mouth: self.line([(-.10, z-.33), (0, z-.355), (.10, z-.33)], .03, '#5a342a')
# ---- textures: SVG drawn inside a shape, on its colour
def seg(pts, w, col, op=1, straight=True):
    d = ('M' + ' L'.join(P(*p) for p in pts)) if straight else curve(pts)
    return f'<path d="{d}" fill="none" stroke="{col}" stroke-width="{w*S:.1f}" stroke-linecap="round" opacity="{op}"/>'
def band(pts, col, op=1): return f'<path d="{poly(pts)}" fill="{col}" opacity="{op}"/>'
def dot(x, z, r, col): return f'<path d="{circle(x, z, r)}" fill="{col}"/>'
def rivets(spots, r=.032, col='#d8d8d8'): return ''.join(dot(x+.008, z-.012, r*1.35, '#1d1a20') + dot(x, z, r, col) for x, z in spots)
def folds(x0, x1, top, foot, n=5, flare=1.15, op=.5, col='#000000', seed=1):
    r = random.Random(seed); o = ''; mid = 0
    for i in range(n):
        x = x0 + (x1-x0)*(i+.5+r.uniform(-.2, .2))/n; w = r.uniform(.03, .075); y = top - (top-foot)*r.uniform(0, .25)
        o += f'<path d="M{P(x-.012, y)} L{P(x+.012, y)} L{P(x*flare+w, foot-.1)} L{P(x*flare-w, foot-.1)} Z" fill="{col}" opacity="{op}" filter="url(#soft)"/>'
    return o
def bricks(x0, x1, z0, z1, h=.17, w=.36, col='#1a1416', op=.75, lw=.022, tone='#ffffff', seed=2):
    r = random.Random(seed); o = ''; j = 0; z = z0
    while z < z1:
        x = x0 - (w/2 if j % 2 else 0)
        while x < x1:
            o += f'<path d="{poly([(x, z, .02), (x+w, z, .02), (x+w, z+h, .02), (x, z+h, .02)])}" fill="{tone if r.random()<.5 else "#000000"}" fill-opacity="{r.uniform(0,.16):.2f}" stroke="{col}" stroke-opacity="{op}" stroke-width="{lw*S}"/>'
            x += w
        z += h; j += 1
    return o
def scales(x0, x1, z0, z1, w=.2, h=.15, col='#14181c', op=.8, lw=.02):
    o = ''; j = 0; z = z0
    while z < z1 + h:
        x = x0 - (w/2 if j % 2 else 0)
        while x < x1:
            o += f'<path d="M{P(x, z+h)} Q{P(x+.02*w, z-.02)} {P(x+w/2, z-.03)} Q{P(x+.98*w, z-.02)} {P(x+w, z+h)}" fill="none" stroke="{col}" stroke-opacity="{op}" stroke-width="{lw*S}"/>'; x += w
        z += h; j += 1
    return o
def net(x0, x1, z0, z1, a=.24, col='#d8c9a0', lw=.028, op=1, sag=0):
    o = ''; nx, nz = int((x1-x0)/a)+2, int((z1-z0)/a)+2
    for i in range(-nz, nx):
        o += seg([(x0+i*a, z0), (x0+(i+nz)*a, z0+nz*a)], lw, col, op) + seg([(x0+(i+nz)*a, z0), (x0+i*a, z0+nz*a)], lw, col, op)
    for i in range(nx*2):
        for j in range(nz*2):
            if (i+j) % 2 == 0: o += dot(x0+i*a/2, z0+j*a/2, lw*.95, col)
    return o
def wicker(x0, x1, z0, z1, a=.17, h=.085, light='#d9b57a', dark='#5a3c1e'):
    """Woven willow: rods over and under upright stakes."""
    o = ''; j = 0; z = z0
    while z < z1:
        x = x0 - (a if j % 2 else 0)
        while x < x1:
            o += f'<path d="M{P(x, z+h/2)} Q{P(x+a, z+h*1.15)} {P(x+2*a, z+h/2)} Q{P(x+a, z-h*.15)} {P(x, z+h/2)} Z" fill="{light}" stroke="{dark}" stroke-width="1.6"/>'; x += 2*a
        z += h; j += 1
    return o
def names(x0, x1, z0, z1, h=.10, gap=.075, col='#c9c2d6', op=.85, seed=3, empty=()):
    """Rows of wedge writing. empty = rows left blank, with only their ruled line."""
    r = random.Random(seed); o = ''; z = z1 - h; j = 0
    while z > z0:
        o += seg([(x0, z-gap*.35), (x1, z-gap*.35)], .010, col, op*.45)
        if j not in empty:
            x = x0 + .05; end = x1 - r.uniform(.05, (x1-x0)*.35)
            while x < end:
                k = r.random(); w = h*.34
                if k < .5: o += f'<path d="M{P(x, z+h)} L{P(x+w, z+h)} L{P(x+w/2+.006, z)} L{P(x+w/2-.006, z)} Z" fill="{col}" opacity="{op}"/>'; x += w*1.35
                elif k < .8: q = z+h*r.choice((.25, .65)); o += f'<path d="M{P(x, q+w/2)} L{P(x, q-w/2)} L{P(x+h*.85, q)} Z" fill="{col}" opacity="{op}"/>'; x += h*.95
                else: x += h*.6
        z -= h + gap; j += 1
    return o
def spokes(cx, cz, r0, r1, n, w, col, a0=0, op=1):
    return ''.join(seg([(cx+math.cos(a)*r0, cz+math.sin(a)*r0), (cx+math.cos(a)*r1, cz+math.sin(a)*r1)], w, col, op) for a in (math.radians(a0)+2*math.pi*i/n for i in range(n)))
def soot(x, z, rx, rz, op=.55, col='#000000'): return f'<path d="{circle(x, z, rx, rz)}" fill="{col}" opacity="{op}" filter="url(#wide)"/>'
def grain(x0, x1, z0, z1, n=6, col='#2a1808', op=.5, seed=5, upright=False):
    r = random.Random(seed); o = ''
    for i in range(n):
        t = (i+.5)/n + r.uniform(-.04, .04)
        if upright: x = x0+(x1-x0)*t; o += seg([(x, z0), (x+r.uniform(-.03, .03), (z0+z1)/2), (x, z1)], .012, col, op, False)
        else: z = z0+(z1-z0)*t; o += seg([(x0, z), ((x0+x1)/2, z+r.uniform(-.03, .03)), (x1, z)], .012, col, op, False)
    return o
# ---- what the pairs share
ST_, SD_ = '#aeb6bd', '#59626a'
def reservoir(f, z=4.12, r=.15, ring='#7f868c', x=0):
    """The Wall's own part, the same for all six: flat, dull, grey-milky stone let into the plate, a fine crack and one wedge sign."""
    f.o.append(f'<g filter="url(#hand)"><path d="{circle(x, z, r+.035)}" fill="#3a3a40"/><path d="{circle(x, z, r)}" fill="#a3aaa9"/>'
      f'<path d="{circle(x-r*.2, z+r*.15, r*.62, r*.5)}" fill="#b4bab7"/><path d="{circle(x+r*.35, z-r*.4, r*.4, r*.3)}" fill="#929a9b"/></g>')
    k = r/.15; q = lambda a, b: (x+a*k, z+b*k)
    f.o.append(seg([q(-.13, .06), q(-.05, .035), q(-.02, -.03), q(.05, -.055), q(.075, -.12)], .012, '#4e5557', 1) + seg([q(-.02, -.03), q(-.055, -.10)], .009, '#4e5557', 1)
      + band([(*q(-.015, .10), 0), (*q(.065, .10), 0), (*q(.029, -.005), 0), (*q(.021, -.005), 0)], '#565d60') + band([(*q(.075, .075), 0), (*q(.075, .015), 0), (*q(.125, .045), 0)], '#565d60'))
def steel_shins(f, top=1.8, foot=.34): f.shape([(.05, foot), (1.06, foot), (1.03, top-.12, .1), (.53, top+.04, .2), (.05, top-.12, .1)], ST_, pair=True, tex=[seg([(.54, foot), (.54, top)], .022, SD_), seg([(0, foot+.10), (1.1, foot+.10)], .025, SD_)])
def steel_forearms(f, top=3.32): f.shape([(1.0, 2.46), (2.22, 2.46), (2.12, top, .08), (1.04, top, .08)], ST_, pair=True, tex=[seg([(.9, 2.57), (2.3, 2.57)], .025, SD_), seg([(.9, top-.10), (2.3, top-.10)], .025, SD_)])
def steel_collar(f, z=4.56, w=.90, high=.34): f.shape([(-w, z, .05), (0, z-.14, .5), (w, z, .05), (w-.12, z+high, .08), (0, z+high-.10, .5), (-w+.12, z+high, .08)], ST_, tex=[seg([(-w, z+high-.10), (0, z+high-.20), (w, z+high-.10)], .022, SD_, 1, False)])
def steel_breast(f, w=1.0):
    """The breastplate all six are issued; w = half the waist. The camp's own work lies on top and leaves its edge free."""
    f.shape([(-1.04, 2.6), (1.04, 2.6), (1.0, 2.9, .2), (w, 3.36, .4), (1.08, 4.05, .3), (1.05, 4.78), (-1.05, 4.78), (-1.08, 4.05, .3), (-w, 3.36, .4), (-1.0, 2.9, .2)], ST_, tex=[seg([(0, 2.6), (0, 4.8)], .025, SD_)])
def wheel_shoulder(f, OAK='#a07444', IR='#7d8288'):
    """A small cart wheel laid over the wearer's left shoulder as its plate: it follows the shoulder, hub on top, a leather cap under it."""
    f.shape([(1.0, 3.72, .06), (2.26, 3.72, .06), (2.24, 4.44, .3), (1.96, 4.80, .3), (1.28, 4.84, .3), (1.02, 4.70, .1)], '#5a3a26', 'cloth', tex=[seg([(1.0, 3.82), (2.3, 3.82)], .02, '#d8b98a', .8)])
    cx, cz, rx, rz = 1.66, 4.44, .62, .46; e = lambda t, k=1: (cx+rx*k*math.cos(t), cz+rz*k*math.sin(t))
    for i in range(8): t = math.pi/8+i*math.pi/4; f.tube([e(t, .2), e(t, .92)], .10, OAK, 'wood')
    o = [e(2*math.pi*i/40) for i in range(41)]
    f.tube(o, .17, OAK, 'wood'); f.tube([e(2*math.pi*i/40, 1.17) for i in range(41)], .075, IR, 'metal')
    f.o.append(rivets([e(math.pi/4*i, 1.17) for i in range(8)], .02)); f.disc(cx, cz, .19, OAK, 'wood', rz=.16); f.disc(cx, cz+.02, .10, IR, rz=.08)
# ---- sheet
def light(name, blur, scale, diff, amb, spec=0, exp=18, stain=.10):
    s = f'<feSpecularLighting in="b" surfaceScale="{scale}" specularConstant="{spec}" specularExponent="{exp}" lighting-color="#fff" result="sp"><feDistantLight azimuth="235" elevation="52"/></feSpecularLighting><feComposite in="sp" in2="SourceAlpha" operator="in" result="sp"/><feComposite in="w" in2="sp" operator="arithmetic" k2="1" k3="1"/>' if spec else ''
    return f'''<filter id="{name}" filterUnits="userSpaceOnUse" x="-300" y="-780" width="600" height="800" color-interpolation-filters="sRGB"><feGaussianBlur in="SourceAlpha" stdDeviation="{blur}" result="b"/>
<feDiffuseLighting in="b" surfaceScale="{scale}" diffuseConstant="{diff}" lighting-color="#fff" result="d"><feDistantLight azimuth="235" elevation="50"/></feDiffuseLighting>
<feTurbulence type="fractalNoise" baseFrequency=".012 .03" numOctaves="4" seed="7" result="n"/><feColorMatrix in="n" type="matrix" values="0 0 0 0 1  0 0 0 0 1  0 0 0 0 1  {stain*2} 0 0 0 -{stain*.6}" result="nn"/>
<feComposite in="SourceGraphic" in2="d" operator="arithmetic" k1="1" k2="{amb}" result="m"/><feComposite in="m" in2="SourceAlpha" operator="in" result="m"/><feComposite in="nn" in2="SourceAlpha" operator="in" result="ni"/><feBlend in="ni" in2="m" mode="soft-light" result="w"/>{s}<feDropShadow dx="3" dy="8" stdDeviation="5" flood-color="#120e18" flood-opacity=".38"/></filter>'''
DEFS = '<defs>' + light('metal', 7, 12, 1.04, .14, .75, 60) + light('cloth', 10, 9, 1.08, .14) + light('wood', 6, 8, 1.15, .16, .10, 8, .2) + light('stone', 5, 7, 1.12, .18, .14, 10, .22) + light('flat', 3, 4, 1.15, .15) + '''
<filter id="hand" filterUnits="userSpaceOnUse" x="-300" y="-780" width="600" height="800"><feTurbulence type="fractalNoise" baseFrequency=".014" numOctaves="2" seed="3"/><feDisplacementMap in="SourceGraphic" scale="5"/></filter>
<filter id="soft" x="-60%" y="-20%" width="220%" height="140%"><feGaussianBlur stdDeviation="2.5"/></filter><filter id="wide" x="-80%" y="-80%" width="260%" height="260%"><feGaussianBlur stdDeviation="12"/></filter>
<filter id="black"><feColorMatrix type="matrix" values="0 0 0 0 .1  0 0 0 0 .1  0 0 0 0 .12  0 0 0 1 0"/></filter></defs>'''
def render(figs, out, per_row=4, title='', black=False, W=520, H=790, scale=1.5, note_h=96, extra=''):
    """figs = [(name, note, Fig or [Fig, Fig]), ...]"""
    rows = math.ceil(len(figs)/per_row); wide = max(len(f[2]) if isinstance(f[2], list) else 1 for f in figs); CW = W*wide; top = 78 if title else 10
    body = ''
    for i, (n, note, f) in enumerate(figs):
        x, y = (i % per_row)*CW, top + (i//per_row)*(H+note_h); L = f if isinstance(f, list) else [f]
        body += f'<rect x="{x+6}" y="{y+4}" width="{CW-12}" height="{H+note_h-10}" fill="#d9d3c6" rx="6"/>'
        for j, g in enumerate(L):
            cx = x + W*j + W/2; art = ''.join(g.o)
            body += f'<ellipse cx="{cx}" cy="{y+H-28}" rx="185" ry="17" fill="#6b6358" opacity=".5" filter="url(#soft)"/><g transform="translate({cx},{y+H-30})">{art}</g>'
            if black: body += f'<g transform="translate({cx+W*.385},{y+150}) scale(.2)" filter="url(#black)">{art}</g>'
        body += f'<foreignObject x="{x+22}" y="{y+H}" width="{CW-44}" height="{note_h-10}"><div xmlns="http://www.w3.org/1999/xhtml" style="font:700 23px Lora,Georgia,serif;color:#26222a">{html.escape(n)}<div style="font:400 17.5px Lora,Georgia,serif;margin-top:3px;line-height:1.25">{html.escape(note)}</div></div></foreignObject>'
    TW, TH = CW*per_row, top + rows*(H+note_h) + 6
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" width="{TW}" height="{TH}">{DEFS}<rect width="100%" height="100%" fill="#efeae0"/><text x="20" y="50" font-family="Lora,Georgia,serif" font-weight="700" font-size="34" fill="#26222a">{html.escape(title)}</text>{body}{extra}</svg>'
    h = f'/tmp/sketch_{abs(hash(out))}.html'; open(h, 'w').write(f'<meta charset="utf-8"><body style="margin:0">{svg}</body>')
    js = f"const {{chromium}}=require('playwright');(async()=>{{const b=await chromium.launch();const p=await b.newPage({{viewport:{{width:{TW},height:{TH}}},deviceScaleFactor:{scale}}});await p.goto('file://{h}');await p.screenshot({{path:{json.dumps(out)}{',type:%sjpeg%s,quality:90' % (chr(39), chr(39)) if out.endswith('jpg') else ''}}});await b.close()}})()"
    subprocess.run(['node', '-e', js], check=True)
