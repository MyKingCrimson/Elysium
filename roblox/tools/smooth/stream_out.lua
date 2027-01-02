-- Edit mode, command bar, on the PLAYTEST file. Lets each player's game forget land far behind them
-- (Workspace.StreamOutBehavior: today everything once visited stays loaded until memory runs low).
-- Run it again to switch back. Measure the same ride with both before it goes into the main game.
local A, B = Enum.StreamOutBehavior.Default, Enum.StreamOutBehavior.Opportunistic
workspace.StreamOutBehavior = if workspace.StreamOutBehavior == B then A else B
print("StreamOutBehavior is now", workspace.StreamOutBehavior.Name)
