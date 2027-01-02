--!strict
--!native
--!optimize 2
-- The whole car. simulate(dt) runs once per fixed physics step, and works through that step in ten smaller ones:
-- wheels, tires, springs and body all move together 600 times a second, faster than the wheels can shake.
-- Roblox's own body then gets the mean force, which takes it to the same place.
local Banks = require("./Banks")
local Drive = require("./Drive")
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local SteerLimit = require("./SteerLimit")
local Types = require("./Types")
local Wheel = require("./Wheel")

local clamp01, lerp, inverseLerp = MathUtil.clamp01, MathUtil.lerp, MathUtil.inverseLerp
local moveTowards, fade, signPos = MathUtil.moveTowards, MathUtil.fade, MathUtil.signPos
local slideAngleOf, DEG = MathUtil.slideAngle, MathUtil.DEG

local SMALL_STEPS = 10
local AIR_DENSITY = 1.225
local BURNOUT_REAR_SHARE = 0.7
local STABILITY_BRAKE = 1500 -- N m
local CLUTCH_PLATES = 55 -- N m per rad/s between the wheels of a limited-slip axle
local MIN_SLIDE_SPEED_SQUARED = 1
local NITRO_PUSH = 0.75 -- extra torque on nitrous
local SLING_PUSH = 0.55 -- and in a slingshot
local SHELTER = 0.5 -- share of the drag that is gone right behind another car
local LIFT_THROTTLE = 0.15
local CONTROL_THROTTLE = 0.3
local TURN_IN_TORQUE = 1500 -- N m, most the active differential moves to the outer wheel
local TURN_IN_GAIN = 5600 -- N m per rad/s the body lags behind the steering
-- At speed a real car takes its time to change lanes. This one is quicker than that: its tires hold harder sideways the
-- faster it goes, and the body is helped round until it turns as fast as the wheels ask for.
local BITE_FROM, BITE_TO = 60 / 3.6, 170 / 3.6 -- m/s
local BITE, BITE_TALL = 0.6, 0.22 -- for a car, and for something that would tip over
local FOLLOW, FOLLOW_MOST = 7, 3.2 -- rad/s2 for a rad/s it lags behind, and at most
local FRONT_BITE = 1.9 -- deg past its best angle a steered wheel may point; the front bites harder on turn-in

-- The drift helper. Steering in opens the drift up, steering against it closes it.
local DRIFT_ANGLE, DRIFT_OPEN, DRIFT_CLOSE = 33, 11, 13 -- deg
local DRIFT_PULL, DRIFT_CALM = 9, 4.5 -- rad/s2 for a rad off the angle, and for a rad/s
local DRIFT_MOST = 3.2 -- rad/s2, most it turns the body

-- Counter-steering for those who have only keys: the front wheels look where the car is going, the driver steers around
-- that, and the body is held back before the slide turns into a spin. It never opens a drift up and never holds one.
local CATCH_FROM, CATCH_FULL = 6, 16 -- deg of slide
local CATCH_FOLLOW, CATCH_ASK = 0.85, 0.5 -- of the way the car goes, and of the driver's own steering
local CATCH_LIMIT, CATCH_ROOM = 40, 9 -- deg the slide may grow to, and how much more or less steering makes of it
local CATCH_PULL, CATCH_MOST = 9, 5 -- rad/s2 for a rad too far, and at most

export type Axle = {
	settings: Settings.Axle,
	isRear: boolean,
	left: Wheel.Wheel,
	right: Wheel.Wheel,
	peakSlip: number,
	peakSlipAngle: number,
}

local Vehicle = {}
Vehicle.__index = Vehicle

local function newAxle(s: Settings.Axle, isRear: boolean): Axle
	return {
		settings = s,
		isRear = isRear,
		left = Wheel.new(s, -1),
		right = Wheel.new(s, 1),
		peakSlip = s.tire.peakSlip,
		peakSlipAngle = s.tire.peakAngle,
	}
end

