--!strict
-- Purpose: films the places under the sea: a slow camera, your own character swimming through the picture, the animals' blow in the middle, and how smoothly each place ran.
-- Dependencies: DivePlaces, DivePlace, SwimPose, DiveConfig, ElysiumUI. Client only; the server (DiveService, F2 menu) starts it.
-- Public: start(which, char, root, now, done) ("all" or a letter), running(), step(dt, root) (DiveClient, instead of swimming), pose(dt) -> pose, stop(), results -> { Reading }.

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local Stats = game:GetService("Stats")

local here = script.Parent :: any
local Config = require(here:WaitForChild("DiveConfig")) :: any
local Places = require(here:WaitForChild("DivePlaces")) :: any
local Place = require(here:WaitForChild("DivePlace")) :: any
local Pose = require(here:WaitForChild("SwimPose")) :: any
local UI = require(ReplicatedStorage:WaitForChild("ElysiumUI")) :: any

local Film = {}
local FILM = {
	Order = { "A", "Q", "O", "M", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "N", "P" },
	Settle = 2, Patience = 20, -- seconds a place has to stand before the picture opens; the longest it is waited for
	Fade = 0.5, Name = 3.2, -- seconds
	Lie = 1.36, -- how far the swimmer leans forward from upright (radians)
	Weave = 1.7, Pace = 0.85, Rise = 0.45, -- the way through the picture is no straight line: studs to either side, turns of that (radians a second), studs up and down
	Bend = 0.35, Bank = 0.42, -- the turning (radians a second) that bends the body fully; how far it then rolls (radians)
}

export type Reading = { id: string, name: string, fps: number, slow: number, worst: number, parts: number, memory: number, came: boolean }
Film.results = {} :: { Reading }

type Run = {
	list: { string }, at: number, t: number, waited: number, ready: boolean, loading: boolean, times: { number }, came: boolean,
	cover: Frame, title: TextLabel, gui: ScreenGui, hidden: { ScreenGui }, view: number, kind: Enum.CameraType, root: BasePart, home: CFrame, anchored: boolean, char: Model, lamp: any, arms: { BasePart },
}
local run: Run?
local pose, phase = Pose.new(), 0
local poseInput = { mode = "breast", phase = 0, speed = 6, turn = 0, strain = 0, stone = false }
local ended: (() -> ())? = nil

local function place(r: Run): any
	return Places.ById[r.list[r.at]]
end

local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end

function Film.running(): boolean
	return run ~= nil
end

function Film.stop()
	local r = run
	if not r then
		return
	end
	run = nil
	RunService:UnbindFromRenderStep("DiveFilm")
	Place.script(nil)
	r.gui:Destroy()
	for _, part in r.arms do
		part.LocalTransparencyModifier = 0
	end
	for _, gui in r.hidden do
		gui.Enabled = true
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, true)
	local camera = workspace.CurrentCamera
	camera.CameraType, camera.FieldOfView = r.kind, r.view
	if r.root.Parent then
		r.root.CFrame, r.root.Anchored = r.home, r.anchored
		r.char:SetAttribute("DiveLamp", r.lamp)
	end
	if ended then
		ended()
	end
end

local function report(r: Run)
	local p = place(r)
	local n, sum = #r.times, 0
	for _, t in r.times do
		sum += t
	end
	table.sort(r.times)
	local reading: Reading = {
		id = p.id, name = p.name, came = r.came,
		fps = n / math.max(sum, 1e-3), slow = 1000 * r.times[math.max(1, math.ceil(n * 0.99))], worst = 1000 * r.times[n],
		parts = Place.count(), memory = Stats:GetTotalMemoryUsageMb(),
	}
	table.insert(Film.results, reading)
	print(("[DiveFilm] %s %-22s %5.1f fps   slowest hundredth %5.1f ms   longest %5.1f ms   %d fish   %d MB%s"):format(
		reading.id, reading.name, reading.fps, reading.slow, reading.worst, reading.parts, reading.memory, if r.came then "" else "   ITS MODEL NEVER CAME"))
end

-- The camera, once a frame after every other camera script.
local function shoot(dt: number)
	local r = run
	if not r then
		return
	end
	local p = place(r)
	local f, camera = p.film, workspace.CurrentCamera
	local k = math.clamp(r.t / Places.Film, 0, 1)
	k += (smooth(k) - k) * 0.6 -- it starts and ends softly and drifts evenly between
	camera.CameraType, camera.FieldOfView = Enum.CameraType.Scriptable, f.view
	camera.CFrame = CFrame.lookAt(p.cf * f.from:Lerp(f.to, k), p.cf * f.look)
	if r.ready then
		table.insert(r.times, dt)
	end
	for _, part in r.arms do
		part.LocalTransparencyModifier = 1
	end
	local open = if r.ready then math.clamp(math.min(r.t, Places.Film - r.t) / FILM.Fade, 0, 1) else 0
	r.cover.BackgroundTransparency = open
	r.title.TextTransparency = 1 - open * math.clamp((FILM.Name - r.t) / FILM.Fade, 0, 1)
end

-- Is everything of this place there, with its pictures loaded?
local function waitFor(r: Run, dt: number)
	r.waited += dt
	local model = Place.standing(place(r).id)
	if model and not r.loading then
		r.loading = true
		local of = r.at
		task.spawn(function()
			pcall(ContentProvider.PreloadAsync, ContentProvider, { model })
			if run == r and r.at == of then
				r.came, r.waited = true, 0
			end
		end)
	end
	if r.came and r.waited > FILM.Settle or r.waited > FILM.Patience then
		r.ready, r.t = true, 0
		r.title.Text = place(r).name
	end
