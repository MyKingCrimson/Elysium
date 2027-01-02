-- Flicker recorder, part 3. Play, CLIENT: the table, or where it is now. PART = 1, 2, 3 when it is longer than one answer.
local PART, LONG = 1, 24000
local RS = game:GetService("ReplicatedStorage")
local box = RS:FindFirstChild("FlickerTable")
if RS:GetAttribute("FlickerState") ~= "done" or not box then return "still at " .. tostring(RS:GetAttribute("FlickerPlace")) end
return string.format("part %d of %d\n", PART, math.ceil(#box.Value / LONG)) .. string.sub(box.Value, (PART - 1) * LONG + 1, PART * LONG)
