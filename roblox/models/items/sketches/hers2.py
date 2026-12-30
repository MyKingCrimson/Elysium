"""Her seven Lumengard sets, sketches in the same kit as his.py. One idea per faith, shared with his."""
from sketch import *
STEEL, INK = '#b9c0c6', '#1d1a20'
def lancet(x, z, w, h): return [(x-w/2, z), (x-w/2, z+h*.55), (x-w*.36, z+h*.80), (x, z+h), (x+w*.36, z+h*.80), (x+w/2, z+h*.55), (x+w/2, z)]
def breast(f, col, mat='metal', tex=(), low=2.6, w=.84, top=4.76):
    f.shape([(-1.0, low), (1.0, low), (.98, 2.9, .2), (w, 3.36, .4), (1.04, 4.05, .3), (1.04, top, .05), (-1.04, top, .05), (-1.04, 4.05, .3), (-w, 3.36, .4), (-.98, 2.9, .2)], col, mat, tex=tex)
def boots(f, col, top=.40, mat='cloth'): f.shape([(.03, 0, .05), (1.05, 0, .12), (1.02, top, .1), (.04, top)], col, mat, pair=True)
def shins(f, col, mat='metal', tex=(), top=1.7, foot=.34): f.shape([(.05, foot), (1.05, foot), (1.02, top-.15, .1), (.53, top, .2), (.05, top-.15, .1)], col, mat, pair=True, tex=tex)
def hands(f, col, mat='cloth'): f.shape([(1.06, 2.08, .1), (2.10, 2.08, .1), (2.10, 2.52), (1.06, 2.52)], col, mat, pair=True)
def sleeves(f, col, mat='cloth', tex=()): f.shape([(1.05, 2.7), (2.09, 2.7), (2.08, 4.5, .1), (1.05, 4.5)], col, mat, pair=True, tex=[*tex, folds(1.1, 2.1, 4.2, 2.9, 4, 1, .35)])
def bracer(f, col, mat='metal', tex=(), z=3.26): f.shape([(1.02, 2.46), (2.20, 2.46), (2.12, z, .08), (1.05, z, .08)], col, mat, pair=True, tex=tex)
def belt(f, col, z=2.56, h=.22, mat='cloth', tex=()): f.shape([(-1.05, z), (1.05, z), (1.02, z+h), (-1.02, z+h)], col, mat, tex=tex)
def hood(f, col, mat='cloth', tex=(), r=.72, top=6.14, foot=4.62, w=.50, brow=5.72, chin=4.86):
    """A close hood with an opening for the face: two sides, a crown and a chin cloth, so that the face stays free."""
    f.shape([(-r, foot, .1), (-r, 5.7, .4), (-.42, top, .4), (.42, top, .4), (r, 5.7, .4), (r, foot, .1), (w, chin, .1), (w, 5.45, .2), (.30, brow, .25), (-.30, brow, .25), (-w, 5.45, .2), (-w, chin, .1)], col, mat, tex=tex)
    f.shape([(-r-.04, foot-.06, .1), (r+.04, foot-.06, .1), (w+.06, chin+.06, .1), (0, chin-.04, .3), (-w-.06, chin+.06, .1)], col, mat)

