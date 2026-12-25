--!strict
-- The car physics works in metres in a left-handed frame (x right, y up, z forward), like the original.
-- Roblox works in studs with -z forward. Everything that crosses over goes through here.
local Units = {}

Units.METRES_PER_STUD = 0.28
local M = Units.METRES_PER_STUD

function Units.studs(metres: number): number
	return metres / M
end

-- Positions, velocities and forces: mirror z.
function Units.toCar(v: Vector3): vector
	return vector.create(v.X * M, v.Y * M, -v.Z * M)
end

function Units.toRoblox(v: vector): Vector3
	return Vector3.new(v.x / M, v.y / M, -v.z / M)
end

-- Directions keep their length.
function Units.mirror(v: Vector3): vector
	return vector.create(v.X, v.Y, -v.Z)
end

-- Rotations flip the other two axes under the same mirror.
function Units.axial(v: Vector3): vector
	return vector.create(-v.X, -v.Y, v.Z)
end

function Units.axialToRoblox(v: vector): Vector3
	return Vector3.new(-v.x, -v.y, v.z)
end

return Units
