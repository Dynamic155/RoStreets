--!strict
-- One wheel: ground contact, spring and damper, tire force, spin and anti-lock brakes.
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local Types = require("./Types")

local clamp01, lerp, inverseLerp = MathUtil.clamp01, MathUtil.lerp, MathUtil.inverseLerp
local moveTowards, fade = MathUtil.moveTowards, MathUtil.fade
local HALF_PI = math.pi / 2

-- A rolling wheel's slip is the torque of one step, so it shrinks with the step. The tires were tuned at 50 Hz;
-- scaling back to that step keeps top speed the same at Roblox's 60 Hz.
local TUNED_STEP = 1 / 50
local HOLD_SPEED = 0.4 -- m/s; below it a braked wheel holds with static grip
local MIN_CORNERING_BRAKE_SHARE = 0.2
local MAX_COMBINED_SLIP_ANGLE = 1.5
local SPIN_OVERLOAD = 1.25
local MIN_SPIN_SPEED = 1
local ROLLING_RESISTANCE_SPEED = 0.1
local AIRBORNE_DRAG_TORQUE = 5
local MIN_STRUT_ALIGNMENT = 0.25
local LEVEL_GROUND_NORMAL = 0.9986
local TILTED_GROUND_NORMAL = 0.985
local STEEP_GROUND_NORMAL = 0.5

local Wheel = {}
Wheel.__index = Wheel

function Wheel.new(axle: Settings.Axle, side: number)
	local tire = axle.tire
	return setmetatable({
		axle = axle,
		side = side,
		radius = axle.wheelRadius,
		inertia = 0.5 * axle.wheelMass * axle.wheelRadius ^ 2,
		localMount = vector.create(side * axle.trackWidth / 2, axle.mountHeight, axle.position),
		longitudinalPeakSlip = math.max(tire.longitudinal.peakTime, 0.01),
		lateralPeakSlip = math.tan(math.max(tire.lateral.peakTime * HALF_PI, math.rad(0.5))),

		isGrounded = false,
		springLength = axle.travel,
		suspensionForce = 0,
		contactPoint = vector.zero,
		contactNormal = vector.create(0, 1, 0),
		groundVelocity = vector.zero,
		up = vector.create(0, 1, 0),
		forward = vector.create(0, 0, 1),
		right = vector.create(1, 0, 0),
		forwardSpeed = 0,
		sideSpeed = 0,
		steerAngle = 0,

		load = 0,
		surfaceGrip = 1,
		surfaceRolling = 0,
		longitudinalPeakGrip = tire.longitudinal.peakValue,
		lateralPeakGrip = tire.lateral.peakValue,
		longitudinalGrip = 0,
		lateralGrip = 0,
		corneringGrip = 0,
		driveOverload = 0,
		slipRatio = 0,
		slipAngle = 0, -- degrees
		force = vector.zero,

		angularVelocity = 0,
		shownAngularVelocity = 0,
		hasOwnSpin = false,
		isSpinning = false,
		isRolling = true,
		isLocked = false,
		isAntiLockActive = false,
		isAntiLocked = false,
		driveTorque = 0,
		drivelineInertia = 0,
		brakeTorque = 0,
	}, Wheel)
end

export type Wheel = typeof(Wheel.new(nil :: any, 1))