def bells():
    f = Fig(); W, ST, BR, BL, D = '#ebe8df', '#bcc4cb', '#8f9aa3', '#7288a6', '#59626a'
    # a window of the High Hall stands behind the head
    f.shape([(-.98, 4.6), (-.98, 5.55, .4), (-.68, 6.25, .4), (0, 6.78), (.68, 6.25, .4), (.98, 5.55, .4), (.98, 4.6)], ST, tex=[seg([(-.92, 4.6), (-.92, 5.55), (-.62, 6.2), (0, 6.68), (.62, 6.2), (.92, 5.55), (.92, 4.6)], .022, D)])
    f.shape([(-.82, 4.6), (-.82, 5.5, .3), (-.56, 6.12, .4), (0, 6.56), (.56, 6.12, .4), (.82, 5.5, .3), (.82, 4.6)], '#8ea6c4', 'flat', tex=[seg([(0, 6.1), (0, 6.6)], .05, '#e4eaee'), seg([(0, 6.16), (-.36, 5.95), (-.70, 5.3)], .05, '#e4eaee', 1, False), seg([(0, 6.16), (.36, 5.95), (.70, 5.3)], .05, '#e4eaee', 1, False)])
    f.body(under='#d5d0c4', female=True); boots(f, '#8a8f94', mat='metal'); shins(f, ST, tex=[seg([(.53, .3), (.53, 1.7)], .02, D)])
    # the skirt is the great bell: crown, long waist, cast rings and a thick lip
    prof = [(-1.72, .78, .10), (-1.60, 1.02, .2), (-1.30, 1.42, .6), (-1.08, 2.1, .5), (-1.0, 2.72), (1.0, 2.72), (1.08, 2.1, .5), (1.30, 1.42, .6), (1.60, 1.02, .2), (1.72, .78, .10), (0, .52, 1.4)]
    f.shape(prof, W, 'cloth', tex=[folds(-1.0, 1.0, 2.6, .8, 10, 1.55, .26, '#4d5566')] + [seg([(-1.2, z), (0, z-.10), (1.2, z)], .028, BL, 1, False) for z in (2.28, 2.36)] + [seg(lancet(x, 1.36+abs(x)*.10, .24, .62), .032, BL) for x in (-1.0, -.67, -.335, 0, .335, .67, 1.0)])
    f.tube([(-1.42, 1.22), (-.7, 1.04), (0, .99), (.7, 1.04), (1.42, 1.22)], .07, ST, 'metal')
    f.shape([(-1.76, .74, .06), (0, .46, 1.5), (1.76, .74, .06), (1.62, 1.02, .08), (0, .76, 1.5), (-1.62, 1.02, .08)], ST, tex=[names(-1.6, 1.7, .5, 1.0, .11, .5, '#4d565e', .0, 5), seg([(-1.7, .92), (0, .66), (1.7, .92)], .02, D, 1, False)])
    hands(f, '#8a8f94', 'metal'); sleeves(f, W); bracer(f, ST, tex=[seg([(1, 2.58), (2.3, 2.58)], .03, D), seg([(1, 3.14), (2.3, 3.14)], .03, D), seg(lancet(1.58, 2.66, .30, .42), .026, D)])
    breast(f, ST, tex=[seg(lancet(x, 3.1, .5, 1.25), .035, D) for x in (-.64, .64)] + [names(-.86, -.44, 3.3, 3.86, .09, .07, '#7a848c', .55, 6), names(.46, .9, 3.3, 3.86, .09, .07, '#7a848c', .55, 7)])
    # stole, crossed under the belt
    f.shape([(.10, 1.72, .02), (.42, 1.72, .02), (.42, 3.3), (.66, 4.80), (.24, 4.80), (.10, 3.6)], W, 'cloth', pair=True, tex=[seg([(.05, 1.86), (.5, 1.86)], .035, BL), seg([(.05, 1.95), (.5, 1.95)], .035, BL), band([(.18, 2.04), (.34, 2.04), (.30, 2.16, .02), (.29, 2.27, .05), (.23, 2.27, .05), (.22, 2.16, .02)], BL)])
    belt(f, ST, 2.60, .20, 'metal', [seg([(-1.1, 2.70), (1.1, 2.70)], .02, D)])
    reservoir(f)
    # shoulders: gables of the city, two courses
    f.shape([(1.0, 3.66, .04), (2.36, 3.60, .04), (2.32, 3.98), (1.02, 4.06)], BR, pair=True)
    f.shape([(.98, 3.94, .04), (2.44, 3.88, .04), (2.36, 4.52), (1.66, 5.06, .05), (1.02, 4.62)], ST, pair=True, tex=[seg([(1.06, 4.56), (1.66, 4.96), (2.3, 4.46)], .025, D), seg(lancet(1.66, 4.04, .36, .62), .035, D), seg([(.9, 4.02), (2.5, 3.96)], .022, D)])
    hood(f, W, tex=[folds(-.7, .7, 6.0, 4.7, 5, 1.05, .22, '#4d5566')])
    f.tube([(-.70, 5.62), (-.34, 5.84), (0, 5.90), (.34, 5.84), (.70, 5.62)], .10, ST, 'metal')
    return f

