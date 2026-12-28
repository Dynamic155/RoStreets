-- The dials of the tuning room: what they do to a car, and that no setting of them makes it undriveable.
-- Run from the repo root: luau --codegen tests/setup.luau
local Fleet = require("../src/shared/Vehicle/FleetSettings")
local Settings = require("../src/shared/Vehicle/Settings")
local Setup = require("../src/shared/Garage/Setup")
local Rig = require("./rig")

local failures = 0
local function check(name, ok, value)
	if not ok then failures += 1 end
	print((if ok then "ok   " else "FAIL ") .. name, value or "")
end
local function build(name) return if name == "coupe" then Settings.coupe() elseif name == "truck" then Settings.truck() else Fleet.build(name) end
local CARS = { "coupe", "truck", "hatch", "muscle", "super", "van", "offroad", "lorry", "cruiser", "neon", "kei", "wagon", "rally", "sedan", "roadster", "taxi" }

check("nothing turned is the car as it came", next(Setup.read(nil)) == nil and next(Setup.read({ brakes = 100, bias = 0, nonsense = 5 })) == nil)
local wild = Setup.read({ brakes = 1e9, front = -99, rear = 0 / 0, bias = "x", springs = 134 })
check("what cannot be is put right", wild.brakes == 150 and wild.front == -5 and wild.rear == nil and wild.bias == nil and wild.springs == 130)
for _, dial in Setup.list do
	assert((dial.stock - dial.low) % dial.step == 0 and (dial.high - dial.stock) % dial.step == 0, dial.id)
	local s = Setup.turn(nil, dial, 1)
	assert(dial.stock == dial.high or Setup.value(s, dial) == dial.stock + dial.step)
	for _ = 1, 40 do s = Setup.turn(s, dial, -1) end
	assert(Setup.value(s, dial) == dial.low and #Setup.shown(dial, dial.low, Settings.coupe()) > 0)
end

-- Stops from a speed; returns the way and how far round it came.
local function stop(name, setup, kmh, assists)
	local c = Rig.car(120, { settings = Setup.apply(build(name), setup), assists = assists })
	c.setSpeed(kmh)
	local from, slide = c.b.com.z, 0
	c.v.input.brake = 1
	local start = c.t
	c.step()
	while c.kmh() > 5 and c.t - start < 20 do c.step() slide = math.max(slide, c.v.slideAngle) end
	return c.b.com.z - from, slide, c
end
local none = { steering = 1, traction = 1, drift = 1, brakes = 0 }
local plain, weak, strong = stop("coupe", nil, 100), stop("coupe", { brakes = 30 }, 100), stop("coupe", { brakes = 150 }, 100)
check("weak brakes take longer", weak > plain * 1.08 and strong < plain * 1.12, string.format("%.0f, %.0f and %.0f m", weak, plain, strong))
local _, calm = stop("coupe", { bias = 14 }, 120, none)
local _, wild_ = stop("coupe", { bias = -20, brakes = 50 }, 120, none)
print("without anti-lock, sideways:", calm, wild_)
local s = Setup.apply(Settings.coupe(), { bias = 10 })
check("the bias moves, the sum stays", math.abs(s.axles[1].brakeShare / 1.5 - (2 / 3 + 0.1)) < 1e-6 and math.abs(s.axles[1].brakeShare + s.axles[2].brakeShare - 1.5) < 1e-6)

for _, name in CARS do
	local function height(setup)
		local c = Rig.car(120, { settings = Setup.apply(build(name), setup) })
		c.settle(3)
		return c.height(), c
	end
	local stock, low, high, hard = height(nil), height({ front = -5, rear = -5 }), height({ front = 8, rear = 8 }), height({ springs = 160 })
	check(`{name} stands as high as it is told`, math.abs(stock - low - 0.05) < 0.012 and math.abs(high - stock - 0.08) < 0.012 and math.abs(hard - stock) < 0.02, string.format("%.3f %.3f %.3f %.3f", low, stock, high, hard))
end

-- The worst that can be thought of, driven hard.
local EXTREMES = {
	low = { front = -5, rear = -5, springs = 160, dampers = 160, rollFront = 200, rollRear = 200, brakes = 150, lock = 130, wings = 180, diff = 160, pressure = 5 },
	high = { front = 8, rear = 8, springs = 70, dampers = 60, rollFront = 0, rollRear = 0, brakes = 150, bias = -20, lock = 130, wings = 50, diff = 0, pressure = -5 },
	tail = { front = -5, rear = 8, rollFront = 0, rollRear = 200, bias = -20, handbrake = 150, gears = 80, diff = 160 },
	push = { front = 8, rear = -5, rollFront = 200, rollRear = 0, bias = 20, gears = 120 },
}
for _, name in CARS do
	for which, setup in EXTREMES do
		local c = Rig.car(60, { settings = Setup.apply(build(name), Setup.read(setup)) })
		c.setSpeed(130)
		local lean = 0
		for i = 1, 60 * 6 do
			local t = i / 60
			c.v.input.throttle = 0.5
			c.v.input.steer = if t < 1.5 then 1 elseif t < 3 then -1 else 0
			c.v.input.brake = if t > 4 then 1 else 0
			c.step()
			lean = math.max(lean, math.deg(math.acos(math.clamp(c.b.up.y, -1, 1))))
		end
		check(`{name}, {which}: stays on its wheels`, lean < 30 and c.b.com.y < 3, string.format("%.0f deg", lean))
	end
end
assert(failures == 0, `{failures} checks failed`)
print("all checks passed")
