--!strict
-- Colour and material of everything that stands or lies along the road.
export type Look = { color: Color3, material: Enum.Material, reflectance: number?, transparency: number?, tints: { Color3 }? }
local rgb = Color3.fromRGB
local Mat = Enum.Material

local Looks: { [string]: Look } = {
	-- Road
	Asphalt = { color = rgb(74, 74, 77), material = Mat.Asphalt },
	Kerb = { color = rgb(168, 165, 158), material = Mat.Concrete },
	Walk = { color = rgb(150, 147, 140), material = Mat.Pavement },
	Plaza = { color = rgb(128, 126, 121), material = Mat.Concrete },
	Gravel = { color = rgb(128, 112, 92), material = Mat.Ground },
	Grass = { color = rgb(98, 112, 58), material = Mat.Grass },
	PaintWhite = { color = rgb(222, 222, 214), material = Mat.SmoothPlastic },
	PaintYellow = { color = rgb(226, 172, 44), material = Mat.SmoothPlastic },
	Rail = { color = rgb(150, 153, 156), material = Mat.Metal },
	Barrier = { color = rgb(172, 169, 162), material = Mat.Concrete },
	-- Buildings
	Brick = { color = rgb(142, 82, 62), material = Mat.Brick, tints = { rgb(142, 82, 62), rgb(120, 66, 52), rgb(164, 112, 82), rgb(108, 84, 74) } },
	Stone = { color = rgb(196, 184, 160), material = Mat.Limestone, tints = { rgb(196, 184, 160), rgb(182, 174, 160), rgb(206, 190, 158), rgb(170, 164, 154) } },
	StoneDark = { color = rgb(98, 94, 88), material = Mat.Concrete },
	Concrete = { color = rgb(158, 156, 150), material = Mat.Concrete, tints = { rgb(158, 156, 150), rgb(140, 140, 138), rgb(172, 164, 150), rgb(150, 154, 158) } },
	Plaster = { color = rgb(214, 204, 184), material = Mat.Plaster, tints = { rgb(214, 204, 184), rgb(206, 172, 138), rgb(178, 190, 184), rgb(224, 220, 210) } },
	Timber = { color = rgb(186, 192, 188), material = Mat.WoodPlanks, tints = { rgb(186, 192, 188), rgb(150, 116, 84), rgb(200, 186, 160), rgb(122, 138, 148) } },
	Spandrel = { color = rgb(52, 60, 68), material = Mat.SmoothPlastic, reflectance = 0.08, tints = { rgb(52, 60, 68), rgb(74, 78, 80), rgb(40, 52, 66), rgb(84, 74, 64) } },
	Glass = { color = rgb(44, 54, 62), material = Mat.SmoothPlastic, reflectance = 0.28 },
	GlassBlue = { color = rgb(62, 88, 108), material = Mat.SmoothPlastic, reflectance = 0.38 },
	GlassLit = { color = rgb(74, 74, 70), material = Mat.SmoothPlastic, reflectance = 0.22 },
	Roofing = { color = rgb(84, 82, 80), material = Mat.Concrete },
	RoofTile = { color = rgb(150, 78, 56), material = Mat.ClayRoofTiles },
	RoofSlate = { color = rgb(72, 76, 82), material = Mat.RoofShingles },
	Frame = { color = rgb(226, 224, 216), material = Mat.SmoothPlastic },
	Trim = { color = rgb(38, 39, 42), material = Mat.SmoothPlastic },
	Metal = { color = rgb(118, 122, 126), material = Mat.Metal },
	Door = { color = rgb(92, 48, 34), material = Mat.Wood, tints = { rgb(92, 48, 34), rgb(40, 66, 80), rgb(58, 74, 50), rgb(120, 34, 32) } },
	Awning = { color = rgb(152, 40, 38), material = Mat.Fabric, tints = { rgb(152, 40, 38), rgb(38, 88, 74), rgb(46, 66, 108), rgb(196, 146, 52) } },
	Sign = { color = rgb(38, 88, 112), material = Mat.SmoothPlastic, tints = { rgb(38, 88, 112), rgb(164, 52, 40), rgb(206, 158, 48), rgb(54, 96, 62) } },
	Wood = { color = rgb(126, 92, 62), material = Mat.Wood },
	-- Plants
	Bark = { color = rgb(92, 72, 54), material = Mat.Wood },
	Leaves = { color = rgb(66, 92, 40), material = Mat.LeafyGrass, tints = { rgb(66, 92, 40), rgb(78, 98, 42), rgb(92, 98, 40), rgb(138, 96, 38) } },
	LeavesLight = { color = rgb(88, 114, 50), material = Mat.LeafyGrass, tints = { rgb(88, 114, 50), rgb(102, 118, 50), rgb(122, 116, 48), rgb(172, 112, 42) } },
	Needles = { color = rgb(44, 72, 46), material = Mat.LeafyGrass, tints = { rgb(44, 72, 46), rgb(52, 80, 50), rgb(40, 66, 50), rgb(60, 82, 46) } },
	GrassBlade = { color = rgb(112, 124, 62), material = Mat.Grass },
	LeafBrown = { color = rgb(112, 70, 36), material = Mat.SmoothPlastic },
	LeafGold = { color = rgb(196, 138, 48), material = Mat.SmoothPlastic },
	LeafRed = { color = rgb(156, 70, 34), material = Mat.SmoothPlastic },
	-- Street furniture
	Lamp = { color = rgb(222, 222, 212), material = Mat.SmoothPlastic },
	SignRed = { color = rgb(178, 26, 30), material = Mat.SmoothPlastic },
	SignWhite = { color = rgb(236, 236, 232), material = Mat.SmoothPlastic },
	SignGreen = { color = rgb(18, 92, 62), material = Mat.SmoothPlastic },
	Poster = { color = rgb(34, 60, 92), material = Mat.SmoothPlastic, tints = { rgb(34, 60, 92), rgb(120, 40, 44), rgb(42, 42, 46), rgb(36, 90, 78) } },
	SignalRed = { color = rgb(70, 14, 14), material = Mat.SmoothPlastic },
	SignalAmber = { color = rgb(76, 50, 10), material = Mat.SmoothPlastic },
	SignalGreen = { color = rgb(10, 58, 34), material = Mat.SmoothPlastic },
	ConeOrange = { color = rgb(236, 92, 26), material = Mat.SmoothPlastic },
	Rubble = { color = rgb(104, 100, 94), material = Mat.Slate },
	RubberDark = { color = rgb(24, 24, 25), material = Mat.Rubber },
}

return Looks
