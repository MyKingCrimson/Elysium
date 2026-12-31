#!/usr/bin/env python3
"""python3 build_update.py SCRIPTS_OF_THE_GAME > install/install_creature_update.lua : only what differs between the game's creature scripts and this branch,
small enough to go through Studio's own tools as text. SCRIPTS_OF_THE_GAME: a folder with <path>.lua per script, as studio-turn-creatures/main-1221.
Each script is changed only if it is exactly the one the change was made for, and only if the outcome is exactly the one here; otherwise nothing is touched."""
import difflib, pathlib, re, sys
root = pathlib.Path(__file__).resolve().parents[2]; game = pathlib.Path(sys.argv[1])
SCRIPTS = {"ReplicatedStorage." + n: f"src/shared/{n}.lua" for n in ("KeeperRig", "CreatureData", "CreaturePoses", "KeeperCrawl", "CradleView")}
SCRIPTS |= {"ServerScriptService." + n: f"src/server/{n}.lua" for n in ("CreatureStrikes", "CreatureReach")}
SCRIPTS["StarterPlayer.StarterPlayerScripts.CreatureClient"] = "src/client/CreatureClient.client.lua"


def total(text):
    h = 7
    for b in text.encode(): h = (h * 131 + b) % 2147483647
    return h


def quoted(text):
    n = 1
    while "]" + "=" * n + "]" in text or text.endswith("]" + "=" * (n - 1)): n += 1
    return "[" + "=" * n + "[\n" + text + "]" + "=" * n + "]"


def packed(text):
    """The Keeper's rows of CreatureReach: each number as the step from the same place one stud nearer, else from the frame before. unpack() below reads it."""
    out, before = [], None
    for line in text.split("\n"):
        move = re.match(r"\t\t(\w+) = \{ hit = \{ (\d+), (\d+) \}, free = (\d+), frames = (\d+)", line)
        if move: out.append("\n{ " + ", ".join(['"' + move[1] + '"', *move.groups()[1:]]) + ", {"); before = None
        studs = re.match(r"\t\t\t\[(\d+)\] = \{", line)
        if studs: out.append(f" {{ {studs[1]}, \""); block, last = [], None
        if line.startswith("\t\t\t\t{"):
            row, same = [part.split(", ") for part in re.findall(r"\{ ([^{}]*) \}", line)], 0
            near = before[len(block)] if before else None
            for k, points in enumerate(row):
                ref = near or last
                for c, number in enumerate(points):
                    was = ref[k][c] if ref else "0"
                    want = round(float(was) * 10) - (10 if near and c % 3 == 2 else 0)
                    step = round(float(number) * 10) - want
                    zero = number.startswith("-0") and float(number) == 0
                    if step == 0 and zero == (want == 0 and was.startswith("-0") and float(was) == 0): same += 1; continue
                    if same: out.append(str(same)); same = 0
                    out.append("~" if zero else chr(64 + step) if 0 < step < 27 else chr(96 - step) if -27 < step < 0 else f"({step})")
                if same: out.append(str(same)); same = 0
                out.append("," if k < len(row) - 1 else ";")
            block.append(row); last = row
        if line == "\t\t\t},": out.append('" },'); before = block
        if line == "\t\t} },": out.append(" } },")
    return "{" + "".join(out) + "\n}"