end

local function nextPlace(r: Run)
	report(r)
	r.at += 1
	r.t, r.waited, r.ready, r.loading, r.came = 0, 0, false, false, false
	table.clear(r.times)
	if r.at > #r.list then
		print(("[DiveFilm] done: %d places at %.1f o'clock"):format(#r.list, game:GetService("Lighting").ClockTime))
		Film.stop()
	end
end

function Film.step(dt: number, root: BasePart)
	local r = run
	if not r then
		return
	end
	if root ~= r.root then -- a new body: the old one is gone
		Film.stop()
		return
	end
	if r.ready then
		r.t += dt
		if r.t >= Places.Film then
			nextPlace(r)
			if not run then
				return
			end
		end
	else
		waitFor(r, dt)
	end
	local p = place(r)
	Place.script(p.id, r.t)
	local f = p.film
	local way = p.cf:VectorToWorldSpace(f.drift)
	local flat = math.sqrt(way.X * way.X + way.Z * way.Z)
	-- each stroke drives the body on and lets it slide, as in DiveMove; it weaves a little, leans into the bend and points where it goes
	local stroke = Config.Move.Pulse * math.sin(phase * 2 * math.pi - 5.4) / (2 * math.pi * Config.Move.Cycle.under) -- seconds ahead of an even pace
	local a = (r.t - Places.Mid) * FILM.Pace
	local side = Vector3.new(-way.Z, 0, way.X) / math.max(flat, 0.1)
	local speed = math.max(flat, 0.1)
	local slope = FILM.Weave * FILM.Pace * math.cos(a) / speed
	local at = p.cf * (f.swim + f.drift * (r.t - Places.Mid + stroke)) + side * FILM.Weave * math.sin(a) + Vector3.new(0, FILM.Rise * math.sin(a * 1.6), 0)
	local yaw = math.atan2(-way.X, -way.Z) - math.atan(slope)
	local bend = math.clamp(FILM.Weave * FILM.Pace * FILM.Pace * math.sin(a) / (speed * (1 + slope * slope)) / FILM.Bend, -1, 1)
	local rise = math.atan2(way.Y + FILM.Rise * FILM.Pace * 1.6 * math.cos(a * 1.6), speed)
	root.CFrame = CFrame.new(at) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(rise - FILM.Lie, 0, 0) * CFrame.Angles(0, bend * FILM.Bank, 0)
	phase = (phase + Config.Move.Cycle.under * dt) % 1
	poseInput.speed, poseInput.turn = way.Magnitude, bend
end

function Film.pose(dt: number): any
	poseInput.mode, poseInput.phase = "under", phase
	return Pose.update(pose, dt, poseInput)
end

-- done = told when the last place is filmed or the film is broken off
function Film.start(which: string, char: Model, root: BasePart, now: number, done: () -> ())
	Film.stop()
	if not Places.on() then
		warn("DiveFilm: ReplicatedStorage.DivePlaces is not there; run the arranger first")
		done()
		return
	end
	local list = if Places.ById[which] then { which } else table.clone(FILM.Order)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.DisplayOrder, gui.IgnoreGuiInset, gui.ResetOnSpawn = "DiveFilm", 900, true, false
	local cover = Instance.new("Frame")
	cover.Size, cover.BackgroundColor3, cover.BorderSizePixel = UDim2.fromScale(1, 1), Color3.new(0, 0, 0), 0
	cover.Parent = gui
	local title = UI.text("Title", "", { Parent = gui, Position = UDim2.fromScale(0.04, 0.88), Size = UDim2.fromScale(0.6, 0.06), TextXAlignment = Enum.TextXAlignment.Left, TextTransparency = 1 })
	local hidden = {}
	local own = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, one in own:GetChildren() do
		if one:IsA("ScreenGui") and one.Enabled and one.Name ~= "DiveVeil" then
			one.Enabled = false
			table.insert(hidden, one)
		end
	end
	gui.Parent = own
	local arms = {} -- no drawn sword in the picture
	for _, name in { "EquippedWeapon", "OffHandWeapon" } do
		local held = char:FindFirstChild(name)
		for _, part in if held then held:GetDescendants() else {} do
			if part:IsA("BasePart") then
				table.insert(arms, part)
			end
		end
	end
	pcall(StarterGui.SetCoreGuiEnabled, StarterGui, Enum.CoreGuiType.All, false)
	local camera = workspace.CurrentCamera
	run = {
		list = list, at = 1, t = 0, waited = 0, ready = false, loading = false, times = {}, came = false, cover = cover, title = title, gui = gui, hidden = hidden,
		view = camera.FieldOfView, kind = camera.CameraType, root = root, home = root.CFrame, anchored = root.Anchored,
		char = char, lamp = char:GetAttribute("DiveLamp"), arms = arms,
	}
	root.Anchored = true -- on this screen only: for the server the body stays where it was, so no breath, cold or beast touches it
	char:SetAttribute("DiveLamp", now + #list * (Places.Film + FILM.Patience)) -- the diver's lamp burns all through
	ended = done
	table.clear(Film.results)
	RunService:BindToRenderStep("DiveFilm", Enum.RenderPriority.Last.Value, shoot)
end

return Film
