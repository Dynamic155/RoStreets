--!strict
-- The whole car. simulate(dt) runs once per fixed physics step.
local Axle = require("./Axle")
local Drive = require("./Drive")
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local SteerLimit = require("./SteerLimit")
local Types = require("./Types")
local Wheel = require("./Wheel")

local clamp01, lerp, inverseLerp = MathUtil.clamp01, MathUtil.lerp, MathUtil.inverseLerp
local moveTowards, fade, signPos = MathUtil.moveTowards, MathUtil.fade, MathUtil.signPos
local slideAngleOf, DEG = MathUtil.slideAngle, MathUtil.DEG

local AIR_DENSITY = 1.225
local BURNOUT_REAR_SHARE = 0.7
local MIN_SLIDE_SPEED_SQUARED = 1
local LIFT_THROTTLE = 0.15
local CONTROL_THROTTLE = 0.3

local Vehicle = {}
Vehicle.__index = Vehicle

function Vehicle.new(body: Types.Body, settings: Settings.Vehicle, assists: Settings.Assists)
	local axles: { Axle.Axle } = {}
	local wheels: { Wheel.Wheel } = {}
	local driveTotal, rearDriveTotal = 0, 0
	local peakGrip, peakSlipAngle, track, rearmost = math.huge, math.huge, math.huge, math.huge
	for _, s in settings.axles do
		local isRear = s.position < settings.centerOfMass.z
		local axle = Axle.new(s, isRear)
		table.insert(axles, axle)
		table.insert(wheels, axle.left)
		table.insert(wheels, axle.right)
		driveTotal += s.driveShare
		rearDriveTotal += if isRear then s.driveShare else 0
		peakGrip = math.min(peakGrip, s.tire.lateral.peakValue)
		peakSlipAngle = math.min(peakSlipAngle, axle.peakSlipAngle)
		track = math.min(track, s.trackWidth)
		rearmost = math.min(rearmost, s.position)
	end
	local rollover = track / (2 * math.max(settings.centerOfMass.y, 0.01))
	local rollGrip = if rollover < peakGrip then 0.8 * rollover else math.huge

	return setmetatable({
		body = body,
		settings = settings,
		assists = assists,
		axles = axles,
		wheels = wheels,
		drive = Drive.new(settings.engine, settings.gearbox),
		steerLimit = SteerLimit.new(settings.turningCircle / 2, peakGrip, peakSlipAngle, rollGrip),
		input = { throttle = 0, brake = 0, handbrake = 0, burnout = 0, steer = 0 } :: Types.Input,

		driveTotal = driveTotal,
		rearDriveTotal = rearDriveTotal,
		hasDrivenFront = driveTotal - rearDriveTotal > 0,
		hasDrivenRear = rearDriveTotal > 0,
		peakSlipAngle = peakSlipAngle,
		rollGrip = rollGrip,
		rearAxlePosition = rearmost,

		groundVelocity = vector.zero,
		speedForward = 0,
		travelSpeed = 0,
		acceleration = 0,
		slideAngle = 0,
		driftIntent = 0,
		driftControl = 0,
		counterSteerSide = 1,
		rearCounterSteered = 0,
		handbrakeHeld = 0,
		handbrakeSpeed = 0,
		burnoutToRear = 0,
	}, Vehicle)
end

export type Vehicle = typeof(Vehicle.new(nil :: any, nil :: any, nil :: any))

-- After a respawn. The caller moves the body.
function Vehicle.reset(self: Vehicle)
	self.drive:reset()
	self.groundVelocity = vector.zero
	self.speedForward, self.travelSpeed, self.acceleration = 0, 0, 0
	self.slideAngle, self.driftIntent, self.driftControl = 0, 0, 0
	self.rearCounterSteered, self.handbrakeHeld = 0, 0
	for _, wheel in self.wheels do
		wheel.angularVelocity, wheel.shownAngularVelocity = 0, 0
		wheel.longitudinalGrip, wheel.lateralGrip = 0, 0
		wheel.hasOwnSpin = false
	end
end

local function isMoving(v: vector): boolean
	return v.x * v.x + v.z * v.z > MIN_SLIDE_SPEED_SQUARED
