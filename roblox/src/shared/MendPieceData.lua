--!strict
-- Purpose: sizes of the pieces of a mending limb (made by roblox/models/mend/pieces.py, do not edit).
-- Dependencies: none.
-- Public: MendPieceData[piece] = { Size, Middle }: studs as modelled, and where the middle of its box lies from its own origin. x across, y along the limb, z out.

return {
	MendBoneShaft = { Size = Vector3.new(1.034, 1, 1.0227), Middle = Vector3.new(-0.0079, 0, 0.0054) },
	MendBoneEnd = { Size = Vector3.new(0.999, 1, 0.6602), Middle = Vector3.new(0, 0, 0) },
	MendCord = { Size = Vector3.new(1, 1, 1), Middle = Vector3.new(0, 0, 0) },
	MendBand = { Size = Vector3.new(1.06, 0.096, 0.03), Middle = Vector3.new(0, 0, 0.015) },
	MendWedge = { Size = Vector3.new(0.126, 0.33, 0.03), Middle = Vector3.new(0, -0.09, 0.015) },
	MendSkinEdge = { Size = Vector3.new(1, 0.127, 0.024), Middle = Vector3.new(0, -0.0515, 0.012) },
	MendLimbWalls = { Size = Vector3.new(1, 1, 1), Middle = Vector3.new(0, 0, 0) },
}
