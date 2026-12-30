--!strict
-- Purpose: starts the player's side of the Passage service.
-- Dependencies: ReplicatedStorage.Passage.PassageView.
-- Public: none. Put this LocalScript in StarterPlayerScripts, named "PassageClient".

require(game:GetService("ReplicatedStorage"):WaitForChild("Passage"):WaitForChild("PassageView")).start()