end

-- How far the driver asks to slide: handbrake or burnout.
local function updateDriftIntent(self: Vehicle, request: number, velocity: vector, rearSlide: number, dt: number)
	if request > 0 then
		self.driftIntent = moveTowards(self.driftIntent, 1, 3.3 * request * dt)
	elseif not (isMoving(velocity) and rearSlide >= self.peakSlipAngle) then
		self.driftIntent = moveTowards(self.driftIntent, 0, dt)
	end
end

-- How much the driver shows they hold the slide on purpose.
local function updateDriftControl(
	self: Vehicle,
	input: Types.Input,
	velocity: vector,
	rearVelocity: vector,
	rearSlide: number,
	slideRate: number,
	dt: number
)
	local isSliding = isMoving(velocity) and rearSlide >= lerp(20, 8, self.driftIntent * self.assists.drift)
	local towardsSlide = input.steer * signPos(rearVelocity.x) * signPos(rearVelocity.z)
	local backsOff = input.brake > 0.1 or input.throttle < LIFT_THROTTLE or (towardsSlide < -0.5 and slideRate > 0)
	if not isSliding or backsOff then
		self.driftControl = moveTowards(self.driftControl, 0, 4 * dt)
	elseif towardsSlide > 0.5 and input.throttle >= CONTROL_THROTTLE then
		self.driftControl = moveTowards(self.driftControl, 1, (if self.driftIntent > 0.5 then 3.3 else 1) * dt)
	end
end

local function counterSteerShare(self: Vehicle, steer: number, rearCounterSlide: number, velocity: vector, dt: number)
	local rearShare = inverseLerp(0, 1, rearCounterSlide)
	if rearShare > 0 then
		self.counterSteerSide = signPos(steer)
	end
	self.rearCounterSteered = math.max(rearShare, moveTowards(self.rearCounterSteered, 0, dt / 1.5))
	local heading = math.atan2(math.abs(velocity.x), velocity.z) * DEG
	local share = if steer * self.counterSteerSide > 0 then self.rearCounterSteered else 0
	return share * inverseLerp(90, 75, heading)
end

-- Lets the handbrake go before the slide grows past what counter-steering can catch.
local function limitHandbrake(self: Vehicle, handbrake: number, velocity: vector, yawRate: number, slideRate: number, dt: number)
	if handbrake <= 0 then
		self.handbrakeHeld = 0
		return 0
	end
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	if self.handbrakeHeld == 0 then
		self.handbrakeSpeed = speed
	end
	self.handbrakeHeld += dt
	local strength = inverseLerp(50 / 3.6, 80 / 3.6, self.handbrakeSpeed)
		* (1 - inverseLerp(0.8, 1.5, self.handbrakeHeld))
		* self.assists.drift
	local slide = self.slideAngle + 0.2 * math.max(0, slideRate)
	handbrake *= lerp(1, 1 - inverseLerp(20, 30, slide), strength)
	if self.assists.steering > 0 and self.rollGrip < math.huge then
		local lateral = math.abs(yawRate) * speed / (self.rollGrip * self.body.gravity)
		handbrake *= lerp(1, 1 - inverseLerp(0.6, 1, lateral), self.assists.steering)
	end
	return handbrake
end

-- Share of drive torque a drift leaves, so full throttle does not spin the car.
local function driftDrive(self: Vehicle, counterSteer: number, velocity: vector, slideRate: number): number
	if not isMoving(velocity) then
		return 1
	end
	local control = self.driftControl * self.assists.drift
	local slide = self.slideAngle + 0.15 * math.max(0, slideRate)
	local share = lerp(1, lerp(0.2, 0.35, control), inverseLerp(lerp(45, 50, control), lerp(60, 70, control), slide))
	return lerp(1, share, counterSteer)
end

