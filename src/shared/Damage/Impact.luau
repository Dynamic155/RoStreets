--!strict
-- Feels what hits the car. Every step it compares how the body moves with how its own forces should have moved it.
-- What is left over came from outside: its direction and size, and from the spin it caused, the place.
-- That covers walls, cars, poles and the ground alike, with no need to know what was there.
export type Frame = { right: vector, up: vector, forward: vector }
export type Hit = {
	speed: number, -- the sudden change in the body's speed, m/s
	point: vector, -- on the body, from its origin, m: right, up, forward
	push: vector, -- unit length, the way it was pushed
}

local Impact = {}
Impact.__index = Impact

local LONGEST = 5 -- steps before a long crash is reported in parts

-- size: of the box that carries the weight, for its inertia. shell: half the size of the body's outside.
-- com and middle: the centre of mass and the middle of the shell, from the body's origin.
function Impact.new(size: vector, com: vector, shell: vector, middle: vector, quiet: number)
	return setmetatable({
		-- Inertia for every kg.
		inertia = vector.create(size.y * size.y + size.z * size.z, size.x * size.x + size.z * size.z, size.x * size.x + size.y * size.y) / 12,
		com = com,
		shell = shell,
		middle = middle - com,
		quiet = quiet, -- m/s in one step that counts as nothing
		velocity = nil :: vector?,
		spin = vector.zero,
		linear = vector.zero,
		angular = vector.zero,
		steps = 0,
	}, Impact)
end

export type Impact = typeof(Impact.new(vector.one, vector.zero, vector.one, vector.zero, 0.1))

-- Forgets the last speed, after the body has been put somewhere else.
function Impact.reset(self: Impact)
	self.velocity = nil
	self.linear, self.angular, self.steps = vector.zero, vector.zero, 0
end

local function locate(self: Impact, linear: vector, angular: vector): Hit
	local size = vector.magnitude(linear)
	local push = linear / size
	-- angular = r x linear, so this is the part of r at right angles to the push.
	local r = vector.cross(linear, angular) / (size * size)
	local shell, middle = self.shell, self.middle
	r = vector.clamp(r, middle - shell, middle + shell)
	-- Then outwards against the push until it leaves the body.
	local far = math.huge
	local function side(at: number, way: number, center: number, half: number)
		if math.abs(way) > 1e-3 then
			far = math.min(far, ((if way > 0 then center + half else center - half) - at) / way)
		end
	end
	side(r.x, -push.x, middle.x, shell.x)
	side(r.y, -push.y, middle.y, shell.y)
	side(r.z, -push.z, middle.z, shell.z)
	return { speed = size, point = r - push * math.max(far, 0) + self.com, push = push }
end

-- velocity and spin: now, in the world. push and twist: the change per second the body's own forces and gravity
-- should cause, m/s2 and rad/s2. Returns a finished hit, and the light contact of this very step if there is any.
function Impact.step(self: Impact, frame: Frame, velocity: vector, spin: vector, push: vector, twist: vector, dt: number): (Hit?, Hit?)
	local before = self.velocity
	local spun = self.spin
	self.velocity, self.spin = velocity, spin
	if not before then
		return nil, nil
	end
	local function inside(p: vector): vector
		return vector.create(vector.dot(p, frame.right), vector.dot(p, frame.up), vector.dot(p, frame.forward))
	end
	local linear = inside(velocity - before - push * dt)
	local angular = inside(spin - spun - twist * dt) * self.inertia
	local touch: Hit? = nil
	if vector.magnitude(linear) > self.quiet then
		self.linear += linear
		self.angular += angular
		self.steps += 1
		touch = locate(self, linear, angular)
		if self.steps < LONGEST then
			return nil, touch
		end
	end
	if self.steps == 0 then
		return nil, nil
	end
	local hit: Hit? = nil
	if vector.magnitude(self.linear) > self.quiet then
		hit = locate(self, self.linear, self.angular)
	end
	self.linear, self.angular, self.steps = vector.zero, vector.zero, 0
	return hit, touch
end

return Impact
