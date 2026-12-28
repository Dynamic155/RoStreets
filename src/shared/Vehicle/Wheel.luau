--!strict
--!native
--!optimize 2
-- One corner of the car: a wheel with its own weight, moving up and down between two springs.
-- Below it is the tire, a stiff spring full of air. Above it are the coil spring, the damper and the rubber stops.
-- A hit from the road first has to move the wheel, and only what the spring and damper pass on reaches the body.
local MathUtil = require("./MathUtil")
local Settings = require("./Settings")
local Tire = require("./Tire")
local Types = require("./Types")

local lerp, inverseLerp, moveTowards, DEG = MathUtil.lerp, MathUtil.inverseLerp, MathUtil.moveTowards, MathUtil.DEG

-- The tire touches the road over an arc, not at a point. These places along it are tested for contact.
local ARC: { number } = { -0.27, -0.14, 0, 0.14, 0.27 } -- m from the middle, along the wheel
local STRIP = 9 -- heights read from the road per step; everything in between is a straight line
local SIDEWALL = 0.075 -- m the tire can give before the rim hits the road
local RIM_STIFFNESS = 700000
local TIRE_DAMPING = 900
local STOP_STIFFNESS = 130000
local DROOP_STIFFNESS = 60000
local STOP_DAMPING = 5000
local MAX_SLOPE = 1.1
local CLIFF = 1.4 -- steeper than this is a wall, which holds the body and not the wheels: see Banks
local GRAVITY = 9.81

local Wheel = {}
Wheel.__index = Wheel

function Wheel.new(axle: Settings.Axle, side: number)
	local arc: { number } = {}
	for i, o in ARC do
		arc[i] = axle.wheelRadius - math.sqrt(axle.wheelRadius ^ 2 - o * o)
	end
	return setmetatable({
		axle = axle,
		side = side,
		radius = axle.wheelRadius,
		inertia = 0.5 * axle.wheelMass * axle.wheelRadius ^ 2,
		localMount = vector.create(side * axle.trackWidth / 2, axle.mountHeight, axle.position),
		tire = Tire.new(axle.tire),
		arc = arc,

		-- The strut.
		springLength = axle.rest,
		hubSpeed = 0, -- of the wheel along the car's up axis, m/s
		suspensionForce = 0, -- what the strut pushes the body up with
		steerAngle = 0, -- degrees
		bent = 0, -- degrees a crash has knocked it out of line

		-- The road under it, read once per step.
		strip = table.create(STRIP, 0) :: { number },
		stripStart = 0,
		stripGap = 1,
		stripX = 0,
		stripZ = 0,
		tilt = 0, -- slope across the wheel
		surfaceGrip = 1,
		surfaceRolling = 0,
		bite = 1, -- how much harder than a real tire it holds sideways, see Vehicle
		ahead = vector.create(0, 0, 1), -- the way the wheel points, level

		-- The tire.
		isGrounded = false,
		load = 0,
		squash = 0,
		leanAlong = 0, -- how far the tread is dragged, m
		leanAcross = 0,
		slipRatio = 0,
		slipAngle = 0, -- degrees
		slip = 0, -- both together against the peak: 1 grips most, more slides
		forwardSpeed = 0,
		sideSpeed = 0,
		forceAlong = 0,
		forceAcross = 0,
		heat = 0, -- J rubbed in during this step

		angularVelocity = 0,
		driveTorque = 0,
		brakeTorque = 0,
		isSpinning = false,
		isLocked = false,
		isAntiLockActive = false,
		shownAngularVelocity = 0,
	}, Wheel)
end

export type Wheel = typeof(Wheel.new(nil :: any, 1))

function Wheel.reset(self: Wheel)
	self.springLength, self.hubSpeed = self.axle.rest, 0
	self.angularVelocity, self.shownAngularVelocity = 0, 0
	self.leanAlong, self.leanAcross, self.squash = 0, 0, 0
	self.forceAlong, self.forceAcross, self.suspensionForce = 0, 0, 0
	self.isGrounded, self.load, self.slip, self.slipRatio, self.slipAngle = false, 0, 0, 0, 0
	self.forwardSpeed, self.sideSpeed, self.heat = 0, 0, 0
	self.driveTorque, self.brakeTorque, self.steerAngle, self.bent = 0, 0, 0, 0
	self.surfaceGrip, self.surfaceRolling, self.bite = 1, 0, 1
	self.isSpinning, self.isLocked, self.isAntiLockActive = false, false, false
	self.tire:reset()
end

