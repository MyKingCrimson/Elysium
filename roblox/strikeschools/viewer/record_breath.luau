-- Plays one breath through the real BreathFX and prints every frame for breath.js, in record.luau's format.
local M, StrikeFX, BreathFX, DATA, makeDrake, OPT, recorder = ...
local now = 100
M.service("Players").LocalPlayer:SetAttribute("Quality", OPT.quality)
M.service("Lighting").ClockTime = OPT.clock
M.env.workspace.CurrentCamera.CFrame = M.CFrame.lookAt(OPT.eye, OPT.look)
local remote = M.new("RemoteEvent")
remote.Name = "CombatRemote"
remote.OnClientEvent = M.signal()
remote.Parent = M.service("ReplicatedStorage")
StrikeFX.start()
BreathFX.start()
local drake = makeDrake(function() return now end)
local beat = M.service("RunService").Heartbeat
for _ = 1, 9 * 20 do
	now += 1 / 20
	M.set(now)
	beat:fire(1 / 20)
end
local rec = recorder(M)
for f = 0, OPT.frames - 1 do
	now += 1 / OPT.fps
	M.set(now)
	rec.clear()
	if f == math.floor(0.5 * OPT.fps) then drake.breathe(OPT.kind) end
	drake.move()
	beat:fire(1 / OPT.fps)
	assert(#M.errors == 0, tostring(M.errors[1]))
	print(rec.frame(f / OPT.fps, drake.mouth))
end
