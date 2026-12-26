-- Trailers behind the real car physics: pulling, stopping, bends, hills and reversing.
-- Run from the repo root: luau -O2 --codegen tests/towing.luau
local Fleet = require("../src/shared/Vehicle/FleetSettings")
local Settings = require("../src/shared/Vehicle/Settings")
local Pedals = require("../src/shared/Vehicle/Pedals")
local Towing = require("../src/shared/Vehicle/Towing")
local Trailers = require("../src/shared/Garage/Trailers")
local Rig = require("./rig")

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-46s %8.2f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end
local HITCH = { truck = vector.create(0, 0.52, -2.99), hatch = vector.create(0, 0.42, -2.08), van = vector.create(0, 0.42, -2.57), offroad = vector.create(0, 0.56, -2.24), muscle = vector.create(0, 0.40, -2.50), lorry = vector.create(0, 1.12, -1.72) }

local function new(name, id, ground)
	local parts = { trailer = id }
	local settings = if name == "truck" then Settings.truck(parts) else Fleet.build(name, parts)
	local tow = Towing.new(Trailers.find(id))
	local options = { settings = settings, ground = ground }
	local puller
	options.before = function(self)
		puller = puller or { mass = self.v.sprungMass, turning = self.v.inertia.y, com = settings.centerOfMass, hitch = HITCH[name] }
		tow:step(self.b:read(), puller, self.v.input.brake, function(x, z) return self.b:ground(x, z, 0) end, 9.81, self.dt)
		self.v.isTowing = true
		self.v.loadForce, self.v.loadTorque = tow.force, tow.torque
	end
	local car = Rig.car(60, options)
	car.tow = tow
	function car.run(seconds, fn)
		local stop = car.t + seconds
		while car.t < stop do
			if fn and fn() then return true end
			car.step()
		end
		return false
	end
	-- How far the two halves of the coupling are apart.
	function car.gap()
		local s = car.b:read()
		local h = HITCH[name]
		local at = s.position + s.right * h.x + s.forward * h.z + s.up * h.y
		local sn, c = math.sin(tow.h), math.cos(tow.h)
		return math.sqrt((tow.x + sn * tow.lead - at.x) ^ 2 + (tow.z + c * tow.lead - at.z) ^ 2)
	end
	car.run(3)
	return car
end
local function drive(car, seconds, keys, each)
	local pedals = Pedals.new()
	keys.handbrake, keys.nitro, keys.analog = 0, 0, false
	car.run(seconds, function() pedals:update(car.v, keys, car.dt) if each then each() end end)
end
local function alone(name) return if name == "truck" then Settings.truck() else Fleet.build(name) end
local function sprint(car, to)
	local from = car.t
	car.v.input.throttle = 1
	return if car.run(90, function() return car.kmh() >= to end) then car.t - from else 99
end