-- Reads the road the wheel will cover in this step.
function Wheel.scan(self: Wheel, body: Types.Body, state: Types.State, com: vector, dt: number)
	local m = self.localMount
	local mount = state.position + state.right * m.x + state.up * m.y + state.forward * m.z
	local hub = mount - state.up * self.springLength
	local velocity = state.velocity + vector.cross(state.angularVelocity, hub - com)

	local angle = math.rad(self.steerAngle + self.bent)
	local heading = state.forward * math.cos(angle) + state.right * math.sin(angle)
	self.ahead = MathUtil.normalize(vector.create(heading.x, 0, heading.z))
	local ahead = self.ahead
	local across = vector.create(ahead.z, 0, -ahead.x)
	local along, aside = vector.dot(velocity, ahead) * dt, vector.dot(velocity, across) * dt
	-- Half a step to the side, so a wheel sliding across the strip stays near it.
	local x, z = hub.x + across.x * aside / 2, hub.z + across.z * aside / 2

	local from, to = -0.29 + math.min(along, 0), 0.29 + math.max(along, 0)
	local gap = (to - from) / (STRIP - 1)
	local top = mount.y
	for i = 1, STRIP do
		local s = from + gap * (i - 1)
		self.strip[i] = (body:ground(x + ahead.x * s, z + ahead.z * s, top))
	end
	self.stripX, self.stripZ, self.stripStart, self.stripGap = x, z, from, gap

	local mx, mz = x + ahead.x * along / 2, z + ahead.z * along / 2
	local _, grip, rolling = body:ground(mx, mz, top)
	self.surfaceGrip, self.surfaceRolling = math.max(grip, 0.05), rolling
	local left = body:ground(mx - across.x * 0.16, mz - across.z * 0.16, top)
	local right = body:ground(mx + across.x * 0.16, mz + across.z * 0.16, top)
	-- The side of a kerb is not a slope to lean on, but a steep bank is.
	local across_ = (right - left) / 0.32
	local steep = math.clamp((math.abs(across_) - 0.5) / 0.3, 0, 1)
	self.tilt = math.clamp(across_, -0.12, 0.12) * (1 - steep) + math.clamp(across_, -MAX_SLOPE, MAX_SLOPE) * steep
	-- A steep bank is loose earth: it takes the way off a car that is driven up it, before it can leap off the top.
	local climb = (self.strip[STRIP] - self.strip[1]) / (to - from) * (if along >= 0 then 1 else -1)
	self.surfaceRolling += math.clamp(climb - 0.35, 0, 0.75) * 5
	if math.max(math.abs(across_), math.abs(self.strip[STRIP] - self.strip[1]) / (to - from)) > CLIFF then
		-- At the foot of a wall it stands on what the middle of the car stands over.
		local axle, middle = state.position + state.forward * m.z, state.position
		local foot = math.min((body:ground(axle.x, axle.z, top)), (body:ground(middle.x, middle.z, top)))
		local most = if foot > middle.y + 0.25 then hub.y - self.radius else math.min(foot, hub.y - self.radius + 0.10)
		for i = 1, STRIP do
			self.strip[i] = math.min(self.strip[i], most)
		end
		self.tilt = 0
	end
	self.heat = 0
end

local function heightAt(self: Wheel, s: number): number
	local f = math.clamp((s - self.stripStart) / self.stripGap, 0, STRIP - 1.001)
	local i = math.floor(f)
	local a = self.strip[i + 1]
	return a + (self.strip[i + 2] - a) * (f - i)
end

-- The most torque the tire can pass on to the road.
function Wheel.peakTorque(self: Wheel): number
	return self.axle.tire.gripAlong * self.tire:loadFactor(self.load) * self.surfaceGrip * self.load * self.radius
end

function Wheel.peakAcross(self: Wheel): number
	return self.axle.tire.gripAcross * self.tire:loadFactor(self.load) * self.surfaceGrip * self.bite * self.load
end

-- Share of the tire's grip that cornering leaves for driving or braking.
function Wheel.spare(self: Wheel): number
	local peak = self:peakAcross()
	local used = if peak > 1 then math.min(math.abs(self.forceAcross) / peak, 1) else 0
	return math.sqrt(1 - used * used)
end

-- Share of its force that squeezed rubber still has while it opens again.
local function springBack(closing: number): number
	return lerp(0.15, 1, inverseLerp(-0.25, 0.05, closing))
end

