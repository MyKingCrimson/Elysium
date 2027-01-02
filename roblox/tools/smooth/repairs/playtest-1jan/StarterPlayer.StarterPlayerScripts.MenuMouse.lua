--!strict
-- Purpose: frees the mouse while one of the game's windows is open, also when Shift has locked it to the middle.
-- Dependencies: the names of the game's window ScreenGuis (below). Installed as StarterPlayerScripts.MenuMouse.
-- Public: none. Roblox's camera sets the lock anew every frame, so closing the window gives back what was there.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local WINDOWS = {
	"ElysiumMenu", "AdminMenu", "ElysiumInventory", "ElysiumEquipment", "ElysiumSkills", "ElysiumStyles", "ElysiumStable",
	"ElysiumWardrobe", "ElysiumLoot", "CraftMarket", "CraftBook", "CraftForge", "LoreHUD", "LoreMenus",
}
local EVERY = 0.1 -- seconds between two looks

local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
local open, wait = false, 0

local function shown(button: GuiButton): boolean
	if button.AbsoluteSize.X < 2 then
		return false
	end
	local at: Instance? = button
	while at and at:IsA("GuiObject") do
		if not at.Visible then
			return false
		end
		at = at.Parent
	end
	return true
end

local function anyOpen(): boolean
	if GuiService.MenuIsOpen or UserInputService:GetFocusedTextBox() then
		return true
	end
	for _, name in WINDOWS do
		local window = gui:FindFirstChild(name)
		if window and window:IsA("ScreenGui") and window.Enabled then
			for _, d in window:GetDescendants() do
				if d:IsA("GuiButton") and shown(d) then
					return true
				end
			end
		end
	end
	return false
end

RunService:BindToRenderStep("MenuMouse", Enum.RenderPriority.Last.Value, function(dt: number)
	wait -= dt
	if wait <= 0 then
		wait = EVERY
		open = anyOpen()
		local player = game:GetService("Players").LocalPlayer
		if (player:GetAttribute("MenuOpen") == true) ~= open then
			player:SetAttribute("MenuOpen", open) -- whoever holds the mouse for looking round takes it back when this ends
		end
	end
	if open and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end)
