--!strict
-- The cars that can be owned, and everything about each that is not a part or a colour: sizes, places and meshes.
-- Metres in the car's own frame, from the ground under it. Vectors called ...At are x right, y up, z BACKWARDS, as
-- Roblox has it; the rest are x right, y up, z ahead, as the physics has it.
local Cargo = require("../Vehicle/Cargo")
local Settings = require("../Vehicle/Settings")
local FleetSettings = require("../Vehicle/FleetSettings")
local Fits = require("./Fits")
local Fleet = require("./Fleet")

type Parts = { [string]: string }
export type Pipe = { at: vector, way: vector } -- an open end, and where it blows
export type Car = {
	id: string,
	name: string,
	price: number,
	pass: string?, -- comes with that instead of a price: "vip", or "met" for whoever has met the owner
	note: string,
	facts: { string },
	meshes: string, -- folder in Shared
	settings: (parts: Parts?) -> Settings.Vehicle,
	-- Boxes that hit things: width, height, length, middle's height, middle's place ahead.
	hulls: { { number } },
	shell: vector, -- half the size of its outside
	middle: vector, -- of that
	low: vector, high: vector, -- bounds of the paint, z backwards
	wide: number, -- half the width without mirrors
	plates: { [string]: { way: number, width: number, height: number } },
	driver: number, -- from the middle to the driver
	seats: number, -- for friends
	wheelAt: vector, -- the steering wheel's hub, on the driver's centre line
	cabinAt: vector, -- the lamp in the roof
	eyeAt: vector, -- the driver's, from the centre of mass
	bonnetAt: vector, -- the camera on the hood, likewise
	far: number, -- how much further away the camera stands
	smokeAt: vector, -- where it smokes when it is done for, from the centre of mass
	pipes: (parts: Parts) -> { Pipe },
	tubes: { { vector } }, -- the light under the car, from end to end, z backwards
	under: { live: boolean, box: vector, middle: vector? }, -- live: a solid rear axle. box: where the shaft to it begins, and middle where it rests on the way
	bed: ((parts: Parts) -> Cargo.Bed)?,
	hitch: vector?, -- where a trailer couples, z ahead; without one it tows nothing
}

local v = vector.create
local Cars = {}

local pickupPipes: { [string]: { Pipe } } = {
	["pipes.stock"] = { { at = v(0.93, 0.35, 2.60), way = v(1, 0, 0.55) } },
	["pipes.twin"] = { { at = v(-0.61, 0.415, 3.01), way = v(0, 0, 1) }, { at = v(0.61, 0.415, 3.01), way = v(0, 0, 1) } },
	["pipes.side"] = { { at = v(-1.055, 0.34, 1.02), way = v(-0.75, 0, 1) }, { at = v(1.055, 0.34, 1.02), way = v(0.75, 0, 1) } },
	["pipes.stacks"] = { { at = v(-0.69, 1.98, 1.18), way = v(0, 1, 0.42) }, { at = v(0.69, 1.98, 1.18), way = v(0, 1, 0.42) } },
}

