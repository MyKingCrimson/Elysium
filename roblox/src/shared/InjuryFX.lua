--!strict
-- Purpose: shows injuries on bodies while they last (bruises, cuts, skull cracks) and closes them in view when they heal, however they heal (client).
-- Dependencies: BuildQueue, LimbData (regions, condition), SpellFX (hold, mend), characters tagged "LimbTracked" with Limb_<Region> / LimbBroken_<Region> attributes (LimbService).
-- Public: InjuryFX.start(), InjuryFX.stop(), InjuryFX.stats() -> { characters, near }, InjuryFX.config

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local LimbData = (require :: any)(ReplicatedStorage:WaitForChild("LimbData"))
local BuildQueue = require(ReplicatedStorage:WaitForChild("BuildQueue"))
local SpellFX = require(ReplicatedStorage:WaitForChild("SpellFX"))
local SpellData = require(ReplicatedStorage:WaitForChild("SpellData"))

local CFG = {
	Tag = "LimbTracked",
	Range = 70, -- studs from the camera within which injuries are drawn
	CheckEvery = 1, -- seconds between range checks
	MaxCharacters = { [0] = 3, 6, 10, 14 }, -- nearest characters that show injuries, by quality level
	-- which looks a region wears, by what made the injury (LimbHurt_<Region>: cut, pierce, blunt) and its state
	-- (1 bruised, 2 wounded, 3 broken). Looks are SpellFX numbers: 1 bruise, 2 slash, 3 broken, 4 stab, 5 battering.
	Looks = {
		cut = { { 1 }, { 2 }, { 2, 1 } },
		pierce = { { 1 }, { 4 }, { 4, 1 } },
		blunt = { { 1 }, { 5 }, { 5 } },
		claw = { { 1 }, { 2 }, { 2, 1 } },
		bite = { { 1 }, { 4 }, { 4, 1 } },
	},
	-- wet wounds: SeaSwim (true while afloat) and Swim ("under" below the surface) are written by the sea and diving clients
	Swimming = "SeaSwim",
	Depth = "Swim",
	DryAfter = 45, -- seconds out of the water until clothes are dry
	-- a visor swung up or down (FaceCoverServer): what lies on the head is laid anew once it has settled
	FaceCover = "FaceCoverOpen",
	FaceRegions = { "Head", "Eyes" },
	Settle = 0.1, -- seconds
	-- Anatomical looks (Dec 17): a region wears SpellData.Fx.Mend.Anatomy[group]["<cause><tier>"], one look that
	-- covers bare skin, drawn garments and every armour material. false = the numbered Looks above.
	Anatomy = true,
	-- regions whose broken state has a look of its own, worn with nothing else
	OwnBroken = { Head = true, Eyes = true },
	-- regions that regrow whole when a break heals: their marks just go (SpellFX.regrow covers them)
	Regrows = { LeftArm = true, RightArm = true, LeftLeg = true, RightLeg = true },
}

local armourModels: { string } = (require :: any)(ReplicatedStorage:WaitForChild("SpellData")).Fx.Mend.Armour.Models -- rebuilt whenever equipment changes

local TIER: { [string]: number } = { healthy = 0, bruised = 1, wounded = 2, broken = 3 }

type Body = {
	character: Model,
	near: boolean,
	distance: number, -- studs from the camera at the last range check
	waiting: { [string]: () -> () }, -- regions whose marks wait for their turn in BuildQueue; call to cancel
	tiers: { [string]: number },
	held: { [string]: { () -> () } },
	looks: { [string]: { number | string } }, -- what each region wears now, so it closes as what it was
	seed: { [string]: number }, -- sets one injury apart from the next (SpellFX Vary)
	token: { [string]: number }, -- bumped per region so a late redraw of an older state is dropped
	wet: string?, -- "under", "soaked" or nil, as its marks show it now
	dries: number, -- when it is dry again (os.clock)
	changed: RBXScriptConnection,
	dressed: { RBXScriptConnection },
}

type Spot = { body: Body, distance: number }

local Injury = { config = CFG }

local bodies: { [Model]: Body } = {}
local connections: { RBXScriptConnection } = {}
local started = false
local sinceCheck = 0

local function quality(): number
	local player = game:GetService("Players").LocalPlayer
	local value = player and player:GetAttribute("Quality")
	return if typeof(value) == "number" then math.clamp(math.floor(value), 0, 3) else 3
end

