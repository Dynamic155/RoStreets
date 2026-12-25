--!strict
-- Every tuning value of the car. Units are SI: metres, kilograms, newtons, seconds.
-- Car frame: x right, y up, z forward, origin on the ground under the car.
local Curve = require("./Curve")
local key = Curve.key

export type Tire = {
	longitudinal: Curve.Curve,
	lateral: Curve.Curve,
	longitudinalRelaxation: number,
	lateralRelaxation: number,
	rollingResistance: number,
}

export type Axle = {
	name: string,
	position: number,
	trackWidth: number,
	mountHeight: number,
	wheelRadius: number,
	wheelMass: number,
	travel: number,
	springRate: number,
	damperRate: number,
	antiRollRate: number,
	driveShare: number,
	limitedSlip: number,
	brakeShare: number,
	handbrakeShare: number,
	tire: Tire,
}

export type Engine = {
	maxTorque: number,
	torqueCurve: Curve.Curve,
	idleRpm: number,
	maxRpm: number,
	engineBrakeTorque: number,
	inertia: number,
}

export type Gearbox = {
	ratios: { number },
	reverseRatio: number,
	finalDrive: number,
	shiftUpRpm: number,
	shiftDownRpm: number,
}

export type Vehicle = {
	mass: number,
	centerOfMass: vector,
	turningCircle: number,
	turnCenter: number,
	maxBrakeTorque: number,
	maxHandbrakeTorque: number,
	speedLimit: number, -- km/h, 0 for none
	dragArea: number,
	axles: { Axle },
	engine: Engine,
	gearbox: Gearbox,
}

export type Assists = { steering: number, traction: number, drift: number, brakes: number }

local Settings = {}

-- grip 1 is the sport tire. City cars use about 0.9, a semi-slick 1.2.
function Settings.tire(grip: number): Tire
	return {
		longitudinal = Curve.new({
			key(0, 0, 6.6666665 * grip),
			key(0.15, grip),
			key(1, 0.7 * grip, 0.005827481 * grip),
		}),
		lateral = Curve.new({
			key(0, 0, 15.75 * grip),
			key(0.0667, 1.05 * grip),
			key(0.2, grip),
			key(1, 0.75 * grip),
		}),
		longitudinalRelaxation = 0.01,
		lateralRelaxation = 0.007,
		rollingResistance = 0.012,
	}
end

local function coupeAxle(name: string, position: number, isRear: boolean): Axle
	return {
		name = name,
		position = position,
		trackWidth = 1.48,
		mountHeight = 0.67,
		wheelRadius = 0.35,
		wheelMass = 20,
		travel = 0.4,
		springRate = 30672,
		damperRate = 3067,
		antiRollRate = 0,
		driveShare = if isRear then 1 else 0,
		limitedSlip = if isRear then 0.5 else 0,
		brakeShare = if isRear then 0.5 else 1,
		handbrakeShare = if isRear then 1 else 0,
		tire = Settings.tire(1),
	}
end

function Settings.coupe(): Vehicle
	return {
		mass = 1420,
		centerOfMass = vector.create(0, 0.45, 0.125),
		turningCircle = 10.4,
		turnCenter = -1.26,
		maxBrakeTorque = 4000,
		maxHandbrakeTorque = 8000,
		speedLimit = 0,
		dragArea = 0.64,
		axles = { coupeAxle("Front", 1.51, false), coupeAxle("Rear", -1.26, true) },
		engine = {
			maxTorque = 320,
			torqueCurve = Curve.new({
				key(0, 0.6, 1.5),
				key(0.42, 1),
				key(0.81, 0.95, -0.3),
				key(0.97, 0.9, -0.5),
				key(1, 0, -30),
			}),
			idleRpm = 1000,
			maxRpm = 7200,
			engineBrakeTorque = 60,
			inertia = 0.2,
		},
		gearbox = {
			ratios = { 4.20, 2.49, 1.66, 1.24, 1.00 },
			reverseRatio = 3.8,
			finalDrive = 3.15 * 0.35 / 0.31,
			shiftUpRpm = 6500,
			shiftDownRpm = 3000,
		},
	}
end

function Settings.fullAssists(): Assists
	return { steering = 1, traction = 1, drift = 1, brakes = 1 }
end

return Settings