function Wheel.updateContact(self: Wheel, body: Types.Body, state: Types.State, comWorld: vector)
	local axle = self.axle
	local up = state.up
	self.up = up
	local m = self.localMount
	local mount = state.position + state.right * m.x + up * m.y + state.forward * m.z
	local hit = body:raycast(mount, -up, axle.travel + self.radius)
	self.isGrounded = hit ~= nil
	if not hit then
		self.springLength = axle.travel
		self.suspensionForce = 0
		self.groundVelocity = vector.zero
		self.forwardSpeed = 0
		self.sideSpeed = 0
		return
	end

	-- Past full compression the spring keeps pushing, so a hard landing cannot sink through the road.
	self.springLength = hit.distance - self.radius
	self.contactPoint = hit.point
	self.contactNormal = hit.normal
	self.groundVelocity = hit.groundVelocity
	self.surfaceGrip = math.max(hit.grip, 0.01)
	self.surfaceRolling = hit.rollingResistance
	self.longitudinalPeakGrip = axle.tire.longitudinal.peakValue * self.surfaceGrip
	self.lateralPeakGrip = axle.tire.lateral.peakValue * self.surfaceGrip

	local relative = state.velocity + vector.cross(state.angularVelocity, hit.point - comWorld) - hit.groundVelocity

	local compressionSpeed = -vector.dot(relative, up)
	if hit.normal.y < LEVEL_GROUND_NORMAL then
		local exact = -vector.dot(relative, hit.normal) / math.max(vector.dot(up, hit.normal), MIN_STRUT_ALIGNMENT)
		compressionSpeed =
			lerp(exact, compressionSpeed, inverseLerp(TILTED_GROUND_NORMAL, LEVEL_GROUND_NORMAL, hit.normal.y))
	end
	local compression = axle.travel - self.springLength
	self.suspensionForce = math.max(0, axle.springRate * compression + axle.damperRate * compressionSpeed)

	local steer = math.rad(self.steerAngle)
	local heading = state.forward * math.cos(steer) + state.right * math.sin(steer)
	self.forward = MathUtil.normalize(heading - hit.normal * vector.dot(heading, hit.normal))
	self.right = vector.cross(hit.normal, self.forward)
	self.forwardSpeed = vector.dot(relative, self.forward)
	self.sideSpeed = vector.dot(relative, self.right)
end

-- The most torque the tire can pass on to the road.
function Wheel.peakTorque(self: Wheel): number
	return if self.isGrounded then self.longitudinalPeakGrip * self.suspensionForce * self.radius else 0
end

-- Road speed while the wheel rolls, its own spin once it has broken loose or left the ground.
function Wheel.turningSpeed(self: Wheel): number
	return if self.hasOwnSpin then self.angularVelocity else self.forwardSpeed / self.radius
end

local function updateSpinning(self: Wheel, slipSpeed: number, forwardSpeed: number)
	local torque = math.abs(self.driveTorque)
	local peak = self.longitudinalPeakGrip * self.load * self.radius
	local isLoose = self.hasOwnSpin
		and self.axle.driveShare > 0
		and (torque > peak or math.abs(slipSpeed) > math.max(self.longitudinalPeakSlip * forwardSpeed, MIN_SPIN_SPEED))
	self.isSpinning = torque > SPIN_OVERLOAD * peak or isLoose
end

-- A sliding wheel shares one budget of grip along the direction it slides.
local function combineSlip(self: Wheel, slipAngle: number, slip: number, along: number, across: number): (number, number)
	local lateralSlip = math.tan(math.min(slipAngle, MAX_COMBINED_SLIP_ANGLE))
	local total = math.sqrt(slip * slip + lateralSlip * lateralSlip)
	if total == 0 then
		return along, across
	end
	local combined = math.sqrt((slip / self.longitudinalPeakSlip) ^ 2 + (lateralSlip / self.lateralPeakSlip) ^ 2)
	local tire = self.axle.tire
	return tire.longitudinal:evaluate(combined * self.longitudinalPeakSlip) * slip / total,
		tire.lateral:evaluate(math.atan(combined * self.lateralPeakSlip) / HALF_PI) * lateralSlip / total
end

