--!strict
-- Follows the direction of travel rather than the nose, so a drift is seen from the side.
local UserInputService = game:GetService("UserInputService")

local ChaseCamera = {}
ChaseCamera.__index = ChaseCamera

type View = { distance: number, height: number, look: number, eye: CFrame?, isInside: boolean? }
local M = 0.28

-- From further off, from close by, from the hood and from the driver's seat.
local function viewsOf(car: any): { View }
	local far, eye, bonnet = car.far, car.eyeAt, car.bonnetAt
	return {
		{ distance = 21 * far, height = 7 * far, look = 3.5 * far },
		{ distance = 30 * far, height = 11 * far, look = 3.5 * far },
		{ distance = 0, height = 0, look = 0, eye = CFrame.new(0, bonnet.y / M, bonnet.z / M) },
		{ distance = 0, height = 0, look = 0, eye = CFrame.new(0, eye.y / M, eye.z / M), isInside = true },
	}
end

-- car: from Shared/Garage/Cars. driverX: studs from the centre line to the driver, positive to the right.
function ChaseCamera.new(chassis: BasePart, car: any, driverX: number)
	local look = chassis.CFrame.LookVector
	return setmetatable({
		chassis = chassis,
		driverX = driverX,
		views = viewsOf(car),
		view = 1,
		isInside = false,
		held = nil :: CFrame?, -- a place to stand in the garage
		at = CFrame.identity,
		lens = 50,
		sway = Vector2.zero,
		push = 0, -- in the garage: 1 dashes ahead, -1 has yet to arrive
		isCalm = false, -- stands still in the garage
		drift = 0,
		pull = 0, -- how hard the car speeds up, -1 to 1, a moment late
		bank = 0, -- the same sideways
		last = Vector3.zero,
		rough = 0, -- 0 to 1, how uneven the ground is
		rush = 0, -- 0 to 1, how hard the nitrous pushes
		trailer = nil :: any, -- what is in tow, from Shared/Garage/Trailers: something to stand behind
		wide = 0, -- deg, added to the lens by the player
		shaking = 1, -- share of the shaking the player wants
		isShowing = false, -- circles the car instead of following it
		circle = 0,
		showFrom = CFrame.identity,
		showFor = 0,
		yaw = math.atan2(-look.X, -look.Z),
		height = chassis.Position.Y,
		orbit = 0,
		shake = 0,
		shakeTime = 0,
	}, ChaseCamera)
end

-- Another car, with another seat.
function ChaseCamera.take(self: any, car: any, driverX: number)
	self.views, self.driverX = viewsOf(car), driverX
end

function ChaseCamera.next(self: any)
	self.view = self.view % #self.views + 1
	self.isInside = self.views[self.view].isInside == true
end

-- Forgets how the car moved, after it was lost.
function ChaseCamera.settle(self: any)
	self.pull, self.bank, self.last, self.rough, self.rush, self.lean, self.shake, self.orbit = 0, 0, Vector3.zero, 0, 0, 0, 0, 0
	self:show(false)
end

-- Circles the car, for a look at the wreck, or goes back to following it.
function ChaseCamera.show(self: any, isShowing: boolean)
	self.isShowing = isShowing
	local camera = workspace.CurrentCamera
	if isShowing and camera then
		local away = camera.CFrame.Position - self.chassis.Position
		self.circle = math.atan2(away.X, away.Z)
		self.showFrom, self.showFor = camera.CFrame, 0
	else
		-- Straight behind the fresh car.
		local look = self.chassis.CFrame.LookVector
		self.yaw = math.atan2(-look.X, -look.Z)
		self.height = self.chassis.Position.Y
		self.shake = 0
	end
end

