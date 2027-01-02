-- The hands of a tester in the strict stand-in. Needs engine.luau, boot.luau. API: start() -> P with ask, click, press, enter, go.
local E = require("./boot")
local P = { E = E }
local w = E.world
local RS = w:GetService("ReplicatedStorage")
P.client, P.server = { side = "client", name = "play" }, { side = "server", name = "play" }
function P.ask(remote, ...) -- a request to the server, with its answer
	local a, out, done = table.pack(...), nil, false
	E.run(function() out = table.pack(pcall(function() return remote:InvokeServer(table.unpack(a, 1, a.n)) end)) done = true end, P.client)
	local t = E.now
	E.play(0.2)
	while not done and E.now - t < 15 do E.step(1 / 30) end
	if not done then return nil, "no answer" end
	return table.unpack(out, 2, out.n)
end
function P.admin(...) return P.ask(RS.AdminRemote, ...) end
function P.click(what) -- a button by its text
	for _, d in E.player.PlayerGui:GetDescendants() do
		if d:IsA("GuiButton") then
			local text = d._.class == "TextButton" and d.Text or ""
			for _, c in d:GetDescendants() do if c._.class == "TextLabel" then text = text .. " " .. c.Text end end
			if d.Name:lower() == what:lower() or text:lower():match("^%s*" .. what:lower() .. "%s*$") then
				E.hear(d, "MouseButton1Click") E.hear(d, "Activated", E.raw("InputObject"), 1)
				return true
			end
		end
	end
	return false
end
function P.press(key, up) -- a key down, or up
	local E_ = E.lib.Enum
	local i = E.raw("InputObject")
	i._.p.KeyCode = if key:match("^Mouse") then E_.KeyCode.None else E_.KeyCode[key]
	i._.p.UserInputType, i._.p.UserInputState = E_.UserInputType.Keyboard, if up then E_.UserInputState.End else E_.UserInputState.Begin
	if key:match("^Mouse") then i._.p.UserInputType = E_.UserInputType[key] end
	P.input(i, up)
end
function P.input(i, up)
	local list, sunk = {}, false
	for name, b in E.binds or {} do for _, k in b.keys do if k == i.KeyCode or k == i.UserInputType then table.insert(list, { name, b }) break end end end
	table.sort(list, function(a, b) return a[2].pr > b[2].pr or a[2].pr == b[2].pr and a[2].n > b[2].n end)
	for _, l in list do -- the highest first, and who sinks it keeps it
		local answer
		E.run(function() answer = l[2].f(l[1], i.UserInputState, i) end, l[2].ctx)
		if answer ~= E.lib.Enum.ContextActionResult.Pass then sunk = true break end
	end
	E.hear(w:GetService("UserInputService"), if up then "InputEnded" else "InputBegan", i, sunk)
end
function P.tap(key) P.press(key) E.play(0.1) P.press(key, true) end
function P.root() local c = E.player.Character return c and c:FindFirstChild("HumanoidRootPart") end
function P.go(v) P.root().CFrame = P.root().CFrame.Rotation + v end
function P.need(m) local out E.run(function() out = E.require(m) end, P.server) return out end
function P.start() -- past the title menu, as a new player
	P.ask(RS:FindFirstChild("ProfileRemote", true), "Create", 1, "Tester Bold", "Human")
	E.play(1)
	print("wake", P.click("wake"))
	E.play(2)
	print("play", P.click("play"))
	E.play(4)
	local cam = w:GetService("Workspace").CurrentCamera
	print("character", P.root() ~= nil, E.player.Character and E.player.Character:GetAttribute("Weapon"), tostring(cam.CameraType))
	if not P.root() then P.ask(RS:FindFirstChild("ProfileRemote", true), "Play", 1) E.play(3) end
	cam.CameraType = E.lib.Enum.CameraType.Custom
	E.run(function() -- a window that is open (for a new Ringbearer the talk in the carriage) takes the keys away: shut it
		local ui = E.require(RS.ElysiumUI)
		for k in table.clone(ui.Overlay) do print("window open:", k) ui.Overlay[k] = nil end
	end, P.client)
end
return P
