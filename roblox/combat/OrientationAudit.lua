-- Elysium: Ringbearers — weapon orientation audit (Phase 0)
-- ModuleScript in ReplicatedStorage, named "OrientationAudit".
--
--   local report = require(ReplicatedStorage.OrientationAudit).run()
--   print(report.text)
--
-- For every weapon of WeaponData it checks
--   the model      exists, has a Grip, the blade runs along +Y from the grip,
--                  Reach and Butt match the geometry, the length suits the
--                  class (AnimConfig.Audit.Scale), the flat of the blade is
--                  across the declared Edge axis and an axe or hammer head
--                  sits on the Edge side
--   the hands      two-handed weapons have a left-hand range that lies on the
--                  model; off-hand models exist
--   every move     the cutting edge leads each slash, the point runs along
--                  each thrust (Clips.measure on the baked clip, the same
--                  maths the server uses for hits)
-- Each finding carries a suggested fix (a WeaponData value).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CFG = require(ReplicatedStorage:WaitForChild("AnimConfig"))
local Clips = require(ReplicatedStorage:WaitForChild("Clips"))
local Movesets = require(ReplicatedStorage:WaitForChild("Movesets"))

local A = {}
local HEIGHT = 5.2 -- studs, a stock character

-- Extents of a model in its grip's space. Returns min, max (Vector3) and, for
-- the striking part (above `from` studs along +Y), the widths along X and Z
-- and the volume-weighted centre.
local function measure(model, grip, from)
	local inv = grip.CFrame:Inverse()
	local lo, hi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
	local hlo, hhi = lo, hi
	local centre, weight = Vector3.zero, 0
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			local cf = inv * p.CFrame
			local h = p.Size / 2
			local plo, phi = Vector3.new(1e9, 1e9, 1e9), Vector3.new(-1e9, -1e9, -1e9)
			for x = -1, 1, 2 do for y = -1, 1, 2 do for z = -1, 1, 2 do
				local c = cf * Vector3.new(h.X * x, h.Y * y, h.Z * z)
				plo, phi = plo:Min(c), phi:Max(c)
			end end end
			lo, hi = lo:Min(plo), hi:Max(phi)
			if phi.Y > from then
				hlo, hhi = hlo:Min(Vector3.new(plo.X, math.max(plo.Y, from), plo.Z)), hhi:Max(phi)
				local vol = p.Size.X * p.Size.Y * p.Size.Z
				centre += cf.Position * vol
				weight += vol
			end
		end
	end
	return lo, hi, hlo, hhi, weight > 0 and centre / weight or Vector3.zero
end

local function near(a, b, tol) return math.abs(a - b) <= tol end

