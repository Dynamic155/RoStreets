--!strict
-- Connects the car physics to a Roblox part. The only file that knows both sides.
local Types = require("./Vehicle/Types")
local Settings = require("./Vehicle/Settings")
local Units = require("./Units")
local surfaceOf = require("./Surfaces")

local M = Units.METRES_PER_STUD

local RobloxBody = {}

function RobloxBody.new(chassis: BasePart, model: Model, settings: Settings.Vehicle): Types.Body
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

	function body.raycast(_: Types.Body, origin: vector, direction: vector, length: number): Types.Hit?
		local hit = workspace:Raycast(Units.toRoblox(origin), Units.toRoblox(direction * length), params)
		if not hit then
			return nil
		end
		local surface = surfaceOf(hit.Material)
		local ground = hit.Instance
		return {
			distance = hit.Distance * M,
			point = Units.toCar(hit.Position),
			normal = Units.mirror(hit.Normal),
			groundVelocity = if ground:IsA("BasePart") and not ground.Anchored
				then Units.toCar(ground:GetVelocityAtPosition(hit.Position))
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