-- Glides to a place and stays there, or jumps with isAtOnce. nil: back to the car.
function ChaseCamera.hold(self: any, frame: CFrame?, lens: number?, isAtOnce: boolean?)
	if self.held and not frame then
		self:show(false)
	end
	self.held = frame
	if frame then
		self.lens = lens or self.lens
		if isAtOnce then
			self.at = frame
		end
	end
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
	-- The mouse is held only while somebody looks around on the road. After a wreck there are buttons to press.
	local isLooking = not self.held and not self.isShowing and UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton2)
	if not self.held then
		UserInputService.MouseBehavior = if isLooking then Enum.MouseBehavior.LockCurrentPosition else Enum.MouseBehavior.Default
	end
	self.shake *= math.exp(-5 * dt)
	self.shakeTime += dt * 24
	local held = self.held
	if held then
		self.at = self.at:Lerp(held, 1 - math.exp(-7 * dt))
		-- Leans after the mouse a little, so that the room has depth.
		local screen = camera.ViewportSize
		local mouse = UserInputService:GetMouseLocation()
		local wanted = if UserInputService.MouseEnabled then Vector2.new(math.clamp(mouse.X / screen.X - 0.5, -0.5, 0.5), math.clamp(mouse.Y / screen.Y - 0.5, -0.5, 0.5)) else Vector2.zero
		self.sway = self.sway:Lerp(wanted, 1 - math.exp(-4 * dt))
		if self.isCalm then
			camera.CFrame, camera.FieldOfView = self.at, self.lens
			return
		end
		-- And breathes, as if somebody held it.
		self.drift += dt
		local t, push = self.drift, self.push
		local x, y = self.sway.X * 0.7 + math.sin(t * 0.31) * 0.10, -self.sway.Y * 0.4 + math.sin(t * 0.43) * 0.05
		camera.CFrame = self.at * CFrame.new(x, y, -push * 5) * CFrame.Angles(-self.sway.Y * 0.02 + math.sin(t * 0.27) * 0.0025, -self.sway.X * 0.035 + math.sin(t * 0.21) * 0.004, 0)
		camera.FieldOfView = self.lens + math.abs(push) * 16
		return
	end
	-- What the driver's neck would feel. The camera falls back when the car pulls and closes in when it brakes.
	local moving = self.chassis.AssemblyLinearVelocity
	local push = (moving - self.last) / math.max(dt, 1e-3)
	self.last = moving
	if push.Magnitude < 260 then
		local frame = self.chassis.CFrame
		self.pull += (math.clamp(push:Dot(frame.LookVector) / 40, -1.3, 1) - self.pull) * (1 - math.exp(-5 * dt))
		self.bank += (math.clamp(push:Dot(frame.RightVector) / 40, -1, 1) - self.bank) * (1 - math.exp(-4 * dt))
	end
	-- The road itself shakes a little at speed, and more off it.
	local pace = math.clamp(moving.Magnitude / 240, 0, 1)
	local hum = pace * pace * 0.022 + self.rough * math.clamp(moving.Magnitude / 60, 0, 1) * 0.05
	local t, power = self.shakeTime, math.max(self.shake * self.shake, self.rush * 0.045, hum) * self.shaking
	local jolt = CFrame.new(math.noise(t, 1) * power * 1.6, math.noise(t, 7) * power * 1.6, 0)
		* CFrame.Angles(math.noise(t, 13) * power * 0.09, math.noise(t, 19) * power * 0.07, math.noise(t, 23) * power * 0.12)
	local cf = self.chassis.CFrame
	local velocity = self.chassis.AssemblyLinearVelocity
	local speed = velocity.Magnitude
	if self.isShowing then
		self.circle += 0.22 * dt
		self.showFor += dt
		local middle = cf.Position + Vector3.new(0, 1.5, 0)
		local away = 19 + (if self.trailer then self.trailer.tail * 0.7 / M else 0)
		local out = Vector3.new(math.sin(self.circle) * away, away * 0.29, math.cos(self.circle) * away)
		local params = RaycastParams.new()
		params.FilterDescendantsInstances = { self.chassis.Parent }
		params.RespectCanCollide = true
		local hit = workspace:Raycast(middle, out, params)
		local at = if hit then hit.Position + hit.Normal * 0.5 else middle + out
		-- Glides over from wherever it was.
		local glide = math.min(self.showFor / 1.4, 1)
		camera.CFrame = (self.showFrom :: CFrame):Lerp(CFrame.lookAt(at, middle), glide * glide * (3 - 2 * glide)) * jolt
		camera.FieldOfView += (55 - camera.FieldOfView) * (1 - math.exp(-3 * dt))
		return
	end
	local view = self.views[self.view]
	self.lean = (self.lean or 0) + (self.rush - (self.lean or 0)) * (1 - math.exp(-5 * dt))
	camera.FieldOfView = 67 + self.wide + 21 * math.clamp(speed / 240, 0, 1) ^ 1.25 + 9 * self.lean + 2.5 * self.pull * self.shaking

	-- Hold the right mouse button to look around.
	if isLooking then
		self.orbit -= UserInputService:GetMouseDelta().X * 0.006
	else
		self.orbit *= math.exp(-6 * dt)
	end

	if view.eye then
		local offset = if view.isInside then CFrame.new(self.driverX, 0, 0) else CFrame.identity
		camera.CFrame = cf * offset * view.eye * CFrame.Angles(0, self.orbit, 0) * CFrame.Angles(math.rad(-3 - 0.9 * self.pull * self.shaking), 0, math.rad(1.6 * self.bank * self.shaking)) * CFrame.new(-0.10 * self.bank * self.shaking, 0, 0.12 * self.pull * self.shaking) * jolt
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
	local trailer = self.trailer
	local further, higher = if trailer then trailer.tail * 0.95 / M else 0, if trailer then trailer.height * 0.55 / M else 0
	local back = CFrame.Angles(0, self.yaw + self.orbit, 0).LookVector * -((view.distance + further) * (1 + (0.13 * self.pull + 0.05 * self.rush) * self.shaking))
	local wanted = target + back + Vector3.new(0, view.height + higher - view.look, 0)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { self.chassis.Parent }
	params.RespectCanCollide = true
	local hit = workspace:Raycast(target, wanted - target, params)
	camera.CFrame = CFrame.lookAt(if hit then hit.Position + hit.Normal * 0.5 else wanted, target) * CFrame.Angles(0, 0, math.rad(-1.5 * self.bank * self.shaking)) * jolt
end

return ChaseCamera