local function damper(axle: Settings.Axle, closing: number): number
	local slow, fast = axle.bump, axle.bumpFast
	if closing < 0 then
		slow, fast = axle.rebound, axle.reboundFast
	end
	local speed = math.abs(closing)
	local force = slow * math.min(speed, axle.knee) + fast * math.max(speed - axle.knee, 0)
	return if closing < 0 then -force else force
end

-- What the strut pushes with, before the anti-roll bar. Positive holds the car up.
function Wheel.strut(self: Wheel, mountSpeed: number): number
	local axle = self.axle
	local closing = self.hubSpeed - mountSpeed
	local length = self.springLength
	local force = axle.springRate * (axle.longest - length) + damper(axle, closing)
	local stop = axle.shortest + axle.bumpStop - length
	if stop > 0 then
		-- Rubber: soft at first, then nearly solid. It swallows most of a hit instead of throwing it back.
		local rubber = STOP_STIFFNESS * stop + 2600000 * stop * stop
		force += rubber * springBack(closing) + math.max(closing, 0) * STOP_DAMPING
	elseif length > axle.longest then
		force -= DROOP_STIFFNESS * (length - axle.longest)
	end
	return force
end

-- One small step. strut is the force from strut() with the anti-roll bar added.
-- Returns the force on the body and where it acts.
function Wheel.advance(
	self: Wheel,
	right: vector,
	up: vector,
	forward: vector,
	position: vector,
	com: vector,
	velocity: vector,
	spin: vector,
	strut: number,
	drivelineInertia: number,
	keepSide: number, -- 0..1, how much side grip a spinning wheel keeps in a held drift
	h: number
): (vector, vector, vector)
	local m = self.localMount
	local mount = position + right * m.x + up * m.y + forward * m.z
	local hub = mount - up * self.springLength
	local radius: number, tire: Tire.Tire, tireSettings: Tire.Settings = self.radius, self.tire, self.axle.tire
	local unsprung = self.axle.unsprungMass

	-- Contact: the highest place where the arc of the tire meets the road.
	local ahead = self.ahead
	local s = (hub.x - self.stripX) * ahead.x + (hub.z - self.stripZ) * ahead.z
	local reach = -math.huge
	for i, o in ARC do
		reach = math.max(reach, heightAt(self, s + o) - (self.arc[i] :: number))
	end
	local squash = if up.y > 0.3 then reach + radius - hub.y else 0
	local load: number = 0
	if squash > 0 then
		local rate = (squash - self.squash) / h
		load = tire.stiffness * squash + TIRE_DAMPING * math.clamp(rate, -4, 4)
		if squash > SIDEWALL then
			load += RIM_STIFFNESS * (squash - SIDEWALL) * springBack(rate)
		end
		load = math.clamp(load, 0, math.max(30000, (tire.stiffness - 300000) * 0.24)) -- a lorry's carry more
	end
	self.squash = math.max(squash, 0)
	self.load = load
	self.isGrounded = load > 0

	-- Slope of the road under the whole tire, so a kerb pushes back but does not become a wall.
	local slope = math.clamp((heightAt(self, s + 0.22) - heightAt(self, s - 0.22)) / 0.44, -MAX_SLOPE, MAX_SLOPE)
	local across = vector.create(ahead.z, 0, -ahead.x)
	local normal = vector.normalize(vector.create(0, 1, 0) - ahead * slope - across * self.tilt)
	local along = vector.normalize(ahead - normal * vector.dot(ahead, normal))
	local side = vector.cross(normal, along)
	local contact = hub - normal * (radius - math.min(self.squash, SIDEWALL))

	local v = velocity + vector.cross(spin, contact - com)
	local vx, vy = vector.dot(v, along), vector.dot(v, side)
	self.forwardSpeed, self.sideSpeed = vx, vy

	-- The tread sticks to the road and is dragged along with it, until rolling carries fresh rubber in.
	-- This one rule covers driving, sliding and standing still on a hill.
	local rolling = self.angularVelocity * radius
	local forceAlong: number, forceAcross: number = 0, 0
	if load > 0 then
		local renew = math.max(math.abs(vx), math.abs(rolling)) * h
		local relaxAlong, relaxAcross = tireSettings.relaxAlong, tireSettings.relaxAcross
		local a = (self.leanAlong + (rolling - vx) * h) / (1 + renew / relaxAlong)
		local b = (self.leanAcross - vy * h) / (1 + renew / relaxAcross)
		local slipAlong, slipAcross = a / relaxAlong, b / relaxAcross
		local na, nb = slipAlong / tire.peakSlip, slipAcross / tire.peakAcross
		local total: number = math.sqrt(na * na + nb * nb)
		local slowness = 1 - math.min(renew / h / 3, 1)
		if total > 1 and slowness > 0 then
			-- Hardly rolling: nothing renews the tread, so it lets go once it is dragged past its peak.
			local limit = lerp(total, 1.05, slowness)
			a, b, na, nb = a * limit / total, b * limit / total, na * limit / total, nb * limit / total
			total = limit
		end
		self.leanAlong, self.leanAcross, self.slip = a, b, total
		if total > 1e-5 then
			local grip: number = tire:loadFactor(load) * self.surfaceGrip * load * tire:curve(total)
			-- Below the peak each direction follows its own slip. A sliding tire pushes against the way it slides.
			local da: number, db: number = na / total, nb / total
			if total > 1 then
				local ra, rb = na * tire.peakSlip, nb * tire.peakAcross
				local rl = math.sqrt(ra * ra + rb * rb)
				local t = math.min((total - 1) / 2, 1)
				da, db = lerp(da, ra / rl, t), lerp(db, rb / rl, t)
			end
			forceAlong = grip * tireSettings.gripAlong * da
			forceAcross = grip * tireSettings.gripAcross * self.bite * (db :: number)
			if keepSide > 0 and math.abs(na) > 1 then
				local alone = tire:loadFactor(load) * self.surfaceGrip * load * tireSettings.gripAcross * self.bite
				local angle = math.atan2(math.abs(vy), math.abs(vx)) / math.atan(tire.peakAcross)
				local held: number = alone * tire:curve(angle) * -math.sign(vy)
				forceAcross = lerp(forceAcross, held, keepSide)
			end
		end
		-- Rubber is not a perfect spring; this stops a parked car from rocking on its tires.
		if slowness > 0 and total < 1 then
			forceAcross -= 1800 * vy * slowness
			forceAlong += 1800 * (rolling - vx) * slowness
		end
	else
		self.leanAlong, self.leanAcross, self.slip = 0, 0, 0
	end
	self.forceAlong, self.forceAcross = forceAlong, forceAcross
	self.heat += (math.abs(forceAlong * (rolling - vx)) + math.abs(forceAcross * vy)) * h

	-- The wheel turns: engine against tire, and the brake last, which can stop it but never reverse it.
	local inertia = self.inertia + drivelineInertia
	local w = self.angularVelocity + (self.driveTorque - forceAlong * radius) / inertia * h
	if load <= 0 then
		w = moveTowards(w, 0, 5 / inertia * h)
	end
	self.angularVelocity = moveTowards(w, 0, self.brakeTorque / inertia * h)

	-- The wheel moves up and down between tire and strut.
	local lift = load * vector.dot(normal, up)
	self.hubSpeed += ((lift - strut) / unsprung - GRAVITY * up.y) * h
	self.suspensionForce = strut

	-- The strut pushes along the car's up axis. Everything else goes through the arms that hold the wheel.
	local resistance = -(tire.rolling + self.surfaceRolling) * load * math.clamp(vx / 0.3, -1, 1)
	local held = normal * load - up * lift + along * (forceAlong + resistance) + side * forceAcross
	return up * strut, held, contact
