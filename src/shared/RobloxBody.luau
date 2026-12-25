--!strict
-- Connects the car physics to a Roblox part. The only file that knows both sides.
local Types = require("./Vehicle/Types")
local Settings = require("./Vehicle/Settings")
local Units = require("./Units")
local surfaceOf = require("./Surfaces")

local M = Units.METRES_PER_STUD

local RobloxBody = {}

-- Height, grip and rolling resistance of the ground at a point, in metres in the car's frame.
export type Ground = (x: number, z: number) -> (number, number, number)

-- ground: the exact road, if there is one. Parts in ignore are then left to it.
function RobloxBody.new(chassis: BasePart, model: Model, settings: Settings.Vehicle, ground: Ground?, ignore: { Instance }?): Types.Body
	local drive = chassis:FindFirstChild("DriveForce") :: VectorForce
	local turn = chassis:FindFirstChild("DriveTorque") :: Torque
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local skip: { Instance } = { model }
	for _, thing in ignore or {} do
		table.insert(skip, thing)
	end
	params.FilterDescendantsInstances = skip
	params.RespectCanCollide = true

	-- The chassis part is centred on the centre of mass; the car's origin is on the ground below it.
	local com = settings.centerOfMass
	local toOrigin = CFrame.new(-com.x / M, -com.y / M, com.z / M)
	-- Roblox has its own mass unit. Scaling by the ratio makes a newton move the car as a newton should.
	local forceScale = chassis.AssemblyMass / settings.mass / M

	local body = { gravity = workspace.Gravity * M }

	function body.read(_: Types.Body): Types.State
		local origin = chassis.CFrame * toOrigin
		return {
			position = Units.toCar(origin.Position),
			right = Units.mirror(origin.RightVector),
			up = Units.mirror(origin.UpVector),
			forward = Units.mirror(origin.LookVector),
			velocity = Units.toCar(chassis.AssemblyLinearVelocity),
			angularVelocity = Units.axial(chassis.AssemblyAngularVelocity),
		}
	end

	-- Where a ray meets the exact road.
	local function meetGround(origin: vector, direction: vector, length: number): Types.Hit?
		local height = ground :: Ground
		if direction.y > -0.2 then
			return nil -- lying on its side or its roof
		end
		local distance = 0
		for _ = 1, 3 do
			local p = origin + direction * distance
			local h = height(p.x, p.z)
			distance = math.max(0, (h - origin.y) / direction.y)
		end
		if distance > length then
			return nil
		end
		local point = origin + direction * distance
		local _, grip, rolling = height(point.x, point.z)
		local r = 0.12 -- about the length of a tire's footprint
		local dx = (height(point.x + r, point.z) - height(point.x - r, point.z)) / (2 * r)
		local dz = (height(point.x, point.z + r) - height(point.x, point.z - r)) / (2 * r)
		return {
			distance = distance,
			point = point,
			normal = vector.normalize(vector.create(-dx, 1, -dz)),
			groundVelocity = vector.zero,
			grip = grip,
			rollingResistance = rolling,
		}
	end

	function body.raycast(_: Types.Body, origin: vector, direction: vector, length: number): Types.Hit?
		local hit = workspace:Raycast(Units.toRoblox(origin), Units.toRoblox(direction * length), params)
		local road = if ground then meetGround(origin, direction, length) else nil
		if not hit or (road and road.distance <= hit.Distance * M) then
			return road
		end
		local surface = surfaceOf(hit.Material)
		local part = hit.Instance
		return {
			distance = hit.Distance * M,
			point = Units.toCar(hit.Position),
			normal = Units.mirror(hit.Normal),
			groundVelocity = if part:IsA("BasePart") and not part.Anchored
				then Units.toCar(part:GetVelocityAtPosition(hit.Position))
				else vector.zero,
			grip = surface.grip,
			rollingResistance = surface.rolling,
		}
	end

	function body.apply(_: Types.Body, force: vector, torque: vector)
		drive.Force = Vector3.new(force.x, force.y, -force.z) * forceScale
		turn.Torque = Units.axialToRoblox(torque) * (forceScale / M)
	end

	return body :: any
end

return RobloxBody
