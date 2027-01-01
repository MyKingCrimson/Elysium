local MODE = "check" -- "check" only looks, "install" writes
-- Elysium: the creatures' scripts brought up to date (the Keeper's closing Embrace, its head that stops before whom it strikes, the side eyes of keeper-v6,
-- the Cradle's sleepers that fade one after another). Built by roblox/tools/creatures/build_update.py. Edit mode. Safe to run again. Refitted by refit_update.py: goes before or after the kobolds' home, drake, wolves and Amaria.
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
		table.insert(out, ("\t\t%s = { hit = { %d, %d }, free = %d, frames = %d, near = {"):format(m[1], m[2], m[3], m[4], m[5]))
		local before
		for _, near in m[6] do
			table.insert(out, ("\t\t\t[%d] = {"):format(near[1]))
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
				table.insert(out, "\t\t\t\t{ " .. table.concat(shown, ", ") .. " },")
			end
			before = block
			table.insert(out, "\t\t\t},")
		end
		table.insert(out, "\t\t} },")
	end
	return table.concat(out, "\n")
end

table.insert(CHANGES, { path = 'ReplicatedStorage.KeeperRig', was = 226217178, now = 769755975, lines = {
	{ 3, 1, [=[
-- Dependencies: none. Made by tools/keeper/rig.py from FieldKeeper.json (keeper-v6); do not edit.]=] },
	{ 28, 21, [=[
		Eye4 = { parent = "Head", pivot = Vector3.new(-0.5193, 1.4159, -1.5406), centre = Vector3.new(-0.4821, 1.4373, -1.5063), eye = 4, most = 8, looks = Vector3.new(-0.6834, -0.389, -0.6177) },
		Eye5 = { parent = "Head", pivot = Vector3.new(0.2256, 1.2515, -1.5678), centre = Vector3.new(0.1981, 1.2744, -1.539), eye = 5, most = 8, looks = Vector3.new(0.6003, -0.4874, -0.6341) },
		Fold1 = { parent = "Head", pivot = Vector3.new(-0.0535, 1.3935, -1.2747), centre = Vector3.new(0.2232, 1.3518, -1.4405), shut = Vector3.new(-0.0115, -0.05, 0.0808) },
		Fold1Hem = { parent = "Fold1Tip", pivot = Vector3.new(-0.05, 0.5335, -1.1284), centre = Vector3.new(-0.0541, 0.5834, -1.1919), shut = Vector3.new(-0.0085, -0.1301, 0.4539) },
		Fold1Tip = { parent = "Fold1", pivot = Vector3.new(-0.05, 0.8586, -1.3194), centre = Vector3.new(-0.0382, 0.8316, -1.2024), shut = Vector3.new(0.0087, -0.2036, 0.368) },
		Fold2 = { parent = "Head", pivot = Vector3.new(-0.8533, 1.5454, -1.0897), centre = Vector3.new(-0.899, 1.5401, -1.1762), shut = Vector3.new(0.0049, -0.0325, 0.0176) },
		Fold2Hem = { parent = "Fold2Tip", pivot = Vector3.new(-0.7552, 0.645, -1.1077), centre = Vector3.new(-0.6923, 0.6982, -1.0099), shut = Vector3.new(0.3522, -0.1494, 0.4247) },
		Fold2Tip = { parent = "Fold2", pivot = Vector3.new(-0.8968, 0.9511, -1.278), centre = Vector3.new(-0.7853, 1.0372, -1.0391), shut = Vector3.new(0.2771, -0.1196, 0.3304) },
		Fold3 = { parent = "Head", pivot = Vector3.new(-1.0302, 2.2584, -0.4592), centre = Vector3.new(-1.0729, 1.7017, -0.6292), shut = Vector3.new(0.0151, -0.0139, 0.0129) },
		Fold3Hem = { parent = "Fold3Tip", pivot = Vector3.new(-0.885, 0.8666, -0.4952), centre = Vector3.new(-0.89, 0.8709, -0.4908), shut = Vector3.new(0.4137, -0.0648, 0.1503) },
		Fold3Tip = { parent = "Fold3", pivot = Vector3.new(-0.9718, 1.199, -0.5101), centre = Vector3.new(-0.9762, 1.2517, -0.5204), shut = Vector3.new(0.3301, -0.0505, 0.0961) },
		Fold4 = { parent = "Head", pivot = Vector3.new(-0.9622, 2.2613, 0.2735), centre = Vector3.new(-0.9967, 1.85, 0.0383), shut = Vector3.new(0.0322, -0.0127, 0.0005) },
		Fold4Hem = { parent = "Fold4Tip", pivot = Vector3.new(-0.9478, 0.8966, 0.3476), centre = Vector3.new(-0.824, 0.9314, 0.2401), shut = Vector3.new(0.4776, -0.0584, -0.3056) },
		Fold4Tip = { parent = "Fold4", pivot = Vector3.new(-0.8549, 1.2958, 0.294), centre = Vector3.new(-0.8759, 1.3777, 0.2588), shut = Vector3.new(0.2565, -0.047, -0.1891) },
		Fold5 = { parent = "Head", pivot = Vector3.new(-0.424, 2.2562, 0.6928), centre = Vector3.new(-0.4311, 1.9472, 0.4558), shut = Vector3.new(0.0048, -0.013, -0.0054) },
		Fold5Hem = { parent = "Fold5Tip", pivot = Vector3.new(-0.4814, 0.9044, 0.7161), centre = Vector3.new(-0.3598, 0.9503, 0.6302), shut = Vector3.new(0.2178, -0.0598, -0.4543) },
		Fold5Tip = { parent = "Fold5", pivot = Vector3.new(-0.4478, 1.3205, 0.625), centre = Vector3.new(-0.4318, 1.3861, 0.6366), shut = Vector3.new(0.1518, -0.0475, -0.3148) },
		Fold6 = { parent = "Head", pivot = Vector3.new(0.2864, 2.2565, 0.6997), centre = Vector3.new(0.3297, 1.9613, 0.4071), shut = Vector3.new(-0.005, -0.0129, 0.0043) },
		Fold6Hem = { parent = "Fold6Tip", pivot = Vector3.new(0.3839, 0.9027, 0.7227), centre = Vector3.new(0.3043, 0.9524, 0.6144), shut = Vector3.new(-0.2195, -0.0598, -0.4378) },
		Fold6Tip = { parent = "Fold6", pivot = Vector3.new(0.3652, 1.3091, 0.6721), centre = Vector3.new(0.336, 1.3627, 0.6297), shut = Vector3.new(-0.148, -0.0478, -0.3268) },
		Fold7 = { parent = "Head", pivot = Vector3.new(0.8663, 2.2549, 0.2618), centre = Vector3.new(0.8532, 1.8361, 0.0324), shut = Vector3.new(-0.0104, -0.013, 0.0115) },]=] },
	{ 50, 7, [=[
		Fold7Tip = { parent = "Fold7", pivot = Vector3.new(0.7536, 1.289, 0.2932), centre = Vector3.new(0.8129, 1.3514, 0.2768), shut = Vector3.new(-0.3294, -0.0459, -0.2303) },
		Fold8 = { parent = "Head", pivot = Vector3.new(0.9334, 2.256, -0.4263), centre = Vector3.new(0.9775, 1.6915, -0.6837), shut = Vector3.new(-0.0222, -0.0129, 0.0152) },
		Fold8Hem = { parent = "Fold8Tip", pivot = Vector3.new(0.8668, 0.8631, -0.5092), centre = Vector3.new(0.7964, 0.8796, -0.4573), shut = Vector3.new(-0.4408, -0.0621, 0.1301) },
		Fold8Tip = { parent = "Fold8", pivot = Vector3.new(1.1926, 1.1609, -0.5652), centre = Vector3.new(0.913, 1.2273, -0.4986), shut = Vector3.new(-0.3358, -0.0537, 0.1015) },
		Fold9 = { parent = "Head", pivot = Vector3.new(0.6774, 1.5099, -1.1365), centre = Vector3.new(0.7551, 1.5159, -1.2282), shut = Vector3.new(-0.008, -0.0364, 0.0238) },
		Fold9Hem = { parent = "Fold9Tip", pivot = Vector3.new(0.5465, 0.6496, -0.977), centre = Vector3.new(0.5502, 0.694, -1.0007), shut = Vector3.new(-0.3055, -0.1588, 0.4088) },
		Fold9Tip = { parent = "Fold9", pivot = Vector3.new(0.7257, 0.9507, -1.1925), centre = Vector3.new(0.6657, 1.0294, -1.0441), shut = Vector3.new(-0.2726, -0.1081, 0.3195) },]=] },
	{ 75, 1, [=[
		Head = { parent = "Crown", pivot = Vector3.new(-0.0545, 2.5891, -0.4759), centre = Vector3.new(-0.0929, 1.9921, -1.0079) },]=] },
	{ 79, 2, [=[
		Light4 = { parent = "Eye4", pivot = Vector3.new(-0.4618, 1.4567, -1.4911), centre = Vector3.new(-0.447, 1.4659, -1.4771), light = 4, rise = Vector3.new(-0.0152, -0.0086, -0.0137) },
		Light5 = { parent = "Eye5", pivot = Vector3.new(0.1861, 1.2871, -1.519), centre = Vector3.new(0.1753, 1.2949, -1.5082), light = 5, rise = Vector3.new(0.0102, -0.0083, -0.0108) },]=] },
} })
table.insert(CHANGES, { path = 'ReplicatedStorage.CreatureData', places = {
	{ [=[
	remains: number?, -- seconds a dead one lies there longer than the others]=], [=[
	remains: number?, -- seconds a dead one lies there longer than the others
	fades: number?, -- seconds it takes to go at the end of that (none: 1.2)]=] },
	{ [=[
			Embrace = { kind = "heavy", damage = 20, poise = 45, knockback = 30, reach = { 4, 10 }, rest = { 1.2, 2 }, aside = math.rad(18), armor = true },]=], [=[
			Embrace = { kind = "heavy", damage = 20, poise = 45, knockback = 30, reach = { 5, 9 }, rest = { 1.2, 2 }, aside = math.rad(18), armor = true },]=] },
	{ [=[
		root = Vector3.new(24, 14, 5), float = 3.5, height = 20.5, rooted = true, sleepers = true, remains = 14, room = 42, wide = 26,]=], [=[
		root = Vector3.new(24, 14, 5), float = 3.5, height = 20.5, rooted = true, sleepers = true, remains = 14, fades = 6, room = 42, wide = 26,]=] },
} })
table.insert(CHANGES, { path = 'ReplicatedStorage.CreaturePoses', places = {
	{ [=[
type Hunted = { mode: string, fighting: boolean, look: Vector3?, walk: Vector3, turn: number, move: string?, frame: number?, hurt: boolean, dying: boolean, born: number? }]=], [=[
type Hunted = { mode: string, fighting: boolean, look: Vector3?, walk: Vector3, turn: number, move: string?, frame: number?, near: number?, hurt: boolean, dying: boolean, born: number? }]=] },
	{ [=[
			own.struckAt, own.move, own.frame, own.stamped = at, model:GetAttribute("Move"), 0, false]=], [=[
			own.struckAt, own.move, own.frame, own.stamped = at, model:GetAttribute("Move"), 0, false
			own.near = model:GetAttribute("Near")]=] },
	{ [=[
			walk = walk, turn = turn, move = own.move, frame = own.frame, hurt = own.hurt > 0 or mode == "stunned", dying = dying, born = if mode == "birth" then since else nil,]=], [=[
			walk = walk, turn = turn, move = own.move, frame = own.frame, near = own.near, hurt = own.hurt > 0 or mode == "stunned", dying = dying, born = if mode == "birth" then since else nil,]=] },
	{ [=[
	return (KEEPER.update(state, dt, { root = origin, look = h.look, up = h.fighting, move = h.move, frame = h.frame, hurt = h.hurt }))]=], [=[
	return (KEEPER.update(state, dt, { root = origin, look = h.look, up = h.fighting, move = h.move, frame = h.frame, near = h.near, hurt = h.hurt }))]=] },
} })
table.insert(CHANGES, { path = 'ReplicatedStorage.KeeperCrawl', was = 36799330, now = 611929514, lines = {
	{ 19, 0, [=[
	near: number?, -- studs to whom the attack is meant for, as it began: the arms reach them, the head stops before them]=] },
	{ 70, 0, [=[
	Face = { Vector3.new(0.65, -1.2, -2.15), Vector3.new(-0.65, -1.2, -2.15) }, -- the front ends of its shut shell, from the joint of the head
	Gap = 2.2, GapEase = 0.35, HoldBack = 5.8, -- studs its head stays before the middle of whoever it strikes; how softly it is stopped; the most all of it is held back for that
	GapQuick = 11, -- how fast it is let go again
	Curl = { Neck = 57, Crown = -20, Head = -83 }, CurlQuick = 20, -- degrees; how fast
	Aside = { Head = 1, Crown = 0.4 }, -- shares of the attack's `aside`]=] },
	{ 74, 2, [=[
-- where (the last one is there 6 x CFG.Whip frames later); aside: degrees the head turns out of the way of its own arm as it strikes; curls: its neck arches back and its head bows (CFG.Curl) instead of thrusting forward, so that it stands over somebody; gap: instead of CFG.Gap; comes: studs it slides closer than it would, until the gap is that; body: frame, drawn back (above 0) or thrown forward (below), wound up to the side, raised.
type Move = { frames: number, hit: { number }, next: number, arm: number, turn: number, strike: number, aside: number?, curls: boolean?, gap: number?, comes: number?, keys: { any }, body: { { number } } }]=] },
	{ 78, 1, [=[
		frames = 128, hit = { 64, 76 }, next = 88, arm = 1, turn = -1, strike = 46, aside = 16,]=] },
	{ 88, 3, [=[
		frames = 162, hit = { 84, 102 }, next = 126, arm = 0, turn = 0, strike = 64, curls = true, gap = 0.7, comes = 1,
		keys = { { at = 0 }, { at = 14, to = "Fold" }, { at = 34, to = "Wings" }, { at = 64, to = "High" }, { at = 72, to = "Open" }, { at = 80, to = "Clasp" }, { at = 88, to = "Close" }, { at = 100, to = "Tight" }, { at = 110, to = "Clasp" }, { at = 124, to = "Spent" }, { at = 150 } },
		body = { { 0, 0, 0, 0 }, { 14, -0.12, 0, -0.5 }, { 38, 0.9, 0, 0.8 }, { 62, 1.2, 0, 1.2 }, { 77, -0.9, 0, 0 }, { 87, -1.2, 0, -0.7 }, { 108, -1.1, 0, -0.7 }, { 122, -0.6, 0, -0.3 }, { 136, -0.15, 0, 0 }, { 150, 0, 0, 0 } },]=] },
	{ 113, 2, [=[
	Clasp = FLOW.shape({ { 0.85, 0, -0.5 }, { 0.6, 0, -0.8 }, { 0.5, -0.1, -0.85 }, { 0.42, -0.15, -0.9 }, { 0.38, -0.15, -0.93 }, { 0.35, -0.1, -0.95 }, { 0.3, -0.1, -0.95 } }),
	Close = FLOW.shape({ { 0.85, -0.15, -0.55 }, { 0.5, -0.2, -0.85 }, { 0.35, -0.24, -0.93 }, { 0.1, -0.2, -1 }, { -0.12, -0.1, -1 }, { -0.9, 0, -0.45 }, { -1, 0, 0 } }),
	Tight = FLOW.shape({ { 0.85, -0.15, -0.55 }, { 0.5, -0.2, -0.85 }, { 0.34, -0.24, -0.93 }, { 0.08, -0.2, -1 }, { -0.3, -0.1, -1 }, { -1, 0, -0.15 }, { -1, 0, 0.1 } }),]=] },
	{ 437, 0, [=[
	local after = if move then 1 - MM.between(frame, move.next, move.next + 20) else 0
	local struck = soft(state, "struck", if move then MM.between(frame, 0.4 * move.strike, 0.8 * move.strike) * after else 0, CFG.GapQuick, dt) -- ready while its head is still far back
	local turns = soft(state, "turns", if move and move.aside then move.aside * MM.between(frame, move.strike, move.hit[1]) * after else 0, CFG.GapQuick, dt)
	local curls = soft(state, "curls", if move and move.curls then MM.between(frame, move.strike, move.hit[1]) * (1 - MM.between(frame, move.hit[2] + 6, move.next + 14)) else 0, CFG.CurlQuick, dt)
	local comes = soft(state, "comes", if move then move.comes or 0 else 0, CFG.GapQuick, dt)
	local gap = soft(state, "gap", if move then move.gap or CFG.Gap else CFG.Gap, CFG.GapQuick, dt)]=] },
	{ 445, 0, [=[
		local curl = (CFG.Curl :: any)[name]
		if curl then lean += (curl - lean) * curls end]=] },
	{ 448, 0, [=[
		if (CFG.Aside :: any)[name] then tall = CFrame.Angles(0, rad(turns * (CFG.Aside :: any)[name]), 0) * tall end]=] },
	{ 456, 0, [=[
	end
	if struck > 0.001 and input.near then -- all of it is held back as far as its head would come too near; the arms are long enough
		local ahead = -math.min((world.Head * CFG.Face[1]).Z, (world.Head * CFG.Face[2]).Z)
		local slides = comes * math.clamp(-drawn, 0, 1)
		local over = ahead + slides - (input.near - gap)
		local held = (math.min(CFG.GapEase * math.log(1 + math.exp(math.min(over / CFG.GapEase, 40))), CFG.HoldBack) - slides) * struck * raise
		pose.Trunk += Vector3.new(0, 0, held)
		for name, at in world do world[name] = at + Vector3.new(0, 0, held) end]=] },
} })
table.insert(CHANGES, { path = 'ReplicatedStorage.CradleView', was = 1418677427, now = 1325295520, lines = {
	{ 18, 1, [=[
	Sleepers = { Hz = { [0] = 5, 8, 12, 15 }, Far = 60, Goes = 0.45 }, -- times a second those who only breathe are moved, studs from which on they are not, and the share of her fading in which one of them goes: one after another]=] },
	{ 59, 0, [=[
	local goes = math.random() * (1 - CFG.Sleepers.Goes)]=] },
	{ 60, 1, [=[
		if inst:IsA("BasePart") or inst:IsA("Decal") then table.insert(view.looks, { inst = inst, clear = inst.Transparency, from = goes }) end]=] },
	{ 157, 1, [=[
		for _, look in view.looks do
			local gone = math.clamp((input.fade - look.from) / CFG.Sleepers.Goes, 0, 1)
			look.inst.Transparency = look.clear + (1 - look.clear) * gone * gone * (3 - 2 * gone)
		end]=] },
} })
table.insert(CHANGES, { path = 'ServerScriptService.CreatureStrikes', places = {
	{ [=[
-- char's attribute Near: which row of CreatureReach counts: studs to whom it strikes, as the parts of some reach out to there, or how far a feeler of the Cradle turns.]=], [=[
-- char's attribute Near: where between the rows of CreatureReach it strikes: studs to whom it strikes, as the parts of some reach out to there, or how far a feeler of the Cradle turns.]=] },
	{ [=[
		end
	end]=], [=[
		end
		table.sort(rows[id], function(a, b) return a.near < b.near end)
	end]=] },
	{ [=[
			local best, least = nil, math.huge
			for _, row in rows[id] do
				local off = math.abs(row.near - near)
				if off < least then best, least = row, off end]=], [=[
			local list, i = rows[id], frame - table_[id].hit[1] + 1
			local over = 1
			while over < #list and list[over].near < near do over += 1 end
			local high, low = list[over], list[math.max(over - 1, 1)]
			local a, b = low.at[i], high.at[i]
			if not (a and b) or high == low then return b end
			local share = math.clamp((near - low.near) / (high.near - low.near), 0, 1)
			if share == 0 then return a elseif share == 1 then return b end
			local lines: { Line } = table.create(#b)
			for n, line in b do -- between two rows its parts are between them too
				lines[n] = table.create(#line)
				for k, point in line do lines[n][k] = a[n][k]:Lerp(point, share) end]=] },
	{ [=[
			return best and best.at[frame - table_[id].hit[1] + 1]]=], [=[
			return lines]=] },
} })
table.insert(CHANGES, { path = 'ServerScriptService.CreatureReach', was = 1855386451, now = 2146813844, keeper = {
{ "Embrace", 84, 102, 126, 162, { { 5, "p(39)qw(35)(-28)(-30)(32)(-40)(-38)(30)(-50)(-46)(30)(-55)(-51)(30)(-56),P(38)qW(35)(-29)(30)(31)(-41)(38)(29)(-50)(45)(29)(-54)(51)(30)(-56),(-51)(30)(-56)(-51)(30)(-56);1aaAaaBbbCcbDdcDde,1aaababbaccbddddde,DdeDde;1aa1aaAbaBbbDccDcc,aaaaaaabbcbbdbcedc,DccDcc;1aaAaaAaaBbbCbbDbc,1aa1aaaaababcbbdbc,DbcDbc;1aa1aaAaaCaaCabDbb,2aaaabaabbacbbcbc,DbbDbb;3AaaAaaBaaCaaDab,1a2a1aaab1ac1adaa,DabDab;2a3A1aA1aC1aC1a,2a2aa2baacaad1b,C1aC1a;5aA2B1aD1aD1a,8aa2c1ad2,D1aD1a;2a5aA2C2E2,2a3a2b1acA1d1a,E2E2;9A2CAAE2,5a4A1c1Ae1A,E2E2;6A2A1aB1ADAB,8aa2bAAdAB,~Q(50)~AB;5a4A1AAABAC,12b1AcAC,4AC;9A2A2BAB,9a4AaAB,5B;12A1A2A,12a2a1A,4AA;15A1A,15a1A,5A;8a3A5,2a6a2a3AA,6;9A5A1A,13AA3,2a2A;2a11A1A1,5a9a2,6;12AA4,12a4A,6;" }, { 6, "18,18,6;18,18,6;18,18,6;18,18,6;18,14A3,6;18,18,6;18,18,6;18,18,6;8A9,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;" }, { 7, "18,5A12,6;18,18,6;18,18,6;18,18,6;18,17A,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;18,18,6;8A9,18,6;18,18,6;18,18,6;18,18,6;" }, { 8, "18,18,6;18,18,6;18,18,6;18,11A6,6;18,18,6;18,18,6;18,17A,6;18,18,6;2A15,18,6;18,18,6;11A6,8A9,6;18,18,6;18,18,6;18,17A,6;18,18,6;18,2A11A3,6;8A9,2A15,2A3;2A15,5A12,2A3;2A15,5A12,2A2A;" }, { 9, "2A2A5A2A3,2A5A2A6,6;2A5A8A,5A8A2A,2A2A;2A15,5A2A2A2A3,6;2A8A6,2A2A2A5A3,6;2A8A2A3,2A2A2A2A6,6;5A2A2A5A,8A2A2A3,2A2A;2A5A2A6,2A2A2A2A2A3,6;2A2A2A2A2A3,2A2A2A2A2A3,6;5A5A2A3,2A5A2A2A2A,6;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2A;2A2A2A2A2A2A,2A2A5A2A2A,2A2A;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2A;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2A;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2A;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2A;2A2A2A2A2A2A,2A2A2A2A2A2A,2A2B;2A2A2A2A2B2A,2A2A2A2A2A2A,2A2A;2A2A2B2B2A2A,2B2A2A2A2A2B,2A2A;2A2A2B2B2A2B,2B2A2A2A2B2A,2A2A;" }, { 10, "2D2D2E2D2D2E,2D2D2D2D2D2E,2E2E;2D2D2D2D2E2D,2E2D2D2E2D2D,2D2D;2D2D2E2E2E2E,2E2D2D2D2D2E,2E2E;2D2E2E2D2E2E,2D2D2D2D2D2E,2E2E;2D2E2E2D2D2E,2D2E2D2D2E2E,2E2E;2E2E2D2D2E2D,2E2E2E2E2E2E,2D2D;2E2E2E2E2E2E,2E2E2D2E2E2E,2E2E;2E2E2E2E2E2F,2E2E2E2E2E2F,2F2F;2F2E2F2E2E2F,2F2F2E2F2F2F,2F2F;2F2E2F2E2E2F,2F2F2E2F2F2F,2F2F;2F2E2F2E2E2F,2F2F2F2F2F2F,2F2F;2F2F2F2F2E2F,2F2F2F2F2F2F,2F2F;2F2F2F2F2F2F,2F2F2F2F2F2F,2F2F;2F2F2F2F2F2F,2F2F2F2F2F2F,2F2F;2F2F2F2G2F2F,2F2F2F2F2G2G,2F2F;2F2G2F2G2G2G,2F2F2F2F2F2F,2F2F;2F2G2F2G2F2F,2F2F2G2F2F2G,2F2F;2F2G2F2F2F2G,2F2F2G2F2G2F,2F2G;2F2G2F2F2G2F,2F2F2G2G2F2G,2F2F;" }, } },
{ "Lash", 64, 76, 88, 128, { { 5, "L(35)CK(30)jG(27)wD(28)(-35)C(33)(-42)C(38)(-45);1b2b2e2hAaj1bja;1aa1c2cAaeAahAaj1;1a2aA1cA1dB1fA~gA;4a2a2bA~cBaeA;4a2aAa2a1AaaA;3A1A2A2Aa1Ab1A;2A1A1A2a1Aa1Aa1B;AA1A1A2A2Ba1Ba1B;2A1A2AA2Aa1Cb1B;1AAA1AA1AA1A2Ba1C;A1AAABAAAAABA1A2C;1AA2AA1AA1AA1BA1B;" }, { 6, "2D2D2C2D2D2D;2D2E2E2D2D2D;2E2E2E2E2E2E;2E2E2E2E2F2E;2F2E2F2E2E2E;2E2F2E2F2E2E;2E2E2E2E2E2E;2D2E2E2E2E2D;2E2D2D2D2E2D;2D2D2D2D2C2D;2C2C2C2C2C2C;2B2B2B2B2C2B;2B2A2A2A2A2A;" }, { 7, "18;18;18;2A15;5A12;2A15;18;18;18;18;18;18;18;" }, { 8, "8A9;18;2A2A12;18;18;18;2A15;2A15;18;18;18;18;18;" }, { 9, "18;11A2A3;18;18;18;18;18;17A;18;18;11A6;18;18;" }, { 10, "2A2A8A3;2A14A;11A6;18;14A3;8A9;11A6;18;8A9;18;5A12;2A15;8A5A2A;" }, } },
{ "Sweep", 66, 82, 94, 134, { { 5, "n(39)Gs(35)d(-28)(30)o(-40)(27)t(-48)Yu(-54)Yu;A1aCabF1cHafHahHah;AaaB1aEabHaeIafIbg;A2BaaDaaGabIadIae;A1aB1aDaaG1aHacIad;1aaBa1D2EaaG1aIab;A1aB1aCa1EaAGa1H1a;3A2C2E1AF1BGaA;4a1B1AD1BFaBG1B;3A2A1AC1BD1CE1C;3a1A1aAB1BDACEAD;9A1BB1CC1C;3a4A1aA2BB1D;aAA3a2a4B1AB;3a1Aa2a1Aa4B;a2a2b1Aba1aaAb1A;2Aa1Aaa1a2b2aa1;" }, { 6, "11A6;14A3;2A15;18;5A12;18;5A12;8A9;18;18;18;18;18;18;18;18;18;" }, { 7, "8A9;2A15;11A6;18;18;18;2A15;18;18;18;18;18;18;18;18;18;18;" }, { 8, "2A11A3;5A12;18;18;18;18;18;18;18;18;18;18;18;18;14A3;18;18;" }, { 9, "5A11A;8A2A5A;5A8A2A;5A12;18;11A6;14A2A;5A12;5A2A9;5A12;18;8A9;2A15;5A5A5A;8A8A;2A2A12;17A;" }, { 10, "2D2C2D2D2D2D;2C2C2C2C2C2C;2C2B2C2C2B2B;2B2B2B2C2C2B;2B2B2B2B2C2B;2B2B2B2B2B2B;2B2B2B2B2B2A;2B2A2B2B2B2B;2B2A2B2B2B2B;2B2B2B2B2B2B;2B2B2B2B2B2B;2B2B2B2B2B2C;2B2C2B2B2C2B;2B2B2C2B2C2B;2C2C2B2C2C2B;2C2C2C2C2C2D;2D2C2D2D2C2C;" }, } },
} })
table.insert(CHANGES, { path = 'StarterPlayer.StarterPlayerScripts.CreatureClient', places = {
	{ [=[
local FADE = 1.2 -- seconds a dead one takes to go, at the end of its Remains]=], [=[
local FADE = 1.2 -- seconds a dead one takes to go, at the end of its Remains (CreatureData: fades)]=] },
	{ [=[
	remains: number, wide: number, prey: Model?, waited: number, died: number?, ground: (at: Vector3, up: number) -> RaycastResult?,]=], [=[
	remains: number, fades: number, wide: number, prey: Model?, waited: number, died: number?, ground: (at: Vector3, up: number) -> RaycastResult?,]=] },
	{ [=[
		MESHES.fade(body.meshes, math.clamp((now - (body.died :: number) - DATA.Service.Remains - body.remains + FADE) / FADE, 0, 1))]=], [=[
		MESHES.fade(body.meshes, math.clamp((now - (body.died :: number) - DATA.Service.Remains - body.remains + body.fades) / body.fades, 0, 1))]=] },
	{ [=[
		state = looks.new((inst:GetAttribute("Seed") or 1) :: number), own = {}, lift = def.float + def.root.Y / 2, height = def.height or 0, remains = def.remains or 0, wide = def.wide or 8,]=], [=[
		state = looks.new((inst:GetAttribute("Seed") or 1) :: number), own = {}, lift = def.float + def.root.Y / 2, height = def.height or 0, remains = def.remains or 0, fades = def.fades or FADE, wide = def.wide or 8,]=] },
	{ [=[
		if dist > VIEW.Far or (dist > math.max(VIEW.Behind, body.wide) and (at - eye.Position):Dot(eye.LookVector) < -body.wide) then continue end]=], [=[
		if dist > VIEW.Far or (body.model:GetAttribute("Mode") ~= "strike" and dist > math.max(VIEW.Behind, body.wide) and (at - eye.Position):Dot(eye.LookVector) < -body.wide) then continue end -- what a blow sends out reaches into view]=], [=[body.model:GetAttribute("Mode") ~= "strike"]=] },
} })

-- 1. work everything out first: nothing is written unless every script is the one expected and comes out right
for _, c in CHANGES do
	local at: any = game
	for part in string.gmatch(c.path, "[^%.]+") do at = if at == game then game:GetService(part) else at:FindFirstChild(part) assert(at, "missing " .. c.path) end
	local text = string.gsub(at.Source, "\r\n", "\n")
	if c.places then -- other installers write in this one too: each place is found by its text, the rest stays as it is
		local done = 0
		for i, p in c.places do
			if string.find(text, p[3] or p[2], 1, true) then done += 1 continue end
			local a, b = string.find(text, p[1], 1, true)
			assert(a and not string.find(text, p[1], b + 1, true), ("%s: place %d is not there, or twice; nothing has been changed"):format(c.path, i))
			text = string.sub(text, 1, a - 1) .. p[2] .. string.sub(text, b + 1)
		end
		if done == #c.places then table.insert(report, "already up to date: " .. c.path) else table.insert(planned, { script = at, source = text, path = c.path }) end
		continue
	end
	local sum = total(text)
	if sum == c.now then table.insert(report, "already up to date: " .. c.path) continue end
	assert(sum == c.was, c.path .. " is not the script this change was made for; nothing has been changed")
	if c.keeper then
		local from = select(2, string.find(text, "\tKeeper = {\n", 1, true))
		local to = string.find(text, "\n\t},\n", from, true)
		text = string.sub(text, 1, from) .. unpack(c.keeper) .. string.sub(text, to)
	else
		local lines, out, next = string.split(text, "\n"), {}, 1
		for _, h in c.lines do
			for i = next, h[1] - 1 do table.insert(out, lines[i]) end
			if h[3] then table.insert(out, h[3]) end
			next = h[1] + h[2]
		end
		for i = next, #lines do table.insert(out, lines[i]) end
		text = table.concat(out, "\n")
	end
	assert(total(text) == c.now, c.path .. " came out wrong (a mistake in this text); nothing has been changed")
	table.insert(planned, { script = at, source = text, path = c.path })
end
if MODE ~= "install" then
	for _, p in planned do table.insert(report, "fits: " .. p.path) end
	return "CHECK ONLY, nothing changed\n" .. table.concat(report, "\n")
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
print(table.concat(report, "\n"))
return table.concat(report, "\n")
