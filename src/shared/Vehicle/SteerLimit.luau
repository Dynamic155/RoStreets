--!strict
-- Keeps a key press from asking for a tighter turn than the tires can hold at this speed.
local MathUtil = require("./MathUtil")
local lerp, inverseLerp, moveTowards = MathUtil.lerp, MathUtil.inverseLerp, MathUtil.moveTowards

local BASE_REACH = 1.05 -- share of the tightest turn a quick key press asks for
local MAX_REACH = 1.2
local REACH_GROWTH = 3
local REACH_DECAY = 0.5
local REACH_BACK = 1.5
local LEAD = 3.8 -- how hard the wheels turn in while the body is still catching up
local MIN_LEAD_SPEED = 3

local SteerLimit = {}
SteerLimit.__index = SteerLimit

function SteerLimit.new(minTurnRadius: number, peakGrip: number, peakSlipAngle: number, rollGrip: number)
	return setmetatable({
		minTurnRadius = minTurnRadius,
		peakGrip = peakGrip,
		peakSlipAngle = peakSlipAngle,
		rollGrip = rollGrip,
		reach = BASE_REACH,
		lag = 0, -- how much slower the body turns than the driver asks, rad/s
	}, SteerLimit)
end

export type SteerLimit = typeof(SteerLimit.new(1, 1, 1, 1))

function SteerLimit.reset(self: SteerLimit)
	self.reach, self.lag = BASE_REACH, 0
end

function SteerLimit.limit(
	self: SteerLimit,
	steer: number,
	velocity: vector,
	yawRate: number,
	rearSlipAngle: number,
	driftIntent: number,
	counterSteer: number,
	surfaceGrip: number,
	gravity: number,
	dt: number
): number
	local speedSquared = math.max(velocity.x ^ 2 + velocity.z ^ 2, 1)
	local gripSteer = self.peakGrip * surfaceGrip * gravity * self.minTurnRadius / speedSquared

	local room = lerp(MAX_REACH, BASE_REACH, inverseLerp(0.5, 1.1, rearSlipAngle / self.peakSlipAngle))
	local target = if math.abs(steer) > self.reach * gripSteer then room else BASE_REACH
	local rate = if target > self.reach then REACH_GROWTH elseif room < self.reach then REACH_BACK else REACH_DECAY
	self.reach = math.clamp(moveTowards(self.reach, target, rate * dt), BASE_REACH, MAX_REACH)

	local maxSteer = self.reach * gripSteer
	local limited = math.clamp(steer, -maxSteer, maxSteer)
	self.lag = 0
	if velocity.z > MIN_LEAD_SPEED then
		self.lag = limited * velocity.z / self.minTurnRadius - yawRate
		local led = limited + LEAD * (limited - yawRate * self.minTurnRadius / velocity.z)
		limited = if steer > 0 then math.clamp(led, 0, steer) else math.clamp(led, steer, 0)
	end
	limited = lerp(limited, steer, counterSteer)
	limited = lerp(limited, steer, driftIntent)

	-- A tall vehicle tips before it slides, so this limit always holds.
	local rollSteer = self.rollGrip * gravity * self.minTurnRadius / speedSquared
	return math.clamp(limited, -rollSteer, rollSteer)
end

return SteerLimit