def furnace():
    f = Fig(); IR, RED, BRK, IRO, HI = '#4b4a4f', '#97372a', '#a2553c', '#6e6a6a', '#d08a6a'
    f.body(skin='#8a5a3e', under='#3a2f2d', female=True); boots(f, '#3a302c')
    shins(f, IR, top=1.86, tex=[rivets([(.16, 1.50), (.92, 1.50), (.16, .52), (.92, .52)], .035, '#8a8787')])
    # brick courses quilted into the skirt, under a scorched apron cut away to one side
    f.shape([(-1.46, 1.10, .05), (0, .96, .8), (1.46, 1.10, .05), (1.0, 2.74), (-1.0, 2.74)], BRK, 'cloth', tex=[bricks(-1.6, 1.6, .9, 2.8, .20, .42), folds(-1.0, 1.0, 2.6, 1.0, 6, 1.35, .35), soot(0, 1.0, 1.5, .18, .5)])
    f.shape([(-.98, 2.74), (.70, 2.74), (.62, 1.9, .3), (.20, .92, .1), (-.30, .52, .08), (-1.02, .72, .1), (-1.14, 1.5, .3)], RED, 'cloth', tex=[folds(-.95, .6, 2.6, .6, 5, 1.05, .35), soot(-.5, .62, .9, .30, 1), soot(-.5, .78, .8, .30, .8), seg([(.62, 2.74), (.54, 1.92), (.12, 1.0), (-.32, .62), (-.94, .82)], .018, HI, .8, False)])
    hands(f, '#5b2a20'); sleeves(f, '#6b3a2c')
    f.shape([(.98, 2.46), (2.28, 2.46), (2.14, 3.40, .08), (1.04, 3.40, .08)], RED, 'cloth', pair=True, tex=[seg([(.98, 2.58), (2.3, 2.58)], .016, HI, .8), seg([(.98, 3.28), (2.3, 3.28)], .016, HI, .8), soot(1.6, 2.5, .6, .16, .6)])
    for z in (2.74, 2.98): f.shape([(1.0, z), (2.24, z), (2.18, z+.22, .06), (1.03, z+.22, .06)], IRO, pair=True)
    # breast: the grate low and wide, like the stoke hole
    breast(f, IR, tex=[soot(-.8, 3.2, .3, .5, .35), rivets([(x, 4.56) for x in (-.8, -.45, .45, .8)], .035, '#8a8787')])
    f.shape([(-.66, 3.0), (-.66, 3.64, .4), (-.44, 4.06, .3), (0, 4.24, .4), (.44, 4.06, .3), (.66, 3.64, .4), (.66, 3.0)], BRK, 'stone', tex=[spokes(0, 3.45, .4, 1.1, 24, .022, '#1a1416', 0, .8), soot(0, 3.3, .6, .6, .5)])
    f.shape([(-.44, 3.0), (-.44, 3.55, .3), (-.28, 3.82, .2), (0, 3.92, .3), (.28, 3.82, .2), (.44, 3.55, .3), (.44, 3.0)], '#1b1719', 'stone')
    for x in (-.29, -.10, .10, .29): f.tube([(x, 3.02), (x, 3.72 if abs(x) > .2 else 3.84)], .062, IRO, 'metal')
    f.tube([(-.42, 3.34), (.42, 3.34)], .055, IRO, 'metal')
    # wrapped waist: three turns of leather, tongs in the belt
    for i, z in enumerate((2.58, 2.74, 2.90)): f.shape([(-1.0+i*.03, z), (1.0-i*.03, z), (.98-i*.03, z+.19, .04), (-.98+i*.03, z+.19, .04)], ['#5b2a20', '#6b3325', '#5b2a20'][i], 'cloth')
    f.shape([(-.17, 2.56, .03), (.17, 2.56, .03), (.17, 2.86, .03), (-.17, 2.86, .03)], IRO, tex=[band([(-.08, 2.64), (.08, 2.64), (.08, 2.78), (-.08, 2.78)], '#241c1c')])
    f.tube([(.74, 2.72), (.80, 2.36), (.77, 2.08)], .065, IRO, 'metal'); f.tube([(.90, 2.72), (.84, 2.36), (.87, 2.08)], .065, IRO, 'metal'); f.tube([(.66, 2.44), (.98, 2.44)], .12, '#5b2a20', 'cloth')
    reservoir(f, 4.17, .13, '#5d5a5c')
    # shoulders: the lids of a stove, three rings
    f.shape([(1.0, 3.66, .04), (2.40, 3.66, .04), (2.38, 3.98), (1.0, 3.98)], BRK, 'stone', pair=True, tex=[bricks(.9, 2.5, 3.66, 3.98, .165, .34, seed=5)])
    f.shape([(.98, 3.94, .04), (2.48, 3.94, .04), (2.40, 4.36, .1), (1.0, 4.36)], IR, pair=True, tex=[rivets([(x, 4.06) for x in (1.14, 1.5, 1.86, 2.24)], .035, '#8a8787')])
    f.shape([(1.0, 4.32, .04), (2.34, 4.32, .04), (2.12, 4.86, .25), (1.2, 4.90, .2)], IRO, pair=True, tex=[soot(1.5, 4.9, .5, .2, .35)])
    # cap: the forge's bellows, folds of red leather between two iron boards
    f.shape([(-.62, 5.62), (-.62, 5.95, .2), (-.40, 6.32, .2), (.40, 6.32, .2), (.62, 5.95, .2), (.62, 5.62), (0, 5.74, .5)], RED, 'cloth', tex=[seg([(x*.72, 6.36), (x*.98, 6.05), (x, 5.55)], .045, '#33100a', .9, False) + seg([(x*.72+.04, 6.36), (x*.98+.045, 6.05), (x+.045, 5.55)], .018, HI, .9, False) for x in (-.44, -.33, -.22, -.11, 0, .11, .22, .33, .44)])
    f.shape([(.50, 6.30, .08), (.68, 6.18, .1), (.76, 5.75, .2), (.76, 5.02, .15), (.56, 4.94, .1), (.54, 5.5, .2)], IR, pair=True, tex=[rivets([(.65, 6.06), (.66, 5.62), (.66, 5.18)], .032, '#8a8787')])
    # heat scarf
    f.shape([(-.96, 4.50, .15), (0, 4.36, .4), (.96, 4.50, .15), (.80, 4.96, .15), (0, 4.84, .4), (-.80, 4.96, .15)], RED, 'cloth', tex=[seg([(-.9, 4.68), (0, 4.52), (.9, 4.74)], .03, INK, .55, False), seg([(-.86, 4.84), (0, 4.68), (.86, 4.86)], .03, INK, .55, False)])
    return f

