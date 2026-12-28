-- Crashes and drifts a car, puts a fresh one on the road, and compares it with one that has never been hurt.
-- Run from the repo root: luau tests/again.luau
local Settings = require("../src/shared/Vehicle/Settings")
local Rig = require("./rig")

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-52s %8.3f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end

local function upright(car)
	local b = car.b
	b.right, b.up, b.forward = vector.create(1, 0, 0), vector.create(0, 1, 0), vector.create(0, 0, 1)
	b.velocity, b.omega, b.force, b.torque = vector.zero, vector.zero, vector.zero, vector.zero
	b.com = car.v.settings.centerOfMass + vector.create(b.com.x, 0.06, b.com.z)
	car.v:reset()
end

-- Up to 80 km/h, then hard round a bend: how sideways it gets and how far it goes round in the same time.
local function drive(car)
	local input = car.v.input
	input.throttle, input.brake, input.steer, input.handbrake, input.burnout = 1, 0, 0, 0, 0
	local start = car.t
	while car.kmh() < 80 and car.t - start < 30 do car.step() end
	local took = car.t - start
	input.steer = 1
	local slide, turned, stop = 0, 0, car.t + 3
	while car.t < stop do
		car.step()
		slide = math.max(slide, car.v.slideAngle)
		turned += car.b.omega.y * car.dt
	end
	return took, slide, math.deg(turned)
end

-- What a crash is like for the tires: a long spin with everything smoking.
local function hurt(car)
	car.setSpeed(150)
	local input = car.v.input
	input.throttle, input.steer, input.handbrake = 1, 1, 1
	car.b.omega = vector.create(0, 4, 0)
	car.settle(6)
end

-- Nothing of the old car may be left in it.
local function numbers(t, path, out, seen)
	if seen[t] then return out end
	seen[t] = true
	for k, v in t do
		if type(v) == "table" then numbers(v, path .. "." .. tostring(k), out, seen)
		elseif type(v) == "number" or type(v) == "boolean" or type(v) == "vector" then out[path .. "." .. tostring(k)] = v end
	end
	return out
end

for _, one in { { "coupe", Settings.coupe() } } do
	local fresh = Rig.car(60, { settings = one[2] })
	upright(fresh)
	fresh.settle(1)
	local t1, s1, a1 = drive(fresh)
	local other = Rig.car(60, { settings = one[2] })
	hurt(other)
	local hottest = 0
	for _, w in other.v.wheels do hottest = math.max(hottest, w.tire.temperature) end
	print(`the crash leaves the tires at {math.round(hottest)} degrees`)
	for _, w in other.v.wheels do w.tire:update(0 / 0, 10, 1 / 60) w.tire.temperature, w.tire.gas, w.bent = 170, 140, 2 end
	upright(other)
	local bare = Rig.car(60, { settings = one[2] })
	upright(bare)
	local before, after, left = numbers(bare.v, "", {}, {}), numbers(other.v, "", {}, {}), {}
	for name, value in after do
		-- Where the wheel last looked at the road is read anew before it is used.
		if before[name] ~= value and not string.find(name, "strip") and not string.find(name, "ahead") and not string.find(name, "^%.body") then table.insert(left, name) end
	end
	table.sort(left)
	if #left > 0 then print(table.concat(left, "  ")) end
	check("things left over from the old car", #left, 0, 0, "")
	other.settle(1)
	local worst = 1
	for _, w in other.v.wheels do worst = math.min(worst, w.tire.condition) end
	local t2, s2, a2 = drive(other)
	print("fresh", t1, s1, a1, "again", t2, s2, a2)
	check("grip of the worst tire after a reset", worst, 0.97, 1, "")
	check("time to 80 km/h, against a new car", t2 / t1, 0.999, 1.001, "")
	check("slide in the bend, against a new car", s2 - s1, -0.02, 0.02, "deg")
	check("round the bend, against a new car", a2 / a1, 0.999, 1.001, "")
end
assert(failures == 0, `{failures} checks failed`)
print("all checks passed")
