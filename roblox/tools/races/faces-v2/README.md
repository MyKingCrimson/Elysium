# Faces, second look (pilot, Dec 21 2026)

Not in the game. `faces2.js` draws the pilot faces in four images per head (Marks, Brows, Iris, Face; the
old look used up to seven) as flat, tapered ink shapes that match the modelled hair. Once the owner
approves the look, the other faces, peoples and extras are drawn here and it replaces `../faces.js`.

`node draw.cjs` writes `new/*.png` from `jobs.json`; `shots.py` renders them on the head with the pilot
hairstyles of PR 49 (paths at the top are local to the machine it was written on); `sheet.py` lays out the sheets.
