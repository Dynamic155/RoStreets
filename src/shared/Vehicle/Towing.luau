--!strict
--!native
--!optimize 2
-- A trailer behind a car. It turns about its coupling, its tires hold it to the road sideways as far as they can, and
-- it pushes and pulls the car with its weight: slow to set off, long to stop, and it swings out if one is rough with it.
-- Seen from above it is a body of its own; how high its two ends are follows from the road. World metres, x right, y up,
-- z ahead, as the car's physics has it. No Roblox calls.
local Trailers = require("../Garage/Trailers")
local Types = require("./Types")

type Ground = (x: number, z: number) -> (number, number, number)
-- The car: what it weighs, how hard it is to turn, where its centre of mass is and where the coupling is, both in its
-- own frame. Without a mass nothing the trailer does can move it, as with a friend's car.
export type Puller = { mass: number?, turning: number?, com: vector, hitch: vector }

local Towing = {}
Towing.__index = Towing

local STEPS = 4
local GRIP = 0.92
local SLIP = 0.10 -- rad at which its tires hold best
local FOLD = 1.30 -- rad it can stand to the car
local RUB = 1.6 -- 1/s
local CALM = 4 -- m/s
local FAR = 4 -- m the coupling may be off before the trailer is hitched afresh
local v = vector.create

local function wrap(a: number): number
	return (a + math.pi) % (2 * math.pi) - math.pi
end

function Towing.new(spec: Trailers.Trailer)
	local long = spec.axle
	local ahead = long * (1 - spec.nose) -- from the coupling back to the middle of its weight
	local body = spec.tail + spec.front
	return setmetatable({
		spec = spec,
		-- From the middle of its weight to the coupling, and to the wheels.
		lead = ahead, trail = long - ahead,
		turning = spec.mass * (body * body + spec.width * spec.width) / 12 + spec.mass * ((spec.tail - spec.front) / 2 - ahead) ^ 2,
		x = 0, z = 0, h = 0, vx = 0, vz = 0, w = 0,
		isHitched = false,
		noseY = 0, tailY = 0, lean = 0, -- m and rad, smoothed
		force = vector.zero, torque = vector.zero,
		along = 0, -- m/s
		side = 0, -- m/s2 felt sideways
		rise = 0,
		jolt = 0, -- m/s, how hard its wheels were thrown up a moment ago
		slide = 0, -- 0 to 1, how much its tires scrub
		fold = 0, -- rad, how far it stands to the car
	}, Towing)
end

export type Towing = typeof(Towing.new(nil :: any))

-- Straight behind the car, moving with it.
function Towing.hitch(self: Towing, state: Types.State, at: vector)
	local f = state.forward
	self.h = math.atan2(f.x, f.z)
	local s, c = math.sin(self.h), math.cos(self.h)
	self.x, self.z = at.x - s * self.lead, at.z - c * self.lead
	self.vx, self.vz, self.w = state.velocity.x, state.velocity.z, 0
	self.noseY, self.tailY, self.lean = at.y, at.y - self.spec.coupling, 0
	self.force, self.torque = vector.zero, vector.zero
	self.isHitched = true
	self.rise, self.jolt, self.slide, self.side = 0, 0, 0, 0
end

-- The world has moved, m.
function Towing.shift(self: Towing, x: number, z: number)
	self.x += x
	self.z += z
end

function Towing.release(self: Towing)
	self.isHitched = false
end

