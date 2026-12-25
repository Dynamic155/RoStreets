--!strict
-- Every tuning value of the car. Units are SI: metres, kilograms, newtons, seconds.
-- Car frame: x right, y up, z forward, origin on the ground under the car.
local Curve = require("./Curve")
local Tire = require("./Tire")
local key = Curve.key

export type Axle = {
	name: string,
	position: number,
	trackWidth: number,
	mountHeight: number, -- top of the strut
	wheelRadius: number,
	wheelMass: number, -- the part that turns
	unsprungMass: number, -- everything that moves with the wheel
	-- The strut, measured from its mount down to the wheel's centre.
	shortest: number, -- fully compressed
	longest: number, -- fully drooped
	bumpStop: number, -- where the rubber stop starts, m before the shortest
	springRate: number,
	-- Dampers: firm for slow body movement, soft for sharp hits.
	bump: number, -- N s/m while compressing slowly
	rebound: number, -- while extending slowly
	bumpFast: number,
	reboundFast: number,
	knee: number, -- m/s where slow ends
	antiRollRate: number,
	driveShare: number,
	limitedSlip: number,
	brakeShare: number,
	handbrakeShare: number,
	camber: number, -- degrees, negative leans the top in; for show
	tire: Tire.Settings,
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
	mass: number, -- the whole car
	inertiaBox: vector, -- the body turns like an even box of this size: width, height, length
	centerOfMass: vector,
	turningCircle: number,
	turnCenter: number,
	maxBrakeTorque: number,
	maxHandbrakeTorque: number,
	speedLimit: number, -- km/h, 0 for none
	dragArea: number, -- m2
	frontDownforce: number, -- m2, lift coefficient times area, pressing down
	rearDownforce: number,
	axles: { Axle },
	engine: Engine,
	gearbox: Gearbox,
}

export type Assists = { steering: number, traction: number, drift: number, brakes: number }

local Settings = {}

function Settings.sportTire(): Tire.Settings
	return {
		gripAlong = 1.12,
		gripAcross = 1.14,
		peakSlip = 0.12,
		peakAngle = 6.5,
		slideGrip = 0.78,
		ratedLoad = 3500,
		loadLoss = 0.09,
		pressure = 2.1,
		bestPressure = 2.35,
		stiffness = 215000,
		relaxAlong = 0.12,
		relaxAcross = 0.2,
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
		unsprungMass = 36,
		shortest = 0.17,
		longest = 0.39,
		bumpStop = 0.05,
		springRate = if isRear then 32000 else 34000,
		bump = 2700,
		rebound = 4200,
		bumpFast = 800,
		reboundFast = 3500,
		knee = 0.12,
		antiRollRate = if isRear then 9000 else 15000,
		driveShare = if isRear then 1 else 0,
		limitedSlip = if isRear then 0.5 else 0,
		brakeShare = if isRear then 0.5 else 1,
		handbrakeShare = if isRear then 1 else 0,
		camber = -1.2,
		tire = Settings.sportTire(),
	}
end

function Settings.coupe(): Vehicle
	return {
		mass = 1420,
		inertiaBox = vector.create(1.7, 0.95, 4.0),
		centerOfMass = vector.create(0, 0.45, 0.125),
		turningCircle = 10.4,
		turnCenter = -1.26,
		maxBrakeTorque = 4000,
		maxHandbrakeTorque = 8000,
		speedLimit = 0,
		dragArea = 0.64,
		frontDownforce = 0.36,
		rearDownforce = 0.5,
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
			inertia = 0.12,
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

-- What the springs carry: the car without its wheels, brakes and hubs.
function Settings.sprungMass(vehicle: Vehicle): number
	local mass = vehicle.mass
	for _, axle in vehicle.axles do
		mass -= axle.unsprungMass * 2
	end
	return mass
end

function Settings.fullAssists(): Assists
	return { steering = 1, traction = 1, drift = 1, brakes = 1 }
end

return Settings
