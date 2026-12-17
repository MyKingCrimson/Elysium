-- Z-fight fix: for every visible coplanar pair in _G.ZV, the smaller part's shared face is pushed
-- out by D studs (the part grows on that side only; nothing else moves). Anchored parts only.
-- _G.ZUNDO restores the old Size and CFrame. Recorded as one undo step.
local D = 0.05
local CH = game:GetService("ChangeHistoryService")
local AX = { Vector3.xAxis, Vector3.yAxis, Vector3.zAxis }
local rec = CH:TryBeginRecording("ZFightFix")
local done, undo, skipped = {}, {}, 0
local function faceOf(p, c)
	-- the face of p whose plane holds the point c (the shared plane)
	local best, bi, bs = math.huge, nil, 1
	for i = 1, 3 do
		local half = p.Size[({ "X", "Y", "Z" })[i]] / 2
		for _, s in ipairs({ 1, -1 }) do
			local n = p.CFrame:VectorToWorldSpace(AX[i] * s)
			local off = math.abs((c - (p.Position + n * half)):Dot(n))
			if off < best then best, bi, bs = off, i, s end
		end
	end
	return bi, bs, best
end
for _, pr in ipairs(_G.ZV or {}) do
	local a, b = pr[1], pr[2]
	local va, vb = a.Size.X * a.Size.Y * a.Size.Z, b.Size.X * b.Size.Y * b.Size.Z
	local p, other = a, b
	if vb < va then p, other = b, a end
	if not p.Anchored then p, other = other, p end
	if not p.Anchored or not p.Parent then skipped += 1; continue end
	local i, s, off = faceOf(p, pr[4])
	if off > 0.1 then skipped += 1; continue end
	local key = p:GetDebugId(0) .. i .. s
	if done[key] then continue end
	done[key] = true
	if not undo[p] then undo[p] = { p.Size, p.CFrame } end
	local grow = AX[i] * D
	p.Size += grow
	p.CFrame *= CFrame.new(AX[i] * s * D / 2)
end
local n = 0
for _ in pairs(undo) do n += 1 end
_G.ZUNDO = function()
	for part, old in pairs(undo) do part.Size = old[1]; part.CFrame = old[2] end
end
if rec then CH:FinishRecording(rec, Enum.FinishRecordingOperation.Commit) end
local txt = string.format("ZFIX faces pushed=%d parts=%d skipped=%d", (function() local k = 0 for _ in pairs(done) do k += 1 end return k end)(), n, skipped)
print(txt)
game:GetService("CoreGui").ZScanGui.L.Text = txt
