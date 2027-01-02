-- One way of swimming after the other on still water, for judging the poses.
local d = Diver.new(0, -1, 0, 0)
local frames, marks, cams = {}, {}, {}
local DT = 1 / 60
local function run(name, sec, input, ex, strain)
	table.insert(marks, string.format('[%d,"%s"]', #frames, name))
	for i = 1, sec * 60 do
		local inp = { x = input[1], y = input[2], z = input[3], strong = input.strong, kick = input.kick and i == 1, down = input.down }
		if input.circle then local a = i / 60 * 1.6 inp.x, inp.z = math.sin(a), -math.cos(a) end
		local env = { surface = ex and ex.surface or 0, level = 0, slope = ex and ex.slope or 0, slopeX = 0, slopeZ = -1, cx = 0, cz = 0, load = ex and ex.load or 0, armour = 0, extra = 0, speed = 1, stone = ex and ex.stone or false }
		d:step(inp, env, DT, strain)
		table.insert(frames, d.body:record())
	end
end
run("tread", 3, { 0, 0, 0 })
run("breaststroke", 3.5, { 0, 0, -1 })
run("crawl", 3.5, { 0, 0, -1, strong = true })
run("duck dive", 1.6, { 0, -1, 0, down = true })
run("under water", 3.5, { 0, -0.1, -0.99 })
run("glide", 1.6, { 0, 0, 0 })
run("burst, strong", 3, { 0, 0, -1, strong = true, kick = true })
run("turning", 4, { 0, 0, -1, circle = true })
run("hanging", 2.5, { 0, 0, 0 })
run("sinking", 2, { 0, 0, 0 }, { load = 1.4 })
run("stone", 2, { 0, 0, 0 }, { stone = true })
run("no air", 2, { 0, 0.7, -0.7 }, nil, 1)
print('{"weapon":null,"fps":60,"frames":[' .. table.concat(frames, ",") .. '],"marks":[' .. table.concat(marks, ",") .. "]}")
