--!strict
-- Purpose: lets the shore astern of a sailing ship go and brings in the one ahead: the middle of what each player aboard has loaded runs ahead of her.
-- Dependencies: SeaConfig.Coast, ShipService (riderAt, get), tag LeviathanZone. Server only. The client's SeaCoast draws the land's rough shape where the real one is gone.
-- Public: lead(dx, dz, speed, kept) -> studs, start(). Each focus is a part workspace.SeaFocus_<UserId>.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Config = require((ReplicatedStorage :: any):WaitForChild("SeaConfig"))
local COAST = Config.Coast

type Ship = { x: number, z: number, dx: number, dz: number, speed: number }
type Focus = { part: Part, x: number, z: number, most: number }

local SeaFocus = {}

-- How far ahead the focus may run on the course dx, dz at this speed. `kept` lists what must stay loaded (other players, a leviathan), seen from the ship.
function SeaFocus.lead(dx: number, dz: number, speed: number, kept: { Vector3 }): number
	local most = math.clamp((speed - COAST.Slow) * COAST.Seconds, 0, COAST.Lead)
	local reach = COAST.Loaded - COAST.Spare
	for _, r in kept do
		local away = r.X * r.X + r.Z * r.Z
		if away < reach * reach then
			local along = r.X * dx + r.Z * dz
			most = math.min(most, along + math.sqrt(along * along + reach * reach - away))
		end
	end
	return most
end

local focuses: { [Player]: Focus } = {}
local ships: { [number]: Ship } = {}

local function drop(player: Player)
	local focus = focuses[player]
	if not focus then
		return
	end
	focuses[player] = nil
	if player.ReplicationFocus == focus.part then
		player.ReplicationFocus = nil
	end
	focus.part:Destroy()
end

local function make(player: Player, at: Vector3): Focus
	local part = Instance.new("Part")
	part.Name = "SeaFocus_" .. player.UserId
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency, part.Size, part.Position = 1, Vector3.one, at
	part.Parent = workspace
	local focus = { part = part, x = 0, z = 0, most = COAST.Lead }
	focuses[player] = focus
	return focus
end

-- Course and speed of every ship with somebody aboard, from where she was last time.
local function sail(service: any, id: number, dt: number, seen: { [number]: Ship }): Ship?
	if seen[id] then
		return seen[id]
	end
	local ship = service.get(id)
	if not ship then
		return nil
	end
	local x, z, old = ship.state.x, ship.state.z, ships[id]
	local now: Ship = { x = x, z = z, dx = 0, dz = 0, speed = 0 }
	if old then
		local mx, mz = x - old.x, z - old.z
		local way = math.sqrt(mx * mx + mz * mz)
		if way > 0.1 and way < COAST.Leap then
			now.dx, now.dz, now.speed = mx / way, mz / way, way / dt
		end
	end
	seen[id] = now
	return now
end

local function rootOf(player: Player): BasePart?
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function keptBy(player: Player, id: number, ship: Ship, service: any): { Vector3 }
	local kept = {}
	for _, other in Players:GetPlayers() do
		local root = other ~= player and service.riderAt(other) ~= id and rootOf(other)
		if root then
			table.insert(kept, root.Position - Vector3.new(ship.x, 0, ship.z))
		end
	end
	for _, zone in CollectionService:GetTagged("LeviathanZone") do
		if zone:IsA("BasePart") and zone:IsDescendantOf(workspace) then
			table.insert(kept, zone.Position - Vector3.new(ship.x, 0, ship.z))
		end
	end
	return kept
end

local function follow(player: Player, service: any, dt: number, seen: { [number]: Ship })
	local id = service.riderAt(player)
	local root = rootOf(player)
	local ship = id and root and sail(service, id, dt, seen)
	local focus = focuses[player]
	if not ship or (player.ReplicationFocus and not (focus and player.ReplicationFocus == focus.part)) then
		drop(player) -- ashore, or somebody else (the title menu) looks elsewhere
		return
	end
	if focus and player.GameplayPaused then
		focus.most = COAST.LeadWeak -- a machine with little memory: what is under the player must stay in
	end
	local lead = math.min(SeaFocus.lead(ship.dx, ship.dz, ship.speed, keptBy(player, id, ship, service)), if focus then focus.most else COAST.Lead)
	if not focus then
		if lead < COAST.Least then
			return
		end
		focus = make(player, Vector3.new(ship.x, 0, ship.z))
		player.ReplicationFocus = focus.part
	end
	-- it swings round with the ship instead of jumping, so a tight turn does not fetch the harbour back
	local mx, mz = ship.dx * lead - focus.x, ship.dz * lead - focus.z
	local way = math.sqrt(mx * mx + mz * mz)
	local share = if way > 0 then math.min(1, COAST.Swing * dt / way) else 0
	focus.x += mx * share
	focus.z += mz * share
	if lead < COAST.Least and focus.x * focus.x + focus.z * focus.z < COAST.Least * COAST.Least then
		drop(player)
		return
	end
	focus.part.Position = Vector3.new(ship.x + focus.x, 0, ship.z + focus.z)
end

function SeaFocus.start()
	local module = ServerScriptService:FindFirstChild("ShipService")
	if not module then
		return
	end
	local service = (require :: any)(module)
	Players.PlayerRemoving:Connect(drop)
	task.spawn(function()
		while true do
			local dt = task.wait(COAST.Beat)
			local seen: { [number]: Ship } = {}
			for _, player in Players:GetPlayers() do
				follow(player, service, dt, seen)
			end
			ships = seen
		end
	end)
end

return SeaFocus
