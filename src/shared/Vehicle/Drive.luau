--!strict
-- Combustion engine, automatic clutch and automatic gearbox.
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local Tune = require("./Tune")

local clamp01, inverseLerp, moveTowards, RPM = MathUtil.clamp01, MathUtil.inverseLerp, MathUtil.moveTowards, MathUtil.RPM

local CLUTCH_CLOSED_THROTTLE = 0.25
local REV_UP_RATE = 11
local CLUTCH_PULL_RATE = 900
local COAST_RATE = 2600
local IDLE_RETURN_RATE = 1800
local CLUTCH_RELEASE_FACTOR = 1.25
local FULL_ENGINE_BRAKE_SHARE = 0.9
local LIMITER_BAND = 250
local SHIFT_DELAY = 0.4
local SHIFT_CUT, SHIFT_SHARE = 0.11, 0.35 -- s without full power between two gears, and what is left of it
local DIRECTION_CHANGE_SPEED = 1
local BLEED = 0.09 -- s for the boost to go when the throttle shuts
local TALLER = 0.42 -- how much of the extra power goes into longer gears

-- What the wheels tell the engine, averaged over the driven wheels, rad/s.
export type Wheels = {
	shown: number,
	turning: number,
	rolling: number,
	grounded: boolean,
	peakSlip: number,
}

local Drive = {}
Drive.__index = Drive

function Drive.new(engine: Settings.Engine, gearbox: Settings.Gearbox)
	return setmetatable({
		stock = engine,
		stockBox = gearbox,
		engine = engine,
		gearbox = gearbox,
		charger = nil :: Tune.Charger?,
		boost = 0, -- 0..1 of what the charger can give
		gear = 1, -- -1 is reverse
		rpm = engine.idleRpm,
		shiftTimer = 0,
		cut = 0, -- s left of the breath between two gears
		isAtLimiter = false,
		isSlipping = true, -- the clutch lets the engine turn faster than the wheels
	}, Drive)
end

export type Drive = typeof(Drive.new(nil :: any, nil :: any))

-- Bolts other parts to the engine. The gears are made longer to suit, or it would only run into the limiter sooner.
function Drive.fit(self: Drive, tune: Tune.Tune)
	local engine, box = table.clone(self.stock), table.clone(self.stockBox)
	engine.maxTorque *= tune.power
	engine.maxRpm += tune.revs
	box.shiftUpRpm += tune.revs
	box.shiftDownRpm += tune.revs * 0.5
	local all = tune.power * (1 + if tune.charger then tune.charger.gain else 0)
	box.finalDrive *= engine.maxRpm / self.stock.maxRpm / all ^ TALLER
	self.engine, self.gearbox, self.charger, self.boost = engine, box, tune.charger, 0
end

function Drive.reset(self: Drive)
	self.boost = 0
	self.gear = 1
	self.rpm = self.engine.idleRpm
	self.shiftTimer = 0
	self.cut = 0
	self.isAtLimiter, self.isSlipping = false, true
end

-- Total ratio, negative in reverse. The sign carries the direction through every formula.
function Drive.ratio(self: Drive): number
	local g = self.gearbox
	return (if self.gear < 0 then -g.reverseRatio else g.ratios[self.gear]) * g.finalDrive
end

function Drive.inertia(self: Drive): number
	return self.engine.inertia * self:ratio() ^ 2
end

