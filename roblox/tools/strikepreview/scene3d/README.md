# 3D strike preview
three.js scene (blocky fighters, swinging sword) with fire built from Roblox-style parts: cut Beam ribbon, flipbook-like flame particles, embers, smoke, one PointLight.
npm i three@0.170 in this folder, then: node shot.js <fire|plain> <fps> <grey 0|1> <outdir>

## From-scratch combos (combo.js, Dec 24)
Three-hit combos, one idea per school: fire = a hunger that spreads and starves, storm = a delay before the bolt. Preview only, not in the game.
`node shoot.js <fire|storm> <night 0|1> <-|behind|side|far> <outdir> <fps | still:t1,t2> [grey 1]`
Flame flipbooks come from a small gas simulation: `python3 flamesim.py <seed> <lick|loop> <out.png>` (1024 px, 8x8 frames, R = heat, G = soot; tinted at run time).
sea.js = a real fluid (position based) on a leash along the blade's path, then one breaking wave. holy.js = the Wholeness sign, pressed line by line. Modes: fire, storm, sea, holy.