function Vehicle.new(body: Types.Body, settings: Settings.Vehicle, assists: Settings.Assists)
	local axles: { Axle } = {}
	local wheels: { Wheel.Wheel } = {}
	local driveTotal, rearDriveTotal = 0, 0
	local peakGrip, peakSlipAngle, track, rearmost = math.huge, math.huge, math.huge, math.huge
	for _, s in settings.axles do
		local isRear = s.position < settings.centerOfMass.z
		local axle = newAxle(s, isRear)
		table.insert(axles, axle)
		table.insert(wheels, axle.left)
		table.insert(wheels, axle.right)
		driveTotal += s.driveShare
		rearDriveTotal += if isRear then s.driveShare else 0
		peakGrip = math.min(peakGrip, s.tire.gripAcross)
		peakSlipAngle = math.min(peakSlipAngle, axle.peakSlipAngle)
		track = math.min(track, s.trackWidth)
		rearmost = math.min(rearmost, s.position)
	end
	local rollover = track / (2 * math.max(settings.centerOfMass.y, 0.01))
	local rollGrip = if rollover < peakGrip then 0.8 * rollover else math.huge
	local sprung = Settings.sprungMass(settings)
	local b = settings.inertiaBox

	return setmetatable({
		body = body,
		sprungMass = sprung,
		inertia = vector.create(b.y * b.y + b.z * b.z, b.x * b.x + b.z * b.z, b.x * b.x + b.y * b.y) * (sprung / 12),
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

		speedForward = 0,
		travelSpeed = 0,
		acceleration = 0,
		slideAngle = 0,
		stability = 0, -- 0..1, how hard stability control works
		driftIntent = 0,
		driftControl = 0,
		nitro = 0, -- 0..1, how much nitrous goes into the engine
		wake = 0, -- 0..1, how sheltered the car is from the air
		sling = 0, -- 0..1, the push on pulling out of a slipstream
		driftHold = 0, -- 0..1, how far the drift helper has taken hold
		caught = 0, -- how much of the steering is the counter-steering helper's
		counterSteerSide = 1,
		rearCounterSteered = 0,
		handbrakeHeld = 0,
		handbrakeSpeed = 0,
		burnoutToRear = 0,
		-- What a load pushes the body with: world axes, about the centre of mass. See Cargo.
		loadForce = vector.zero,
		loadTorque = vector.zero,
		-- Where its outside can touch a steep bank, from Banks.corners, and what the bank did in the last step.
		corners = nil :: { vector }?,
		wallForce = vector.zero,
		wallTorque = vector.zero,
		isTowing = false, -- nobody helps to hold a slide with a trailer on
	}, Vehicle)
end

export type Vehicle = typeof(Vehicle.new(nil :: any, nil :: any, nil :: any))

-- After a respawn. The caller moves the body.
function Vehicle.reset(self: Vehicle)
	self.drive:reset()
	self.speedForward, self.travelSpeed, self.acceleration = 0, 0, 0
	self.nitro, self.wake, self.sling = 0, 0, 0
	self.slideAngle, self.driftIntent, self.driftControl, self.driftHold = 0, 0, 0, 0
	self.caught = 0
	self.rearCounterSteered, self.handbrakeHeld, self.handbrakeSpeed, self.counterSteerSide = 0, 0, 0, 1
	self.stability, self.burnoutToRear = 0, 0
	self.steerLimit:reset()
	self.input.throttle, self.input.brake, self.input.handbrake, self.input.burnout, self.input.steer = 0, 0, 0, 0, 0
	self.loadForce, self.loadTorque = vector.zero, vector.zero
	self.wallForce, self.wallTorque = vector.zero, vector.zero
	for _, wheel in self.wheels do
		wheel:reset()
	end
end

local function isMoving(v: vector): boolean
	return v.x * v.x + v.z * v.z > MIN_SLIDE_SPEED_SQUARED
end

-- How far the driver asks to slide: handbrake or burnout.
local function updateDriftIntent(self: Vehicle, request: number, velocity: vector, rearSlide: number, isCountering: boolean, dt: number)
	if request > 0 then
		self.driftIntent = moveTowards(self.driftIntent, 1, 3.3 * request * dt)
	elseif not (isMoving(velocity) and rearSlide >= self.peakSlipAngle) then
		self.driftIntent = moveTowards(self.driftIntent, 0, 2 * dt)
	elseif not isCountering and self.driftHold < 0.5 then
		-- Sliding, but not steering against it: the driver wants the car back, not a spin.
		self.driftIntent = moveTowards(self.driftIntent, 0, 3.5 * dt)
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

