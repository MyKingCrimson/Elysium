--!strict
-- Purpose: the pieces of the Moray: what each hangs on, its pivot and its middle, in studs, at rest.
-- Dependencies: none. Made by tools/keeper/rig.py from diving/models/moray/Moray.json; do not edit.
-- Public: MorayRig.Parts (what MorayMotion.new takes).
return {
	Parts = {
		Body1 = { parent = "Root", pivot = Vector3.new(0, 0, -0.62), centre = Vector3.new(0.0001, 0.0336, -0.8094) },
		Body10 = { parent = "Body9", pivot = Vector3.new(0, 0, -10.52), centre = Vector3.new(0.0008, 0.0804, -11.054) },
		Body11 = { parent = "Body10", pivot = Vector3.new(0, 0, -11.62), centre = Vector3.new(-0, 0.0414, -11.7531) },
		Body2 = { parent = "Body1", pivot = Vector3.new(0, 0, -1.72), centre = Vector3.new(0.0007, 0.0532, -2.2703) },
		Body3 = { parent = "Body2", pivot = Vector3.new(0, 0, -2.82), centre = Vector3.new(-0.0008, 0.0612, -3.3697) },
		Body4 = { parent = "Body3", pivot = Vector3.new(0, 0, -3.92), centre = Vector3.new(0.0008, 0.0697, -4.4694) },
		Body5 = { parent = "Body4", pivot = Vector3.new(0, 0, -5.02), centre = Vector3.new(-0.0009, 0.1039, -5.5631) },
		Body6 = { parent = "Body5", pivot = Vector3.new(0, 0, -6.12), centre = Vector3.new(0.0009, 0.118, -6.6696) },
		Body7 = { parent = "Body6", pivot = Vector3.new(0, 0, -7.22), centre = Vector3.new(-0.0008, 0.1207, -7.7701) },
		Body8 = { parent = "Body7", pivot = Vector3.new(0, 0, -8.32), centre = Vector3.new(0.0008, 0.1219, -8.8702) },
		Body9 = { parent = "Body8", pivot = Vector3.new(0, 0, -9.42), centre = Vector3.new(-0.0007, 0.1166, -9.9695) },
		Head = { parent = "Body11", pivot = Vector3.new(0, 0.06, -12.12), centre = Vector3.new(0.0003, 0.0969, -13.1336) },
		Jaw = { parent = "Head", pivot = Vector3.new(0, -0.13, -12.42), centre = Vector3.new(0, -0.2489, -13.1067) },
		Root = { pivot = Vector3.new(0, 0, 0), centre = Vector3.new(0, 0, 0) },
	} :: { [string]: { parent: string?, pivot: Vector3, centre: Vector3, along: Vector3?, hinge: Vector3?, eye: number?, most: number?, looks: Vector3?, light: number?, rise: Vector3?, shut: Vector3?, axis: Vector3?, open: number?, at: Vector3? } },
}
