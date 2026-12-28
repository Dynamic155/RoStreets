--!strict
-- How the cars that came after the coupe and the pickup drive. Each is a short list of what matters; springs, dampers
-- and heights follow from its weight, so that every one of them stands level on its wheels.
local Curve = require("./Curve")
local Settings = require("./Settings")
local Trailers = require("../Garage/Trailers")
local key = Curve.key

type Parts = { [string]: string }
type Row = {
	mass: number, box: vector, com: vector, circle: number, brakes: number, hand: number, drag: number, down: { number },
	axles: { number }, track: number, radius: number, hub: number, -- hub: how high its middle is drawn
	wheel: number, unsprung: number,
	bounce: { number }, -- Hz of the springs, front and rear
	travel: number, stiff: number, -- anti-roll, N/m for each kilogram
	drive: { number }, -- front and rear share
	allDrive: { number }?, -- the same with drive.all fitted
	grip: number, load: number, soft: number, -- soft: 1 for a sporty tire, more for a lazy one
	torque: number, idle: number, revs: number, curve: { { number } }, spin: number,
	ratios: { number }, reverse: number, final: number, up: number, down_: number,
	limit: number?,
}

local LAZY = { { 0, 0.74, 1.2 }, { 0.38, 1 }, { 0.78, 0.86, -0.5 }, { 0.96, 0.72, -0.8 }, { 1, 0, -30 } }
local EAGER = { { 0, 0.58, 1.2 }, { 0.55, 1 }, { 0.86, 0.95, -0.3 }, { 0.97, 0.88, -0.5 }, { 1, 0, -30 } }
local WORK = { { 0, 0.80, 1.6 }, { 0.30, 1 }, { 0.62, 0.92, -0.5 }, { 0.92, 0.66, -1.0 }, { 1, 0, -30 } }

