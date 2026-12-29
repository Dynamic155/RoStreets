--!strict
-- What a mechanic can turn without buying anything: brakes, springs, height, gearing. Each car keeps its own setup. Every
-- number is how far it is from how the car came, so that nothing at all is the car as it was. No Roblox calls.
local Settings = require("../Vehicle/Settings")

-- low, high, step: what it may be. stock: where it begins.
export type Dial = { id: string, name: string, about: string, low: number, high: number, step: number, unit: string, stock: number }
export type Setup = { [string]: number }

local Setup = {}

local function share(id: string, name: string, low: number, high: number, about: string): Dial
	return { id = id, name = name, about = about, low = low, high = high, step = 10, unit = "%", stock = 100 }
end

Setup.list = {
	share("brakes", "Brake strength", 30, 150, "Low rolls on longer. High locks the wheels, unless anti-lock helps"),
	{ id = "bias", name = "Brake bias", about = "To the rear, and the back comes round. Felt most with anti-lock off", low = -20, high = 20, step = 2, unit = "bias", stock = 0 },
	share("handbrake", "Handbrake", 50, 150, "How hard it locks the rear wheels"),
	{ id = "front", name = "Height, front", about = "Low leans less and looks right. High takes kerbs", low = -5, high = 8, step = 1, unit = "cm", stock = 0 },
	{ id = "rear", name = "Height, rear", about = "Higher than the front makes her turn in more", low = -5, high = 8, step = 1, unit = "cm", stock = 0 },
	share("springs", "Springs", 70, 160, "Stiff is quick and nervous, soft is slow and forgiving"),
	share("dampers", "Dampers", 60, 160, "How fast she stops bouncing"),
	share("rollFront", "Front roll bar", 0, 200, "Stiffer: less lean, and she pushes wide"),
	share("rollRear", "Rear roll bar", 0, 200, "Stiffer: less lean, and the back slides sooner"),
	{ id = "camber", name = "Wheel tilt", about = "Leans the tops of the wheels in. Only for looks", low = -8, high = 0, step = 1, unit = "deg", stock = 0 },
	{ id = "pressure", name = "Tire pressure", about = "Too soft or too hard both cost grip", low = -5, high = 5, step = 1, unit = "bar", stock = 0 },
	share("diff", "Rear differential", 0, 160, "Locked drives both wheels, and slides more readily"),
	share("gears", "Gearing", 80, 120, "Low pulls harder, high goes faster"),
	share("wings", "Downforce", 50, 180, "Grip at speed, paid for with top speed"),
	share("lock", "Steering lock", 80, 130, "How far the front wheels turn"),
} :: { Dial }

-- The dials, a few at a time: name, icon, and the first and last of the list.
Setup.groups = {
	{ name = "Brakes", icon = "wheels", from = 1, to = 3 },
	{ name = "Suspension", icon = "chassis", from = 4, to = 9 },
	{ name = "Wheels", icon = "tuning", from = 10, to = 11 },
	{ name = "Drive", icon = "engine", from = 12, to = 15 },
}

function Setup.find(id: any): Dial?
	for _, dial in Setup.list do
		if dial.id == id then
			return dial
		end
	end
	return nil
end

-- The nearest thing a dial can be set to.
local function snap(dial: Dial, value: number): number
	return math.clamp(dial.low + math.round((value - dial.low) / dial.step) * dial.step, dial.low, dial.high)
end

-- Reads what is saved or sent. Only what differs from stock is kept.
function Setup.read(saved: any): Setup
	local out: Setup = {}
	if type(saved) == "table" then
		for _, dial in Setup.list do
			local value = saved[dial.id]
			if type(value) == "number" and value == value then
				local set = snap(dial, value)
				if set ~= dial.stock then
					out[dial.id] = set
				end
			end
		end
	end
	return out
end

function Setup.value(setup: Setup?, dial: Dial): number
	return if setup and setup[dial.id] then setup[dial.id] else dial.stock
end

-- One notch up or down. Returns a new setup.
function Setup.turn(setup: Setup?, dial: Dial, way: number): Setup
	local new = table.clone(setup or {})
	new[dial.id] = Setup.value(setup, dial) + way * dial.step
	return Setup.read(new)
end

-- What stands behind a dial. car: its settings as it came, for the ones that have a number of their own.
function Setup.shown(dial: Dial, value: number, car: Settings.Vehicle): string
	if dial.unit == "bias" then
		local front, rear = car.axles[1].brakeShare, car.axles[2].brakeShare
		return string.format("%d%% front", math.round(front / (front + rear) * 100 + value))
	elseif dial.unit == "bar" then
		return string.format("%.1f bar", car.axles[1].tire.pressure + value / 10)
	elseif dial.unit == "cm" then
		return if value == 0 then "stock" else string.format("%+d cm", value)
	elseif dial.unit == "deg" then
		return string.format("%.1f deg", car.axles[1].camber + value)
	end
	return `{value}%`
end

-- Turns the dials on a car. vehicle: made for this alone, because it is changed. Returns it.
function Setup.apply(vehicle: Settings.Vehicle, setup: Setup?): Settings.Vehicle
	if not setup or next(setup) == nil then
		return vehicle
	end
	local function get(id: string): number
		return Setup.value(setup, Setup.find(id) :: Dial)
	end
	vehicle.maxBrakeTorque *= get("brakes") / 100
	vehicle.maxHandbrakeTorque *= get("handbrake") / 100
	vehicle.gearbox.finalDrive *= 200 / (get("gears") + 100) -- half as much as it says, or first gear would be useless
	local wings = get("wings") / 100
	vehicle.frontDownforce *= wings
	vehicle.rearDownforce *= wings
	vehicle.dragArea *= 1 + 0.16 * (wings - 1)
	vehicle.turningCircle *= 100 / get("lock")

	local front, rear = vehicle.axles[1], vehicle.axles[2]
	local all = front.brakeShare + rear.brakeShare
	local toFront = math.clamp(front.brakeShare / all + get("bias") / 100, 0.3, 0.92)
	front.brakeShare, rear.brakeShare = all * toFront, all * (1 - toFront)
	rear.limitedSlip = math.min(rear.limitedSlip * get("diff") / 100, 0.95)

	local springs, dampers = get("springs") / 100, get("dampers") / 100
	for _, axle in vehicle.axles do
		local isRear = axle == rear
		-- A stiffer spring gives less under the same weight, so it is shorter, and the car stands as high as before.
		local give = (axle.longest - axle.rest) / springs
		local up = get(if isRear then "rear" else "front") / 100
		axle.rest += up
		axle.shortest += up
		axle.longest = axle.rest + give
		axle.springRate *= springs
		local firm = dampers * math.sqrt(springs)
		axle.bump *= firm
		axle.rebound *= firm
		axle.bumpFast *= firm
		axle.reboundFast *= firm
		axle.antiRollRate *= get(if isRear then "rollRear" else "rollFront") / 100
		axle.camber += get("camber")
		axle.tire.pressure += get("pressure") / 10
	end
	return vehicle
end

return Setup