def wheel():
    f = Fig(); BL, OAK, IR, LE, CV = '#35548c', '#a07444', '#7d8288', '#6a452c', '#d8cbad'
    f.body(skin='#c08d6b', under='#4a3c30', female=True); boots(f, '#3d2a1e', .5)
    steel_shins(f, 1.66, .44)
    for z in (.80, 1.20): f.tube([(.08, z), (1.03, z)], .09, LE, 'cloth', pair=True)
    # road coat below, wagon canvas gathered over hoops above
    f.shape([(.10, .62, .05), (1.52, .74, .1), (1.02, 2.75), (.06, 2.75)], BL, 'cloth', pair=True, tex=[folds(.2, 1.0, 2.6, .6, 6, 1.35, .42), soot(.9, .62, .9, .18, .5, '#a08a5c'), seg([(.18, .5), (.12, 2.8)], .03, '#93a6c8', .9)])
    for i, (z, w) in enumerate(((1.42, 1.44), (1.84, 1.28), (2.26, 1.12))):
        f.shape([(.34, z-.06, .1), (w+.10, z+.02, .1), (w-.06, z+.50, .1), (.36, z+.50, .1)], CV, 'cloth', pair=True, tex=[folds(.4, w, z+.5, z, 6, 1.02, .3, '#5a4a30', i)])
        f.tube([(.35, z+.01), (w*.72, z+.0), (w+.06, z+.09)], .075, OAK, 'wood', pair=True)
    hands(f, '#4a3324'); sleeves(f, BL); steel_forearms(f, 3.24); f.tube([(1.02, 2.86), (2.16, 2.86)], .10, LE, 'cloth', pair=True)
    steel_breast(f, .84)
    f.shape([(-.82, 2.6), (.82, 2.6), (.80, 2.9, .2), (.68, 3.36, .4), (.84, 4.05, .2), (.60, 4.38, .2), (-.60, 4.38, .2), (-.84, 4.05, .2), (-.68, 3.36, .4), (-.80, 2.9, .2)], OAK, 'wood', tex=[grain(-1.1, 1.1, 2.6, 4.8, 18, upright=True)] + [seg([(x, 4.8), (x*.86, 3.36), (x, 2.6)], .035, '#241509', 1, False) for x in (-.54, -.27, 0, .27, .54)])
    f.shape([(-.80, 2.93, .02), (0, 2.85, .5), (.80, 2.93, .02), (.78, 3.09, .02), (0, 3.01, .5), (-.78, 3.09, .02)], IR, tex=[rivets([(x, 2.96) for x in (-.6, -.3, .3, .6)], .03)])
    f.tube([(-.98, 4.70), (-.4, 3.98), (.86, 2.9)], .19, LE); f.tube([(.98, 4.70), (.4, 3.98), (-.86, 2.9)], .19, LE)
    f.disc(0, 3.70, .30, IR); reservoir(f, 3.70, .15)
    belt(f, '#4a3324', tex=[seg([(-1.1, 2.61), (1.1, 2.61)], .014, '#d8b98a', .8), seg([(-1.1, 2.73), (1.1, 2.73)], .014, '#d8b98a', .8)])
    for x in (-.42, .42): f.disc(x, 2.67, .13, IR); f.disc(x, 2.67, .065, '#3d2a1e', 'flat')
    # her right shoulder: the wagon cover; her left: half a wheel
    f.shape([(-2.40, 3.44, .1), (-1.0, 3.40, .1), (-1.0, 4.90, .15), (-2.02, 4.92, .35), (-2.34, 4.5, .3)], CV, 'cloth', tex=[folds(-2.3, -1.0, 4.8, 3.5, 6, 1, .3, '#5a4a30')])
    for z in (3.56, 3.98, 4.40): f.tube([(-2.36+max(0, z-4.2)*.3, z), (-1.7, z+.07), (-1.03, z)], .075, OAK, 'wood')
    wheel_shoulder(f)
    steel_collar(f, 4.50, .92, .30)
    # hood of canvas on two hoops, like the cover of her wagon, tied under the chin
    hood(f, CV, tex=[folds(-.7, .7, 6.1, 4.7, 7, 1.02, .28, '#5a4a30')], r=.76, top=6.22)
    f.tube([(-.70, 4.86), (-.70, 5.66), (-.40, 6.10), (0, 6.17), (.40, 6.10), (.70, 5.66), (.70, 4.86)], .08, OAK, 'wood')
    f.tube([(-.53, 4.94), (-.53, 5.46), (-.30, 5.74), (0, 5.79), (.30, 5.74), (.53, 5.46), (.53, 4.94)], .08, IR, 'metal')
    f.shape([(0, 4.72), (-.10, 4.76), (-.46, 4.30, .05), (-.24, 4.22, .02), (0, 4.60)], BL, 'cloth', pair=True); f.disc(0, 4.70, .10, BL, 'cloth')
    return f