local ROWS: { [string]: Row } = {
	hatch = {
		mass = 1160, box = vector.create(1.6, 0.95, 3.6), com = vector.create(0, 0.47, 0.26), circle = 10.0, brakes = 3500, hand = 6500, drag = 0.62, down = { 0.26, 0.34 },
		axles = { 1.28, -1.25 }, track = 1.47, radius = 0.325, hub = 0.35, wheel = 17, unsprung = 31, bounce = { 1.72, 1.9 }, travel = 0.115, stiff = 15,
		drive = { 1, 0 }, allDrive = { 0.55, 0.45 }, grip = 1.10, load = 3000, soft = 1,
		torque = 245, idle = 900, revs = 7600, curve = EAGER, spin = 0.10, ratios = { 3.60, 2.12, 1.48, 1.13, 0.90 }, reverse = 3.5, final = 4.3, up = 7000, down_ = 3300,
	},
	muscle = {
		mass = 1690, box = vector.create(1.8, 0.95, 4.5), com = vector.create(0, 0.49, 0.13), circle = 11.8, brakes = 5000, hand = 9500, drag = 0.76, down = { 0.28, 0.40 },
		axles = { 1.55, -1.32 }, track = 1.60, radius = 0.350, hub = 0.365, wheel = 24, unsprung = 42, bounce = { 1.55, 1.5 }, travel = 0.125, stiff = 14,
		drive = { 0, 1 }, allDrive = { 0.35, 0.65 }, grip = 1.09, load = 4100, soft = 1.08,
		torque = 640, idle = 750, revs = 6300, curve = LAZY, spin = 0.18, ratios = { 2.97, 2.07, 1.43, 1.06, 0.80 }, reverse = 3.0, final = 3.6, up = 5800, down_ = 2600,
	},
	super = {
		mass = 1390, box = vector.create(1.8, 0.80, 3.7), com = vector.create(0, 0.40, -0.14), circle = 11.2, brakes = 5200, hand = 8500, drag = 0.68, down = { 0.95, 1.35 },
		axles = { 1.38, -1.30 }, track = 1.67, radius = 0.345, hub = 0.35, wheel = 19, unsprung = 34, bounce = { 2.0, 2.1 }, travel = 0.085, stiff = 24,
		drive = { 0, 1 }, allDrive = { 0.32, 0.68 }, grip = 1.26, load = 3800, soft = 0.92,
		torque = 540, idle = 1000, revs = 8400, curve = EAGER, spin = 0.11, ratios = { 3.05, 2.12, 1.62, 1.29, 1.05, 0.86 }, reverse = 3.0, final = 3.75, up = 7800, down_ = 3900,
	},
	cruiser = {
		mass = 1980, box = vector.create(1.8, 1.0, 5.2), com = vector.create(0, 0.50, 0.12), circle = 12.8, brakes = 6400, hand = 11500, drag = 0.74, down = { 0.26, 0.34 },
		axles = { 1.72, -1.62 }, track = 1.63, radius = 0.360, hub = 0.375, wheel = 25, unsprung = 44, bounce = { 1.35, 1.4 }, travel = 0.14, stiff = 15,
		drive = { 0, 1 }, allDrive = { 0.40, 0.60 }, grip = 1.11, load = 4900, soft = 1.10,
		torque = 860, idle = 650, revs = 6000, curve = LAZY, spin = 0.20, ratios = { 3.10, 2.15, 1.52, 1.14, 0.88, 0.70 }, reverse = 3.0, final = 3.35, up = 5500, down_ = 2500,
	},
	neon = {
		mass = 1420, box = vector.create(1.8, 0.80, 3.8), com = vector.create(0, 0.40, -0.13), circle = 11.2, brakes = 5200, hand = 8600, drag = 0.60, down = { 0.80, 1.10 },
		axles = { 1.40, -1.32 }, track = 1.68, radius = 0.355, hub = 0.358, wheel = 19, unsprung = 34, bounce = { 1.95, 2.05 }, travel = 0.085, stiff = 23,
		drive = { 0, 1 }, allDrive = { 0.32, 0.68 }, grip = 1.21, load = 3800, soft = 0.94,
		torque = 500, idle = 900, revs = 8000, curve = EAGER, spin = 0.10, ratios = { 3.30, 2.35, 1.80, 1.44, 1.18, 0.98, 0.82 }, reverse = 3.0, final = 3.70, up = 7500, down_ = 3900,
	},
	kei = {
		mass = 720, box = vector.create(1.35, 1.15, 3.0), com = vector.create(0, 0.48, 0.16), circle = 8.4, brakes = 2100, hand = 3800, drag = 0.74, down = { 0.10, 0.10 },
		axles = { 1.14, -1.08 }, track = 1.25, radius = 0.270, hub = 0.290, wheel = 9, unsprung = 20, bounce = { 1.75, 1.9 }, travel = 0.10, stiff = 16,
		drive = { 1, 0 }, allDrive = { 0.55, 0.45 }, grip = 1.11, load = 1900, soft = 1.05,
		torque = 96, idle = 1000, revs = 8200, curve = EAGER, spin = 0.05, ratios = { 3.70, 2.25, 1.56, 1.17, 0.92 }, reverse = 3.6, final = 4.9, up = 7600, down_ = 3600,
	},
	wagon = {
		mass = 1840, box = vector.create(1.8, 1.0, 4.7), com = vector.create(0, 0.51, 0.08), circle = 11.6, brakes = 5700, hand = 10500, drag = 0.70, down = { 0.26, 0.36 },
		axles = { 1.46, -1.36 }, track = 1.55, radius = 0.340, hub = 0.355, wheel = 23, unsprung = 41, bounce = { 1.55, 1.65 }, travel = 0.12, stiff = 17,
		drive = { 0.38, 0.62 }, grip = 1.11, load = 4500, soft = 1.05,
		torque = 660, idle = 720, revs = 6300, curve = LAZY, spin = 0.18, ratios = { 3.05, 2.10, 1.48, 1.12, 0.86, 0.70 }, reverse = 3.0, final = 3.45, up = 5800, down_ = 2700,
	},
	rally = {
		mass = 1290, box = vector.create(1.65, 1.0, 3.8), com = vector.create(0, 0.51, 0.12), circle = 10.0, brakes = 4300, hand = 9500, drag = 0.76, down = { 0.42, 0.55 },
		axles = { 1.30, -1.22 }, track = 1.56, radius = 0.335, hub = 0.375, wheel = 18, unsprung = 33, bounce = { 1.65, 1.75 }, travel = 0.15, stiff = 15,
		drive = { 0.45, 0.55 }, grip = 1.14, load = 3300, soft = 1.02,
		torque = 400, idle = 1000, revs = 7400, curve = EAGER, spin = 0.10, ratios = { 3.40, 2.30, 1.70, 1.32, 1.05, 0.86 }, reverse = 3.4, final = 4.1, up = 6900, down_ = 3700,
	},
	sedan = {
		mass = 1330, box = vector.create(1.7, 0.95, 4.2), com = vector.create(0, 0.47, 0.10), circle = 9.0, brakes = 4000, hand = 8800, drag = 0.66, down = { 0.24, 0.30 },
		axles = { 1.38, -1.28 }, track = 1.47, radius = 0.320, hub = 0.340, wheel = 17, unsprung = 32, bounce = { 1.7, 1.75 }, travel = 0.11, stiff = 17,
		drive = { 0, 1 }, allDrive = { 0.35, 0.65 }, grip = 1.09, load = 3300, soft = 1.04,
		torque = 340, idle = 900, revs = 7300, curve = EAGER, spin = 0.11, ratios = { 3.25, 2.05, 1.46, 1.12, 0.88 }, reverse = 3.3, final = 4.0, up = 6800, down_ = 3300,
	},
	roadster = {
		mass = 970, box = vector.create(1.6, 0.75, 3.6), com = vector.create(0, 0.42, 0.05), circle = 9.6, brakes = 3100, hand = 6000, drag = 0.64, down = { 0.22, 0.26 },
		axles = { 1.22, -1.12 }, track = 1.45, radius = 0.310, hub = 0.325, wheel = 14, unsprung = 26, bounce = { 1.8, 1.8 }, travel = 0.105, stiff = 17,
		drive = { 0, 1 }, grip = 1.14, load = 2500, soft = 1,
		torque = 200, idle = 900, revs = 7500, curve = EAGER, spin = 0.08, ratios = { 3.40, 2.10, 1.52, 1.18, 0.94, 0.78 }, reverse = 3.4, final = 4.1, up = 7000, down_ = 3500,
	},
	taxi = {
		mass = 1640, box = vector.create(1.75, 1.15, 4.5), com = vector.create(0, 0.56, 0.12), circle = 9.8, brakes = 4700, hand = 8500, drag = 0.90, down = { 0.12, 0.12 },
		axles = { 1.50, -1.40 }, track = 1.55, radius = 0.350, hub = 0.370, wheel = 22, unsprung = 42, bounce = { 1.35, 1.45 }, travel = 0.14, stiff = 14,
		drive = { 0, 1 }, allDrive = { 0.40, 0.60 }, grip = 1.02, load = 4000, soft = 1.12,
		torque = 400, idle = 650, revs = 5400, curve = LAZY, spin = 0.18, ratios = { 3.10, 2.00, 1.38, 1.00, 0.80 }, reverse = 3.1, final = 3.8, up = 4900, down_ = 2200,
	},
	offroad = {
		mass = 2120, box = vector.create(1.75, 1.30, 3.9), com = vector.create(0, 0.80, 0.06), circle = 11.6, brakes = 6400, hand = 11000, drag = 1.16, down = { 0.12, 0.12 },
		axles = { 1.36, -1.34 }, track = 1.54, radius = 0.405, hub = 0.445, wheel = 32, unsprung = 60, bounce = { 1.45, 1.55 }, travel = 0.15, stiff = 13,
		drive = { 0.45, 0.55 }, grip = 0.97, load = 5300, soft = 1.2,
		torque = 480, idle = 750, revs = 5600, curve = LAZY, spin = 0.2, ratios = { 3.80, 2.25, 1.52, 1.14, 0.88 }, reverse = 3.6, final = 4.1, up = 5100, down_ = 2300,
	},
	van = {
		mass = 1740, box = vector.create(1.75, 1.25, 4.6), com = vector.create(0, 0.62, 0.22), circle = 11.6, brakes = 5000, hand = 8500, drag = 0.86, down = { 0.18, 0.18 },
		axles = { 1.55, -1.43 }, track = 1.60, radius = 0.335, hub = 0.355, wheel = 20, unsprung = 38, bounce = { 1.45, 1.6 }, travel = 0.13, stiff = 15,
		drive = { 1, 0 }, allDrive = { 0.55, 0.45 }, grip = 1.02, load = 4300, soft = 1.12,
		torque = 330, idle = 800, revs = 6600, curve = LAZY, spin = 0.14, ratios = { 3.70, 2.20, 1.50, 1.12, 0.86 }, reverse = 3.5, final = 3.9, up = 6000, down_ = 2700,
	},
	lorry = {
		mass = 7200, box = vector.create(2.3, 1.90, 4.9), com = vector.create(0, 0.84, 0.62), circle = 14.6, brakes = 30000, hand = 52000, drag = 5.2, down = { 0, 0 },
		axles = { 1.95, -1.85 }, track = 1.97, radius = 0.500, hub = 0.52, wheel = 95, unsprung = 330, bounce = { 1.7, 2.0 }, travel = 0.12, stiff = 34,
		drive = { 0, 1 }, grip = 0.82, load = 21000, soft = 1.25,
		torque = 2500, idle = 600, revs = 2600, curve = WORK, spin = 1.6, ratios = { 9.6, 6.7, 4.7, 3.4, 2.45, 1.80, 1.34, 1.0 }, reverse = 9.0, final = 3.5, up = 2250, down_ = 1300, limit = 135,
	},
}