-- brake: 0 to 1, as the driver has it. The push on the car is left in force and torque, in world axes about its centre
-- of mass.
function Towing.step(self: Towing, state: Types.State, car: Puller, brake: number, ground: Ground, gravity: number, dt: number)
	local spec = self.spec
	local arm = state.right * (car.hitch.x - car.com.x) + state.up * (car.hitch.y - car.com.y) + state.forward * (car.hitch.z - car.com.z)
	local at = state.position + state.right * car.hitch.x + state.up * car.hitch.y + state.forward * car.hitch.z
	local moving = state.velocity + vector.cross(state.angularVelocity, arm)
	do
		local s, c = math.sin(self.h), math.cos(self.h)
		local dx, dz = self.x + s * self.lead - at.x, self.z + c * self.lead - at.z
		if not self.isHitched or dx * dx + dz * dz > FAR * FAR or dx ~= dx then
			self:hitch(state, at)
		end
	end

	-- How the road lies under its wheels.
	local s0, c0 = math.sin(self.h), math.cos(self.h)
	local ax, az = self.x - s0 * self.trail, self.z - c0 * self.trail
	local half = spec.track / 2
	local yl, grip, rolling = ground(ax - c0 * half, az + s0 * half)
	local yr, gripR = ground(ax + c0 * half, az - s0 * half)
	local rested = (yl + yr) / 2
	local ease = 1 - math.exp(-16 * dt)
	local before = self.tailY
	self.tailY += (rested - self.tailY) * ease
	-- How suddenly it rises or falls: a hill is no bump.
	local rise = (self.tailY - before) / math.max(dt, 1e-4)
	self.jolt = math.max(self.jolt * math.exp(-20 * dt), math.abs(rise - self.rise))
	self.rise = rise
	self.noseY = at.y
	local slope = math.clamp((at.y - spec.coupling - self.tailY) / spec.axle, -0.5, 0.5)

	local mass, turning = spec.mass, self.turning
	local press = mass * gravity * (1 - spec.nose)
	local hold = GRIP * math.min(grip, gripR)
	local kMass = if car.mass then 1 / car.mass else 0
	local kTurn = if car.turning then 1 / car.turning else 0
	local cx, cz = moving.x, moving.z
	local sumX, sumZ = 0, 0
	local dtS = dt / STEPS
	local oldX, oldZ = self.vx, self.vz
	local scrub = 0

	for _ = 1, STEPS do
		local s, c = math.sin(self.h), math.cos(self.h)
		-- The tires. Their hold is limited, and it is shared between keeping to the line and stopping.
		local tx, tz = -s * self.trail, -c * self.trail
		local wx, wz = self.vx + self.w * tz, self.vz - self.w * tx
		local along, across = wx * s + wz * c, wx * c - wz * s
		local most = hold * press * dtS
		local slow = (rolling + 0.012) * press + brake * spec.brakes * hold * press * 0.85
		local stop = math.min(slow * dtS, math.abs(along) * mass) * (if along > 0 then -1 else 1)
		local left = math.sqrt(math.max(most * most - stop * stop, most * most * 0.2))
		local angle = math.abs(math.atan2(across, math.max(math.abs(along), 1.5)))
		local share = math.min(angle / SLIP, 1)
		scrub = math.max(scrub, angle / SLIP - 1)
		local whole = 1 / (1 / mass + self.trail * self.trail / turning)
		local sideways = -math.clamp(across * whole, -left * share, left * share)
		-- Wind and the hill.
		local wind = -0.5 * 1.225 * spec.drag * along * math.abs(along) * dtS
		local hill = -mass * gravity * slope * dtS
		local jx, jz = c * sideways + s * stop, -s * sideways + c * stop
		self.vx += (jx + s * (wind + hill)) / mass
		self.vz += (jz + c * (wind + hill)) / mass
		self.w += (tz * jx - tx * jz) / turning

		-- The coupling: whatever it takes for both to move together there.
		local hx, hz = s * self.lead, c * self.lead
		local dx = cx - (self.vx + self.w * hz)
		local dz = cz - (self.vz - self.w * hx)
		local kxx = 1 / mass + hz * hz / turning + kMass + arm.z * arm.z * kTurn
		local kzz = 1 / mass + hx * hx / turning + kMass + arm.x * arm.x * kTurn
		local kxz = -hx * hz / turning - arm.x * arm.z * kTurn
		local det = kxx * kzz - kxz * kxz
		local px, pz = (dx * kzz - dz * kxz) / det, (dz * kxx - dx * kxz) / det
		self.vx += px / mass
		self.vz += pz / mass
		self.w += (hz * px - hx * pz) / turning
		local yank = (arm.z * px - arm.x * pz) * kTurn
		cx -= px * kMass + yank * arm.z
		cz -= pz * kMass - yank * arm.x
		sumX += px
		sumZ += pz

		self.x += self.vx * dtS
		self.z += self.vz * dtS
		self.h += self.w * dtS
	end

	-- It cannot fold further than its nose lets it.
	local carH = math.atan2(state.forward.x, state.forward.z)
	local fold = wrap(self.h - carH)
	if math.abs(fold) > FOLD then
		fold = math.clamp(fold, -FOLD, FOLD)
		self.h = carH + fold
		self.w = state.angularVelocity.y
	end
	self.fold = fold

	-- What is left of the gap between the two halves of the coupling.
	local s, c = math.sin(self.h), math.cos(self.h)
	local next_ = at + state.velocity * dt + vector.cross(state.angularVelocity, arm) * dt
	self.x += (next_.x - (self.x + s * self.lead)) * 0.8
	self.z += (next_.z - (self.z + c * self.lead)) * 0.8

	self.along = self.vx * s + self.vz * c
	local gained = ((self.vx - oldX) * s + (self.vz - oldZ) * c) / dt
	self.side = self.w * self.along
	self.slide = math.clamp(scrub * 0.6, 0, 1) * (if math.abs(self.along) > 3 then 1 else 0)
	self.lean += (math.atan2(yl - yr, spec.track) + math.clamp(self.side, -8, 8) * 0.006 * spec.middle - self.lean) * (1 - math.exp(-7 * dt))

	if car.mass then
		local down = math.clamp(mass * (gravity * spec.nose - math.clamp(gained, -9, 9) * (spec.middle - car.hitch.y) / spec.axle), -mass * gravity * 0.1, mass * gravity * 0.6)
		-- A car on its side or its roof is not pressed down by it any more.
		down *= math.clamp(state.up.y * 2 - 0.6, 0, 1)
		local limit = 9 * (car.mass :: number) * gravity
		local fx, fz = math.clamp(-sumX / dt, -limit, limit), math.clamp(-sumZ / dt, -limit, limit)
		local blend = 1 - math.exp(-dt / 0.05)
		self.force = v(fx, self.force.y + (-down - self.force.y) * blend, fz)
		self.torque = vector.cross(arm, self.force)
		-- The coupling rubs, so that swinging from side to side at speed dies down.
		self.w += (state.angularVelocity.y - self.w) * (1 - math.exp(-RUB * math.clamp(math.abs(self.along) / 12, 0, 1) * dt))
		-- What a careful driver would do before it folds up: more of an angle than any bend at this speed asks for is
		-- turned back. Slowly, and in reverse, it may stand as it likes.
		local pace = math.abs(self.along)
		if self.along > CALM then
			local most = math.clamp((spec.axle + 3) * 7 / (pace * pace), 0.16, FOLD)
			local over = math.max(math.abs(fold) - most, 0) * (if fold > 0 then 1 else -1)
			-- Nor may the car itself go sideways: with this pushing from behind it would not come back.
			local slip = math.atan2(vector.dot(state.velocity, state.right), math.max(vector.dot(state.velocity, state.forward), 1))
			local off = math.max(math.abs(slip) - 0.045, 0) * (if slip > 0 then 1 else -1)
			if (over ~= 0 or off ~= 0) and car.turning then
				local share = math.clamp((self.along - CALM) / 3, 0, 1) * math.clamp(state.up.y * 2 - 1, 0, 1)
				local twist = (over * 14 - (state.angularVelocity.y - self.w) * 3.5 * math.clamp(math.abs(over) / 0.08, 0, 1) + math.clamp(off, -0.2, 0.2) * 40) * share
				self.torque += v(0, math.clamp(twist, -7, 7) * (car.turning :: number), 0)
			end
		end
	end
