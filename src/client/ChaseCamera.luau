--!strict
-- Follows the direction of travel rather than the nose, so a drift is seen from the side.
local UserInputService = game:GetService("UserInputService")

local ChaseCamera = {}
ChaseCamera.__index = ChaseCamera

type View = { distance: number, height: number, look: number, eye: CFrame?, isInside: boolean? }
local VIEWS: { View } = {
	{ distance = 21, height = 7, look = 3.5 },
	{ distance = 30, height = 11, look = 3.5 },
	{ distance = 0, height = 0, look = 0, eye = CFrame.new(0, 2.5, -2.4) }, -- bonnet
	{ distance = 0, height = 0, look = 0, eye = CFrame.new(0, 2.27, 1.75), isInside = true },
}

-- driverX: studs from the centre line to the driver, positive to the right.
function ChaseCamera.new(chassis: BasePart, driverX: number)
	local look = chassis.CFrame.LookVector
	return setmetatable({
		chassis = chassis,
		driverX = driverX,
		view = 1,
		isInside = false,
		yaw = math.atan2(-look.X, -look.Z),
		height = chassis.Position.Y,
		orbit = 0,
		shake = 0,
		shakeTime = 0,
	}, ChaseCamera)
end

function ChaseCamera.next(self: any)
	self.view = self.view % #VIEWS + 1
	self.isInside = VIEWS[self.view].isInside == true
end

-- strength: 0 to 1.
function ChaseCamera.jolt(self: any, strength: number)
	self.shake = math.min(1, math.max(self.shake, strength))
end

local function turnTowards(from: number, to: number, share: number): number
	local difference = (to - from + math.pi) % (2 * math.pi) - math.pi
	return from + difference * share
end

function ChaseCamera.update(self: any, dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	self.shake *= math.exp(-5 * dt)
	self.shakeTime += dt * 24
	local t, power = self.shakeTime, self.shake * self.shake
	local jolt = CFrame.new(math.noise(t, 1) * power * 1.6, math.noise(t, 7) * power * 1.6, 0)
		* CFrame.Angles(math.noise(t, 13) * power * 0.09, math.noise(t, 19) * power * 0.07, math.noise(t, 23) * power * 0.12)
	local cf = self.chassis.CFrame
	local velocity = self.chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	local view = VIEWS[self.view]
	camera.FieldOfView = 68 + 16 * math.clamp(speed / 240, 0, 1)

	-- Hold the right mouse button to look around.
	if UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		self.orbit -= UserInputService:GetMouseDelta().X * 0.006
	else
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		self.orbit *= math.exp(-6 * dt)
	end

	if view.eye then
		local offset = if view.isInside then CFrame.new(self.driverX, 0, 0) else CFrame.identity
		camera.CFrame = cf * offset * view.eye * CFrame.Angles(0, self.orbit, 0) * CFrame.Angles(math.rad(-3), 0, 0) * jolt
		return
	end

	local look = cf.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	if speed > 12 and look:Dot(velocity) > 0 then
		local travel = math.atan2(-velocity.X, -velocity.Z)
		heading = turnTowards(heading, travel, 0.6)
	end
	self.yaw = turnTowards(self.yaw, heading, 1 - math.exp(-7 * dt))
	self.height += (cf.Position.Y - self.height) * (1 - math.exp(-12 * dt))

	local target = Vector3.new(cf.Position.X, self.height + view.look, cf.Position.Z)
	local back = CFrame.Angles(0, self.yaw + self.orbit, 0).LookVector * -view.distance
	local wanted = target + back + Vector3.new(0, view.height - view.look, 0)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { self.chassis.Parent }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(target, wanted - target, params)
	camera.CFrame = CFrame.lookAt(if hit then hit.Position + hit.Normal * 0.5 else wanted, target) * jolt
end

return ChaseCamera