local function tierOf(character: Model, regionId: string): number
	local hp = character:GetAttribute("Limb_" .. regionId)
	if typeof(hp) ~= "number" then return 0 end
	local broken = character:GetAttribute("LimbBroken_" .. regionId) == true
	return TIER[LimbData.condition(hp, broken).id] or 0
end

local function looksOf(character: Model, regionId: string, tier: number): { number | string }
	local kind = character:GetAttribute("LimbHurt_" .. regionId)
	if CFG.Anatomy and tier > 0 then
		local cause = if type(kind) == "string" and (CFG.Looks :: any)[kind] then kind else "cut"
		return { cause .. tostring(tier) }
	end
	if tier == 3 and CFG.OwnBroken[regionId] then return { 3 } end
	local looks = CFG.Looks :: { [string]: { { number } } }
	local byKind = looks[if type(kind) == "string" then kind else "cut"] or looks.cut
	return byKind[tier] or {}
end

local function drop(body: Body, regionId: string)
	local list = body.held[regionId]
	if not list then return end
	for _, take in list do
		take()
	end
	body.held[regionId] = nil
end

local function show(body: Body, regionId: string)
	drop(body, regionId)
	local list: { () -> () } = {}
	local looks = looksOf(body.character, regionId, body.tiers[regionId] or 0)
	body.looks[regionId] = looks
	for _, look in looks do
		local take = SpellFX.hold(body.character, regionId, look, body.seed[regionId])
		if take then table.insert(list, take) end
	end
	if #list > 0 then body.held[regionId] = list end
end

local function unwait(body: Body, regionId: string)
	local cancel = body.waiting[regionId]
	if cancel then cancel() end
	body.waiting[regionId] = nil
end

-- For many regions at once: each is built when there is time for it. What is worn now stays until then.
local function showSoon(body: Body, regionId: string)
	unwait(body, regionId)
	if (body.tiers[regionId] or 0) == 0 and not body.held[regionId] then return end
	body.waiting[regionId] = BuildQueue.add(body.distance, function()
		body.waiting[regionId] = nil
		if bodies[body.character] == body and body.near then show(body, regionId) end
	end)
end

-- Lays what these regions wear anew on what is worn there now.
local function relay(body: Body, regions: { string })
	if bodies[body.character] ~= body or not body.near then return end
	for _, regionId in regions do
		showSoon(body, regionId)
	end
end

-- Marks of a body that went under, came out or dried are made anew, a few a frame.
local function wetness(body: Body)
	local character, now = body.character, os.clock()
	local state: string? = nil
	if character:GetAttribute(CFG.Swimming) == true then
		state = if character:GetAttribute(CFG.Depth) == "under" then "under" else "soaked"
		body.dries = now + CFG.DryAfter
	elseif now < body.dries then
		state = "soaked"
	end
	if state == body.wet then return end
	body.wet = state
	SpellFX.setWet(character, state)
	if not body.near then return end
	for regionId in body.held do
		showSoon(body, regionId)
	end
end

-- A region's state changed. Worse: the new marks appear. Better: the old marks close in view, then what is left shows.
local function update(body: Body, regionId: string)
	local was = body.tiers[regionId] or 0
	local now = tierOf(body.character, regionId)
	if now == was then return end
	body.tiers[regionId] = now
	if not body.near then return end
	local token = (body.token[regionId] or 0) + 1
	body.token[regionId] = token
	unwait(body, regionId)
	local closing = 0
	if now < was then
		-- what is worn goes in the moment the closing marks take its place
		local worn = body.held[regionId]
		body.held[regionId] = nil
		local function take()
			for _, one in worn or {} do
				one()
			end
			worn = nil
		end
		if not (was == 3 and CFG.Regrows[regionId]) then
			for _, look in body.looks[regionId] or {} do
				closing = math.max(closing, SpellFX.mend(body.character, regionId, look, 0, SpellFX.holdShare(), body.seed[regionId], take) or 0)
			end
			if was == 3 and not CFG.OwnBroken[regionId] then
				closing = math.max(closing, SpellFX.mend(body.character, regionId, 3) or 0)
			end
		end
		if closing == 0 then take() end
	else
		-- a new injury: it sits somewhere new, and flecks fly as it lands
		body.seed[regionId] = math.random(1, 1e6)
		task.defer(function()
			local kind = body.character:GetAttribute("LimbHurt_" .. regionId)
			SpellFX.strike(body.character, regionId, if type(kind) == "string" then kind else "cut")
		end)
	end
	-- deferred: what made the injury arrives in the same batch of attributes, just after the health
	task.delay(closing, function()
		if bodies[body.character] == body and body.near and body.token[regionId] == token then show(body, regionId) end
	end)
