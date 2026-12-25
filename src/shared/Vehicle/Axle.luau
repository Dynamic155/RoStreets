--!strict
-- Two wheels: Ackermann angles, anti-roll bar, differential, traction control and traction brake.
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local Types = require("./Types")
local Wheel = require("./Wheel")

local lerp, inverseLerp, moveTowards = MathUtil.lerp, MathUtil.inverseLerp, MathUtil.moveTowards
local fade, signPos, DEG = MathUtil.fade, MathUtil.signPos, MathUtil.DEG

local Axle = {}
Axle.__index = Axle

function Axle.new(settings: Settings.Axle, isRear: boolean)
	return setmetatable({
		settings = settings,
		isRear = isRear,
		left = Wheel.new(settings, -1),
		right = Wheel.new(settings, 1),
		peakSlip = settings.tire.longitudinal.peakTime,
		peakSlipAngle = settings.tire.lateral.peakTime * 90,
		tractionScale = 1,
		tractionBrakeLevel = 0,
	}, Axle)
end

export type Axle = typeof(Axle.new(nil :: any, true))

function Axle.steer(self: Axle, steer: number, minTurnRadius: number, turnCenter: number)
	local offset = self.settings.position - turnCenter
	if offset == 0 or steer == 0 then
		self.left.steerAngle = 0
		self.right.steerAngle = 0
		return
	end
	local radius = minTurnRadius / math.abs(steer)
	local half = self.settings.trackWidth / 2
	local inner = math.atan2(offset, radius - half) * DEG
	local outer = math.atan2(offset, radius + half) * DEG
	if steer > 0 then
		self.left.steerAngle, self.right.steerAngle = outer, inner
	else
		self.left.steerAngle, self.right.steerAngle = -inner, -outer
	end
end

-- Holds a wheel within its peak slip angle of the line it travels along. Never steers further than asked.
local function limitWheel(
	wheel: Wheel.Wheel,
	maxSlip: number,
	velocity: vector,
	angularVelocity: vector,
	com: vector,
	strength: number,
	counterStrength: number,
	closing: number
)
	local angle = wheel.steerAngle
	if angle == 0 then
		return
	end
	local v = velocity + vector.cross(angularVelocity, wheel.localMount - com)
	local travel = math.atan2(v.x * signPos(v.z), math.abs(v.z)) * DEG
	local f = math.max(strength, counterStrength)
		* inverseLerp(1, 3, math.sqrt(v.x * v.x + v.z * v.z))
		* inverseLerp(90, 75, math.abs(travel))
	if f == 0 then
		return
	end
	local shift = closing * signPos(angle)
	local limited = math.clamp(angle, travel - maxSlip - shift, travel + maxSlip - shift)
	limited = if angle > 0 then math.clamp(limited, 0, angle) else math.clamp(limited, angle, 0)
	wheel.steerAngle = lerp(angle, limited, f)
end

function Axle.limitSteer(
	self: Axle,
	velocity: vector,
	angularVelocity: vector,
	com: vector,
	strength: number,
	counterStrength: number,
	closing: number
)
	limitWheel(self.left, self.peakSlipAngle, velocity, angularVelocity, com, strength, counterStrength, closing)
	limitWheel(self.right, self.peakSlipAngle, velocity, angularVelocity, com, strength, counterStrength, closing)
end

function Axle.updateContacts(self: Axle, body: Types.Body, state: Types.State, comWorld: vector)
	local left, right = self.left, self.right
	left:updateContact(body, state, comWorld)
	right:updateContact(body, state, comWorld)
	local antiRoll = (right.springLength - left.springLength) * self.settings.antiRollRate
	if left.isGrounded then
		left.suspensionForce = math.max(0, left.suspensionForce + antiRoll)
	end
	if right.isGrounded then
		right.suspensionForce = math.max(0, right.suspensionForce - antiRoll)
	end
end

local function wheelSpin(wheel: Wheel.Wheel, driveTorque: number): number
	return if wheel.isGrounded then math.max(0, wheel.slipRatio * math.sign(driveTorque)) else 0
end