Cars.list = {
	{
		id = "coupe", name = "The coupe", price = 0, note = "she started it all",
		facts = { "Low, light and happy sideways", "Rear-wheel drive, five gears" },
		meshes = "CarMesh",
		settings = function()
			return Settings.coupe()
		end,
		hulls = { { 1.74, 0.5, 4.4, 0.55, 0.10 }, { 1.3, 0.5, 1.9, 1.03, -0.4 } },
		shell = v(0.88, 0.5, 2.24), middle = v(0, 0.66, 0.1),
		low = v(-1.04, 0.10, -2.40), high = v(1.04, 1.30, 2.21), wide = 0.87,
		plates = { Body_Plate = { way = 1, width = 0.44, height = 0.115 }, Body_bumper_front_Plate = { way = -1, width = 0.36, height = 0.080 } },
		seats = 1, driver = 0.36, wheelAt = v(0, 0.68, -0.30), cabinAt = v(0, 0.62, 0.10),
		eyeAt = v(0, 0.6356, 0.49), bonnetAt = v(0, 0.70, -0.672), far = 1,
		smokeAt = v(0, 0.4, -1.5),
		pipes = function()
			return { { at = v(0.235, 0.232, 2.21), way = v(0, 0, 1) }, { at = v(0.345, 0.232, 2.21), way = v(0, 0, 1) } }
		end,
		tubes = {
			{ v(-0.74, 0.187, -0.755), v(-0.74, 0.193, 0.795) }, { v(0.74, 0.187, -0.755), v(0.74, 0.193, 0.795) },
			{ v(-0.45, 0.173, -1.72), v(0.45, 0.173, -1.72) }, { v(-0.45, 0.196, 1.58), v(0.45, 0.196, 1.58) },
		},
		under = { live = false, box = v(0, 0.192, 0.74), middle = v(0, 0.192, -0.90) },
	},
	{
		id = "truck", name = "The pickup", price = 20000, note = "she carries things",
		facts = { "Big V8, long bed, slow to turn", "Barrels, crates, rocks and logs in the back", "Four driven wheels if you want them" },
		meshes = "TruckMesh",
		settings = Settings.truck,
		hulls = { { 1.90, 0.60, 5.60, 0.80, -0.05 }, { 1.50, 0.62, 1.50, 1.42, -0.20 } },
		shell = v(0.98, 0.62, 2.86), middle = v(0, 0.92, -0.06),
		low = v(-1.04, 0.36, -2.76), high = v(1.04, 1.88, 2.86), wide = 0.97,
		plates = { Body_Plate = { way = 1, width = 0.40, height = 0.110 }, Body_face_stock_Plate = { way = -1, width = 0.40, height = 0.110 }, Body_nose_winch_Plate = { way = -1, width = 0.40, height = 0.110 } },
		seats = 2, driver = 0.40, wheelAt = v(0, 0.95, -0.49), cabinAt = v(0, 1.05, -0.05),
		eyeAt = v(0, 0.80, 0.37), bonnetAt = v(0, 0.74, -0.75), far = 1.24,
		smokeAt = v(0, 0.42, -1.5),
		pipes = function(parts)
			return pickupPipes[parts.exhaust :: string] or pickupPipes["pipes.stock"]
		end,
		tubes = {
			{ v(-0.80, 0.402, -1.18), v(-0.80, 0.402, 0.86) }, { v(0.80, 0.402, -1.18), v(0.80, 0.402, 0.86) },
			{ v(-0.38, 0.405, -2.25), v(0.38, 0.405, -2.25) }, { v(-0.38, 0.405, 2.45), v(0.38, 0.405, 2.45) },
		},
		under = { live = true, box = v(0, 0.42, 0.40) }, hitch = v(0, 0.52, -2.99),
		bed = function(parts)
			-- A tool box or stacks take the front of it.
			local front = if parts.bed == "bed.box" then -1.46 elseif parts.exhaust == "pipes.stacks" then -1.24 else -1.03
			return { half = 0.79, floor = 0.775, top = 1.12, front = front, back = -2.72, cab = 1.8, gate = 0.42, arch = { x = 0.605, y = 0.455, z = -1.79, r = 0.50 } }
		end,
	},
} :: { Car }

-- The others, whose sizes come from their models.
type Rest = { id: string, name: string, price: number, note: string, facts: { string }, seats: number, far: number, pass: string? }
local REST: { Rest } = {
	{ id = "kei", name = "The kei car", price = 4000, note = "fits in your pocket", facts = { "Tiny, light, and through any gap", "Front-wheel drive, revs like a sewing machine" }, seats = 3, far = 0.88 },
	{ id = "van", name = "The minivan", price = 8000, note = "seats seven, fears nothing", facts = { "Front-wheel drive, room for friends", "Tows more than you would think" }, seats = 4, far = 1.14 },
	{ id = "taxi", name = "The old taxi", price = 10000, note = "the meter is running", facts = { "Night Shift pays 20% more in this one", "Soft, heavy, and it knows every street" }, seats = 3, far = 1.12 },
	{ id = "hatch", name = "The hatch", price = 14000, note = "small, light and up for it", facts = { "Front-wheel drive, revs to 7,600", "Turns in like nothing else" }, seats = 3, far = 0.96 },
	{ id = "roadster", name = "The roadster", price = 18000, note = "mind your hair", facts = { "No roof, so everybody sees your plushies", "Under a tonne, rear-wheel drive" }, seats = 1, far = 0.96 },
	{ id = "sedan", name = "The 90s sedan", price = 28000, note = "sideways is a direction", facts = { "Turns its wheels further than any other", "Rear-wheel drive, made to slide" }, seats = 3, far = 1.04 },
	{ id = "offroad", name = "The off-roader", price = 36000, note = "a box on big wheels", facts = { "Four driven wheels, always", "Rides over what others drive round" }, seats = 3, far = 1.14 },
	{ id = "muscle", name = "The muscle car", price = 50000, note = "all shoulder and no subtlety", facts = { "Big V8 up front, rear wheels behind it", "Goes sideways if you look at it" }, seats = 2, far = 1.08 },
	{ id = "wagon", name = "The wagon", price = 60000, note = "groceries, very quickly", facts = { "Looks like the school run, pulls like a muscle car", "Big V8, four driven wheels" }, seats = 3, far = 1.10 },
	{ id = "rally", name = "The rally hatch", price = 70000, note = "seven left over crest", facts = { "Four driven wheels, always", "Lamp pod, roof scoop and mud flaps as standard" }, seats = 1, far = 1.00 },
	{ id = "lorry", name = "The lorry", price = 90000, note = "eight gears and a bed", facts = { "Pulls the big trailers", "Eight gears, 135 km/h and no hurry" }, seats = 1, far = 1.75 },
	{ id = "super", name = "The supercar", price = 170000, note = "low, loud and behind you", facts = { "V8 behind the seats, six gears", "0 to 100 in under four seconds" }, seats = 1, far = 1.02 },
	{ id = "cruiser", name = "The cruiser", price = 0, pass = "vip", note = "the back seat has a view", facts = { "Five and a half metres, and a chrome cat", "Big V8, quieter than it should be" }, seats = 3, far = 1.24 },
	{ id = "neon", name = "The concept", price = 0, pass = "met", note = "it is from next Thursday", facts = { "Light in every seam, in your cabin glow", "V8 behind the seats, seven gears" }, seats = 1, far = 1.02 },
}