local function updateGrip(self: Wheel, isBraking: boolean, driftGrip: number, dt: number)
	local tire = self.axle.tire
	local slipSpeed = self.angularVelocity * self.radius - self.forwardSpeed
	local forwardSpeed = math.abs(self.forwardSpeed)
	self.slipRatio = if forwardSpeed > 0 then math.clamp(slipSpeed / forwardSpeed, -1, 1) else math.sign(slipSpeed)
	local slipAngle = math.atan2(math.abs(self.sideSpeed), forwardSpeed)
	self.slipAngle = slipAngle * MathUtil.DEG

	local isHolding = isBraking and forwardSpeed < HOLD_SPEED
	local isLocked = isBraking and self.angularVelocity == 0 and not self.isAntiLocked
	self.isLocked = isLocked and not isHolding
	updateSpinning(self, slipSpeed, forwardSpeed)
	self.isRolling = not isHolding and not isLocked and not self.isSpinning

	local gripSlip = math.abs(self.slipRatio)
	if self.isRolling then
		gripSlip = if self.isAntiLockActive
			then self.longitudinalPeakSlip
			else math.min(gripSlip * TUNED_STEP / dt, self.longitudinalPeakSlip)
	end
	local along = tire.longitudinal:evaluate(gripSlip)
	local across = tire.lateral:evaluate(slipAngle / HALF_PI)

	if not isHolding and (isLocked or self.isSpinning) then
		local slip = if self.isSpinning and forwardSpeed > 0
			then math.abs(slipSpeed) / forwardSpeed
			else math.abs(self.slipRatio)
		local rollingAcross = across
		along, across = combineSlip(self, slipAngle, slip, along, across)
		if self.isSpinning and not isLocked then
			across = lerp(across, rollingAcross, driftGrip)
		end
	end

	along *= math.sign(self.slipRatio)
	across *= -math.sign(self.sideSpeed)
	if isHolding then
		along = -math.sign(self.forwardSpeed)
	end
	along *= self.surfaceGrip
	across *= self.surfaceGrip

	self.longitudinalGrip =
		lerp(self.longitudinalGrip, along, math.abs(slipSpeed) * dt / tire.longitudinalRelaxation)
	self.lateralGrip = lerp(self.lateralGrip, across, math.abs(self.sideSpeed) * dt / tire.lateralRelaxation)
end

-- The tire cannot pass on more torque than the wheel got in this step.
local function limitByWheelTorque(self: Wheel, isBraking: boolean, dt: number)
	if isBraking and math.abs(self.forwardSpeed) < HOLD_SPEED then
		return
	end
	local inertia = if self.isSpinning then self.inertia + self.drivelineInertia else self.inertia
	local torque =
		math.max(inertia * math.abs(self.angularVelocity - self.forwardSpeed / self.radius) / dt, self.brakeTorque)
	local maxGrip = if self.load > 0 then torque / self.radius / self.load else 0
	self.longitudinalGrip = math.clamp(self.longitudinalGrip, -maxGrip, maxGrip)
end

local function applyFrictionCircle(self: Wheel, driftIntent: number)
	self.corneringGrip = self.lateralGrip
	self.driveOverload = 0
	if not self.isRolling then
		return
	end
	local combined = math.sqrt(
		(self.longitudinalGrip / self.longitudinalPeakGrip) ^ 2 + (self.lateralGrip / self.lateralPeakGrip) ^ 2
	)
	if self.driveTorque * self.forwardSpeed > 0 then
		self.driveOverload = combined
	end
	if combined > 1 then
		local share = if self.isAntiLocked then 1 / combined else lerp(1 / combined, 1, driftIntent)
		self.longitudinalGrip *= share
		self.lateralGrip *= share
	end
	self.slipRatio = self.axle.tire.longitudinal:slipAtGrip(math.abs(self.longitudinalGrip) / self.surfaceGrip)
		* math.sign(self.longitudinalGrip)
end

local function updateTire(self: Wheel, isBraking: boolean, assists: Types.AssistState, dt: number)
	self.load = self.suspensionForce
	local upright = self.up.y
	if self.contactNormal.y < STEEP_GROUND_NORMAL then
		upright = lerp(
			vector.dot(self.up, self.contactNormal),
			self.up.y,
			math.max(self.contactNormal.y, 0) / STEEP_GROUND_NORMAL
		)
	end
	updateGrip(self, isBraking, assists.driftGrip, dt)
	limitByWheelTorque(self, isBraking, dt)
	applyFrictionCircle(self, assists.driftIntent)

	local rolling = -(self.axle.tire.rollingResistance + self.surfaceRolling)
		* self.load
		* math.clamp(self.forwardSpeed / ROLLING_RESISTANCE_SPEED, -1, 1)
	self.force = self.contactNormal * (self.suspensionForce * upright)
		+ self.forward * (self.longitudinalGrip * self.load + rolling)
		+ self.right * (self.lateralGrip * self.load)