-- Shifts by road speed, so spinning wheels keep their gear.
local function shift(self: Drive, wheels: Wheels, driftIntent: number, dt: number)
	self.shiftTimer -= dt
	if self.shiftTimer > 0 or self.gear < 0 then
		return
	end
	local g, maxRpm = self.gearbox, self.engine.maxRpm
	local roadRpm = math.abs(wheels.rolling * self:ratio()) * RPM
	local isHeldByLimiter = self.isAtLimiter
		and driftIntent <= 0
		and roadRpm * (1 + wheels.peakSlip) > maxRpm - LIMITER_BAND
	if self.gear < #g.ratios and (roadRpm > math.min(g.shiftUpRpm, maxRpm) or isHeldByLimiter) then
		self.gear += 1
		self.shiftTimer = SHIFT_DELAY
		-- Sideways there is no such pause, or it would end the slide.
		self.cut = if driftIntent > 0 then 0 else SHIFT_CUT
	elseif self.gear > 1 and roadRpm < g.shiftDownRpm then
		self.gear -= 1
		self.shiftTimer = SHIFT_DELAY
	end
end

-- Returns the torque at the driven wheels together.
function Drive.simulate(
	self: Drive,
	wheels: Wheels,
	throttleInput: number,
	travelSpeed: number,
	driftIntent: number,
	dt: number
): number
	if throttleInput < 0 and self.gear > 0 and travelSpeed < DIRECTION_CHANGE_SPEED then
		self.gear = -1
	elseif throttleInput > 0 and self.gear < 0 and travelSpeed > -DIRECTION_CHANGE_SPEED then
		self.gear = 1
	end
	if wheels.grounded then
		shift(self, wheels, driftIntent, dt)
	end

	local engine = self.engine
	local idle, maxRpm = engine.idleRpm, engine.maxRpm
	local ratio = self:ratio()
	local gearboxRpm = wheels.shown * ratio * RPM
	local gearboxSpeed = math.abs(gearboxRpm)
	local throttle = clamp01(throttleInput * math.sign(ratio))
	local releaseRpm = idle * CLUTCH_RELEASE_FACTOR

	self.rpm = math.clamp(self.rpm, idle, maxRpm)
	self.isAtLimiter = false
	self.isSlipping = true
	local torque = engine.torqueCurve:evaluate(inverseLerp(idle, maxRpm, self.rpm)) * engine.maxTorque * throttle
	local charger = self.charger
	if charger then
		local wanted = Tune.reach(charger, self.rpm) * (if self.cut > 0 then 0.75 else throttle)
		self.boost += (wanted - self.boost) * (1 - math.exp(-dt / (if wanted > self.boost then charger.lag else BLEED)))
		torque *= 1 + charger.gain * self.boost
	end
	local clutch = clamp01(throttle / CLUTCH_CLOSED_THROTTLE)
	local engineBrake = engine.engineBrakeTorque
		* inverseLerp(releaseRpm, maxRpm * FULL_ENGINE_BRAKE_SHARE, gearboxSpeed)
		* math.sign(gearboxRpm)

	if throttle > 0 and clutch >= 1 then
		-- Slips at peak torque when moving off, then turns with the wheels.
		local wheelRpm = math.abs(wheels.turning * ratio * RPM)
		local launch = MathUtil.lerp(idle, maxRpm, engine.torqueCurve.peakTime)
		self.rpm = math.max(wheelRpm, launch)
		self.isSlipping = wheelRpm < launch
		self.isAtLimiter = wheelRpm > maxRpm - LIMITER_BAND
		if self.isAtLimiter then
			torque *= inverseLerp(maxRpm, maxRpm - LIMITER_BAND, wheelRpm)
		end
	elseif throttle > 0 then
		self.rpm += torque * REV_UP_RATE * dt
		self.rpm = moveTowards(self.rpm, math.max(gearboxSpeed, idle), clutch * CLUTCH_PULL_RATE * dt)
	elseif gearboxSpeed > releaseRpm then
		self.rpm = moveTowards(self.rpm, gearboxSpeed, COAST_RATE * dt)
	else
		self.rpm = moveTowards(self.rpm, idle, IDLE_RETURN_RATE * dt)
	end
	if self.cut > 0 then
		self.cut -= dt
		torque *= SHIFT_SHARE
	end
	self.rpm = math.clamp(self.rpm, idle, maxRpm)
	return (torque * clutch - engineBrake) * ratio
end

return Drive