def garden():
    f = Fig(); GR, DG, WI, RT, WH, HR, LN = '#5f8347', '#3f5a33', '#b98f55', '#5e4532', '#dcc06a', '#7a4522', '#ddd6bd'
    # tall collar of woven willow, open like a basket behind her head
    f.shape([(-.70, 4.5), (-1.04, 5.5, .3), (-1.06, 6.02, .1), (-.5, 6.26, .3), (.5, 6.26, .3), (1.06, 6.02, .1), (1.04, 5.5, .3), (.70, 4.5)], WI, 'wood', tex=[wicker(-1.2, 1.2, 4.5, 6.3)])
    f.tube([(-1.06, 6.02), (-.5, 6.24), (0, 6.30), (.5, 6.24), (1.06, 6.02)], .11, RT, 'wood', twist=True)
    f.body(skin='#c99572', under='#4b4a33', female=True)
    f.shape([(-.70, 4.82, .15), (-.70, 5.7, .3), (-.40, 6.08, .3), (.40, 6.08, .3), (.70, 5.7, .3), (.70, 4.82, .15), (.52, 4.94, .1), (.50, 5.5, .2), (.20, 5.76, .2), (-.30, 5.66, .2), (-.50, 5.42, .2), (-.52, 4.94, .1)], HR, 'cloth', tex=[seg([(.1, 6.1), (-.4, 5.9), (-.62, 5.2)], .025, '#3d2010', .7, False), seg([(.1, 6.1), (.46, 5.9), (.62, 5.3)], .025, '#3d2010', .7, False), seg([(.1, 6.1), (-.2, 5.96), (-.45, 5.6)], .025, '#3d2010', .6, False)])
    boots(f, RT, .5); steel_shins(f, 1.66, .44)
    f.tube([(.08, .52), (1.03, .52)], .10, RT, 'wood', pair=True, twist=True)
    # ploughed field: furrows that fan out from the belt
    fur = lambda s: ''.join(band([(x*.9*s, 2.8), ((x+.055)*.9*s, 2.8), ((x*1.62+.10)*s, .6), (x*1.62*s, .6)], '#22371a', .75) + band([((x+.07)*.9*s, 2.8), ((x+.085)*.9*s, 2.8), ((x*1.62+.17)*s, .6), ((x*1.62+.13)*s, .6)], '#c9dc92', .45) for x in [i*.125 for i in range(1, 10)])
    f.shape([(.14, .66, .05), (1.66, .84, .1), (1.02, 2.76), (.05, 2.76)], GR, 'cloth', pair=True, tex=[fur(1), seg([(.1, .78), (.9, .80), (1.7, .97)], .09, WI, 1, False), seg([(.1, .78), (.9, .80), (1.7, .97)], .02, RT, 1, False)])
    hands(f, '#6b4f38'); sleeves(f, '#8aa168'); steel_forearms(f, 3.26); f.tube([(1.02, 2.90), (2.16, 2.90)], .10, RT, 'wood', pair=True, twist=True)
    steel_breast(f, .84)
    f.shape([(-.88, 2.6), (.88, 2.6), (.85, 2.9, .2), (.72, 3.36, .4), (.84, 3.76), (.4, 3.64, .2), (0, 3.74, .2), (-.4, 3.64, .2), (-.84, 3.76), (-.72, 3.36, .4), (-.85, 2.9, .2)], WI, 'wood', tex=[wicker(-1.1, 1.1, 2.5, 4.0)])
    f.tube([(-.84, 3.76), (-.4, 3.64), (0, 3.74), (.4, 3.64), (.84, 3.76)], .08, RT, 'wood', twist=True)
    # roots climb from the belt and hold the stone
    for d in ([(-.55, 2.75), (-.50, 3.25), (-.28, 3.62), (-.20, 4.14)], [(.55, 2.75), (.46, 3.2), (.30, 3.60), (.20, 4.14)], [(-.12, 2.7), (-.22, 3.1), (-.02, 3.5), (0, 3.96)], [(-.18, 4.24), (-.34, 4.36), (-.56, 4.38)], [(.18, 4.24), (.34, 4.38), (.56, 4.40)]): f.tube(d, .10, RT, 'wood')
    reservoir(f, 4.18, .15, RT)
    # gathered apron, full of what the camp grows
    for i, x in enumerate((-.56, -.40, -.26, -.10, .04, .20, .36, .52)):
        f.line([(x, 2.3), (x*1.04, 2.72)], .04, '#3f6a2e'); c = ('#8b78b8', '#e9e4d4', WH, '#8b78b8')[i % 4]
        for dx, dz in ((-.05, .02), (.05, .04), (0, .12), (0, -.05)): f.disc(x*1.04+dx, 2.72+dz, .048, c, 'flat', ink=.014)
    f.shape([(-.74, 2.56, .1), (-.4, 2.46, .2), (0, 2.44, .2), (.4, 2.46, .2), (.74, 2.56, .1), (.70, 1.96, .3), (.38, 1.58, .3), (-.38, 1.58, .3), (-.70, 1.96, .3)], LN, 'cloth', tex=[folds(-.6, .6, 2.5, 1.6, 6, .8, .3, '#4a4028')])
    f.tube([(-1.0, 2.74), (-.72, 2.56), (0, 2.45), (.72, 2.56), (1.0, 2.74)], .10, RT, 'cloth', twist=True)
    steel_collar(f, 4.54, .84, .30)
    # shoulders: two woven shields like upturned baskets
    f.shape([(1.0, 3.54, .1), (2.38, 3.54, .1), (2.30, 4.2, .1), (1.0, 4.2)], WI, 'wood', pair=True, tex=[wicker(.9, 2.5, 3.5, 4.2)])
    f.tube([(1.02, 3.58), (1.7, 3.52), (2.38, 3.58)], .09, RT, 'wood', pair=True)
    f.shape([(.98, 4.02, .1), (2.46, 4.02, .1), (2.36, 4.66, .3), (1.96, 4.94, .3), (1.24, 4.94, .3), (1.0, 4.7, .1)], WI, 'wood', pair=True, tex=[wicker(.9, 2.5, 4.0, 5.0)])
    f.tube([(1.0, 4.06), (1.7, 3.99), (2.44, 4.06)], .10, RT, 'wood', pair=True)
    # wheat plaited into one long braid over her left shoulder
    for i in range(9): z = 5.12-i*.155; f.disc(.68-max(0, i-3)*.035, z, .125, HR, 'cloth', ink=.024, rz=.115, tex=[seg([(.5, z-.10), (.68, z+.07), (.88, z+.10)] if i % 2 else [(.5, z+.10), (.68, z+.07), (.88, z-.10)], .06, WH, 1, False), seg([(.5, z-.03), (.68, z-.02), (.85, z-.06)], .014, '#3d2010', .6, False)])
    for dx in (-.14, 0, .14): f.shape([(.49+dx*.5, 3.72), (.45+dx*1.3, 3.50, .05), (.48+dx*1.6, 3.28), (.53+dx*1.2, 3.50, .05)], WH, 'cloth', ink=.02)
    for i in range(15): t = i/14; x = -.56+t*1.12; z = 5.56+math.sin(t*math.pi)*.24; f.shape([(x-.07, z-.05), (x+.01, z-.02), (x+.08, z+.07), (x-.01, z+.05)], WH, 'cloth', ink=.018)
    return f

