"""Known good and bad scripts for code_check.py. Usage: python3 check_test.py"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from code_check import File, check
CASES = [
 ('scan inline', 'RunService.Heartbeat:Connect(function(dt)\n for _, d in workspace:GetDescendants() do d.Name = "x" end\nend)', {'frame-scan', 'world-scan'}),
 ('make through a call', 'local function b() return Instance.new("Part") end\nlocal function a() b() end\nRunService.RenderStepped:Connect(a)', {'frame-create'}),
 ('bound step', 'local function s() remote:FireServer(1) end\nRunService:BindToRenderStep("X", 200, s)', {'frame-remote'}),
 ('paced by return', 'local acc = 0\nRunService.Heartbeat:Connect(function(dt)\n acc += dt\n if acc < 0.5 then return end\n acc = 0\n local p = Instance.new("Part")\nend)', set()),
 ('paced by if', 'local acc = 0\nlocal function r() return CollectionService:GetTagged("A") end\nRunService.Heartbeat:Connect(function(dt)\n acc += dt\n if acc >= 1 then acc = 0 r() end\nend)', set()),
 ('only what is missing', 'local function mk() return Instance.new("Part") end\nRunService.Heartbeat:Connect(function(dt)\n local p = pool[1] or mk()\nend)', set()),
 ('if as a value', 'RunService.Heartbeat:Connect(function(dt)\n local a = if x then 1 else 2\n local p = Instance.new("Part")\nend)', {'frame-create'}),
 ('word in a comment', '-- RunService.Heartbeat:Connect(function() workspace:GetDescendants() end)\nlocal s = "wait(1)"', set()),
 ('accepted', 'RunService.Heartbeat:Connect(function(dt)\n -- smooth: ok one part, test only\n local p = Instance.new("Part")\nend)', set()),
 ('old wait', 'wait(1)\ntask.wait(1)\nx:wait()', {'old-wait'}),
 ('listener', 'workspace.DescendantAdded:Connect(f)', {'world-listen'}),
 ('one edge', 'l.Enabled = d < 90', {'edge'}),
 ('spread scan', 'for i, d in workspace:GetDescendants() do\n if i % 2000 == 0 then task.wait() end\nend', set()),
]
bad = 0
for name, src, want in CASES:
    got = {r[1] for r in check(File('x.lua', src))}
    if got != want: bad += 1; print('WRONG', name, 'wanted', want, 'got', got)
print(f'{len(CASES) - bad} of {len(CASES)} right'); sys.exit(1 if bad else 0)
