--!strict
-- Purpose: the pieces of the Clinger: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from clinger-v2/Clinger.json; do not edit.
-- Public: ClingerRig.Parts (what ClingerMotion.new takes).
return {
	Parts = {
		Eye1 = { parent = "Front", pivot = Vector3.new(0.0357, 0.3581, -0.8701), centre = Vector3.new(0.0189, 0.2894, -0.8064), eye = 1, most = 8, looks = Vector3.new(0.1667, 0.7343, -0.658) },
		Eye2 = { parent = "Front", pivot = Vector3.new(-0.1535, 0.3291, -0.8723), centre = Vector3.new(-0.1338, 0.2798, -0.8194), eye = 2, most = 8, looks = Vector3.new(-0.2426, 0.6523, -0.7181) },
		Eye3 = { parent = "Front", pivot = Vector3.new(0.2044, 0.323, -0.8503), centre = Vector3.new(0.1847, 0.279, -0.8166), eye = 3, most = 8, looks = Vector3.new(0.3272, 0.751, -0.5736) },
		Eye4 = { parent = "Front", pivot = Vector3.new(-0.0927, 0.3924, -0.771), centre = Vector3.new(-0.0843, 0.3602, -0.7524), eye = 4, most = 8, looks = Vector3.new(-0.2302, 0.8495, -0.4747) },
		FeelerLeft = { parent = "Front", pivot = Vector3.new(-0.13, 0.17, -0.8), centre = Vector3.new(-0.2795, 0.12, -1.111) },
		FeelerRight = { parent = "Front", pivot = Vector3.new(0.13, 0.17, -0.8), centre = Vector3.new(0.2795, 0.12, -1.111) },
		Front = { parent = "Middle", pivot = Vector3.new(-0, 0.2, -0.35), centre = Vector3.new(-0.0101, 0.2888, -0.7906) },
		Leg1Left = { parent = "Tail", pivot = Vector3.new(-0.32, 0.13, 0.55), centre = Vector3.new(-0.6129, 0.1047, 0.4652) },
		Leg1Right = { parent = "Tail", pivot = Vector3.new(0.32, 0.13, 0.55), centre = Vector3.new(0.6129, 0.1047, 0.4652) },
		Leg2Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, 0.28), centre = Vector3.new(-0.6129, 0.1045, 0.2376) },
		Leg2Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, 0.28), centre = Vector3.new(0.6129, 0.1045, 0.2376) },
		Leg3Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, 0), centre = Vector3.new(-0.6129, 0.1044, -0) },
		Leg3Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, 0), centre = Vector3.new(0.6129, 0.1044, -0) },
		Leg4Left = { parent = "Middle", pivot = Vector3.new(-0.32, 0.13, -0.28), centre = Vector3.new(-0.6129, 0.1045, -0.2376) },
		Leg4Right = { parent = "Middle", pivot = Vector3.new(0.32, 0.13, -0.28), centre = Vector3.new(0.6129, 0.1045, -0.2376) },
		Leg5Left = { parent = "Front", pivot = Vector3.new(-0.32, 0.13, -0.52), centre = Vector3.new(-0.6129, 0.1047, -0.4352) },
		Leg5Right = { parent = "Front", pivot = Vector3.new(0.32, 0.13, -0.52), centre = Vector3.new(0.6129, 0.1047, -0.4352) },
		Light1 = { parent = "Eye1", pivot = Vector3.new(0.012, 0.2635, -0.7789), centre = Vector3.new(0.0094, 0.2553, -0.7712), light = 1, rise = Vector3.new(0.0021, 0.0091, -0.0081) },
		Light2 = { parent = "Eye2", pivot = Vector3.new(-0.1257, 0.2589, -0.7968), centre = Vector3.new(-0.1235, 0.253, -0.7903), light = 2, rise = Vector3.new(-0.0023, 0.0063, -0.0069) },
		Light3 = { parent = "Eye3", pivot = Vector3.new(0.1777, 0.2599, -0.804), centre = Vector3.new(0.1749, 0.2549, -0.8003), light = 3, rise = Vector3.new(0.0024, 0.0055, -0.0042) },
		Light4 = { parent = "Eye4", pivot = Vector3.new(-0.0808, 0.3456, -0.7426), centre = Vector3.new(-0.0799, 0.3426, -0.741), light = 4, rise = Vector3.new(-0.0009, 0.0032, -0.0018) },
		Middle = { parent = "Root", pivot = Vector3.new(-0, 0.2, 0.1), centre = Vector3.new(0, 0.2552, 0.0294) },
		Rolled = { parent = "Root", pivot = Vector3.new(-0, 0.5, 0), centre = Vector3.new(-0, 0.5, 0) },
		Root = { pivot = Vector3.new(-0, 0, 0), centre = Vector3.new(-0, 0, 0) },
		Tail = { parent = "Middle", pivot = Vector3.new(-0, 0.2, 0.45), centre = Vector3.new(0, 0.1995, 0.7824) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number? } },
}