local function drivenWheels(self: Vehicle): Drive.Wheels
	local shown, turning, rolling, peakSlip = 0, 0, 0, 1
	local grounded = false
	for _, axle in self.axles do
		local share = axle.settings.driveShare
		if share > 0 then
			local weight = share / self.driveTotal / 2
			for _, wheel in { axle.left, axle.right } do
				shown += wheel.shownAngularVelocity * weight
				turning += wheel:turningSpeed() * weight
				rolling += wheel.forwardSpeed / wheel.radius * weight
				grounded = grounded or wheel.isGrounded
			end
			peakSlip = math.min(peakSlip, axle.peakSlip)
		end
	end
	return { shown = shown, turning = turning, rolling = rolling, grounded = grounded, peakSlip = peakSlip }
end

local function updateSpeed(self: Vehicle, state: Types.State, dt: number)
	local sum, grounded = vector.zero, 0
	for _, wheel in self.wheels do
		if wheel.isGrounded then
			sum += wheel.groundVelocity
			grounded += 1
		end
	end
	self.groundVelocity = if grounded > 0 then sum / grounded else vector.zero
	local relative = state.velocity - self.groundVelocity
	local previous = self.speedForward
	self.speedForward = vector.dot(relative, state.forward)
	self.acceleration = (self.speedForward - previous) / dt
	self.travelSpeed = self.speedForward
	if self.speedForward < 0 then
		-- Fast and well off the axis is a slide with the tail swung round, not reversing.
		local sideways = vector.dot(relative, state.right)
		local planar = math.sqrt(self.speedForward ^ 2 + sideways ^ 2)
		if planar >= 2 and math.abs(sideways) > -self.speedForward * 0.577 then
			self.travelSpeed = planar
		end
	end
end

