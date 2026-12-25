--!strict
-- Grip and extra rolling resistance of each road material. Dry asphalt is 1.
export type Surface = { grip: number, rolling: number }

local ASPHALT: Surface = { grip = 1, rolling = 0 }

local Surfaces: { [Enum.Material]: Surface } = {
	[Enum.Material.Grass] = { grip = 0.6, rolling = 0.03 },
	[Enum.Material.LeafyGrass] = { grip = 0.6, rolling = 0.03 },
	[Enum.Material.Ground] = { grip = 0.7, rolling = 0.015 },
	[Enum.Material.Sand] = { grip = 0.6, rolling = 0.05 },
	[Enum.Material.Snow] = { grip = 0.24, rolling = 0.015 },
	[Enum.Material.Ice] = { grip = 0.12, rolling = 0 },
}

return function(material: Enum.Material): Surface
	return Surfaces[material] or ASPHALT
end
