--!strict
-- A proving ground for tuning the car: a long straight, a skid pad, a hill, bumps, ice and gravel.
local M = 0.28
local TestTrack = {}

function TestTrack.build(parent: Instance): CFrame
	local folder = Instance.new("Folder")
	folder.Name = "TestTrack"

	local function part(size: Vector3, cf: CFrame, color: Color3, material: Enum.Material): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.Size = size / M
		p.CFrame = CFrame.new(cf.Position / M) * cf.Rotation
		p.Color = color
		p.Material = material
		p.TopSurface = Enum.SurfaceType.Smooth
		p.Parent = folder
		return p
	end
	-- Paint has no collision, so the wheels never feel its edges.
	local function paint(size: Vector3, cf: CFrame)
		local p = part(size, cf, Color3.fromRGB(228, 228, 222), Enum.Material.SmoothPlastic)
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
	end
	local asphalt = Color3.fromRGB(58, 59, 62)

	-- Two kilometres of ground. Everything drivable sits on this one flat top at y = 0.
	for i = 0, 3 do
		part(Vector3.new(400, 1, 500), CFrame.new(0, -0.5, -250 - i * 500 + 250), asphalt, Enum.Material.Asphalt)
	end

	-- The straight: lane lines and a marker every 100 m.
	for i = 0, 149 do
		paint(Vector3.new(0.12, 0.06, 4), CFrame.new(-1.8, 0, -20 - i * 11))
	end
	for _, x in { -5.4, 1.8 } do
		for i = 0, 3 do
			paint(Vector3.new(0.12, 0.06, 412), CFrame.new(x, 0, -226 - i * 412))
		end
	end
	for i = 0, 16 do
		paint(Vector3.new(7.2, 0.06, 0.4), CFrame.new(-1.8, 0, -20 - i * 100))
		part(Vector3.new(0.3, 1.2, 0.3), CFrame.new(2.6, 0.6, -20 - i * 100), Color3.fromRGB(235, 120, 30), Enum.Material.SmoothPlastic)
	end

	-- Skid pad, 30 m radius.
	for i = 0, 71 do
		local a = i * math.pi * 2 / 72
		paint(Vector3.new(0.15, 0.06, 2.0), CFrame.new(60, 0, -80) * CFrame.Angles(0, a, 0) * CFrame.new(30, 0, 0))
	end

	-- Slalom cones: loose, so hitting them is harmless.
	for i = 0, 9 do
		local cone = part(Vector3.new(0.35, 0.6, 0.35), CFrame.new(-40, 0.3, -40 - i * 18), Color3.fromRGB(240, 95, 25), Enum.Material.SmoothPlastic)
		cone.Anchored = false
		cone.CustomPhysicalProperties = PhysicalProperties.new(0.05, 0.6, 0.2)
	end

	-- A 10 degree hill up and over, 5 m high.
	local slope, rise = math.rad(10), 5
	local run = rise / math.sin(slope)
	local flat = run * math.cos(slope)
	for _, side in { 1, -1 } do
		local cf = CFrame.new(-100, rise / 2, -100 - side * -(flat / 2 + 5)) * CFrame.Angles(side * slope, 0, 0) * CFrame.new(0, -0.5, 0)
		part(Vector3.new(10, 1, run), cf, asphalt, Enum.Material.Concrete)
	end
	part(Vector3.new(10, 1, 10.2), CFrame.new(-100, rise - 0.5, -100), asphalt, Enum.Material.Concrete)

	-- Speed bumps for the suspension.
	for i = 0, 7 do
		local bump = part(Vector3.new(8, 0.9, 0.9), CFrame.new(-70, -0.37, -60 - i * 9), Color3.fromRGB(200, 170, 50), Enum.Material.Concrete)
		bump.Shape = Enum.PartType.Cylinder
	end

	-- Ice and gravel. Laid 3 cm proud so the wheel rays find them first.
	part(Vector3.new(40, 0.1, 60), CFrame.new(60, -0.02, -180), Color3.fromRGB(190, 220, 235), Enum.Material.Ice)
	part(Vector3.new(40, 0.1, 60), CFrame.new(110, -0.02, -180), Color3.fromRGB(120, 104, 84), Enum.Material.Ground)

	folder.Parent = parent
	return CFrame.new(-3.6 / M, 0, -10 / M)
end

return TestTrack