for _, one in REST do
	local id, at = one.id, Fleet[one.id]
	local com = FleetSettings.build(id).centerOfMass
	local middle, tall, long = (at.nose + at.tail) / 2, at.roof - at.bottom, at.nose - at.tail
	local floor, belt = at.bottom + 0.13, at.belt - 0.03
	local rear, front = at.cabin[1], at.cabin[2]
	local shorter = (front - rear) * (if at.is_cab then 0.98 else 0.74)
	local hulls = {
		{ at.wide * 2 - 0.02, belt - floor, long - 0.06, (belt + floor) / 2, middle },
		{ at.half_top * 2 + 0.12, at.roof - 0.02 - belt, shorter, (at.roof - 0.02 + belt) / 2, (front + rear) / 2 - (if at.is_cab then 0 else 0.05) },
	}
	if at.is_cab then
		hulls[1] = { 2.36, 0.62, long - 0.06, 0.79, middle }
		hulls[2] = { 2.36, at.roof - 1.12, front - rear, (at.roof + 1.10) / 2, (front + rear) / 2 }
	end
	local pipes = at.pipes
	table.insert(Cars.list, {
		id = id, name = one.name, price = one.price, pass = one.pass, note = one.note, facts = one.facts,
		meshes = string.upper(string.sub(id, 1, 1)) .. string.sub(id, 2) .. "Mesh",
		settings = function(parts)
			return FleetSettings.build(id, parts)
		end,
		hulls = hulls,
		shell = v(at.wide, tall / 2, long / 2), middle = v(0, at.bottom + tall / 2, middle),
		low = at.low, high = at.high, wide = at.wide,
		plates = { Body_Plate = { way = 1, width = 0.44, height = 0.115 }, Body_plate_front_Plate = { way = -1, width = if at.is_cab then 0.44 else 0.36, height = if at.is_cab then 0.100 else 0.080 } },
		seats = one.seats, driver = at.driver, wheelAt = at.wheelAt, cabinAt = at.cabinAt,
		-- From the centre of mass, z backwards.
		eyeAt = v(0, at.eye.y - com.y, at.eye.z + com.z), bonnetAt = if at.is_cab then v(0, 1.95 - com.y, com.z - 2.80) else v(0, at.bonnet.y - com.y, at.bonnet.z + com.z), far = one.far,
		smokeAt = v(0, at.smoke.y - com.y, at.smoke.z + com.z),
		pipes = function(parts)
			return pipes[parts.exhaust :: string] or pipes["exhaust.stock"]
		end,
		tubes = at.tubes, hitch = if at.is_cab then v(0, 1.12, -1.72) elseif at.hitch[1] > 0 then v(0, at.hitch[1], at.hitch[2]) else nil,
		under = if at.is_cab then { live = true, box = v(0, 0.60, 0.9) }
			elseif at.mid then { live = false, box = v(0, at.bottom + 0.12, at.axles[2] + 0.55) }
			else { live = false, box = v(0, at.bottom + 0.02, at.axles[1] - 0.72), middle = v(0, at.bottom + 0.02, -0.55) },
	} :: any)
end

-- Rubber, gearbox and steering are the same goods for every car.
for _, car in Cars.list do
	local build = car.settings
	car.settings = function(parts)
		return Fits.apply(build(parts), parts)
	end
end

function Cars.find(id: any): Car
	for _, car in Cars.list do
		if car.id == id then
			return car
		end
	end
	return Cars.list[1]
end

function Cars.exists(id: any): boolean
	return Cars.find(id).id == id
end

return Cars
