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

-- ground: the exact road, if there is one. Otherwise the wheels feel the world with rays.
function RobloxBody.new(chassis: BasePart, model: Model, settings: Settings.Vehicle, ground: Ground?): Types.Body
	local drive = chassis:FindFirstChild("DriveForce") :: VectorForce
	local turn = chassis:FindFirstChild("DriveTorque") :: Torque
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true

	-- The chassis part is centred on the centre of mass; the car's origin is on the ground below it.
	local com = settings.centerOfMass
	local toOrigin = CFrame.new(-com.x / M, -com.y / M, com.z / M)
	-- Roblox has its own mass unit. Scaling by the ratio makes a newton move the car as a newton should.
	-- Not AssemblyMass: that is infinite while the car is anchored, which it is until the road is there.
	local forceScale = chassis.Mass / Settings.sprungMass(settings) / M

	local body = { gravity = workspace.Gravity * M, force = vector.zero, torque = vector.zero }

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

	local down = Vector3.new(0, -3 / M, 0)
	function body.ground(_: Types.Body, x: number, z: number, from: number): (number, number, number)
		if ground then
			return ground(x, z)
		end
		local hit = workspace:Raycast(Vector3.new(x / M, (from + 0.3) / M, -z / M), down, params)
		if not hit then
			return -1000, 1, 0
		end
		local surface = surfaceOf(hit.Material)
		return hit.Position.Y * M, surface.grip, surface.rolling
	end

	function body.apply(_: Types.Body, force: vector, torque: vector)
		local sum = vector.dot(force, force) + vector.dot(torque, torque)
		if sum ~= sum or sum == math.huge then
			force, torque = vector.zero, vector.zero -- one such number, and Roblox loses the car for good
		end
		body.force, body.torque = force, torque
		drive.Force = Vector3.new(force.x, force.y, -force.z) * forceScale
		turn.Torque = Units.axialToRoblox(torque) * (forceScale / M)
	end

	return body :: any
end

return RobloxBody