end

local function setNear(body: Body, near: boolean)
	if body.near == near then return end
	body.near = near
	for _, regionId in LimbData.Regions do
		if near then
			body.tiers[regionId] = tierOf(body.character, regionId)
			body.seed[regionId] = body.seed[regionId] or math.random(1, 1e6)
			showSoon(body, regionId)
		else
			unwait(body, regionId)
			body.token[regionId] = (body.token[regionId] or 0) + 1
			drop(body, regionId)
		end
	end
end

local function untrack(character: Instance)
	local body = bodies[character :: Model]
	if not body then return end
	bodies[character :: Model] = nil
	body.changed:Disconnect()
	for _, connection in body.dressed do
		connection:Disconnect()
	end
	body.near = false
	for regionId in body.waiting do
		unwait(body, regionId)
	end
	for regionId in body.held do
		drop(body, regionId)
	end
end

local function track(character: Instance)
	if not character:IsA("Model") or bodies[character] then return end
	local body: Body
	body = {
		character = character,
		near = false,
		distance = 0,
		wet = nil,
		dries = 0,
		waiting = {},
		tiers = {},
		held = {},
		looks = {},
		seed = {},
		token = {},
		changed = character.AttributeChanged:Connect(function(name: string)
			local regionId = string.match(name, "^Limb_(.+)$") or string.match(name, "^LimbBroken_(.+)$")
			if regionId and LimbData.Parts[regionId] then
				update(body, regionId)
			elseif name == CFG.FaceCover then
				task.delay(CFG.Settle, relay, body, CFG.FaceRegions)
			end
		end),
		dressed = {},
	}
	-- armour put on or taken off: marks move onto or off the pieces, or they would hang in the air where the armour was
	local function dress(child: Instance)
		if table.find(armourModels, child.Name) then task.defer(relay, body, LimbData.Regions) end
	end
	body.dressed = { character.ChildAdded:Connect(dress), character.ChildRemoved:Connect(dress) }
	bodies[character] = body
end

-- Which bodies are close enough to show injuries: the nearest few within range.
local function checkRange()
	local camera = workspace.CurrentCamera
	if not camera then return end
	local eye = camera.CFrame.Position
	local inRange: { Spot } = {}
	for character, body in bodies do
		local root = character:FindFirstChild("HumanoidRootPart")
		local distance = if root and root:IsA("BasePart") then (root.Position - eye).Magnitude else math.huge
		body.distance = distance
		wetness(body)
		if distance <= CFG.Range then
			table.insert(inRange, { body = body, distance = distance })
		else
			setNear(body, false)
		end
	end
	table.sort(inRange, function(a: Spot, b: Spot): boolean
		return a.distance < b.distance
	end)
	local most = CFG.MaxCharacters[quality()] or 0
	for index, entry in inRange do
		setNear(entry.body, index <= most)
	end
end

function Injury.stats(): { characters: number, near: number }
	local count, near = 0, 0
	for _, body in bodies do
		count += 1
		if body.near then near += 1 end
	end
	return { characters = count, near = near }
end

function Injury.start()
	if started then return end
	started = true
	SpellFX.setInjuriesShown(true)
	-- the drawn sheets are fetched ahead, or the first bruise of a visit stays unseen for seconds
	task.spawn(function()
		local sheets: { string } = {}
		for _, id in SpellData.Fx.Mend.Sheets do
			if id ~= 0 then table.insert(sheets, "rbxassetid://" .. id) end
		end
		pcall(function() game:GetService("ContentProvider"):PreloadAsync(sheets) end)
	end)
	table.insert(connections, CollectionService:GetInstanceAddedSignal(CFG.Tag):Connect(track))
	table.insert(connections, CollectionService:GetInstanceRemovedSignal(CFG.Tag):Connect(untrack))
	for _, character in CollectionService:GetTagged(CFG.Tag) do
		track(character)
	end
	-- a slow range check; nothing here runs per frame
	table.insert(connections, RunService.Heartbeat:Connect(function(dt: number)
		sinceCheck += dt
		if sinceCheck < CFG.CheckEvery then return end
		sinceCheck = 0
		checkRange()
	end))
end

function Injury.stop()
	if not started then return end
	started = false
	SpellFX.setInjuriesShown(false)
	for _, connection in connections do
		connection:Disconnect()
	end
	table.clear(connections)
	for character in bodies do
		untrack(character)
	end
end

return Injury
