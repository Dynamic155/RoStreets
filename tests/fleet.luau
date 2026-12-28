-- The six later cars: whether each stands, pulls, stops and corners as it should, and how fast it is.
-- Run from the repo root: luau -O2 --codegen tests/fleet.luau
local Fleet = require("../src/shared/Vehicle/FleetSettings")
local Pedals = require("../src/shared/Vehicle/Pedals")
local Tune = require("../src/shared/Vehicle/Tune")
local Rig = require("./rig")

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-46s %8.2f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end
local function new(name, parts, options)
	options = options or {}
	options.settings = Fleet.build(name, parts)
	local car = Rig.car(60, options)
	function car.run(seconds, fn)
		local stop = car.t + seconds
		while car.t < stop do
			if fn and fn() then return true end
			car.step()
		end
		return false
	end
	car.run(3)
	return car
end
local function sprint(car, to)
	local from = car.t
	car.v.input.throttle = 1
	return if car.run(60, function() return car.kmh() >= to end) then car.t - from else 99
end
local function corner(name, parts, kmh)
	local c = new(name, parts)
	c.setSpeed(kmh)
	local least, most, sum, n = 1, 0, 0, 0
	local pedals, keys = Pedals.new(), { forward = 0.35, backward = 0, handbrake = 0, steer = 1, nitro = 0, analog = false }
	local from = c.t
	c.run(5, function()
		pedals:update(c.v, keys, c.dt)
		least = math.min(least, c.b.up.y)
		most = math.max(most, math.abs(math.deg(math.asin(c.b.right.y))))
		if c.t > from + 1.5 then
			sum += vector.magnitude(c.b.velocity) * math.abs(c.b.omega.y) / 9.81
			n += 1
		end
	end)
	return least, most, sum / n
end

local WANTED = {
	hatch = { hp = { 200, 240 }, sprint = { 5.5, 8 }, top = { 215, 260 }, brake = { 0.9, 1.35 }, lean = { 0.8, 5 }, side = { 0.75, 1.15 } },
	muscle = { hp = { 380, 480 }, sprint = { 4, 6 }, top = { 250, 310 }, brake = { 0.9, 1.35 }, lean = { 1, 5 }, side = { 0.75, 1.15 } },
	super = { hp = { 500, 620 }, sprint = { 2.8, 4.4 }, top = { 290, 350 }, brake = { 1.05, 1.95 }, lean = { 0.3, 3 }, side = { 0.9, 1.4 } },
	cruiser = { hp = { 470, 640 }, sprint = { 3.8, 5.6 }, top = { 265, 325 }, brake = { 0.9, 1.35 }, lean = { 1, 6 }, side = { 0.75, 1.15 } },
	neon = { hp = { 460, 580 }, sprint = { 2.9, 4.6 }, top = { 285, 350 }, brake = { 1.05, 1.9 }, lean = { 0.3, 3 }, side = { 0.9, 1.4 } },
	kei = { hp = { 75, 100 }, sprint = { 8, 13 }, top = { 150, 190 }, brake = { 0.85, 1.3 }, lean = { 1, 7 }, side = { 0.62, 1.15 } },
	wagon = { hp = { 390, 490 }, sprint = { 3.6, 5.4 }, top = { 250, 310 }, brake = { 0.9, 1.35 }, lean = { 1, 5 }, side = { 0.75, 1.15 } },
	rally = { hp = { 300, 370 }, sprint = { 3.4, 5 }, top = { 220, 275 }, brake = { 0.95, 1.4 }, lean = { 0.8, 5 }, side = { 0.8, 1.2 } },
	sedan = { hp = { 250, 310 }, sprint = { 4.8, 7 }, top = { 220, 270 }, brake = { 0.9, 1.35 }, lean = { 0.8, 5 }, side = { 0.75, 1.15 } },
	roadster = { hp = { 140, 190 }, sprint = { 5.8, 8.5 }, top = { 195, 240 }, brake = { 0.95, 1.4 }, lean = { 0.5, 4 }, side = { 0.8, 1.2 } },
	taxi = { hp = { 200, 260 }, sprint = { 6.5, 10 }, top = { 190, 235 }, brake = { 0.75, 1.15 }, lean = { 1.5, 8 }, side = { 0.6, 1.05 } },
	offroad = { hp = { 230, 330 }, sprint = { 6, 10 }, top = { 170, 215 }, brake = { 0.75, 1.1 }, lean = { 1.5, 8 }, side = { 0.55, 1 } },
	van = { hp = { 200, 290 }, sprint = { 6.5, 10 }, top = { 195, 240 }, brake = { 0.8, 1.1 }, lean = { 1.5, 7 }, side = { 0.6, 1.05 } },
	lorry = { hp = { 520, 780 }, sprint = { 7, 17 }, top = { 125, 136 }, brake = { 0.6, 1.0 }, lean = { 0.8, 8 }, side = { 0.45, 0.9 } },
}
for name, want in WANTED do
	print("--- " .. name)
	local settings = Fleet.build(name)
	local still = new(name)
	check("stands level", math.deg(math.asin(still.b.forward.y)), -0.5, 0.5, "deg")
	for i = 1, 3, 2 do
		check("the spring sits where it should", still.v.wheels[i].springLength - settings.axles[(i + 1) // 2].rest, -0.012, 0.012, "m")
	end
	check("horsepower", Tune.horsepower(settings.engine, Tune.of({})), want.hp[1], want.hp[2], "hp")
	check("0 to 100 km/h", sprint(still, 100), want.sprint[1], want.sprint[2], "s")
	still.run(55)
	check("top speed", still.kmh(), want.top[1], want.top[2], "km/h")
	still.v.input.throttle, still.v.input.brake = 0, 1
	local z, speed = still.b.com.z, still.kmh() / 3.6
	still.run(20, function() return still.kmh() < 1 end)
	check("brakes, as g", speed ^ 2 / 2 / (still.b.com.z - z) / 9.81, want.brake[1], want.brake[2], "g")
	check("and stays straight", math.abs(still.b.com.x), 0, 0.6, "m")
	local least, lean, side = corner(name, nil, 80)
	check("full lock at 80 km/h does not tip it over", least, 0.965, 1, "")
	check("it leans", lean, want.lean[1], want.lean[2], "deg")
	check("holds in a bend", side, want.side[1], want.side[2], "g")
	if name ~= "lorry" then
		check("lifted, it still stays on its wheels", (corner(name, { ride = "ride.lift" }, 100)), 0.95, 1, "")
		local built = new(name, { ride = "ride.low", drive = "drive.all" }, { ground = function(_, zz) return if zz > 60 then 0.06 * math.sin((zz - 60) * 0.9) else 0 end })
		check("lowered it sits lower", still.height() - built.height(), 0.025, 0.07, "m")
		built.setSpeed(90)
		built.run(5)
		check("and a rough road does not blow it up", built.b.up.y, 0.95, 1, "")
	end
	local back = new(name)
	local pedals, keys = Pedals.new(), { forward = 0, backward = 1, handbrake = 0, steer = 0, nitro = 0, analog = false }
	back.run(5, function() pedals:update(back.v, keys, back.dt) end)
	check("reverses", back.kmh(), -100, -10, "km/h")
end
assert(failures == 0, failures .. " checks failed")
print("all checks passed")
