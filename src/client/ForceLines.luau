--!strict
-- For the admins: the forces the physics works with, drawn over the car. Green is what each tire carries, orange what it
-- pushes along and across with, blue the strut, white the centre of mass, red the point the car turns about, and yellow
-- what a load in the bed does.
local ForceLines = {}
ForceLines.__index = ForceLines

local M = 0.28
local rgb = Color3.fromRGB
local LONG = 0.00011 -- m of line for a newton
local GREEN, ORANGE, BLUE, WHITE, RED, YELLOW = rgb(90, 220, 110), rgb(255, 140, 40), rgb(90, 160, 255), rgb(255, 255, 255), rgb(240, 60, 50), rgb(250, 220, 60)

function ForceLines.new(chassis: BasePart)
	local folder = Instance.new("Folder")
	folder.Name = "ForceLines"
	folder.Parent = workspace
	return setmetatable({ chassis = chassis, folder = folder, lines = {} :: { LineHandleAdornment }, used = 0, isOn = false }, ForceLines)
end

function ForceLines.show(self: any, isOn: boolean)
	self.isOn = isOn
	for _, line in self.lines do
		line.Visible = false
	end
end

-- From one place to another, both in the chassis' frame, in studs.
local function draw(self: any, from: Vector3, to: Vector3, color: Color3, thick: number)
	local way = to - from
	if way.Magnitude < 0.02 then
		return
	end
	self.used += 1
	local line = self.lines[self.used]
	if not line then
		line = Instance.new("LineHandleAdornment")
		line.Adornee = self.chassis
		line.AlwaysOnTop = true
		line.ZIndex = 2
		line.Parent = self.folder
		self.lines[self.used] = line
	end
	line.CFrame = CFrame.lookAt(from, to, if math.abs(way.Unit.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis)
	line.Length, line.Thickness, line.Color3, line.Visible = way.Magnitude, thick, color, true
end

function ForceLines.update(self: any, vehicle: any)
	if not self.isOn then
		return
	end
	self.used = 0
	local com = vehicle.settings.centerOfMass
	local state = vehicle.body:read()
	local function inside(p: vector): Vector3
		return Vector3.new(vector.dot(p, state.right), vector.dot(p, state.up), -vector.dot(p, state.forward))
	end
	local turns, count, center = Vector3.zero, 0, vehicle.settings.turnCenter
	for _, wheel in vehicle.wheels do
		local m = wheel.localMount
		local mount = Vector3.new(m.x - com.x, m.y - com.y, com.z - m.z) / M
		local hub = mount - Vector3.new(0, wheel.springLength / M, 0)
		local foot = hub - Vector3.new(0, wheel.radius / M, 0)
		draw(self, mount, hub, BLUE, 5)
		draw(self, hub, foot, BLUE:Lerp(WHITE, 0.6), 2)
		if wheel.isGrounded then
			draw(self, foot, foot + inside(vector.create(0, wheel.load * LONG, 0)) / M, GREEN, 5)
			local ahead = wheel.ahead
			local push = ahead * wheel.forceAlong + vector.create(ahead.z, 0, -ahead.x) * wheel.forceAcross
			draw(self, foot, foot + inside(push * LONG * 1.6) / M, ORANGE, 7)
		end
		if math.abs(wheel.steerAngle) > 0.8 then
			-- Every steered wheel stands square to a line that runs through the same spot.
			local x = m.x + (m.z - center) / math.tan(math.rad(wheel.steerAngle))
			turns += Vector3.new(x, 0, 0)
			count += 1
		end
	end
	draw(self, Vector3.new(0, -0.9, 0), Vector3.new(0, 0.9, 0), WHITE, 6)
	draw(self, Vector3.new(-0.9, 0, 0), Vector3.new(0.9, 0, 0), WHITE, 6)
	if count > 0 then
		local x = math.clamp(turns.X / count, -40, 40)
		local at = Vector3.new(x - com.x, 0.05 - com.y, com.z - center) / M
		draw(self, at, at + Vector3.new(0, 5, 0), RED, 8)
		for _, wheel in vehicle.wheels do
			local m = wheel.localMount
			draw(self, at, Vector3.new(m.x - com.x, 0.05 - com.y, com.z - m.z) / M, RED, 2)
		end
	end
	local load = inside(vehicle.loadForce)
	if load.Magnitude > 50 then
		local bed = Vector3.new(0, 0.75 - com.y, com.z + 1.85) / M
		draw(self, bed + Vector3.new(0, 4, 0), bed + Vector3.new(0, 4, 0) + load * LONG * 1.6 / M, YELLOW, 8)
	end
	for i = self.used + 1, #self.lines do
		self.lines[i].Visible = false
	end
end

return ForceLines