-- Holding the throttle in a slide that was asked for keeps it going. Lifting off, braking or running straight ends it.
local function updateDriftHold(self: Vehicle, input: Types.Input, velocity: vector, rearSlide: number, dt: number)
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	local isDriving = input.throttle >= CONTROL_THROTTLE and input.brake < 0.1
	local isSliding = velocity.z > 0 and speed > 6 and rearSlide >= (if self.driftHold > 0 then 5 else 8)
	if self.assists.drift > 0 and not self.isTowing and isDriving and isSliding and (self.driftHold > 0 or self.driftIntent > 0.5) then
		self.driftHold = moveTowards(self.driftHold, 1, 5 * dt)
		-- Whoever holds it this way means it, with or without steering against it.
		self.driftControl = math.max(self.driftControl, self.driftHold)
	else
		self.driftHold = moveTowards(self.driftHold, 0, 6 * dt)
	end
end

-- The turning force that keeps the body at its drift angle, N m about the car's up axis.
local function driftTorque(self: Vehicle, steer: number, velocity: vector, slideRate: number): number
	local strength = self.driftHold * self.assists.drift
	if strength <= 0 then
		return 0
	end
	local way = -signPos(velocity.x) -- the way the drift turns: 1 right
	local wish = steer * way
	local angle = DRIFT_ANGLE + (if wish > 0 then DRIFT_OPEN else DRIFT_CLOSE) * wish
	local turn = (angle - self.slideAngle) / DEG * DRIFT_PULL - slideRate / DEG * DRIFT_CALM
	local grounded = 0
	for _, wheel in self.wheels do
		grounded += if wheel.isGrounded then 0.25 else 0
	end
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	return way * math.clamp(turn, -DRIFT_MOST, DRIFT_MOST) * self.inertia.y * strength * grounded * inverseLerp(6, 11, speed)
end

-- Returns the steering with the helper's own in it, and the turning force that stops a spin, N m about the up axis.
local function catchSlide(self: Vehicle, steer: number, asked: number, handbrake: number, velocity: vector, angularVelocity: vector, rearSlide: number, slideRate: number, upright: number, dt: number): (number, number)
	local help = self.assists.counter or 0
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	local grounded = 0
	for _, wheel in self.wheels do
		grounded += if wheel.isGrounded then 0.25 else 0
	end
	local wanted = if help <= 0 or self.isTowing or grounded < 0.75
		then 0
		else help
			* inverseLerp(3, 6, speed)
			* inverseLerp(CATCH_FROM, CATCH_FULL, math.max(self.slideAngle, rearSlide))
			* inverseLerp(125, 100, self.slideAngle) -- too late for it, or rolling backwards on purpose
			* inverseLerp(0.95, 0.985, upright) -- on a bank there is other trouble
			* (1 - self.driftHold * self.assists.drift) -- the other helper has it
	self.caught = moveTowards(self.caught, wanted, 6 * dt)
	if self.caught <= 0 then
		return steer, 0
	end
	local axle = self.axles[1].settings
	local front = velocity + vector.cross(angularVelocity, vector.create(0, 0, axle.position) - self.settings.centerOfMass)
	local lock = math.atan2(math.abs(axle.position - self.settings.turnCenter), self.settings.turningCircle / 2) * DEG
	local travel = math.atan2(front.x, math.max(front.z, 0.5)) * DEG
	local mixed = math.clamp(math.clamp(travel / lock, -1, 1) * CATCH_FOLLOW + asked * CATCH_ASK, -1, 1)
	if self.rollGrip < math.huge then
		-- A tall one would trip over its own wheels: no more of it than it can stand up to.
		local most = self.rollGrip * self.body.gravity * self.settings.turningCircle / 2 / math.max(speed * speed, 1)
		mixed = math.clamp(mixed, -most, most)
	end

	local way = -signPos(velocity.x) -- the way the slide turns: 1 right
	local over = self.slideAngle + 0.3 * math.max(0, slideRate) - (CATCH_LIMIT + CATCH_ROOM * asked * way)
	-- Whoever keeps the handbrake on wants to come round.
	local pull = math.clamp(over / DEG * CATCH_PULL, 0, CATCH_MOST) * (1 - 0.6 * handbrake)
	return lerp(steer, mixed, self.caught), -way * pull * self.inertia.y * self.caught * grounded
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

