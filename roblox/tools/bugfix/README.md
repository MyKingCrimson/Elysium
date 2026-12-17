# Bug and performance pass tools (Dec 17 2026)

Run in Studio through the command bar. Edit mode and the server use
`loadstring(game:GetService("StudioService"):PromptImportFile():GetBinaryContents())()`.
The Play client has no loadstring: load the file into a ModuleScript instead
(`m.Source = contents .. "\nreturn true"`, then `require(m)`).

- `zscan.lua` (edit): finds block parts whose same-facing faces lie in one plane and overlap
  (z-fighting) plus exact duplicates. Keeps the pairs in `_G.ZF`.
- `zscan2.lua` (edit): keeps the pairs that can be seen to flicker (different colour or material),
  `_G.ZV`, grouped by folder.
- `zfix.lua` (edit): for each pair in `_G.ZV` the smaller anchored part grows 0.05 studs on the
  shared face only, so one face always wins. One undo step; `_G.ZUNDO()` reverts. Run scan, scan2,
  fix two or three times: each pass leaves fewer pairs.
- `zinspect.lua` (edit): prints a few remaining pairs of one city.
- `perf.lua` (Play client): 20 s of frame times, hitches over 35 ms, client errors.
- `move_core.lua` (Play client): set `_G.MOVE = { name, speed, secs, target | radius, start }`
  first; moves the anchored character along the ground and reports fps, hitches with position,
  grass timings and errors.
- `srv.lua` (Play server): server heartbeat, hitches, errors and warnings.
- `fix_skills.lua` (edit): adds the animation-overhaul weapons to SkillConfig's weapon tags.

Results of the Dec 17 pass on Elysium Remake.rbxl: `BUGFIX-REPORT.md` in the project files.
