--!strict
-- Purpose: one listener for everything that streams in. Land arrives thousands of pieces in one frame; seven scripts each answered every piece in that same frame, which was felt as a hitch.
-- Dependencies: none (client only; required by the scripts that want to know what arrived).
-- Public: Arrivals.now(class, fn) at once, for one exact class (Sound, Trail); Arrivals.parts(order, root, fn) every BasePart under root, spread over frames, lowest order first. Both return an object with Disconnect.
-- fn is never called for a piece that has already left again. Pieces that stood there before are the caller's to walk through.
local RunService = game:GetService("RunService")

local CONFIG = {
	Slice = 0.0015, -- seconds per frame
	Hurry = 0.004, -- the same while more than Crowd pieces wait (start of the game, a teleport)
	Crowd = 12000,
}
type Sub = { order: number, root: Instance, fn: (any) -> () }
export type Link = { Disconnect: (any) -> () }

local Arrivals = {}
local atOnce: { [string]: { (any) -> () } } = {}
local subs: { Sub } = {}
local queue: { Instance }, head = {}, 1

function Arrivals.now(class: string, fn: (any) -> ()): Link
	local list = atOnce[class] or {}
	atOnce[class] = list
	table.insert(list, fn)
	return { Disconnect = function()
		local i = table.find(list, fn)
		if i then table.remove(list, i) end
	end }
end

function Arrivals.parts(order: number, root: Instance, fn: (any) -> ()): Link
	local sub: Sub = { order = order, root = root, fn = fn }
	table.insert(subs, sub)
	table.sort(subs, function(a, b) return a.order < b.order end)
	return { Disconnect = function()
		local i = table.find(subs, sub)
		if i then table.remove(subs, i) end
	end }
end

function Arrivals.waiting(): number
	return #queue - head + 1
end

local function tell(d: Instance)
	for _, s in table.clone(subs) do
		if s.root == workspace or d:IsDescendantOf(s.root) then
			local ok, err = pcall(s.fn, d) -- one faulty listener must not stop the others
			if not ok then warn("[Arrivals] " .. tostring(err)) end
		end
	end
end

workspace.DescendantAdded:Connect(function(d: Instance)
	local list = atOnce[d.ClassName]
	if list then
		for _, fn in list do fn(d) end
	elseif d:IsA("BasePart") then
		table.insert(queue, d)
	end
end)

RunService.Heartbeat:Connect(function()
	local left = #queue - head + 1
	if left <= 0 then return end
	local stop = os.clock() + (if left > CONFIG.Crowd then CONFIG.Hurry else CONFIG.Slice)
	repeat
		for _ = 1, 10 do
			local d = queue[head]
			if not d then break end
			head += 1
			if d:IsDescendantOf(workspace) then tell(d) end
		end
	until head > #queue or os.clock() > stop
	if head > #queue then
		table.clear(queue)
		head = 1
	elseif head > 5000 then -- what is done is let go, or it stays in memory
		table.move(queue, head, #queue, 1)
		for i = #queue, #queue - head + 2, -1 do queue[i] = nil end
		head = 1
	end
end)

return Arrivals
