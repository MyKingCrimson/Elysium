--!strict
-- Purpose: spreads the making of effect parts over frames, nearest first, so that many hurt or healing bodies at once never cost one long frame (client).
-- Dependencies: none. One Heartbeat connection, only while something waits.
-- Public: BuildQueue.add(distance, build) -> cancel(), BuildQueue.idle(build), BuildQueue.waiting() -> number, BuildQueue.config

local RunService = game:GetService("RunService")

local CFG = {
	Most = 2, -- builds a frame, at most
	Seconds = 0.002, -- no further build starts in a frame once this much time is spent; the first one always runs
	OldEnough = 0.75, -- seconds after which the longest waiting goes first, however far away it is
}

type Job = { distance: number, since: number, build: () -> () }

local Queue = { config = CFG }
local jobs: { Job } = {}
local spare: { () -> () } = {} -- work for frames in which nothing waits
local connection: RBXScriptConnection? = nil

local function nextJob(now: number): Job
	local best, oldest = 1, 1
	for index, job in jobs do
		if job.distance < jobs[best].distance then best = index end
		if job.since < jobs[oldest].since then oldest = index end
	end
	return table.remove(jobs, if now - jobs[oldest].since > CFG.OldEnough then oldest else best) :: Job
end

local function step()
	local started = os.clock()
	if #jobs == 0 then
		local build = table.remove(spare)
		if build then
			local ok, problem = pcall(build)
			if not ok then warn("[BuildQueue] " .. tostring(problem)) end
		end
	end
	for _ = 1, CFG.Most do
		if #jobs == 0 then break end
		local ok, problem = pcall(nextJob(started).build)
		if not ok then warn("[BuildQueue] " .. tostring(problem)) end
		if os.clock() - started >= CFG.Seconds then break end
	end
	if #jobs == 0 and #spare == 0 and connection then
		connection:Disconnect()
		connection = nil
	end
end

local function wake()
	if not connection then connection = RunService.Heartbeat:Connect(step) end
end

-- build runs within this frame when there is room, else in one of the next. Call what is returned if it is no longer wanted.
function Queue.add(distance: number, build: () -> ()): () -> ()
	local job: Job = { distance = distance, since = os.clock(), build = build }
	table.insert(jobs, job)
	wake()
	return function()
		local index = table.find(jobs, job)
		if index then table.remove(jobs, index) end
	end
end

-- Small work that is only worth doing while nothing waits (filling a pool ahead of time): one a frame.
function Queue.idle(build: () -> ())
	table.insert(spare, build)
	wake()
end

function Queue.waiting(): number
	return #jobs
end

return Queue
