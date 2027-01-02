--!strict
-- Turns on/off keys into pedals. A key builds up to what the tires can pass on, not straight to full.
local MathUtil = require("./MathUtil")
local Vehicle = require("./Vehicle")
local lerp, clamp01, moveTowards = MathUtil.lerp, MathUtil.clamp01, MathUtil.moveTowards

local CATCH_UP_RATE = 5
local PULLING_ACCELERATION = 0.2
local BRAKE_BUILD_UP_TIME = 0.3
local BURNOUT_SPEED = 10 / 3.6

export type Keys = {
	forward: number, -- 0..1
	backward: number, -- 0..1
	handbrake: number,
	steer: number,
	analog: boolean, -- triggers pass through without a ramp
}

local Pedals = {}
Pedals.__index = Pedals

function Pedals.new()
	return setmetatable({
		throttle = 0,
		pullingThrottle = -1,
		onTopHeld = 0,
		throttleLimit = 1,
		brakeHeld = 0,
		isBurnout = false,
	}, Pedals)
end

export type Pedals = typeof(Pedals.new())

local function rampThrottle(self: Pedals, vehicle: Vehicle.Vehicle, key: number, direction: number, dt: number): number
	if self.pullingThrottle < 0 then
		self.throttle = moveTowards(self.throttle, key, CATCH_UP_RATE * dt)
		if vehicle.acceleration * direction >= PULLING_ACCELERATION or self.throttle >= key then
			self.pullingThrottle = self.throttle
		end
	else
		self.onTopHeld += dt
		local kmh = math.abs(vehicle.travelSpeed) * 3.6
		local share = clamp01(self.onTopHeld / (0.6 * math.clamp(kmh, 30, 80) / 30))
		self.throttle = lerp(self.pullingThrottle, key, share * share)
	end

	local overload = 0
	for _, axle in vehicle.axles do
		if axle.settings.driveShare > 0 then
			for _, wheel in { axle.left, axle.right } do
				local peak = wheel:peakTorque()
				if peak > 0 then
					overload = math.max(overload, math.abs(wheel.driveTorque) / peak)
				end
			end
		end
	end
	self.throttleLimit = if overload > 1
		then math.max(0.15, self.throttleLimit / overload)
		else math.min(1, self.throttleLimit * 1.1 ^ (dt * 50))
	return lerp(math.min(self.throttle, self.throttleLimit), key, vehicle.driftIntent)
end

local function rampBrake(self: Pedals, vehicle: Vehicle.Vehicle, key: number, dt: number): number
	self.brakeHeld += dt
	if math.abs(vehicle.travelSpeed) < 2 then
		return key
	end
	local share = clamp01(self.brakeHeld / BRAKE_BUILD_UP_TIME)
	if share >= 1 then
		return key
	end
	local peak, brakes = 0, 0
	for _, axle in vehicle.axles do
		peak += axle.left:peakTorque() + axle.right:peakTorque()
		brakes += 2 * vehicle.settings.maxBrakeTorque * axle.settings.brakeShare
	end
	return key * clamp01(peak / brakes) * share
end

-- Writes the vehicle's input for this step.
function Pedals.update(self: Pedals, vehicle: Vehicle.Vehicle, keys: Keys, dt: number)
	local input = vehicle.input
	local speed = vehicle.travelSpeed
	input.steer = keys.steer
	input.handbrake = keys.handbrake

	local drive = vehicle.drive
	local bothPedals = keys.forward > 0.5 and keys.backward > 0.5
	if bothPedals and math.abs(speed) < BURNOUT_SPEED then
		self.isBurnout = true
	elseif keys.forward <= 0 or keys.backward > 0 then
		self.isBurnout = false
	end
	input.burnout = if self.isBurnout then 1 else 0

	-- Back brakes while rolling forwards and reverses from a stop. Forward does the same the other way.
	local gas, brake, direction = 0, 0, 1
	if bothPedals then
		gas, brake = keys.forward, keys.backward
	elseif drive.isManual then
		-- One pedal for the gas, one for the brake, and the lever says which way.
		gas, brake, direction = keys.forward, keys.backward, if drive.gear < 0 then -1 else 1
	elseif keys.forward > 0 then
		if speed < -1 then
			brake = keys.forward
		else
			gas = keys.forward
		end
	elseif keys.backward > 0 then
		if speed > 1 then
			brake = keys.backward
		else
			gas, direction = keys.backward, -1
		end
	end

	if gas > 0 then
		input.throttle = direction * (if keys.analog then gas else rampThrottle(self, vehicle, gas, direction, dt))
	else
		input.throttle = 0
		self.throttle, self.pullingThrottle, self.onTopHeld = 0, -1, 0
	end
	if brake > 0 then
		input.brake = if keys.analog then brake else rampBrake(self, vehicle, brake, dt)
	else
		-- Nothing pressed at a crawl: hold the car, as an automatic in park would.
		input.brake = if gas == 0 and math.abs(speed) < 0.5 then 0.3 else 0
		self.brakeHeld = 0
	end
end

return Pedals