print("""-- Elysium: the creatures' scripts brought up to date (the Keeper's closing Embrace, its head that stops before whom it strikes, the side eyes of keeper-v6,
-- the Cradle's sleepers that fade one after another). Built by roblox/tools/creatures/build_update.py. Edit mode. Safe to run again.
local ServerStorage = game:GetService("ServerStorage")
local CHANGES, planned, report = {}, {}, {}
local function total(text)
	local h = 7
	for i = 1, #text do h = (h * 131 + string.byte(text, i)) % 2147483647 end
	return h
end
-- CreatureReach: the rows of the Keeper, written as steps from the same place one stud nearer, else from the frame before
local function unpack(moves)
	local out = {}
	for _, m in moves do
		table.insert(out, ("\\t\\t%s = { hit = { %d, %d }, free = %d, frames = %d, near = {"):format(m[1], m[2], m[3], m[4], m[5]))
		local before
		for _, near in m[6] do
			table.insert(out, ("\\t\\t\\t[%d] = {"):format(near[1]))
			local block, last = {}, nil
			for text in string.gmatch(near[2], "[^;]+") do
				local row, shown, ref = {}, {}, if before then before[#block + 1] else last
				for part in string.gmatch(text, "[^,]+") do
					local points, words, was = {}, {}, ref and ref[#row + 1]
					local function add(step, zero)
						local c = #points + 1
						local from = was and was[c] or { 0, false }
						local value = from[1] + step - (if before and c % 3 == 0 then 10 else 0)
						points[c] = { value, if zero == nil then value == 0 and from[1] == 0 and from[2] else zero }
						if zero then points[c][1] = 0 end
					end
					local i = 1
					while i <= #part do
						local s = string.sub(part, i, i)
						local many, far = string.match(part, "^%d+", i), string.match(part, "^%((-?%d+)%)", i)
						if many then
							for _ = 1, tonumber(many) do add(0) end
							i += #many
						elseif far then
							add(tonumber(far), false)
							i += #far + 2
						else
							if s == "~" then add(0, true) else add(if s < "a" then string.byte(s) - 64 else 96 - string.byte(s), false) end
							i += 1
						end
					end
					for c, p in points do
						local word = (if p[2] then "-0.0" else ("%.1f"):format(p[1] / 10))
						words[c] = if c < #points then (string.gsub(word, "%.0$", "")) else word
					end
					table.insert(row, points)
					table.insert(shown, "{ " .. table.concat(words, ", ") .. " }")
				end
				table.insert(block, row)
				last = row
				table.insert(out, "\\t\\t\\t\\t{ " .. table.concat(shown, ", ") .. " },")
			end
			before = block
			table.insert(out, "\\t\\t\\t},")
		end
		table.insert(out, "\\t\\t} },")
	end
	return table.concat(out, "\\n")
end
""")
for path, file in SCRIPTS.items():
    old, new = (game / f"{path}.lua").read_text().replace("\r\n", "\n"), (root / file).read_text()
    if old == new: continue
    head = f"path = {path!r}, was = {total(old)}, now = {total(new)}"
    if path.endswith("CreatureReach"):
        a, z = "\tKeeper = {\n", "\n\t},\n"
        cut = lambda s: (s[:s.index(a) + len(a)], s[s.index(a) + len(a):s.index(z, s.index(a))], s[s.index(z, s.index(a)):])
        o, n = cut(old), cut(new)
        assert o[0] == n[0] and o[2] == n[2], "more than the Keeper changed in CreatureReach"
        print(f"table.insert(CHANGES, {{ {head}, keeper = {packed(n[1])} }})")
        continue
    a, b = old.split("\n"), new.split("\n")
    print(f"table.insert(CHANGES, {{ {head}, lines = {{")
    for tag, i, j, k, l in difflib.SequenceMatcher(None, a, b, autojunk=False).get_opcodes():
        if tag != "equal": print(f"\t{{ {i + 1}, {j - i}, {quoted(chr(10).join(b[k:l])) if l > k else 'nil'} }},")
    print("} })")
print("""
-- 1. work everything out first: nothing is written unless every script is the one expected and comes out right
for _, c in CHANGES do
	local at: any = game
	for part in string.gmatch(c.path, "[^%.]+") do at = if at == game then game:GetService(part) else at:FindFirstChild(part) assert(at, "missing " .. c.path) end
	local text = string.gsub(at.Source, "\\r\\n", "\\n")
	local sum = total(text)
	if sum == c.now then table.insert(report, "already up to date: " .. c.path) continue end
	assert(sum == c.was, c.path .. " is not the script this change was made for; nothing has been changed")
	if c.keeper then
		local from = select(2, string.find(text, "\\tKeeper = {\\n", 1, true))
		local to = string.find(text, "\\n\\t},\\n", from, true)
		text = string.sub(text, 1, from) .. unpack(c.keeper) .. string.sub(text, to)
	else
		local lines, out, next = string.split(text, "\\n"), {}, 1
		for _, h in c.lines do
			for i = next, h[1] - 1 do table.insert(out, lines[i]) end
			if h[3] then table.insert(out, h[3]) end
			next = h[1] + h[2]
		end
		for i = next, #lines do table.insert(out, lines[i]) end
		text = table.concat(out, "\\n")
	end
	assert(total(text) == c.now, c.path .. " came out wrong (a mistake in this text); nothing has been changed")
	table.insert(planned, { script = at, source = text, path = c.path })
end
-- 2. keep a copy, then write
local backup = ServerStorage:FindFirstChild("CreatureUpdateBackup") or Instance.new("Folder")
backup.Name, backup.Parent = "CreatureUpdateBackup", ServerStorage
for _, p in planned do
	if not backup:FindFirstChild(p.path) then
		local copy = p.script:Clone()
		copy.Name = p.path
		if copy:IsA("BaseScript") then copy.Disabled = true end
		copy.Parent = backup
	end
	p.script.Source = p.source
	table.insert(report, ("updated: %s (%d chars)"):format(p.path, #p.source))
end
return table.concat(report, "\\n")""")