end

-- After the small steps: temperature, and the values that others read.
function Wheel.finish(self: Wheel, dt: number)
	local speed = math.abs(self.forwardSpeed)
	local flex = self.tire.rolling * self.load * speed * 0.6
	self.tire:update(self.heat / dt * 0.55 + flex, speed, dt)
	local rolling = self.angularVelocity * self.radius
	local fastest = math.max(speed, math.abs(rolling))
	self.slipRatio = if fastest > 0.5 then (rolling - self.forwardSpeed) / fastest else 0
	self.slipAngle = if speed + math.abs(self.sideSpeed) > 0.5 then math.atan2(math.abs(self.sideSpeed), speed) * DEG else 0
	self.isLocked = self.isGrounded and self.brakeTorque > 0 and math.abs(self.angularVelocity) < 0.5 and speed > 1
	self.isSpinning = self.isGrounded and math.abs(self.slipRatio) > 2.2 * self.tire.peakSlip and not self.isLocked
	self.shownAngularVelocity = self.angularVelocity
end

-- How hard the tire is sliding, 0..1. For smoke, marks and sound.
function Wheel.slide(self: Wheel): number
	if not self.isGrounded or self.slip < 1.4 then
		return 0
	end
	local rub = math.sqrt((self.angularVelocity * self.radius - self.forwardSpeed) ^ 2 + self.sideSpeed ^ 2)
	return inverseLerp(1.5, 9, rub)
end

return Wheel
