local Rec = require({__mod="Recipes"})
local RM = require({__mod="RhythmMap"})
local D = require({__mod="CraftData"})
print("| Difficulty | Length (s) | BPM | Notes (avg) | Sliders | Spinners | Approach (s) | Perfect / Great / Good (± ms) | Circle size |")
print("|---|---|---|---|---|---|---|---|---|")
for d = 1, 10 do
  local p = Rec.rhythmParams(d)
  local n, s, sp = 0, 0, 0
  for i = 1, 50 do local m = RM.build(i*7, p) n += #m.notes for _, x in ipairs(m.notes) do if x.kind=="slider" then s+=1 elseif x.kind=="spinner" then sp+=1 end end end
  print(string.format("| %d | %.1f | %d | %.0f | %.1f | %.1f | %.2f | %d / %d / %d | %.3f |", d, p.seconds, p.bpm, n/50, s/50, sp/50, p.approach, p.perfect*1000, p.great*1000, p.good*1000, p.radius))
end