local function updateTractionControl(self: Axle, driveTorque: number, assists: Types.AssistState, dt: number): number
	local spin = math.max(wheelSpin(self.left, driveTorque), wheelSpin(self.right, driveTorque))
	local overload = math.max(self.left.driveOverload, self.right.driveOverload)
	local grip = math.min(1 - inverseLerp(self.peakSlip, 4 * self.peakSlip, spin), 1 - inverseLerp(1.1, 1.6, overload))
	local target = lerp(grip, assists.driftDrive, assists.driftIntent)
	self.tractionScale = moveTowards(self.tractionScale, target, (if target < self.tractionScale then 8 else 3) * dt)
	return self.tractionScale
end

local function limitToPeak(self: Axle, driveTorque: number, driftIntent: number): number
	local peak = 2 * math.max(self.left:peakTorque(), self.right:peakTorque())
	local againstRoll = driveTorque * (self.left.forwardSpeed + self.right.forwardSpeed) < 0
	if peak <= 0 or math.abs(driveTorque) <= peak or againstRoll then
		return driveTorque
	end
	return lerp(peak * math.sign(driveTorque), driveTorque, driftIntent)
end

-- Brakes a wheel that cannot use its torque, so the other one keeps the car moving.
local function tractionBrake(
	self: Axle,
	left: number,
	right: number,
	wheelInertia: number,
	assists: Types.AssistState,
	dt: number
): (number, number, number, number)
	local leftPeak, rightPeak = self.left:peakTorque(), self.right:peakTorque()
	local isLeftWeak = leftPeak < rightPeak
	local weak = if isLeftWeak then self.left else self.right
	local weakTorque = math.abs(if isLeftWeak then left else right)
	local strongTorque = math.abs(if isLeftWeak then right else left)
	local weakPeak, strongPeak = math.min(leftPeak, rightPeak), math.max(leftPeak, rightPeak)

	local overload = if strongPeak > 0 then strongTorque / strongPeak else math.huge
	local strength = (1 - inverseLerp(1, 1.25, overload)) * (1 - assists.tractionBrakeRelease) * assists.traction
	local wanted = (weakTorque >= 0.9 * weakPeak or weak.hasOwnSpin) and strength > 0
	local target = if wanted then 1 else 0
	self.tractionBrakeLevel =
		moveTowards(self.tractionBrakeLevel, target, (if target > self.tractionBrakeLevel then 5 else 3) * dt)

	local spinBrake = 0
	if weak.hasOwnSpin and weak.isGrounded then
		local spin = math.abs(weak.angularVelocity - weak.forwardSpeed / weak.radius)
		spinBrake = (weak.inertia + wheelInertia) * spin / 0.2 * strength * self.tractionBrakeLevel
	end
	local excess = math.max(0, weakTorque - weakPeak) * strength * self.tractionBrakeLevel
	if isLeftWeak then
		return moveTowards(left, 0, excess), right, spinBrake, 0
	end
	return left, moveTowards(right, 0, excess), 0, spinBrake
end

function Axle.simulate(
	self: Axle,
	driveTorque: number,
	drivelineInertia: number,
	brakeTorque: number,
	handbrakeTorque: number,
	assists: Types.AssistState,
	dt: number
)
	if assists.traction > 0 then
		driveTorque *= fade(1, updateTractionControl(self, driveTorque, assists, dt), assists.traction)
		driveTorque = fade(driveTorque, limitToPeak(self, driveTorque, assists.driftIntent), assists.traction)
	end

	local left, right = driveTorque / 2, driveTorque / 2
	local leftSpins, rightSpins = self.left.hasOwnSpin, self.right.hasOwnSpin
	if self.settings.limitedSlip > 0 and (leftSpins or rightSpins) then
		local direction = signPos(driveTorque)
		local difference = (self.left:turningSpeed() - self.right:turningSpeed()) * direction
		local transfer = self.settings.limitedSlip * math.abs(driveTorque) / 2 * math.clamp(difference / 2, -1, 1)
		left -= transfer * direction
		right += transfer * direction
	end

	local wheelInertia = drivelineInertia * (if leftSpins and rightSpins then 0.5 else 0.25)
	local leftSpinBrake, rightSpinBrake = 0, 0
	if assists.traction > 0 then
		left, right, leftSpinBrake, rightSpinBrake = tractionBrake(self, left, right, wheelInertia, assists, dt)
	end
	self.left:simulate(left, wheelInertia, brakeTorque, handbrakeTorque, leftSpinBrake, assists, dt)
	self.right:simulate(right, wheelInertia, brakeTorque, handbrakeTorque, rightSpinBrake, assists, dt)
end

return Axle