function Vehicle.simulate(self: Vehicle, dt: number)
	local settings, assists, body = self.settings, self.assists, self.body
	local raw = self.input
	local input: Types.Input = {
		throttle = math.clamp(raw.throttle, -1, 1),
		brake = clamp01(raw.brake),
		handbrake = clamp01(raw.handbrake),
		burnout = clamp01(raw.burnout),
		steer = math.clamp(raw.steer, -1, 1),
	}
	local state = body:read()
	local com = settings.centerOfMass
	local comWorld = state.position + state.right * com.x + state.up * com.y + state.forward * com.z

	local function toLocal(v: vector): vector
		return vector.create(vector.dot(v, state.right), vector.dot(v, state.up), vector.dot(v, state.forward))
	end
	local velocity = toLocal(state.velocity - self.groundVelocity)
	local angularVelocity = toLocal(state.angularVelocity)
	local rearVelocity = velocity + vector.cross(angularVelocity, vector.create(0, 0, self.rearAxlePosition) - com)
	local previousSlide = self.slideAngle
	self.slideAngle = slideAngleOf(velocity)
	local rearSlide = slideAngleOf(rearVelocity)
	local slideRate = (self.slideAngle - previousSlide) / dt

	-- What the driver wants.
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	local burnoutSlide = input.burnout * math.max(input.brake, inverseLerp(20 / 3.6, 10 / 3.6, speed))
	updateDriftIntent(self, math.max(input.handbrake, burnoutSlide), velocity, rearSlide, dt)
	updateDriftControl(self, input, velocity, rearVelocity, rearSlide, slideRate, dt)
	local rearCounterSlide = if input.steer * rearVelocity.x * rearVelocity.z > 0 then rearSlide else 0
	local counterSteer = counterSteerShare(self, input.steer, rearCounterSlide, velocity, dt)

	-- Steering, then wheel contacts with the new angles.
	local steering = assists.steering * (1 - inverseLerp(-1, -3, self.travelSpeed))
	local steer = input.steer
	if steering > 0 then
		local rearSlip, surface = 0, 1
		for _, axle in self.axles do
			for _, wheel in { axle.left, axle.right } do
				if axle.isRear then
					rearSlip = math.max(rearSlip, wheel.slipAngle)
				end
				surface = math.min(surface, wheel.surfaceGrip)
			end
		end
		local free = counterSteer
			* inverseLerp(0.5 * self.peakSlipAngle, self.peakSlipAngle, math.max(rearCounterSlide, self.slideAngle))
		local limited = self.steerLimit:limit(
			steer, velocity, angularVelocity.y, rearSlip, self.driftIntent, free, surface, body.gravity, dt
		)
		steer = fade(steer, limited, steering)
	end
	for _, axle in self.axles do
		axle:steer(steer, settings.turningCircle / 2, settings.turnCenter)
		if steering > 0 then
			local closing = counterSteer * math.max(0, -slideRate) * 0.1
			if counterSteer > 0 and assists.drift > 0 then
				local hold = self.driftControl
					* inverseLerp(LIFT_THROTTLE, CONTROL_THROTTLE, input.throttle)
					* assists.drift
					* inverseLerp(0, self.peakSlipAngle, rearSlide)
				local slideAhead = self.slideAngle + 0.1 * math.max(0, slideRate)
				closing += counterSteer * hold * 1.5 * math.max(0, 40 - slideAhead)
			end
			axle:limitSteer(
				velocity, angularVelocity, com, (1 - self.driftIntent) * steering, counterSteer * steering, closing
			)
		end
		axle:updateContacts(body, state, comWorld)
	end

	local handbrake = limitHandbrake(self, input.handbrake, velocity, angularVelocity.y, slideRate, dt)

	-- Drive torque, from the wheel speeds of the previous step.
	self.burnoutToRear = if self.hasDrivenFront and self.hasDrivenRear then input.burnout * self.driftIntent else 0
	local driveTorque =
		self.drive:simulate(drivenWheels(self), input.throttle, self.travelSpeed, self.driftIntent, dt)
	if settings.speedLimit > 0 and driveTorque * self.speedForward > 0 then
		driveTorque *= inverseLerp(settings.speedLimit, settings.speedLimit - 2, math.abs(self.speedForward) * 3.6)
	end
	local drivelineInertia = self.drive:inertia()

	local drifting = if assists.drift > 0 and not self.hasDrivenFront and input.throttle ~= 0
		then fade(1, driftDrive(self, math.abs(input.steer) * counterSteer, velocity, slideRate), assists.drift)
		else 1
	local rearAssists: Types.AssistState = {
		driftIntent = self.driftIntent,
		tractionBrakeRelease = self.driftIntent,
		traction = assists.traction,
		antiLock = assists.brakes,
		corneringBrakes = (1 - self.driftIntent) * assists.brakes,
		driftDrive = drifting,
		driftGrip = self.driftControl * assists.drift,
	}
	local frontAssists: Types.AssistState = {
		driftIntent = self.driftIntent,
		tractionBrakeRelease = self.driftIntent * (1 - self.burnoutToRear),
		traction = assists.traction,
		antiLock = assists.brakes,
		corneringBrakes = 0,
		driftDrive = drifting,
		driftGrip = 0,
	}

	for _, axle in self.axles do
		local s = axle.settings
		local share = if self.driveTotal > 0 then s.driveShare / self.driveTotal else 0
		if self.burnoutToRear > 0 then
			local axlesShare = if axle.isRear then self.rearDriveTotal else self.driveTotal - self.rearDriveTotal
			local split = if axle.isRear then BURNOUT_REAR_SHARE else 1 - BURNOUT_REAR_SHARE
			share = lerp(share, s.driveShare / axlesShare * split, self.burnoutToRear)
		end
		-- Line lock: a burnout frees the driven axle and holds the other.
		local spinsInBurnout = s.driveShare > 0 and (axle.isRear or not self.hasDrivenRear)
		local brake = if spinsInBurnout then input.brake * (1 - input.burnout) else input.brake
		axle:simulate(
			driveTorque * share,
			drivelineInertia * share,
			settings.maxBrakeTorque * brake * s.brakeShare,
			settings.maxHandbrakeTorque * handbrake * s.handbrakeShare,
			if axle.isRear then rearAssists else frontAssists,
			dt
		)
	end

	-- Air drag through the centre of mass, then every wheel's force at its contact.
	local force = state.velocity * (-0.5 * AIR_DENSITY * settings.dragArea * vector.magnitude(state.velocity))
	local torque = vector.zero
	for _, wheel in self.wheels do
		if wheel.isGrounded then
			force += wheel.force
			torque += vector.cross(wheel.contactPoint - comWorld, wheel.force)
		end
	end
	body:apply(force, torque)
	updateSpeed(self, state, dt)
end

return Vehicle