-- Both wheels point at one turn centre, so the inner one turns further.
local function steerAxle(axle: Axle, steer: number, minTurnRadius: number, turnCenter: number)
	local offset = axle.settings.position - turnCenter
	if offset == 0 or steer == 0 then
		axle.left.steerAngle, axle.right.steerAngle = 0, 0
		return
	end
	local radius = minTurnRadius / math.abs(steer)
	local half = axle.settings.trackWidth / 2
	local inner = math.atan2(offset, radius - half) * DEG
	local outer = math.atan2(offset, radius + half) * DEG
	if steer > 0 then
		axle.left.steerAngle, axle.right.steerAngle = outer, inner
	else
		axle.left.steerAngle, axle.right.steerAngle = -inner, -outer
	end
end

-- Holds a wheel near the angle where its tire grips most, seen from the way it travels. Never steers further than asked.
local function limitWheel(
	wheel: Wheel.Wheel,
	most: number,
	velocity: vector,
	spin: vector,
	com: vector,
	strength: number,
	counterStrength: number,
	closing: number
)
	local angle = wheel.steerAngle
	if angle == 0 then
		return
	end
	local v = velocity + vector.cross(spin, wheel.localMount - com)
	local travel = math.atan2(v.x * signPos(v.z), math.abs(v.z)) * DEG
	local f = math.max(strength, counterStrength)
		* inverseLerp(1, 3, math.sqrt(v.x * v.x + v.z * v.z))
		* inverseLerp(90, 75, math.abs(travel))
	if f == 0 then
		return
	end
	local shift = closing * signPos(angle)
	local limited = math.clamp(angle, travel - most - shift, travel + most - shift)
	limited = if angle > 0 then math.clamp(limited, 0, angle) else math.clamp(limited, angle, 0)
	wheel.steerAngle = lerp(angle, limited, f)
end

local function drivenWheels(self: Vehicle): Drive.Wheels
	local turning, rolling, peakSlip = 0, 0, 1
	local grounded = false
	for _, axle in self.axles do
		local share = axle.settings.driveShare
		if share > 0 then
			local weight = share / self.driveTotal / 2
			local left, right = axle.left, axle.right
			turning += (left.angularVelocity + right.angularVelocity) * weight
			rolling += (left.forwardSpeed / left.radius + right.forwardSpeed / right.radius) * weight
			grounded = grounded or left.isGrounded or right.isGrounded
			peakSlip = math.min(peakSlip, axle.peakSlip)
		end
	end
	return { shown = turning, turning = turning, rolling = rolling, grounded = grounded, peakSlip = peakSlip }
end

local function updateSpeed(self: Vehicle, velocity: vector, forward: vector, right: vector, dt: number)
	local previous = self.speedForward
	self.speedForward = vector.dot(velocity, forward)
	self.acceleration = (self.speedForward - previous) / dt
	self.travelSpeed = self.speedForward
	if self.speedForward < 0 then
		-- Fast and well off the axis is a slide with the tail swung round, not reversing.
		local sideways = vector.dot(velocity, right)
		local planar = math.sqrt(self.speedForward ^ 2 + sideways ^ 2)
		if planar >= 2 and math.abs(sideways) > -self.speedForward * 0.577 then
			self.travelSpeed = planar
		end
	end
end

-- No more brake than the tire can use, and less while the wheel is slowing too fast.
local function antiLock(wheel: Wheel.Wheel, torque: number, strength: number, leaveForCornering: number): number
	wheel.isAntiLockActive = false
	if strength <= 0 or torque <= 0 or not wheel.isGrounded or math.abs(wheel.forwardSpeed) < 1 then
		return torque
	end
	local slip = -wheel.leanAlong / wheel.axle.tire.relaxAlong * math.sign(wheel.forwardSpeed)
	local peak = wheel.tire.peakSlip
	local usable = wheel:peakTorque() * lerp(1, math.max(wheel:spare(), 0.2), leaveForCornering)
	usable *= 1.02 - 0.95 * inverseLerp(0.95 * peak, 1.7 * peak, slip)
	wheel.isAntiLockActive = usable < torque
	return fade(torque, math.min(torque, usable), strength)
end