def names_():
    f = Fig(); SL, VI, D, BK, EM = '#5a5665', '#57457c', '#2c2833', '#2b2831', (5, 6, 7, 8, 9, 10)
    f.body(skin='#a87653', under='#3a3345', female=True); boots(f, BK)
    shins(f, SL, 'stone', [names(.12, .98, .46, 1.6)], 1.8)
    # violet cloth, and slabs of slate over it; the last rows still empty
    f.shape([(-1.56, .60, .05), (0, .46, 1), (1.56, .60, .05), (1.0, 2.74), (-1.0, 2.74)], VI, 'cloth', tex=[folds(-1.0, 1.0, 2.6, .5, 12, 1.48, .45)])
    f.shape([(.52, 1.22, .03), (1.14, 1.30, .03), (.98, 2.72), (.48, 2.72)], SL, 'stone', pair=True, tex=[names(.56, 1.04, 1.32, 2.62, empty=(4, 5, 6, 7, 8), seed=8)])
    f.shape([(-.42, .74, .03), (.42, .74, .03), (.38, 2.72), (-.38, 2.72)], SL, 'stone', tex=[names(-.35, .35, .82, 2.62, empty=(7, 8, 9, 10, 11), seed=4)])
    hands(f, BK); sleeves(f, VI); bracer(f, SL, 'stone', [names(1.08, 2.16, 2.5, 3.18, seed=9)])
    breast(f, SL, 'stone', [names(-.92, -.34, 3.52, 4.6, seed=11), names(.36, .95, 3.52, 4.6, seed=12), names(-.78, .8, 2.9, 3.36, seed=13), seg([(-.28, 3.45), (-.28, 4.8)], .03, INK), seg([(.28, 3.45), (.28, 4.8)], .03, INK), seg([(-1, 3.44), (1, 3.44)], .035, INK), seg([(-.18, 3.58), (.18, 3.58)], .012, '#c9c2d6', .5), seg([(-.18, 3.74), (.18, 3.74)], .012, '#c9c2d6', .5)])
    reservoir(f, 4.14, .14, '#79748a')
    belt(f, BK, 2.60, .24)
    # the mason's chisel and mallet at her hip
    f.tube([(.66, 2.66), (.68, 2.34)], .09, '#8c7355', 'wood'); f.shape([(.63, 2.36), (.73, 2.36), (.74, 2.14, .02), (.64, 2.14, .02)], '#aeb2b8')
    f.tube([(.92, 2.66), (.94, 2.40)], .07, '#8c7355', 'wood'); f.shape([(.80, 2.40, .03), (1.08, 2.40, .03), (1.08, 2.18, .03), (.80, 2.18, .03)], '#8c7355', 'wood'); f.tube([(.58, 2.56), (1.06, 2.56)], .10, BK, 'cloth')
    # shoulders: three tablets, stepped like the wall
    f.shape([(1.02, 3.54, .02), (2.30, 3.54, .02), (2.30, 3.94, .02), (1.02, 3.94, .02)], '#484453', 'stone', pair=True, tex=[names(1.08, 2.26, 3.56, 3.90, seed=14)])
    f.shape([(.98, 3.90, .02), (2.42, 3.90, .02), (2.42, 4.36, .02), (.98, 4.36, .02)], SL, 'stone', pair=True, tex=[names(1.04, 2.38, 3.92, 4.32, seed=15)])
    f.shape([(1.06, 4.32, .02), (2.16, 4.32, .02), (2.16, 4.84, .02), (1.06, 4.84, .02)], '#6a6678', 'stone', pair=True, tex=[names(1.12, 2.10, 4.36, 4.80, seed=16)])
    # standing hood, and the names wall across the brow: pointed middle, two low wings
    f.shape([(-.62, 5.4), (-.66, 6.0, .1), (0, 6.80, .05), (.66, 6.0, .1), (.62, 5.4)], VI, 'cloth', tex=[folds(-.5, .5, 6.7, 5.6, 4, 1.3, .35)])
    hood(f, VI, tex=[folds(-.7, .7, 5.8, 4.7, 5, 1.05, .35)], top=6.05, brow=5.62)
    f.shape([(.26, 5.60, .02), (.74, 5.52, .02), (.74, 6.02, .02), (.26, 6.08, .02)], SL, 'stone', pair=True, tex=[names(.30, .72, 5.58, 6.0, .09, .06, seed=17)])
    f.shape([(-.31, 5.62, .02), (.31, 5.62, .02), (.31, 6.26, .02), (0, 6.58, .02), (-.31, 6.26, .02)], '#6a6678', 'stone', tex=[names(-.27, .27, 5.68, 6.26, .09, .06, seed=18)])
    return f

