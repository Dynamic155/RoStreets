--!strict
-- The car as the physics sees it: one weighted box and a collision hull, both invisible.
-- Each client draws the modelled body around it (see client/CarBody).
-- Every device builds the cars it shows by itself, its own player's and those of friends. Nothing of them is on the
-- server, so strangers on the same server cannot run into each other's cars.
local Cars = require("./Garage/Cars")
local CarShape = require("./CarShape")

local CarBuilder = {}

function CarBuilder.build(car: Cars.Car): Model
	local model = Instance.new("Model")
	model.Name = "Car"

	-- All the mass sits in one box around the centre of mass, sized for a real car's inertia.
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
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
	-- a wall slides along it and does not trip the car or throw it back. CarShape gives the pieces their sizes.
	for i = 1, CarShape.hulls do
		local part = Instance.new("Part")
		part.Name = `Hull{i}`
		part.Transparency = 1
		part.CollisionGroup = "Cars"
		part.Massless = true
		part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.12, 0.02, 4, 4)
		part.CFrame = chassis.CFrame
		local weld = Instance.new("Weld")
		weld.Part0, weld.Part1 = chassis, part
		weld.Parent = part
		part.Parent = model
	end
	CarShape.apply(model, car)
	return model
end

return CarBuilder