end

-- The body as traffic sees it, in the same metres: middle, heading, speed.
function Towing.body(self: Towing, into: any)
	local s, c = math.sin(self.h), math.cos(self.h)
	local spec = self.spec
	-- Its middle, from the middle of its weight.
	local off = self.lead - (spec.tail - spec.front) / 2
	into.x, into.y, into.z, into.h = self.x + s * off, self.tailY, self.z + c * off, self.h
	into.v, into.vx, into.vz = self.along, self.vx, self.vz
	into.half, into.width = (spec.tail + spec.front) / 2, spec.width
end

-- Where the coupling is, and the axes of the trailer: right, up, ahead. The origin is on the ground under the coupling.
function Towing.pose(self: Towing): (vector, vector, vector, vector)
	local spec = self.spec
	local s, c = math.sin(self.h), math.cos(self.h)
	local pitch = math.atan((self.noseY - spec.coupling - self.tailY) / spec.axle)
	local ahead = v(s * math.cos(pitch), math.sin(pitch), c * math.cos(pitch))
	local flat = v(c, 0, -s)
	local up = vector.cross(ahead, flat)
	local right = flat * math.cos(self.lean) - up * math.sin(self.lean)
	up = vector.cross(ahead, right)
	local nose = v(self.x + s * self.lead, self.noseY, self.z + c * self.lead)
	return nose - up * spec.coupling, right, up, ahead
end

return Towing
