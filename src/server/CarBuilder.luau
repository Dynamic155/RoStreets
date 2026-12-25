--!strict
-- The car as the physics sees it: one weighted box and a collision hull, both invisible.
-- Each client draws the modelled body around it (see client/CarBody).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Settings = require(ReplicatedStorage.Shared.Vehicle.Settings)
local Units = require(ReplicatedStorage.Shared.Units)

local M = Units.METRES_PER_STUD

local CarBuilder = {}

-- Car frame in metres: x right, y up from the ground, z forward.
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x / M, y / M, -z / M)
end

function CarBuilder.build(settings: Settings.Vehicle): Model
	local model = Instance.new("Model")
	model.Name = "Car"

	-- All the mass sits in one box around the centre of mass, sized for a real car's inertia.
	local com = settings.centerOfMass
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	local box = settings.inertiaBox
	chassis.Size = Vector3.new(box.x, box.y, box.z) / M
	chassis.CFrame = at(com.x, com.y, com.z)
	chassis.Transparency = 1
	chassis.CanCollide = false
	chassis.CanQuery = false
	chassis.CanTouch = false
	chassis.RootPriority = 127
	chassis.CustomPhysicalProperties = PhysicalProperties.new(1, 0.3, 0.2)
	chassis.Parent = model
	model.PrimaryPart = chassis

	local center = Instance.new("Attachment")
	center.Name = "Center"
	center.Parent = chassis
	local force = Instance.new("VectorForce")
	force.Name = "DriveForce"
	force.Attachment0 = center
	force.ApplyAtCenterOfMass = true
	force.RelativeTo = Enum.ActuatorRelativeTo.World
	force.Force = Vector3.zero
	force.Parent = chassis
	local torque = Instance.new("Torque")
	torque.Name = "DriveTorque"
	torque.Attachment0 = center
	torque.RelativeTo = Enum.ActuatorRelativeTo.World
	torque.Torque = Vector3.zero
	torque.Parent = chassis

	-- Collision hull, above the kerbs so the suspension does the work. Slippery and dull, so that scraping
	-- a wall slides along it and does not trip the car or throw it back.
	for _, hull in { { 1.74, 0.5, 4.4, 0.55, 0.10 }, { 1.3, 0.5, 1.9, 1.03, -0.4 } } do
		local part = Instance.new("Part")
		part.Name = "Hull"
		part.Size = Vector3.new(hull[1], hull[2], hull[3]) / M
		part.CFrame = at(0, hull[4], hull[5])
		part.Transparency = 1
		part.CollisionGroup = "Cars"
		part.Massless = true
		part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.12, 0.02, 4, 4)
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = part
		weld.Parent = part
	end
	return model
end

return CarBuilder