end

local function resetTire(self: Wheel)
	self.load = 0
	self.force = vector.zero
	self.longitudinalGrip = 0
	self.lateralGrip = 0
	self.corneringGrip = 0
	self.driveOverload = 0
	self.slipRatio = 0
	self.slipAngle = 0
	self.isSpinning = false
	self.isRolling = false
	self.isLocked = false
end

function Wheel.simulate(
	self: Wheel,
	driveTorque: number,
	drivelineInertia: number,
	brakeTorque: number,
	handbrakeTorque: number,
	spinBrake: number,
	assists: Types.AssistState,
	dt: number
)
	-- Anti-lock: no more brake torque than the tire passes on. The handbrake may still lock.
	self.isAntiLockActive = false
	local isWithinPeak = false
	if assists.antiLock > 0 and self.isGrounded then
		local lateral = math.min(math.abs(self.corneringGrip) / self.lateralPeakGrip, 1)
		local share = math.max(math.sqrt(1 - lateral * lateral), MIN_CORNERING_BRAKE_SHARE)
		local peak = self:peakTorque() * lerp(1, share, assists.corneringBrakes)
		local limited = fade(brakeTorque, math.min(brakeTorque, peak), assists.antiLock)
		self.isAntiLockActive = limited < brakeTorque and math.abs(self.forwardSpeed) >= HOLD_SPEED
		isWithinPeak = limited <= peak
		brakeTorque = limited
		if self.isAntiLockActive and driveTorque * self.forwardSpeed < 0 then
			driveTorque = fade(driveTorque, 0, assists.antiLock)
		end
	end
	self.isAntiLocked = isWithinPeak and brakeTorque > 0 and brakeTorque >= handbrakeTorque
	self.brakeTorque = math.max(brakeTorque, handbrakeTorque)
	self.driveTorque = driveTorque
	self.drivelineInertia = drivelineInertia

	if self.isGrounded then
		updateTire(self, self.brakeTorque > 0, assists, dt)
	else
		resetTire(self)
	end

	local inertia = self.inertia + drivelineInertia
	local roadSpin = self.forwardSpeed / self.radius
	if self.isGrounded and not self.isSpinning then
		self.angularVelocity = roadSpin + driveTorque / self.inertia * dt
	else
		local spin = if self.hasOwnSpin then self.angularVelocity else self.shownAngularVelocity
		spin += (driveTorque - self.longitudinalGrip * self.load * self.radius) / inertia * dt
		self.angularVelocity = if self.isGrounded
			then moveTowards(spin, roadSpin, spinBrake / inertia * dt)
			else moveTowards(spin, 0, AIRBORNE_DRAG_TORQUE / inertia * dt)
	end
	self.hasOwnSpin = not self.isGrounded or self.isSpinning

	-- Brake last: it can stop the wheel but never turn it backwards.
	self.angularVelocity =
		moveTowards(self.angularVelocity, 0, self.brakeTorque / (if self.hasOwnSpin then inertia else self.inertia) * dt)

	self.shownAngularVelocity = if self.isRolling
		then (self.forwardSpeed + self.slipRatio * math.abs(self.forwardSpeed)) / self.radius
		else self.angularVelocity
end

-- How hard the tire is sliding, 0..1. For smoke, marks and sound.
function Wheel.slide(self: Wheel): number
	if not self.isGrounded then
		return 0
	end
	local spin = if self.isSpinning or self.isLocked
		then math.abs(self.shownAngularVelocity * self.radius - self.forwardSpeed)
		else 0
	local side = if self.slipAngle > 9 then math.abs(self.sideSpeed) else 0
	return clamp01((math.max(spin, side) - 1.5) / 8)
end

return Wheel
