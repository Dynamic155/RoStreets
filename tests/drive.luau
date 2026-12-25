-- Drives the real car code on a small rigid body, without Roblox.
-- Run from the repo root: luau tests/drive.luau
local Pedals = require("../src/shared/Vehicle/Pedals")
local Rig = require("./rig")
local G = 9.81

local function car(hz, options)
	options = options or {}
	local slope = options.slope or 0
	local self = Rig.car(hz, {
		ground = function(_, z) return z * math.tan(slope) end, grip = options.grip, assists = options.assists,
	})
	function self.run(seconds, fn)
		local stop = self.t + seconds
		while self.t < stop do
			if fn and fn(self.t) then return true end
			self.step()
		end
		return false
	end
	self.run(1)
	return self
end

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-44s %8.2f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end

for _, hz in { 60, 30 } do
	print(`--- {hz} Hz`)

	local c = car(hz)
	local start = c.t
	c.v.input.throttle = 1
	c.run(30, function() return c.kmh() >= 100 end)
	check("0 to 100 km/h", c.t - start, 4.5, 7.5, "s")
	c.v.input.throttle = 0
	c.v.input.brake = 1
	local from, locked = c.b.com, 0
	c.run(10, function()
		for _, w in c.v.wheels do if w.isLocked then locked += 1 end end
		return c.v.speedForward < 0.1
	end)
	check("100 to 0 braking distance", vector.magnitude(c.b.com - from), 33, 37, "m") -- physics: v2 / (2 * 1.12 g) = 35.1 m
	check("steps with a locked wheel", locked, 0, 0, "")

	c = car(hz)
	c.v.input.throttle = 1
	c.run(120)
	check("top speed", c.kmh(), 235, 275, "km/h")

	-- Hold 60 km/h with full steer and read the lateral acceleration.
	c = car(hz)
	c.run(30, function() c.v.input.throttle = 1 return c.kmh() >= 60 end)
	local best = 0
	c.v.input.steer = 1
	c.run(8, function()
		c.v.input.throttle = math.clamp((60 - c.kmh()) * 0.2, 0, 1)
		best = best * 0.97 + math.abs(c.b.omega.y) * vector.magnitude(c.b.velocity) / G * 0.03
	end)
	check("steady corner, full key at 60 km/h", best, 0.9, 1.2, "g")
	check("body slide in that corner", c.v.slideAngle, 0, 12, "deg")

	-- Slam the steering left and right at 120 km/h.
	c = car(hz)
	c.run(30, function() c.v.input.throttle = 1 return c.kmh() >= 120 end)
	local worst, t0 = 0, c.t
	c.run(5, function(t)
		local p = t - t0
		c.v.input.steer = if p < 0.6 then 1 elseif p < 1.2 then -1 else 0
		c.v.input.throttle = 0.3
		worst = math.max(worst, c.v.slideAngle)
	end)
	check("lane change at 120, worst slide", worst, 0, 12, "deg")
	check("lane change at 120, spin left after", math.abs(c.b.omega.y), 0, 0.02, "rad/s")

	-- Parked on a 10 degree hill with the brake on.
	c = car(hz, { slope = math.rad(10) })
	c.v.input.brake = 1
	c.run(2)
	local parked = c.b.com
	c.run(10)
	check("creep on a 10 degree hill in 10 s", vector.magnitude(c.b.com - parked) * 1000, 0, 5, "mm")

	-- Handbrake pull at 80 km/h, then counter-steer on the throttle, then lift.
	c = car(hz)
	c.run(30, function() c.v.input.throttle = 1 return c.kmh() >= 80 end)
	t0 = c.t
	worst = 0
	local held = 0
	c.run(5, function(t)
		local p = t - t0
		local i = c.v.input
		i.handbrake = if p < 0.5 then 1 else 0
		i.throttle = if p < 0.5 then 0 else 1
		i.steer = if p < 0.5 then 1 else -1
		worst = math.max(worst, c.v.slideAngle)
		if c.v.slideAngle > 15 then held += c.dt end
	end)
	check("handbrake drift, biggest angle", worst, 20, 75, "deg")
	check("handbrake drift, time held", held, 1, 5, "s")
	c.v.input.throttle, c.v.input.steer = 0, 0
	c.run(4)
	check("after lifting off, slide", if vector.magnitude(c.b.velocity) > 1 then c.v.slideAngle else 0, 0, 8, "deg")

	-- A drift on keys, held with the throttle alone. A handbrake held a little too long does not spin it.
	for _, case in { { 70, 0.5 }, { 90, 0.5 }, { 90, 0.9 }, { 130, 0.6 } } do
		c = car(hz)
		c.setSpeed(case[1])
		local pedals = Pedals.new()
		local keys = { forward = 1, backward = 0, handbrake = 1, steer = 1, analog = false }
		t0 = c.t
		held, worst = 0, 0
		c.run(6, function(t)
			if t - t0 > case[2] then keys.handbrake, keys.steer = 0, 0 end
			pedals:update(c.v, keys, c.dt)
			worst = math.max(worst, c.v.slideAngle)
			if c.v.slideAngle > 15 then held += c.dt end
		end)
		check(`drift on keys at {case[1]}, {case[2]} s of handbrake, held`, held, 3.5, 6, "s")
		check("  biggest angle", worst, 18, 70, "deg")
		keys.forward = 0
		c.run(2.5, function() pedals:update(c.v, keys, c.dt) end)
		check("  off the throttle it straightens", if vector.magnitude(c.b.velocity) > 1 then c.v.slideAngle else 0, 0, 8, "deg")
	end

	-- Full throttle and full lock with every assist on must not spin the car.
	c = car(hz)
	c.run(30, function() c.v.input.throttle = 1 return c.kmh() >= 60 end)
	c.v.input.steer = 1
	worst = 0
	c.run(8, function() worst = math.max(worst, c.v.slideAngle) end)
	check("full throttle at full lock, worst slide", worst, 0, 15, "deg")

	-- Weight, downforce and tires.
	c = car(hz)
	local total = 0
	for _, w in c.v.wheels do total += w.load end
	check("weight on the tires at rest", total / G, 1400, 1440, "kg")
	c.v.input.throttle = 1
	c.run(40, function() return c.kmh() >= 200 end)
	total = 0
	for _, w in c.v.wheels do total += w.load end
	check("weight on the tires at 200 km/h", total / G, 1540, 1680, "kg")
	check("tire pressure after a fast run", c.v.wheels[3].tire.pressure, 2.15, 2.8, "bar")

	-- Burnout on keys, and reverse.
	c = car(hz)
	local pedals = Pedals.new()
	local keys = { forward = 1, backward = 1, handbrake = 0, steer = 0, analog = false }
	c.run(3, function() pedals:update(c.v, keys, c.dt) end)
	check("burnout, rear wheel speed", c.v.axles[2].left.shownAngularVelocity * 0.35 * 3.6, 35, 80, "km/h")
	check("burnout, car speed", math.abs(c.kmh()), 0, 5, "km/h")
	c = car(hz)
	pedals = Pedals.new()
	keys = { forward = 0, backward = 1, handbrake = 0, steer = 0, analog = false }
	c.run(3, function() pedals:update(c.v, keys, c.dt) end)
	check("reverse for 3 s", c.kmh(), -60, -10, "km/h")
	c = car(hz)
	pedals = Pedals.new()
	keys = { forward = 1, backward = 0, handbrake = 0, steer = 0, analog = false }
	start = c.t
	c.run(30, function() pedals:update(c.v, keys, c.dt) return c.kmh() >= 100 end)
	check("0 to 100 km/h on a key", c.t - start, 4.5, 9, "s")

	-- Ice.
	c = car(hz, { grip = 0.12 })
	c.v.input.throttle = 1
	c.run(5)
	check("5 s full throttle on ice", c.kmh(), 5, 25, "km/h")
end

if failures > 0 then
	error(`{failures} checks failed`)
end
print("all checks passed")
