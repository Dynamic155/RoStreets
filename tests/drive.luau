-- Drives the real car code on a small rigid body, without Roblox.
-- Run from the repo root: luau tests/drive.luau
local Pedals = require("../src/shared/Vehicle/Pedals")
local Settings = require("../src/shared/Vehicle/Settings")
local Vehicle = require("../src/shared/Vehicle/Vehicle")

local G = 9.81
local SUBSTEPS = 4

local function newBody(settings, slope, grip)
	local n = vector.create(0, math.cos(slope), -math.sin(slope)) -- uphill is +z
	local box = vector.create(1.8, 1.0, 4.5)
	local m = settings.mass
	local inertia = vector.create(box.y ^ 2 + box.z ^ 2, box.x ^ 2 + box.z ^ 2, box.x ^ 2 + box.y ^ 2) * (m / 12)
	local body = {
		gravity = G,
		right = vector.create(1, 0, 0),
		up = n,
		forward = vector.cross(vector.create(1, 0, 0), n),
		velocity = vector.zero,
		omega = vector.zero,
		force = vector.zero,
		torque = vector.zero,
	}
	local c = settings.centerOfMass
	local function offset()
		return body.right * c.x + body.up * c.y + body.forward * c.z
	end
	body.com = offset() - n * 0.03
	function body.read(_)
		return {
			position = body.com - offset(),
			right = body.right, up = body.up, forward = body.forward,
			velocity = body.velocity, angularVelocity = body.omega,
		}
	end
	function body.raycast(_, origin, direction, length)
		local d = -vector.dot(origin, n) / vector.dot(direction, n)
		if d < 0 or d > length then
			return nil
		end
		return {
			distance = d, point = origin + direction * d, normal = n,
			groundVelocity = vector.zero, grip = grip, rollingResistance = 0,
		}
	end
	function body.apply(_, force, torque)
		body.force, body.torque = force, torque
	end
	local function spin(v, w, dt)
		local angle = vector.magnitude(w) * dt
		if angle < 1e-9 then return v end
		local k = vector.normalize(w)
		return v * math.cos(angle) + vector.cross(k, v) * math.sin(angle) + k * (vector.dot(k, v) * (1 - math.cos(angle)))
	end
	function body.step(dt)
		local h = dt / SUBSTEPS
		for _ = 1, SUBSTEPS do
			body.velocity += (body.force / m - vector.create(0, G, 0)) * h
			local function loc(v)
				return vector.create(vector.dot(v, body.right), vector.dot(v, body.up), vector.dot(v, body.forward))
			end
			local w, t = loc(body.omega), loc(body.torque)
			local a = (t - vector.cross(w, w * inertia)) / inertia
			w += a * h
			body.omega = body.right * w.x + body.up * w.y + body.forward * w.z
			body.com += body.velocity * h
			body.forward = vector.normalize(spin(body.forward, body.omega, h))
			local up = spin(body.up, body.omega, h)
			body.right = vector.normalize(vector.cross(up, body.forward))
			body.up = vector.cross(body.forward, body.right)
		end
	end
	return body
end

local function car(hz, options)
	options = options or {}
	local settings = Settings.coupe()
	local body = newBody(settings, options.slope or 0, options.grip or 1)
	local vehicle = Vehicle.new(body, settings, options.assists or Settings.fullAssists())
	local dt = 1 / hz
	local self = { v = vehicle, b = body, t = 0, dt = dt }
	function self.step()
		vehicle:simulate(dt)
		body.step(dt)
		self.t += dt
		assert(vector.magnitude(body.com) < 1e6 and body.com.x == body.com.x, "simulation blew up")
	end
	function self.run(seconds, fn)
		local stop = self.t + seconds
		while self.t < stop do
			if fn and fn(self.t) then return true end
			self.step()
		end
		return false
	end
	function self.kmh() return vehicle.speedForward * 3.6 end
	self.run(1)
	return self
end

local failures = 0
local function check(name, value, low, high, unit)
	local ok = value >= low and value <= high
	if not ok then failures += 1 end
	print(string.format("%-4s %-44s %8.2f %-5s (expected %g to %g)", if ok then "ok" else "FAIL", name, value, unit, low, high))
end

for _, hz in { 50, 60 } do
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
	check("100 to 0 braking distance", vector.magnitude(c.b.com - from), 38, 42, "m")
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
	check("steady corner, full key at 60 km/h", best, 0.8, 1.1, "g")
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