for _, pair in { { "hatch", "trailer.utility" }, { "truck", "trailer.boat" }, { "van", "trailer.box" }, { "offroad", "trailer.carrier" }, { "muscle", "trailer.carrier" }, { "lorry", "semi.flat" }, { "lorry", "semi.box" }, { "lorry", "semi.tank" } } do
	local name, id = pair[1], pair[2]
	print(`--- {name} with {id}`)
	local isBig = name == "lorry"
	local car = new(name, id)
	check("stands level", math.deg(math.asin(car.b.forward.y)), -1.6, 1.6, "deg")
	check("on its springs, off the stops", car.v.wheels[3].springLength - car.v.axles[2].settings.shortest, 0.02, 0.4, "m")
	local bare = Rig.car(60, { settings = alone(name) })
	bare.run = function(seconds, fn) local stop = bare.t + seconds while bare.t < stop do if fn() then return true end bare.step() end return false end
	bare.settle(3)
	local quick = sprint(bare, 60)
	local slow = sprint(car, 60)
	check("0 to 60 km/h with it, against alone", slow / quick, 1.12, if isBig then 5 else 3.2, "x")
	check("the coupling holds", car.gap(), 0, 0.06, "m")
	car.run(35)
	check("top speed with it", car.kmh(), if isBig then 85 else 105, if isBig then 136 else 240, "km/h")
	check("and it runs straight", math.abs(math.deg(car.tow.fold)), 0, 0.5, "deg")
	-- A flick of the wheel at 90 dies out.
	car.setSpeed(if isBig then 80 else 90)
	car.tow:release()
	car.run(0.5)
	drive(car, 0.4, { forward = 0.4, backward = 0, steer = 1 })
	local worst = 0
	drive(car, 6, { forward = 0.4, backward = 0, steer = 0 }, function() worst = math.max(worst, math.abs(math.deg(car.tow.fold))) end)
	check("a flick swings it", worst, 0.8, 40, "deg")
	check("and it settles again", math.abs(math.deg(car.tow.fold)), 0, 1.2, "deg")
	-- Braking hard in a straight line.
	car = new(name, id)
	car.setSpeed(80)
	car.tow:release()
	car.run(0.3)
	local from, v0 = car.b.com.z, car.kmh() / 3.6
	drive(car, 20, { forward = 0, backward = 1, steer = 0 }, function() if car.kmh() < 1.5 then car.t = 1e9 end end)
	check("stops, as g", v0 ^ 2 / 2 / (car.b.com.z - from) / 9.81, 0.35, 1.15, "g")
	check("without folding up", math.abs(math.deg(car.tow.fold)), 0, 4, "deg")
	-- A steady bend: it cuts the corner and stays behind.
	car = new(name, id)
	car.setSpeed(45)
	car.tow:release()
	local lowest, most = 1, 0
	drive(car, 8, { forward = 0.35, backward = 0, steer = if isBig then 0.3 else 0.22 }, function() lowest = math.min(lowest, car.b.up.y) most = math.max(most, math.abs(math.deg(car.tow.fold))) end)
	check("bends in the middle in a bend", math.abs(math.deg(car.tow.fold)), 0.8, 55, "deg")
	check("does not fold", most, 2, 62, "deg")
	check("nor tips the car over", lowest, 0.96, 1, "")
	check("the coupling holds", car.gap(), 0, 0.10, "m")
	-- Full lock at speed is asking for it, but nothing may blow up.
	car = new(name, id)
	car.setSpeed(100)
	car.tow:release()
	drive(car, 6, { forward = 1, backward = 0, steer = 1 })
	check("survives full lock at 100", car.b.up.y, 0.5, 1, "")
	-- Thrown into a bend, off the gas, then braking: the back of the car must not be pushed round.
	car = new(name, id)
	car.setSpeed(50)
	car.tow:release()
	local widest = 0
	local function watch() widest = math.max(widest, math.abs(math.deg(car.tow.fold))) end
	drive(car, 1.5, { forward = 0, backward = 0, steer = 0.4 }, watch)
	drive(car, 1, { forward = 0, backward = 0, steer = 0 }, watch)
	drive(car, 1, { forward = 0, backward = 1, steer = 0 }, watch)
	check("does not jackknife when it is thrown about", widest, 1, 45, "deg")
	-- Uphill it pulls back, and it can set off there.
	car = new(name, id, function(_, z) return math.max(z, 0) * 0.10 end)
	drive(car, 25, { forward = 1, backward = 0, steer = 0 })
	check("climbs one in ten", car.kmh(), if isBig then 22 else 45, 230, "km/h")
	-- Backwards the trailer goes the other way than the car.
	car = new(name, id)
	drive(car, 3.5, { forward = 0, backward = 1, steer = 0.35 })
	check("reverses", car.kmh(), -80, -4, "km/h")
	check("and swings round", math.abs(math.deg(car.tow.fold)), 3, 76, "deg")
end
assert(failures == 0, failures .. " checks failed")
print("all checks passed")