function A.run(opts)
	opts = opts or {}
	local W = require(ReplicatedStorage:WaitForChild("WeaponData"))
	local folder = ReplicatedStorage:FindFirstChild("Weapons")
	local report = { weapons = {}, issues = {}, moves = 0, checked = 0 }
	local names = {}
	for name, def in pairs(W) do
		if type(def) == "table" and def.Moveset then table.insert(names, name) end
	end
	table.sort(names)
	local function issue(weapon, what, fix)
		table.insert(report.issues, { weapon = weapon, what = what, fix = fix })
	end

	for _, name in ipairs(names) do
		local def = W[name]
		local row = { weapon = name, model = def.Model or name, edge = 0, thrust = 0, moves = 0 }
		table.insert(report.weapons, row)
		report.checked += 1

		-- the model in the hand ------------------------------------------------
		if not def.NoModel then
			local model = folder and folder:FindFirstChild(def.Model or name)
			local grip = model and (model.PrimaryPart or model:FindFirstChild("Grip"))
			if not model then
				issue(name, "no model ReplicatedStorage.Weapons." .. tostring(def.Model or name), "add the model")
			elseif not grip then
				issue(name, "model has no Grip / PrimaryPart", "name the handle part Grip and set it as PrimaryPart")
			else
				local reach = def.Reach or 3
				local lo, hi, hlo, hhi, centre = measure(model, grip, reach * (def.StrikeFrom or 0.2))
				row.length = hi.Y - lo.Y
				row.above, row.below = hi.Y, -lo.Y
				-- grip attachment: the blade must run up the grip's +Y
				local span = hi - lo
				if span.Y < math.max(span.X, span.Z) then
					issue(name, ("model is longest across its grip (%.1f x %.1f x %.1f): the blade does not run along +Y"):format(span.X, span.Y, span.Z), "GripCF: rotate the model so the blade is +Y")
				elseif hi.Y < -lo.Y - 0.05 and def.Class ~= "staff" and not near(hi.Y, -lo.Y, 0.25) then
					issue(name, ("more of the model is below the grip (%.2f) than above (%.2f): it is held upside down"):format(-lo.Y, hi.Y), "GripCF = CFrame.Angles(math.pi, 0, 0)")
				end
				if not near(hi.Y, reach, math.max(0.2, reach * 0.08)) then
					issue(name, ("Reach %.2f but the model ends %.2f above the grip"):format(reach, hi.Y), ("Reach = %.2f"):format(hi.Y))
				end
				if not near(-lo.Y, def.Butt or 0.4, math.max(0.25, (def.Butt or 0.4) * 0.25)) then
					issue(name, ("Butt %.2f but the model ends %.2f below the grip"):format(def.Butt or 0.4, -lo.Y), ("Butt = %.2f"):format(-lo.Y))
				end
				-- scale against the body
				local band = CFG.Audit.Scale[def.Class]
				if band then
					local share = row.length / HEIGHT
					row.share = share
					if share < band[1] or share > band[2] then
						issue(name, ("length %.2f studs is %.0f%% of body height (%s: %d-%d%%)"):format(row.length, share * 100, def.Class, band[1] * 100, band[2] * 100), "rescale the model")
					end
				end
				-- edge alignment: the striking part is flat across the edge axis
				local edge = def.Edge or Vector3.new(0, 0, -1)
				local wide = hhi - hlo
				local along = math.abs(edge.X) > 0.5 and wide.X or wide.Z
				local across = math.abs(edge.X) > 0.5 and wide.Z or wide.X
				row.bladeWide, row.bladeThick = along, across
				if def.EdgeMode ~= "blunt" and def.EdgeMode ~= "point" and across > along * 1.15 then
					issue(name, ("the blade is %.2f wide across the declared edge axis and %.2f along it: the flat would lead the cut"):format(across, along),
						"turn the declared edge a quarter turn (Edge / GripRoll)")
				end
				-- single edges, axe and hammer heads: the mass sits on the edge side
				local side = centre:Dot(edge)
				row.headSide = side
				local headed = def.Class == "axe" or def.Class == "greataxe"
				-- (a curved single-edged blade may sit a little behind its edge line)
				-- (the Sabre mesh, checked vertex by vertex on 15 Dec 2026: knuckle bow and edge on +X,
				-- the blade curving back to -0.5 at the point, measures -0.20 here)
				if def.EdgeMode == "single" and side < (headed and -0.03 or -0.3) then
					issue(name, ("the head sits %.2f studs behind the grip on the back of the declared edge: it would strike backwards"):format(-side), "flip Edge (or GripRoll + 180)")
				end
				-- hand placement
				if def.TwoHanded then
					local lh = def.LeftHand
					if not lh then
						issue(name, "two-handed but no LeftHand range", "LeftHand = { from, to } along the shaft")
					elseif math.min(lh[1], lh[2]) < lo.Y - 0.05 or math.max(lh[1], lh[2]) > hi.Y + 0.05 then
						issue(name, ("LeftHand range %.2f..%.2f leaves the model (%.2f..%.2f)"):format(lh[1], lh[2], lo.Y, hi.Y), "keep the range on the shaft")
					end
				end
				if def.OffHand and not (folder and folder:FindFirstChild(def.OffHand.Model)) then
					issue(name, "off-hand model " .. def.OffHand.Model .. " is missing", "add the model")
				end
			end
		end

		-- every move: edge leads, point follows ---------------------------------
		local set = Movesets.forWeapon(def)
		if not set then
			issue(name, "no moveset " .. tostring(def.Moveset), "add the moveset")
		else
			row.set = set.id
			for _, move in ipairs(Movesets.moves(set)) do
				local clip = Movesets.clip(name, def, set, move)
				local m = Clips.measure(clip, def)
				row.moves += 1
				report.moves += 1
				row.edge, row.thrust = math.max(row.edge, m.edge), math.max(row.thrust, m.thrust)
				if m.edge > CFG.Audit.EdgeTolerance then
					issue(name, ("%s: the edge trails the cut by %.0f deg"):format(move.id, m.edge), "re-key the wrist of the strike pose")
				end
				if clip.kind ~= "air" and (clip.src == nil or clip.src == "R" or clip.src == "L") then
					local under = -CFG.Keying.FloorDepth - Clips.lowest(clip, def)
					if under > CFG.Audit.FloorTolerance then
						issue(name, ("%s: the point sinks %.1f studs into the ground"):format(move.id, under), "raise the strike and follow-through poses")
					end
				end
				if m.thrust > CFG.Audit.ThrustTolerance then
					issue(name, ("%s: the point strays %.0f deg from the thrust path"):format(move.id, m.thrust), "re-key the strike pose")
				end
				if m.samples == 0 and clip.type ~= "strike" and (move.src == nil or move.src == "R" or move.src == "L") then
					issue(name, move.id .. ": the weapon does not move during the active frames", "re-key the move")
				end
			end
		end
	end

	local lines = { ("ORIENTATION AUDIT: %d weapons, %d moves, %d issues"):format(report.checked, report.moves, #report.issues) }
	for _, row in ipairs(report.weapons) do
		table.insert(lines, ("  %-11s model %-11s len %s (%s of height)  worst edge %2.0f  worst point %2.0f  (%d moves)"):format(
			row.weapon, row.model, row.length and ("%.2f"):format(row.length) or "-", row.share and ("%.0f%%"):format(row.share * 100) or "-",
			row.edge, row.thrust, row.moves))
	end
	for _, i in ipairs(report.issues) do
		table.insert(lines, ("  ISSUE %s: %s  ->  %s"):format(i.weapon, i.what, i.fix))
	end
	report.text = table.concat(lines, "\n")
	return report
end

return A