-- The same for the engine: each driven wheel gets what its tire can use.
local function tractionControl(wheel: Wheel.Wheel, torque: number, strength: number, driftIntent: number): number
	if strength <= 0 or torque * wheel.forwardSpeed < 0 then
		return torque
	end
	local slip = wheel.leanAlong / wheel.axle.tire.relaxAlong * math.sign(torque)
	local peak = wheel.tire.peakSlip
	-- In a bend the rear needs its grip to stay in line, so the engine waits.
	local aside = math.abs(wheel.leanAcross) / wheel.axle.tire.relaxAcross / wheel.tire.peakAcross
	local usable = wheel:peakTorque() * math.max(wheel:spare(), 0.3) * (1 - 0.8 * inverseLerp(0.75, 1.25, aside))
	usable *= 1.04 - 0.95 * inverseLerp(0.95 * peak, 2 * peak, slip)
	local held = math.clamp(torque, -usable, usable)
	return lerp(torque, held, strength * (1 - driftIntent))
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

	if self.corners then
		self.wallForce, self.wallTorque = Banks.push(self.corners :: { vector }, body, state, settings, self.sprungMass, self.inertia, dt)
	end

	local function toLocal(v: vector): vector
		return vector.create(vector.dot(v, state.right), vector.dot(v, state.up), vector.dot(v, state.forward))
	end
	local velocity = toLocal(state.velocity)
	local angularVelocity = toLocal(state.angularVelocity)
	local rearVelocity = velocity + vector.cross(angularVelocity, vector.create(0, 0, self.rearAxlePosition) - com)
	local previousSlide = self.slideAngle
	self.slideAngle = slideAngleOf(velocity)
	local rearSlide = slideAngleOf(rearVelocity)
	local slideRate = (self.slideAngle - previousSlide) / dt

	-- What the driver wants.
	local speed = math.sqrt(velocity.x ^ 2 + velocity.z ^ 2)
	local burnoutSlide = input.burnout * math.max(input.brake, inverseLerp(20 / 3.6, 10 / 3.6, speed))
	updateDriftIntent(self, math.max(input.handbrake, burnoutSlide), velocity, rearSlide, input.steer * rearVelocity.x * rearVelocity.z > 0, dt)
	updateDriftControl(self, input, velocity, rearVelocity, rearSlide, slideRate, dt)
	updateDriftHold(self, input, velocity, rearSlide, dt)
	local driftTurn = driftTorque(self, input.steer, velocity, slideRate)
	local rearCounterSlide = if input.steer * rearVelocity.x * rearVelocity.z > 0 then rearSlide else 0
	local counterSteer = counterSteerShare(self, input.steer, rearCounterSlide, velocity, dt)

	-- Not in a slide that was asked for: that is meant to be loose.
	local quick = inverseLerp(BITE_FROM, BITE_TO, math.abs(velocity.z)) * assists.steering * (1 - math.max(self.driftIntent, self.driftHold))
	if self.isTowing then
		quick = 0 -- the trailer has to come along
	end
	local bite = 1 + (if self.rollGrip < math.huge then BITE_TALL else BITE) * quick
	for _, wheel in self.wheels do
		wheel.bite = bite
	end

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
			steer, velocity, angularVelocity.y, rearSlip, self.driftIntent, free, surface * bite, body.gravity, dt
		)
		steer = fade(steer, limited, steering)
	end
	local caughtSteer, catch = catchSlide(self, steer, input.steer, input.handbrake, velocity, angularVelocity, rearSlide, slideRate, state.up.y, dt)
	steer = caughtSteer
	driftTurn += catch
	for _, axle in self.axles do
		steerAxle(axle, steer, settings.turningCircle / 2, settings.turnCenter)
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
			for _, wheel in { axle.left, axle.right } do
				limitWheel(
					wheel, axle.peakSlipAngle + FRONT_BITE, velocity, angularVelocity, com,
					(1 - self.driftIntent) * steering, counterSteer * steering, closing
				)
			end
		end
		axle.left:scan(body, state, comWorld, dt)
		axle.right:scan(body, state, comWorld, dt)
	end

	local handbrake = limitHandbrake(self, input.handbrake, velocity, angularVelocity.y, slideRate, dt)

	self.burnoutToRear = if self.hasDrivenFront and self.hasDrivenRear then input.burnout * self.driftIntent else 0
	local drifting = if assists.drift > 0 and not self.hasDrivenFront and input.throttle ~= 0
		then fade(1, driftDrive(self, math.abs(input.steer) * counterSteer, velocity, slideRate), assists.drift)
		else 1
	-- Nor should it when the slide is being caught: the rear needs some of its grip for that.
	drifting *= lerp(1, 0.4, self.caught * inverseLerp(45, 70, self.slideAngle + 0.15 * math.max(0, slideRate)))
	local driftGrip = self.driftControl * assists.drift

	-- Stability control: when the rear steps out unasked, ease the engine and brake the outer front wheel.
	local stability = 0
	if self.travelSpeed > 4 then
		stability = assists.steering
			* (1 - self.driftIntent)
			* inverseLerp(0.8 * self.peakSlipAngle, 2 * self.peakSlipAngle, rearSlide)
	end
	self.stability = stability
	local turnIn = math.clamp(self.steerLimit.lag * TURN_IN_GAIN, -TURN_IN_TORQUE, TURN_IN_TORQUE)
		* assists.steering * (1 - self.driftIntent) * (1 - stability) * (1 - math.max(input.brake, input.handbrake, input.burnout))
	if self.steerLimit.lag * angularVelocity.y < 0 then
		turnIn = 0 -- coming out of a bend the rear tires need all they have to hold on; twisting them kept the car sliding round
	end
	local slidesRight = rearVelocity.x > 0
	if quick > 0 and self.wheels[1].isGrounded and self.wheels[#self.wheels].isGrounded then
		-- Into a bend only while the rear holds. Out of one always: that is what catches it.
		local lag = self.steerLimit.lag
		local share = if lag * angularVelocity.y < 0 then 1 else (1 - stability) * (1 - input.brake * 0.5)
		driftTurn += math.clamp(lag * FOLLOW, -FOLLOW_MOST, FOLLOW_MOST) * quick * share * self.inertia.y
	end

	-- From here on a copy of the body moves in small steps.
	local right, up, forward = state.right, state.up, state.forward
	local bodyVelocity, spin, center = state.velocity, state.angularVelocity, comWorld
	local mass, inertia, gravity = self.sprungMass, self.inertia, body.gravity
	-- Wheels and hubs are carried along sideways and forwards, but not up and down.
	local carried = mass / settings.mass
	local h = dt / SMALL_STEPS
	local forceSum, torqueSum = vector.zero, vector.zero

	for _ = 1, SMALL_STEPS do
		local origin = center - right * com.x - up * com.y - forward * com.z
		local force, torque = self.loadForce, up * driftTurn + self.loadTorque

		-- The air: drag against the car's travel, and downforce over each axle.
		local speedNow = vector.magnitude(bodyVelocity)
		local pressure = 0.5 * AIR_DENSITY * speedNow
		force -= bodyVelocity * (pressure * settings.dragArea * carried * (1 - SHELTER * self.wake))
		local ahead = vector.dot(bodyVelocity, forward)
		local press = 0.5 * AIR_DENSITY * ahead * math.abs(ahead)
		if ahead > 0 then
			for _, axle in self.axles do
				local area = if axle.isRear then settings.rearDownforce else settings.frontDownforce
				local down = up * (-press * area)
				force += down
				torque += vector.cross(forward * (axle.settings.position - com.z), down)
			end
		end

		local driveTorque = self.drive:simulate(drivenWheels(self), input.throttle, self.travelSpeed, self.driftIntent, h)
		local boost = NITRO_PUSH * self.nitro + SLING_PUSH * self.sling
		if boost > 0 and driveTorque * self.speedForward > 0 and input.throttle > 0 then
			driveTorque *= 1 + boost
		end
		if settings.speedLimit > 0 and driveTorque * self.speedForward > 0 then
			driveTorque *= inverseLerp(settings.speedLimit, settings.speedLimit - 2, math.abs(self.speedForward) * 3.6)
		end
		-- With the clutch closed the wheels have to spin the engine up as well.
		local isCoupled = input.throttle ~= 0 and input.brake < 0.1 and not self.drive.isSlipping
		local driveline = if isCoupled then self.drive:inertia() else 0

		for _, axle in self.axles do
			local s = axle.settings
			local left, rightWheel = axle.left, axle.right

			local share = if self.driveTotal > 0 then s.driveShare / self.driveTotal else 0
			if self.burnoutToRear > 0 then
				local axlesShare = if axle.isRear then self.rearDriveTotal else self.driveTotal - self.rearDriveTotal
				local split = if axle.isRear then BURNOUT_REAR_SHARE else 1 - BURNOUT_REAR_SHARE
				share = lerp(share, s.driveShare / axlesShare * split, self.burnoutToRear)
			end
			local axleTorque = driveTorque * share * lerp(1, drifting, self.driftIntent)
			if axleTorque * self.speedForward > 0 then
				axleTorque *= 1 - 0.95 * stability
			end
			local leftTorque, rightTorque = axleTorque / 2, axleTorque / 2
			if s.limitedSlip > 0 then
				local most = s.limitedSlip * math.abs(axleTorque) / 2 + 30
				local move = math.clamp((left.angularVelocity - rightWheel.angularVelocity) * CLUTCH_PLATES, -most, most)
				leftTorque -= move
				rightTorque += move
			end
			-- An active differential pushes the outer rear wheel and holds the inner one until the body has caught up.
			if axle.isRear and turnIn ~= 0 then
				leftTorque += turnIn
				rightTorque -= turnIn
			end
			if s.driveShare > 0 then
				leftTorque = tractionControl(left, leftTorque, assists.traction, self.driftIntent)
				rightTorque = tractionControl(rightWheel, rightTorque, assists.traction, self.driftIntent)
			end

			-- Line lock: a burnout frees the driven axle and holds the other.
			local spinsInBurnout = s.driveShare > 0 and (axle.isRear or not self.hasDrivenRear)
			local pedal = if spinsInBurnout then input.brake * (1 - input.burnout) else input.brake
			local brakeTorque = settings.maxBrakeTorque * pedal * s.brakeShare
			local handTorque = settings.maxHandbrakeTorque * handbrake * s.handbrakeShare
			local leave = if axle.isRear then (1 - self.driftIntent) * assists.brakes else 0

			-- The anti-roll bar twists when one side is pressed further in than the other.
			local mountLeft = center + right * (left.localMount.x - com.x) + up * (left.localMount.y - com.y) + forward * (s.position - com.z)
			local mountRight = mountLeft + right * (rightWheel.localMount.x - left.localMount.x)
			local speedLeft = vector.dot(bodyVelocity + vector.cross(spin, mountLeft - center), up)
			local speedRight = vector.dot(bodyVelocity + vector.cross(spin, mountRight - center), up)
			local bar = (rightWheel.springLength - left.springLength) * s.antiRollRate

			for _, wheel in { left, rightWheel } do
				local isLeft = wheel == left
				local mountSpeed = if isLeft then speedLeft else speedRight
				wheel.driveTorque = if isLeft then leftTorque else rightTorque
				local foot = brakeTorque
				if stability > 0 and not axle.isRear and isLeft ~= slidesRight then
					foot = math.max(foot, STABILITY_BRAKE * stability)
				end
				wheel.brakeTorque = math.max(antiLock(wheel, foot, assists.brakes, leave), handTorque)
				local strut = wheel:strut(mountSpeed) + (if isLeft then bar else -bar)
				local pushed, held, contact = wheel:advance(
					right, up, forward, origin, center, bodyVelocity, spin, strut,
					driveline * share * 0.5, if axle.isRear then driftGrip else 0, h
				)
				held *= carried
				force += pushed + held
				torque += vector.cross(contact - center, pushed + held)
				if bite > 1 then
					-- What it holds beyond a real tire pulls level with the weight, not down at the road, so it tips nothing over.
					local extra = vector.cross(up, wheel.ahead) * (wheel.forceAcross * (1 - 1 / bite) * carried)
					torque -= vector.cross(up * vector.dot(contact - center, up), extra)
				end
				wheel.springLength = math.clamp(wheel.springLength + (mountSpeed - wheel.hubSpeed) * h, s.shortest - 0.03, s.longest + 0.03)
			end
		end

		forceSum += force
		torqueSum += torque

		-- Move the copy.
		bodyVelocity += (force / mass - vector.create(0, gravity, 0)) * h
		local w = vector.create(vector.dot(spin, right), vector.dot(spin, up), vector.dot(spin, forward))
		local t = vector.create(vector.dot(torque, right), vector.dot(torque, up), vector.dot(torque, forward))
		w += (t - vector.cross(w, w * inertia)) / inertia * h
		spin = right * w.x + up * w.y + forward * w.z
		center += bodyVelocity * h
		forward = vector.normalize(forward + vector.cross(spin, forward) * h)
		right = vector.normalize(vector.cross(up + vector.cross(spin, up) * h, forward))
		up = vector.cross(forward, right)
	end

	body:apply(forceSum / SMALL_STEPS + self.wallForce, torqueSum / SMALL_STEPS + self.wallTorque)
	for _, wheel in self.wheels do
		wheel:finish(dt)
	end
	updateSpeed(self, bodyVelocity, forward, right, dt)
end

return Vehicle