local RIDES: { [string]: { height: number, stiff: number } } = {
	["ride.low"] = { height = -0.045, stiff = 1.22 },
	["ride.lift"] = { height = 0.075, stiff = 1.08 },
}

local Fleet = {}

function Fleet.build(car: string, parts: Parts?): Settings.Vehicle
	local row = ROWS[car]
	local fitted: Parts = parts or {}
	local ride = RIDES[fitted.ride or ""] or { height = 0, stiff = 1 }
	local isAll = fitted.drive == "drive.all" and row.allDrive ~= nil
	local drive = if isAll then row.allDrive :: { number } else row.drive
	local base = row.axles[1] - row.axles[2]
	-- With a trailer on the hook the back gets springs that carry its nose as well.
	local nose = Trailers.weightOn(fitted.trailer)
	local function axle(i: number): Settings.Axle
		local isRear = i == 2
		-- What one spring of this end carries.
		local reach = if isRear then row.axles[1] - row.com.z else row.com.z - row.axles[2]
		local carried = row.mass * reach / base / 2 - row.unsprung
		local laden = carried + (if isRear then nose * 0.5 else 0)
		local rate = laden * (2 * math.pi * row.bounce[i]) ^ 2 * ride.stiff
		local critical = 2 * math.sqrt(rate * laden)
		local rest = 0.29 * (row.radius / 0.35) ^ 0.8 + ride.height
		local travel = if ride.height < 0 then row.travel * 0.7 else row.travel
		return {
			name = if isRear then "Rear" else "Front",
			position = row.axles[i], trackWidth = row.track,
			mountHeight = row.hub + rest - ride.height, wheelRadius = row.radius,
			wheelMass = row.wheel, unsprungMass = row.unsprung,
			shortest = rest - travel, longest = rest + laden * 9.81 / rate, rest = rest, bumpStop = row.travel * 0.42,
			springRate = rate, bump = critical * 0.40, rebound = critical * 0.62, bumpFast = critical * 0.12, reboundFast = critical * 0.52, knee = 0.12,
			antiRollRate = row.mass * row.stiff * (if (drive[1] > 0) == isRear then 1 else 0.6),
			driveShare = drive[i], limitedSlip = if drive[i] > 0 then 0.5 else 0,
			brakeShare = if isRear then 0.5 else 1, handbrakeShare = if isRear then 1 else 0,
			camber = if row.soft < 1.05 then -1.2 else -0.4,
			tire = {
				gripAlong = row.grip, gripAcross = row.grip + 0.01, peakSlip = 0.12 * row.soft, peakAngle = 6.5 * row.soft, slideGrip = 0.79,
				ratedLoad = row.load, loadLoss = 0.085, pressure = 2.2, bestPressure = 2.4, stiffness = 215000 * (row.load / 3500) ^ 0.75,
				relaxAlong = 0.12 * row.soft, relaxAcross = 0.2 * row.soft, rollingResistance = if row.soft > 1.15 then 0.014 else 0.012,
			},
		}
	end
	local curve = {}
	for i, k in row.curve do
		curve[i] = key(k[1], k[2], k[3])
	end
	return {
		mass = row.mass + (if isAll then 70 else 0),
		inertiaBox = row.box, centerOfMass = row.com, turningCircle = row.circle, turnCenter = row.axles[2],
		maxBrakeTorque = row.brakes, maxHandbrakeTorque = row.hand, speedLimit = row.limit or 0,
		dragArea = row.drag, frontDownforce = row.down[1], rearDownforce = row.down[2],
		axles = { axle(1), axle(2) },
		engine = { maxTorque = row.torque, torqueCurve = Curve.new(curve), idleRpm = row.idle, maxRpm = row.revs, engineBrakeTorque = row.torque * 0.17, inertia = row.spin },
		gearbox = { ratios = row.ratios, reverseRatio = row.reverse, finalDrive = row.final, shiftUpRpm = row.up, shiftDownRpm = row.down_ },
	}
end

return Fleet
