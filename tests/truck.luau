-- The pickup: how it drives, and what a load in the bed does to it.
-- Run from the repo root: luau -O2 --codegen tests/truck.luau
local Settings = require("../src/shared/Vehicle/Settings")
local Cargo = require("../src/shared/Vehicle/Cargo")
local Pedals = require("../src/shared/Vehicle/Pedals")
local Tune = require("../src/shared/Vehicle/Tune")
local Rig = require("./rig")

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-52s %8.2f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end
local BED = { half = 0.79, floor = 0.78, top = 1.12, front = -1.0, back = -2.73, cab = 1.8, gate = 0.42, arch = { x = 0.605, y = 0.455, z = -1.79, r = 0.50 } }

-- load: what is in the bed. gate: how far open.
local function truck(parts, load, options)
	options = options or {}
	local settings = Settings.truck(parts)
	local cargo = Cargo.new(BED)
	cargo:fill(load or "")
	local car
	options.settings = settings
	options.gate = 0
	options.before = function(self)
		local state = self.b:read()
		cargo:simulate(state, settings.centerOfMass, 9.81, options.gate, self.dt)
		self.v.loadForce, self.v.loadTorque = cargo:pushOn(state)
	end
	car = Rig.car(60, options)
	car.cargo, car.options = cargo, options
	function car.run(seconds, fn)
		local stop = car.t + seconds
		while car.t < stop do
			if fn and fn() then return true end
			car.step()
		end
		return false
	end
	function car.pitch() return math.deg(math.asin(car.b.forward.y)) end
	function car.lean() return math.deg(math.asin(car.b.right.y)) end
	car.run(2.5)
	return car
end
local function sprint(car, to)
	local from = car.t
	car.v.input.throttle = 1
	return if car.run(40, function() return car.kmh() >= to end) then car.t - from else 99
end

local empty = truck()
check("stands level", empty.pitch(), -0.6, 0.6, "deg")
check("the springs sit where they should", empty.v.wheels[1].springLength, 0.345, 0.385, "m")
check("and at the back", empty.v.wheels[3].springLength, 0.345, 0.385, "m")
check("horsepower", Tune.horsepower(Settings.truck().engine, Tune.of({})), 240, 300, "hp")
local quick = sprint(empty, 100)
check("0 to 100 km/h", quick, 7, 11, "s")
empty.run(45)
check("top speed", empty.kmh(), 195, 235, "km/h")
empty.v.input.throttle, empty.v.input.brake = 0, 1
local z, speed = empty.b.com.z, empty.kmh() / 3.6
empty.run(20, function() return empty.kmh() < 1 end)
check("brakes, as g", speed ^ 2 / 2 / (empty.b.com.z - z) / 9.81, 0.75, 1.1, "g")
check("and stays straight", math.abs(empty.b.com.x), 0, 0.5, "m")
check("four driven wheels pull away harder", quick - sprint(truck({ drive = "drive.all" }), 100), 0.2, 4, "s")

local function corner(parts, load, kmh)
	local c = truck(parts, load)
	c.setSpeed(kmh)
	local least, most, wheels = 1, 0, 0
	local pedals, keys = Pedals.new(), { forward = 0.35, backward = 0, handbrake = 0, steer = 1, nitro = 0, analog = false }
	c.run(5, function()
		pedals:update(c.v, keys, c.dt)
		least = math.min(least, c.b.up.y)
		most = math.max(most, math.abs(c.lean()))
	end)
	return c, least, most, vector.magnitude(c.b.velocity) * math.abs(c.b.omega.y) / 9.81
end
local bend, up, lean, side = corner(nil, "", 80)
check("full lock at 80 km/h does not tip it over", up, 0.97, 1, "")
check("it leans", lean, 1.5, 7, "deg")
check("holds in a bend", side, 0.6, 1.0, "g")
local _, _, low = corner({ ride = "ride.low" }, "", 80)
check("lowered, it leans less", lean - low, 0.3, 5, "deg")
local _, upHigh = corner({ ride = "ride.lift" }, "", 100)
check("lifted, it still stays on its wheels", upHigh, 0.95, 1, "")

for load in Cargo.loads do
	local c = truck(nil, load)
	c.run(2)
	local kg = Cargo.weight(load)
	print(`--- {load}: {#c.cargo.items} pieces, {math.round(kg)} kg`)
	check("all of it stays aboard", c.cargo:left(), 1, 1, "")
	local quickest = 0
	for _, item in c.cargo.items do quickest = math.max(quickest, vector.magnitude(item.velocity)) end
	check("and comes to rest", quickest, 0, 0.05, "m/s")
	check("weighs what it should", -c.cargo.force.y / 9.81 / kg, 0.93, 1.07, "")
	check("pushes the back down", c.pitch(), 0.15, 4, "deg")
	check("off the bump stops", c.v.wheels[3].springLength, 0.25, 0.36, "m")
	check("slower with it", sprint(c, 100) - quick, 0.4, 6, "s")
	check("a hard start keeps it", c.cargo:left(), 0.85, 1, "")
	c.v.input.throttle, c.v.input.brake = 0, 1
	local from, v0 = c.b.com.z, c.kmh() / 3.6
	c.run(12, function() return c.kmh() < 1 end)
	check("brakes with it, as g", v0 ^ 2 / 2 / (c.b.com.z - from) / 9.81, 0.6, 1.1, "g")
	local least = 1
	local b, worst, _, g = corner(nil, load, 80)
	check("a bend at 80 does not tip it over", worst, 0.95, 1, "")
	check("holds in a bend", g, 0.5, 1.0, "g")
	check("pieces still there", b.cargo:left(), 0.3, 1, "")
end

-- The load slides to the outside.
local before, _, _, _ = corner(nil, "load.crates", 60)
local x = 0
for _, item in before.cargo.items do x += item.at.x / #before.cargo.items end
check("a load shifts outwards, m", -x, 0.03, 0.5, "m")

local open = truck(nil, "load.barrels")
open.options.gate = 1.6
sprint(open, 60)
check("an open tailgate lets go of it", open.cargo:left(), 0, 0.7, "")
check("whatever fell can be found", #open.cargo.lost, 1, 6, "")
local bump = truck(nil, "load.barrels", { ground = function(_, zz) return if zz > 60 then 0.09 * math.sin((zz - 60) * 0.9) else 0 end })
bump.setSpeed(70)
bump.run(5)
check("a rough road does not blow it up", bump.b.up.y, 0.9, 1, "")

local started, n = os.clock(), 0
local busy = truck(nil, "load.rubble")
local state = busy.b:read()
started = os.clock()
for _ = 1, 600 do busy.cargo:simulate(state, vector.create(0, 0.66, 0.26), 9.81, 0, 1 / 60) n += 1 end
print(string.format("time for a step of the fullest load: %.3f ms", (os.clock() - started) / n * 1000))
assert(failures == 0, failures .. " checks failed")
print("all checks passed")