def nets():
    f = Fig(); TE, TN, CV, RO, CK, OAK, HO, HR = '#27807c', '#a7b0b4', '#d9d2bd', '#7a5a38', '#c9753a', '#84603c', '#7e868c', '#4f3020'
    f.body(skin='#b57f5c', under='#1f4a4e', female=True); boots(f, '#4a3828', .55)
    steel_shins(f, 1.70, .50)
    f.shape([(-1.54, .84, .1), (-.10, .70, .1), (-.02, 2.74), (-1.0, 2.74)], TE, 'cloth', tex=[folds(-1.0, -.1, 2.6, .8, 6, 1.4, .42)]); f.shape([(1.54, .84, .1), (.10, .70, .1), (.02, 2.74), (1.0, 2.74)], TE, 'cloth', tex=[folds(.1, 1.0, 2.6, .8, 6, 1.4, .42)])
    # the net lies over one hip and carries its corks along the edge
    edge = [(-1.24, 1.98), (-.84, 1.56), (-.30, 1.28), (.36, 1.16), (.98, 1.28), (1.42, 1.62)]
    d = 'M'+P(-1.0, 2.70)+' L'+P(1.0, 2.70)+' L'+P(1.42, 1.62)+' '+curve(edge[::-1])[1:].replace(P(1.42, 1.62), '', 1)+' Z'
    k = [0]; f.o.append(f'<clipPath id="hipnet"><path d="{d}"/></clipPath><g filter="url(#flat)"><g clip-path="url(#hipnet)">{net(-1.6, 1.6, 1.0, 2.8, .25, "#cdb27c", .034)}</g></g>')
    f.tube(edge, .07, RO, 'cloth', twist=True); f.tube([(1.0, 2.62), (1.22, 2.12), (1.42, 1.62)], .055, RO, 'cloth', twist=True); f.tube([(-1.0, 2.62), (-1.13, 2.3), (-1.24, 1.98)], .055, RO, 'cloth', twist=True)
    for x, z in edge + [(-.56, 1.40), (.02, 1.20), (.68, 1.19), (-1.05, 1.75)]: f.disc(x, z-.03, .11, CK, 'wood', ink=.022, rz=.09)
    hands(f, '#4a3828'); sleeves(f, CV); steel_forearms(f, 3.28)
    for z in (2.92,): f.tube([(1.04, z), (2.16, z)], .10, RO, 'cloth', pair=True, twist=True)
    steel_breast(f, .84)
    # barrel staves under two iron hoops
    f.shape([(-.86, 2.6), (.86, 2.6), (.83, 2.9, .2), (.72, 3.3, .4), (.84, 3.84, .04), (0, 3.72, .8), (-.84, 3.84, .04), (-.72, 3.3, .4), (-.83, 2.9, .2)], OAK, 'wood', tex=[seg([(x*1.12, 4.0), (x, 3.3), (x*1.1, 2.6)], .035, '#2a180c', 1, False) for x in (-.66, -.44, -.22, 0, .22, .44, .66)] + [grain(-1, 1, 2.6, 4, 16, upright=True)])
    for z, w in ((3.60, .82), (3.06, .78)): f.shape([(-w, z-.07, .02), (0, z-.17, .7), (w, z-.07, .02), (w, z+.08, .02), (0, z-.02, .7), (-w, z+.08, .02)], HO, tex=[rivets([(-w+.2, z-.03), (w-.2, z-.03)], .032)])
    f.shape([(-.98, 4.28, .1), (0, 4.36, .4), (.98, 4.28, .1), (.92, 4.60, .1), (0, 4.66, .4), (-.92, 4.60, .1)], TE, 'cloth', tex=[folds(-.9, .9, 4.6, 4.2, 6, .9, .3)])
    steel_collar(f, 4.56, .84, .28)
    reservoir(f, 4.12, .15)
    f.tube([(-1.0, 2.72), (0, 2.60), (1.0, 2.72)], .21, RO, 'cloth', twist=True); f.tube([(-.50, 2.60), (-.60, 2.1), (-.54, 1.76)], .09, RO, 'cloth', twist=True); f.tube([(-.42, 2.60), (-.36, 2.2), (-.42, 1.86)], .09, RO, 'cloth', twist=True); f.disc(-.46, 2.63, .17, RO, 'cloth', tex=[seg([(-.56, 2.70), (-.36, 2.56)], .03, '#2a180c'), seg([(-.56, 2.56), (-.36, 2.70)], .03, '#2a180c')])
    # shoulders: caps of tin fish scale, rope at the rim
    f.shape([(1.0, 3.66, .1), (2.42, 3.66, .1), (2.36, 4.5, .35), (1.96, 4.94, .35), (1.24, 4.94, .3), (1.0, 4.7, .1)], TN, pair=True, tex=[scales(.9, 2.6, 3.5, 5.0, .26, .19)])
    f.tube([(1.0, 3.70), (1.7, 3.62), (2.42, 3.70)], .13, RO, 'cloth', pair=True, twist=True)
    f.tube([(1.05, 4.72), (1.6, 4.86), (2.18, 4.70)], .08, CV, 'cloth', pair=True)
    # hair gathered in a knotted net, corks at its edge, tarred rope at the brow
    f.shape([(-.72, 4.70, .15), (-.72, 5.7, .3), (-.42, 6.16, .3), (.42, 6.16, .3), (.72, 5.7, .3), (.72, 4.70, .15), (.52, 4.80, .1), (.50, 5.5, .2), (.24, 5.70, .2), (-.24, 5.70, .2), (-.50, 5.5, .2), (-.52, 4.80, .1)], HR, 'cloth', tex=[net(-.8, .8, 4.6, 6.2, .22, '#b99a66', .026)])
    f.tube([(-.66, 5.50), (-.36, 5.72), (0, 5.79), (.36, 5.72), (.66, 5.50)], .12, RO, 'cloth', twist=True)
    for z in (5.26, 5.00, 4.74): f.disc(.72, z, .11, CK, 'wood', pair=True, ink=.022, rz=.09)
    return f

