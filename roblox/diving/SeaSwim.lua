--!strict
-- Purpose: the sea's swimming, handed over to Diving.DiveClient; keeps the name and calls SeaClient knows.
-- Dependencies: ReplicatedStorage.Diving.
-- Public: start(), step(dt), isSwimming() -> boolean. Character attribute "SeaSwim" is true while afloat.
return (require :: any)(game:GetService("ReplicatedStorage"):WaitForChild("Diving"):WaitForChild("DiveClient"))
