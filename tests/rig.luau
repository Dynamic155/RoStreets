-- A rigid body to drive the real car code on, without Roblox. Used by the tests.
local Settings = require("../src/shared/Vehicle/Settings")
local Vehicle = require("../src/shared/Vehicle/Vehicle")
local G, SUBSTEPS = 9.81, 4
local Rig = {}

function Rig.body(settings, ground, grip)
	local m = Settings.sprungMass(settings)
	local box = settings.inertiaBox
	local inertia = vector.create(box.y ^ 2 + box.z ^ 2, box.x ^ 2 + box.z ^ 2, box.x ^ 2 + box.y ^ 2) * (m / 12)
	local b = {
		gravity = G, right = vector.create(1, 0, 0), up = vector.create(0, 1, 0), forward = vector.create(0, 0, 1),
		velocity = vector.zero, omega = vector.zero, force = vector.zero, torque = vector.zero,
	}
	local c = settings.centerOfMass
	local function offset() return b.right * c.x + b.up * c.y + b.forward * c.z end
	b.com = offset()
	function b.read(_)
		return { position = b.com - offset(), right = b.right, up = b.up, forward = b.forward, velocity = b.velocity, angularVelocity = b.omega }
	end
	function b.ground(_, x, z, _from) return ground(x, z), grip, 0 end
	function b.apply(_, force, torque) b.force, b.torque = force, torque end
	local function spin(v, w, dt)
		local a = vector.magnitude(w) * dt
		if a < 1e-9 then return v end
		local k = vector.normalize(w)
		return v * math.cos(a) + vector.cross(k, v) * math.sin(a) + k * (vector.dot(k, v) * (1 - math.cos(a)))
	end
	function b.step(dt)
		local h = dt / SUBSTEPS
		for _ = 1, SUBSTEPS do
			b.velocity += (b.force / m - vector.create(0, G, 0)) * h
			local function loc(v) return vector.create(vector.dot(v, b.right), vector.dot(v, b.up), vector.dot(v, b.forward)) end
			local w, t = loc(b.omega), loc(b.torque)
			w += (t - vector.cross(w, w * inertia)) / inertia * h
			b.omega = b.right * w.x + b.up * w.y + b.forward * w.z
			b.com += b.velocity * h
			b.forward = vector.normalize(spin(b.forward, b.omega, h))
			b.right = vector.normalize(vector.cross(spin(b.up, b.omega, h), b.forward))
			b.up = vector.cross(b.forward, b.right)
		end
	end
	return b
end

function Rig.car(hz, options)
	local settings = options.settings or Settings.coupe()
	local ground = options.ground or function() return 0 end
	local body = Rig.body(settings, ground, options.grip or 1)
	local vehicle = Vehicle.new(body, settings, options.assists or Settings.fullAssists())
	local self = { v = vehicle, b = body, t = 0, dt = 1 / hz }
	function self.step()
		if options.before then options.before(self) end
		vehicle:simulate(self.dt)
		body.step(self.dt)
		self.t += self.dt
		assert(body.com.x == body.com.x, "simulation blew up")
	end
	function self.settle(seconds)
		local stop = self.t + seconds
		while self.t < stop do self.step() end
	end
	function self.kmh() return vehicle.speedForward * 3.6 end
	function self.height() return body.com.y - ground(body.com.x, body.com.z) end
	function self.setSpeed(kmh)
		self.settle(1)
		body.velocity = vector.create(0, 0, kmh / 3.6)
		for _, w in vehicle.wheels do w.angularVelocity = kmh / 3.6 / w.radius end
	end
	return self
end
return Rig
