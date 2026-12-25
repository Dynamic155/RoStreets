--!strict
-- Builds the stand-in coupe from parts. The modelled car replaces the body in the next stage;
-- the chassis, lights and wheel names stay the same.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Settings = require(ReplicatedStorage.Shared.Vehicle.Settings)
local Units = require(ReplicatedStorage.Shared.Units)

local M = Units.METRES_PER_STUD
local PAINT = Color3.fromRGB(176, 28, 34)
local TRIM = Color3.fromRGB(22, 23, 26)
local GLASS = Color3.fromRGB(28, 34, 40)

local CarBuilder = {}

-- Car frame in metres: x right, y up from the ground, z forward.
local function at(x: number, y: number, z: number): CFrame
	return CFrame.new(x / M, y / M, -z / M)
end

local function finish(part: BasePart, color: Color3, material: Enum.Material)
	part.Color = color
	part.Material = material
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

function CarBuilder.build(settings: Settings.Vehicle): Model
	local model = Instance.new("Model")
	model.Name = "Car"

	-- All the mass sits in one box around the centre of mass, sized for a real car's inertia.
	local com = settings.centerOfMass
	local chassis = Instance.new("Part")
	chassis.Name = "Chassis"
	chassis.Size = Vector3.new(1.8, 1.0, 4.5) / M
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

	local function attach(part: BasePart, name: string)
		part.Name = name
		part.Parent = model
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = chassis
		weld.Part1 = part
		weld.Parent = part
	end

	local function box(name: string, size: Vector3, cf: CFrame, color: Color3, material: Enum.Material?): Part
		local part = Instance.new("Part")
		part.Size = size / M
		part.CFrame = cf
		finish(part, color, material or Enum.Material.SmoothPlastic)
		attach(part, name)
		return part
	end

	-- size is width, height, length. A wedge is tall at its back; flip it to be tall at its front.
	local function wedge(name: string, size: Vector3, cf: CFrame, flip: boolean, color: Color3, material: Enum.Material?)
		local part = Instance.new("WedgePart")
		part.Size = size / M
		part.CFrame = if flip then cf * CFrame.Angles(0, math.pi, 0) else cf
		finish(part, color, material or Enum.Material.SmoothPlastic)
		attach(part, name)
		return part
	end

	-- Collision hull, above the kerbs so the suspension does the work.
	for _, hull in { { 1.78, 0.5, 4.4, 0.55, 0.12 }, { 1.4, 0.5, 2.0, 1.05, -0.2 } } do
		local part = box("Hull", Vector3.new(hull[1], hull[2], hull[3]), at(0, hull[4], hull[5]), TRIM)
		part.Transparency = 1
		part.CanCollide = true
		part.CanTouch = true
		part.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0.25, 0.1)
	end

	-- Lower body, leaving gaps for the wheels at +1.51 and -1.26 m.
	box("Floor", Vector3.new(1.3, 0.3, 4.2), at(0, 0.42, 0.12), TRIM)
	box("Body", Vector3.new(1.8, 0.46, 1.9), at(0, 0.5, 0.125), PAINT)
	box("Sill", Vector3.new(1.82, 0.1, 1.9), at(0, 0.24, 0.125), TRIM)
	box("Nose", Vector3.new(1.76, 0.36, 0.42), at(0, 0.45, 2.15), PAINT)
	box("Tail", Vector3.new(1.76, 0.46, 0.42), at(0, 0.55, -1.92), PAINT)
	box("Shoulder", Vector3.new(1.8, 0.1, 2.9), at(0, 0.78, -0.62), PAINT)
	wedge("Hood", Vector3.new(1.74, 0.2, 1.5), at(0, 0.73, 1.6), false, PAINT)
	box("Boot", Vector3.new(1.7, 0.06, 0.75), at(0, 0.86, -1.7), PAINT)
	box("Lip", Vector3.new(1.6, 0.04, 0.16), at(0, 0.92, -2.05), TRIM)
	box("FrontBumper", Vector3.new(1.78, 0.16, 0.14), at(0, 0.28, 2.36), TRIM)
	box("RearBumper", Vector3.new(1.78, 0.18, 0.12), at(0, 0.33, -2.14), TRIM)
	box("Grille", Vector3.new(0.9, 0.14, 0.04), at(0, 0.48, 2.37), TRIM)

	-- Cabin.
	wedge("Windscreen", Vector3.new(1.42, 0.44, 0.85), at(0, 1.05, 0.52), false, GLASS, Enum.Material.Glass)
	box("Cabin", Vector3.new(1.42, 0.44, 0.95), at(0, 1.05, -0.38), GLASS, Enum.Material.Glass)
	wedge("RearWindow", Vector3.new(1.42, 0.44, 0.8), at(0, 1.05, -1.255), true, GLASS, Enum.Material.Glass)
	box("Roof", Vector3.new(1.36, 0.05, 1.05), at(0, 1.29, -0.38), PAINT)
	for _, side in { -1, 1 } do
		box("DoorLine", Vector3.new(0.01, 0.42, 0.012), at(side * 0.902, 0.52, 0.75), TRIM)
		box("DoorLine", Vector3.new(0.01, 0.42, 0.012), at(side * 0.902, 0.52, -0.45), TRIM)
		box("DoorHandle", Vector3.new(0.02, 0.03, 0.16), at(side * 0.905, 0.68, -0.28), TRIM)
		box("Pillar", Vector3.new(0.04, 0.44, 0.08), at(side * 0.705, 1.05, -0.45), TRIM)
		box("Mirror", Vector3.new(0.2, 0.13, 0.1), at(side * 0.92, 0.93, 0.62), PAINT)
	end

	-- Lights. The client finds them by name and switches them.
	local function lamp(name: string, x: number, y: number, z: number, w: number, h: number, color: Color3)
		return box(name, Vector3.new(w, h, 0.05), at(x, y, z), color, Enum.Material.SmoothPlastic)
	end
	for _, side in { -1, 1 } do
		local head = lamp("Headlight", side * 0.66, 0.55, 2.36, 0.34, 0.12, Color3.fromRGB(255, 246, 225))
		local beam = Instance.new("SpotLight")
		beam.Face = Enum.NormalId.Front
		beam.Range = 60
		beam.Angle = 55
		beam.Brightness = 6
		beam.Color = Color3.fromRGB(255, 244, 220)
		beam.Shadows = true
		beam.Enabled = false
		beam.Parent = head
		local tail = lamp("TailLight", side * 0.62, 0.62, -2.14, 0.42, 0.11, Color3.fromRGB(120, 8, 12))
		local glow = Instance.new("SurfaceLight")
		glow.Face = Enum.NormalId.Back
		glow.Range = 14
		glow.Angle = 120
		glow.Color = Color3.fromRGB(255, 30, 25)
		glow.Enabled = false
		glow.Parent = tail
		local indicator = if side < 0 then "IndicatorLeft" else "IndicatorRight"
		lamp(indicator, side * 0.855, 0.47, 2.35, 0.09, 0.08, Color3.fromRGB(150, 80, 10))
		lamp(indicator, side * 0.855, 0.62, -2.13, 0.09, 0.11, Color3.fromRGB(150, 80, 10))
		lamp("ReverseLight", side * 0.35, 0.62, -2.14, 0.1, 0.09, Color3.fromRGB(190, 190, 190))
	end

	-- Wheels are drawn by the client: a hub part per wheel, spun and steered every frame.
	for _, axle in settings.axles do
		for _, side in { -1, 1 } do
			local name = axle.name .. (if side < 0 then "Left" else "Right")
			local wheel = Instance.new("Model")
			wheel.Name = name
			local cf = at(side * axle.trackWidth / 2, axle.wheelRadius, axle.position)
			local d = axle.wheelRadius * 2

			local function piece(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material, shape: Enum.PartType)
				local part = Instance.new("Part")
				part.Shape = shape
				part.Size = size / M
				part.CFrame = cf * offset
				finish(part, color, material)
				part.Anchored = true
				part.Parent = wheel
				return part
			end
			local cylinder, block = Enum.PartType.Cylinder, Enum.PartType.Block
			local metal = Color3.fromRGB(150, 153, 158)
			wheel.PrimaryPart =
				piece(Vector3.new(0.23, d, d), CFrame.identity, Color3.fromRGB(20, 20, 21), Enum.Material.Rubber, cylinder)
			piece(Vector3.new(0.235, d * 0.7, d * 0.7), CFrame.identity, Color3.fromRGB(48, 49, 52), Enum.Material.Metal, cylinder)
			for spoke = 0, 4 do
				local turn = CFrame.Angles(spoke * math.pi * 2 / 5, 0, 0)
				local out = turn * CFrame.new(side * 0.115 / M, d * 0.17 / M, 0)
				piece(Vector3.new(0.03, d * 0.34, 0.055), out, metal, Enum.Material.Metal, block)
			end
			piece(Vector3.new(0.25, 0.1, 0.1), CFrame.identity, metal, Enum.Material.Metal, cylinder)
			wheel.Parent = model
		end
	end
	return model
end

return CarBuilder