def keep():
    f = Fig(); G, DG, LG, BK = '#84888c', '#5a5d63', '#b3b7ba', '#303237'
    f.body(skin='#c08d6b', under='#3a3c42', female=True, face=False); f.eyes(5.32, False); boots(f, BK, .7)
    # one severe coat from chin to shin, a straight foot, no trim
    f.shape([(-1.40, .52, .03), (1.40, .52, .03), (1.0, 2.74), (-1.0, 2.74)], G, 'cloth', tex=[folds(-1.0, 1.0, 2.6, .5, 9, 1.36, .4)] + [seg([(x, 2.74), (x*1.38, .52)], .025, BK) for x in (-.62, .62)] + [seg([(-1.4, .66), (1.4, .66)], .02, BK, .8)])
    hands(f, BK); sleeves(f, DG); bracer(f, G, tex=[seg([(1, 2.58), (2.3, 2.58)], .03, BK), seg([(1, 3.14), (2.3, 3.14)], .03, BK)])
    breast(f, G, 'metal', [seg([(-.56, 4.8), (-.46, 3.4), (-.62, 2.6)], .028, BK, 1, False), seg([(.56, 4.8), (.46, 3.4), (.62, 2.6)], .028, BK, 1, False)])
    # twelve clasps in one line
    f.shape([(-.24, .52, .02), (.24, .52, .02), (.19, 2.7), (.17, 3.4), (.22, 4.7), (-.22, 4.7), (-.17, 3.4), (-.19, 2.7)], DG, 'cloth')
    for i in range(12): z = 4.44-i*.335; f.shape([(-.17, z-.055, .02), (.17, z-.055, .02), (.17, z+.055, .02), (-.17, z+.055, .02)], LG, 'flat', ink=.022, tex=[rivets([(-.11, z), (.11, z)], .018, '#5a5d63')])
    # at the heart, where the paladins carry the stone: a small iron door, shut and bolted
    f.shape([(.32, 3.78, .02), (.72, 3.78, .02), (.72, 4.22, .2), (.52, 4.36, .15), (.32, 4.22, .2)], '#3a3c42', tex=[seg([(.3, 3.92), (.75, 3.92)], .035, LG), seg([(.3, 4.14), (.75, 4.14)], .035, LG)]); f.tube([(.42, 4.03), (.60, 4.03)], .05, LG, 'metal')
    belt(f, BK, 2.58, .20); f.disc(-.55, 2.42, .15, LG, 'flat'); f.disc(-.55, 2.42, .085, G, 'flat')
    for x, z in ((-.62, 2.0), (-.48, 1.92)): f.tube([(-.55, 2.28), (x, z)], .045, LG, 'metal'); f.tube([(x, z), (x+.07, z)], .045, LG, 'metal')
    # small square shoulders and a short cape, cut like a wall
    f.shape([(1.0, 3.70, .03), (2.26, 3.70, .03), (2.24, 4.20), (1.0, 4.20)], DG, pair=True)
    f.shape([(.98, 4.10, .03), (2.32, 4.10, .03), (2.28, 4.82, .08), (1.0, 4.86, .05)], G, pair=True, tex=[seg([(.9, 4.22), (2.5, 4.22)], .025, BK), seg([(.9, 4.70), (2.5, 4.68)], .025, BK)])
    # close coif; a half mask of slats like a shutter
    hood(f, G, tex=[seg([(0, 5.6), (0, 6.2)], .025, BK), folds(-.7, .7, 5.7, 4.7, 4, 1.04, .3)], r=.69, top=6.08, brow=5.64)
    f.tube([(-.50, 5.46), (-.30, 5.64), (0, 5.68), (.30, 5.64), (.50, 5.46)], .07, LG, 'metal')
    f.shape([(-.56, 4.80, .08), (0, 4.66, .3), (.56, 4.80, .08), (.56, 5.16, .04), (.14, 5.22, .1), (0, 5.27, .1), (-.14, 5.22, .1), (-.56, 5.16, .04)], DG, tex=[seg([(-.44, z), (0, z-.05), (.44, z)], .055, '#17181b', 1, False) + seg([(-.44, z+.045), (0, z-.005), (.44, z+.045)], .02, LG, 1, False) for z in (5.09, 4.98, 4.87, 4.76)])
    f.shape([(-.84, 4.52, .05), (0, 4.42, .5), (.84, 4.52, .05), (.76, 4.80, .1), (0, 4.62, .4), (-.76, 4.80, .1)], DG, 'cloth')
    return f
SETS = [('1  The bells', 'Asthopholes. Her skirt is the great bell; a window of the High Hall stands behind her head.', bells), ('2  The furnace', "Agni. A cap folded like the forge's bellows, a grate on the chest, a scorched apron.", furnace),
        ('3  The wheel', 'The Warden of the Way. Hood and shoulder of wagon canvas on hoops, half a wheel on the other.', wheel), ('4  The garden', "Aranyi. Willow collar, a ploughed field for a skirt, the camp's herbs in her apron.", garden),
        ('5  The names', 'Thanatos. The names wall over her brow. The last rows are still empty.', names_), ('6  The nets', 'Thalasys. Barrel staves and hoops, tin scale, a net with corks at the hip and in her hair.', nets),
        ('7  The keep', "The Inquisition. Twelve clasps, a shutter over the mouth, a shut iron door where the paladins carry the stone.", keep)]
if __name__ == '__main__':
    import sys
    render([(a, b, c()) for a, b, c in SETS], sys.argv[1], 4, black=True, scale=float(sys.argv[2]) if len(sys.argv) > 2 else 1)
