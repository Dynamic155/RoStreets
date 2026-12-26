--!strict
-- Written by tools/truck_model.py. Pivots are in the car frame, in metres.
return {
	meshes = {
		{ name = "Barrel_Band", group = "Barrel", material = "Band" },
		{ name = "Barrel_Drum", group = "Barrel", material = "Drum" },
		{ name = "Barrel_Metal", group = "Barrel", material = "Metal" },
		{ name = "Crate_Wood", group = "Crate", material = "Wood" },
		{ name = "Crate_WoodDark", group = "Crate", material = "WoodDark" },
		{ name = "Log_Bark", group = "Log", material = "Bark" },
		{ name = "Log_Wood", group = "Log", material = "Wood" },
		{ name = "Rock1_Stone", group = "Rock1", material = "Stone" },
		{ name = "Rock2_Stone", group = "Rock2", material = "Stone" },
		{ name = "Rock3_Stone", group = "Rock3", material = "Stone" },
	},
	pivots = {
		Barrel = vector.create(0, 0, 0),
		Crate = vector.create(0, 0, 0),
		Rock1 = vector.create(0, 0, 0),
		Rock2 = vector.create(0, 0, 0),
		Rock3 = vector.create(0, 0, 0),
		Log = vector.create(0, 0, 0),
	},
}
