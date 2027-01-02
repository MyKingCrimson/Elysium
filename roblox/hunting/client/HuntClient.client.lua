--!strict
-- Purpose: the hunter's hands: what the server tells goes to HuntView and HuntHud, draw / loose / cut go back. It decides nothing.
-- Dependencies: HuntConfig, HuntRules, HuntView, HuntHud, HuntJuice, SkillEvent and SkillRemote (the skills' remotes), ElysiumUI.
-- Public: none.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Shared = ReplicatedStorage:WaitForChild("Hunting")
local C = require(Shared:WaitForChild("HuntConfig")) :: any
local R = require(Shared:WaitForChild("HuntRules")) :: any
local V = require(Shared:WaitForChild("HuntView")) :: any
local Hud = require(Shared:WaitForChild("HuntHud")) :: any
local J = require(Shared:WaitForChild("HuntJuice")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any
local event = ReplicatedStorage:WaitForChild("SkillEvent") :: RemoteEvent
local ask = ReplicatedStorage:WaitForChild("SkillRemote") :: RemoteFunction
local player = Players.LocalPlayer

local function request(what: string, a: any?): any
	local ok, res = pcall(ask.InvokeServer, ask, "hunt", what, a)
	return ok and res or nil
end
local function now(): number return workspace:GetServerTimeNow() end

---------------------------------------------------------------------------
-- The bow
---------------------------------------------------------------------------
local PRIORITY = 3000 -- above the sword's keys: a click with the bow up is the bow's
local drawn: number? = nil -- server time of the draw
local bowUp: string? = nil
local watched = false -- an animal is looking for you: nobody looses now
local turned: Humanoid? = nil

local function aim(): (Vector2, Vector3?)
	local cam = workspace.CurrentCamera
	local at = UI.InputMode == "mouse" and UserInputService.MouseBehavior == Enum.MouseBehavior.Default and UserInputService:GetMouseLocation() or cam.ViewportSize / 2
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if not head then return at, nil end
	local ray = cam:ViewportPointToRay(at.X, at.Y)
	local far = ray.Origin + ray.Direction * (C.Bow.Range + (cam.CFrame.Position - head.Position).Magnitude)
	-- the animal nearest the line of sight pulls the aim onto its body, as the server will judge it
	local best, bestOff = far, 0.06
	local folder = workspace:FindFirstChild("Creatures")
	for _, m in folder and folder:GetChildren() or {} do
		local p = (m :: Model).PrimaryPart
		if p and not m:GetAttribute("Corpse") then
			local to = p.Position - ray.Origin
			local off = math.acos(math.clamp(to.Unit:Dot(ray.Direction), -1, 1))
			if off < bestOff and (p.Position - head.Position).Magnitude <= C.Bow.Range then best, bestOff = p.Position, off end
		end
	end
	return at, best - head.Position
end
local function windowNow(dir: Vector3?): number? -- how wide the ring is for the animal under the aim
	if not (dir and bowUp) or dir.Magnitude > C.Bow.Range then return nil end
	return R.window(dir.Magnitude, C.Bows[bowUp], 1)
end

local function draw()
	if drawn or not bowUp then return end
	local t = now()
	drawn = t
	J.sound("draw", 1.3, 0.25)
	task.spawn(function() if request("draw", t) ~= true and drawn == t then drawn = nil end end)
end
local function slack()
	if not drawn then return end
	drawn = nil
	task.spawn(request, "slack")
end
local WORD = { clean = { "Clean", "perfect" }, hit = { "Hit", "add" }, miss = { "Wide", "miss" } }
local function loose()
	if not drawn then return end
	local t = now()
	if watched then return slack() end -- eased, not shot
	local early = t - drawn < C.Bow.Period * 0.5
	drawn = nil
	local _, dir = aim()
	local char = player.Character
	local head = char and char:FindFirstChild("Head") :: BasePart?
	if early or not (dir and head) then task.spawn(request, "slack") return end
	J.sound("loose", 1.4, 0.4)
	J.punch(0.2)
	task.spawn(function()
		local res = request("loose", { t, dir.Unit })
		if not res or not res.to then return end -- eased: too early, or its head had just come up
		V.arrow(head.Position, res.to)
		local w = (WORD :: any)[res.word]
		task.wait((res.to - head.Position).Magnitude / C.Bow.Arrow)
		J.word(res.to + Vector3.new(0, 2, 0), w[1], w[2])
		if res.hit then J.sparks(res.to, res.word == "clean" and "perfect" or "good", 10) end
	end)
end

local function bowInput(_, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if UI.anyOverlay() then return Enum.ContextActionResult.Pass end
	local off = input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2
	if state == Enum.UserInputState.Begin then
		if off then slack() else draw() end
	elseif state == Enum.UserInputState.End and not off then loose()
	elseif state == Enum.UserInputState.Cancel then slack() end
	return Enum.ContextActionResult.Sink
end
local function bowChanged()
	local char = player.Character
	local id = char and char:GetAttribute("HuntBow") :: string?
	if id == bowUp then return end
	bowUp, drawn = id, nil
	if id then
		ContextActionService:BindActionAtPriority("HuntBow", bowInput, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonL2)
		Hud.touch("Draw", draw, loose)
	else
		ContextActionService:UnbindAction("HuntBow")
		Hud.touch(nil)
		Hud.ring(nil)
	end
end
-- while you draw you face where you aim
local function face(dir: Vector3?)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart") :: BasePart?
	local want = drawn ~= nil and dir ~= nil and hum ~= nil and root ~= nil
	if turned and (not want or turned ~= hum) then turned.AutoRotate = true turned = nil end
	if not want then return end
	local h, r, d = hum :: Humanoid, root :: BasePart, (dir :: Vector3) * Vector3.new(1, 0, 1)
	if d.Magnitude < 1 then return end
	h.AutoRotate, turned = false, h
	r.CFrame = r.CFrame:Lerp(CFrame.lookAt(r.Position, r.Position + d), 0.25)
end

---------------------------------------------------------------------------
-- The seam
---------------------------------------------------------------------------
local cutting = false
local function cut()
	task.spawn(function()
		local res = request("cut", now())
		if not res then return end
		Hud.cut(res.word, res.i)
		J.sound(res.word == "miss" and "step" or "tick", res.word == "clean" and 1.3 or 0.9, 0.4)
	end)
end
local function cutInput(_, state: Enum.UserInputState): Enum.ContextActionResult
	if state == Enum.UserInputState.Begin then cut() end
	return Enum.ContextActionResult.Sink
end
local function endSeam()
	if not cutting then return end
	cutting = false
	ContextActionService:UnbindAction("HuntCut")
	Hud.touch(nil)
	Hud.seamEnd()
end
local function startSeam(view: any)
	endSeam()
	cutting = true
	Hud.seam(view)
	ContextActionService:BindActionAtPriority("HuntCut", cutInput, false, PRIORITY, Enum.UserInputType.MouseButton1, Enum.KeyCode.E, Enum.KeyCode.ButtonR2, Enum.KeyCode.ButtonX)
	Hud.touch("Cut", cut)
end

---------------------------------------------------------------------------
-- What the server tells
---------------------------------------------------------------------------
local print_ = "paw"
local quarry: Model? = nil
local ENDS = { lost = "It is gone. A fresh trail will show as you walk on.", far = "You left the trail behind.", ground = "The trail ends on hard ground.", other = "Another hunter took it." }
local GONE = { moved = "It saw you move.", close = "Too close.", arrow = "The arrow went wide." }
local told: { [string]: (any) -> () } = {
	Sign = function(d)
		quarry = nil
		V.signs(d)
		if d[1].fresh then Hud.say("It is out of breath. Run!")
		elseif d[2] and d[1].tell then Hud.say("Two trails. Take one, the other goes cold.") end
	end,
	Read = function(d)
		print_ = d.print
		J.sound("ring", d.coat and 1.4 or 1, 0.25)
		if d.coat then J.sound("slam", 1.2, 0.2) end
		Hud.told(d)
		if d.lines then V.lines(d.at, d.lines, print_) else V.clear() end
	end,
	Cold = function(d)
		V.cold(d.i)
		J.sound("step", 0.7, 0.3)
		Hud.say("These prints give out. Back to the sharper line.", "miss")
	end,
	Near = function(d)
		quarry = d.model
		if d.winded then Hud.say("You ran it down. It stands and blows.")
		elseif d.new then Hud.say("Crouch in the high grass. Move while it feeds, stand still when it looks up.") end
	end,
	Watch = function(d)
		watched = d.on
		if not d.on and drawn and d.draw then drawn = d.draw end -- the ring starts anew
		V.hush(d.on)
	end,
	Gone = function(d)
		J.sound("slam", 1.5, 0.25)
		Hud.say((GONE[d.why] or "It heard you.") .. (d.prey and (d.new and " One quick arrow, or follow it." or "") or " It is coming for you."), "miss")
	end,
	End = function(d)
		quarry = nil
		V.clear()
		if d and ENDS[d.why] then Hud.say(ENDS[d.why]) end
		Hud.gone()
	end,
	Lowered = function() end,
	Slack = function() drawn = nil end,
	Arrow = function(d) V.arrow(d[1], d[2]) end,
	Count = Hud.count,
	Book = Hud.setBook,
	Open = Hud.openBook,
}
event.OnClientEvent:Connect(function(kind: string, a: any, b: any, c: any)
	if kind == "Hunt" then
		local fn = told[a]
		if fn then fn(b) end
	elseif kind == "SkinStart" and c then startSeam(c)
	elseif kind == "SkinEnd" or kind == "SkinDone" then endSeam() end
end)
Hud.onSwap = function() Hud.setBook(request("swap")) end
UserInputService.InputBegan:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.Escape or input.KeyCode == Enum.KeyCode.ButtonB then Hud.closeBook() end
end)

---------------------------------------------------------------------------
-- Bows on everybody near, moods on animals near: looked at ten times a second, drawn each frame
---------------------------------------------------------------------------
local look = 0
RunService.RenderStepped:Connect(function(dt)
	look -= dt
	if look <= 0 then
		look = 0.1
		bowChanged()
		local eye = workspace.CurrentCamera.CFrame.Position
		for _, p in Players:GetPlayers() do
			local char = p.Character
			local root = char and char.PrimaryPart
			if char and root then
				local near = (root.Position - eye).Magnitude < C.View.Range
				V.bow(char, near and char:GetAttribute("HuntBow") or nil, char:GetAttribute("HuntDraw"))
			end
		end
		local folder = workspace:FindFirstChild("Creatures")
		for _, m in folder and folder:GetChildren() or {} do
			local root = (m :: Model).PrimaryPart
			if root then V.mood(m, Hud.green and (bowUp ~= nil or m == quarry) and (root.Position - eye).Magnitude < 110) end
		end
	end
	local at, dir
	if bowUp then
		at, dir = aim()
		Hud.ring(not watched and not UI.anyOverlay() and { at = at, held = drawn and now() - drawn or nil, window = windowNow(dir) } or nil)
	end
	face(dir)
	V.step(dt)
	Hud.step()
end)
