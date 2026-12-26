--!strict
-- Doors, hood and boot as real hinged weights. Gravity, braking, cornering and the wind all swing them.
-- They do not push back on the car: a door is 1 % of its mass.
local MathUtil = require("./MathUtil")
local Types = require("./Types")
local Fleet = require("../Garage/Fleet")

local AIR_DENSITY = 1.225
local HAND_TIME = 1.2 -- s the push that opens or closes a panel lasts
local LATCH_ANGLE = math.rad(1.5)
local MAX_ACCELERATION = 60 -- m/s2; a crash should not fling a panel through its stop

type Spec = {
	pivot: vector, -- hinge, car frame, m
	axis: vector,
	center: vector, -- centre of mass from the hinge when closed
	normal: vector, -- outwards when closed
	mass: number,
	area: number,
	open: number, -- largest angle, rad
	strut: number, -- Nm holding it up, for hood and boot
	friction: number, -- Nm in the hinge
	lift: number, -- share of the head-on wind pressure that gets under it once it is loose
	hand: number, -- Nm of the push
}

export type Panel = {
	spec: Spec,
	angle: number, -- 0 closed
	speed: number,
	isLatched: boolean,
	isBroken: boolean, -- a crash has bent it: it never shuts again and swings as it likes
	push: number, -- 1 opening, -1 closing
	pushTime: number,
}

local v = vector.create
local function door(side: number): Spec
	return {
		pivot = v(side * 0.835, 0.6, 0.695),
		axis = v(0, -side, 0),
		center = v(side * 0.02, 0, -0.62),
		normal = v(side, 0, 0),
		mass = 22,
		area = 0.75,
		open = math.rad(64),
		strut = 0,
		friction = 9,
		lift = 0.03,
		hand = 45,
	}
end

local SETS: { [string]: { [string]: Spec } } = {}
SETS.coupe = {
	DoorLeft = door(-1),
	DoorRight = door(1),
	Hood = {
		pivot = v(0, 0.905, 0.815),
		axis = v(-1, 0, 0),
		center = v(0, -0.05, 0.62),
		normal = v(0, 1, 0),
		mass = 14,
		area = 1.2,
		open = math.rad(56),
		strut = 88,
		friction = 8,
		lift = 0.42,
		hand = 130,
	},
	Boot = {
		pivot = v(0, 0.925, -1.605),
		axis = v(1, 0, 0),
		center = v(0, -0.02, -0.28),
		normal = v(0, 1, 0),
		mass = 10,
		area = 0.6,
		open = math.rad(66),
		strut = 28,
		friction = 4,
		lift = 0.1,
		hand = 45,
	},
}

local function wideDoor(side: number): Spec
	return {
		pivot = v(side * 0.955, 0.8, 0.970),
		axis = v(0, -side, 0),
		center = v(side * 0.02, 0, -0.58),
		normal = v(side, 0, 0),
		mass = 31,
		area = 0.95,
		open = math.rad(66),
		strut = 0,
		friction = 12,
		lift = 0.03,
		hand = 62,
	}
end
SETS.truck = {
	DoorLeft = wideDoor(-1),
	DoorRight = wideDoor(1),
	Hood = {
		pivot = v(0, 1.085, 1.100),
		axis = v(-1, 0, 0),
		center = v(0, -0.02, 0.74),
		normal = v(0, 1, 0),
		mass = 24,
		area = 1.9,
		open = math.rad(52),
		strut = 190,
		friction = 12,
		lift = 0.42,
		hand = 260,
	},
	-- The tailgate. It hangs on its lower edge, so its own weight opens it.
	Boot = {
		pivot = v(0, 0.712, -2.760),
		axis = v(-1, 0, 0),
		center = v(0, 0.21, 0),
		normal = v(0, 0, -1),
		mass = 19,
		area = 0.6,
		open = math.rad(90),
		strut = 0,
		friction = 7,
		lift = 0,
		hand = 95,
	},
}

-- The rest, from their measures. A strut holds a little more than the lid weighs at its worst, a hand lifts half as much again.
for car, at in Fleet :: { [string]: any } do
	local size = if at.is_cab then 1.35 else 1
	local set: { [string]: Spec } = {}
	for _, side in { -1, 1 } do
		local name = if side < 0 then "DoorLeft" else "DoorRight"
		local long, tall = at.door[1] - at.door[2], at.door[4] - at.door[3]
		local mass = 21 * long * size
		set[name] = {
			pivot = at.pivots[name], axis = v(0, -side, 0), center = v(side * 0.02, 0, -long * 0.48), normal = v(side, 0, 0),
			mass = mass, area = long * tall, open = math.rad(64), strut = 0, friction = 9 * size, lift = 0.03, hand = 2.1 * mass * long * 0.8,
		}
	end
	local function lid(pivot: vector, axis: vector, center: vector, normal: vector, mass: number, area: number, open: number, lift: number): Spec
		local weight = mass * 9.81 * vector.magnitude(center)
		return { pivot = pivot, axis = axis, center = center, normal = normal, mass = mass, area = area, open = math.rad(open), strut = weight * 1.05, friction = 0.4 + weight * 0.05, lift = lift, hand = 3 + weight * 1.5 }
	end
	if at.is_cab then
		-- A flap that opens upwards below the windscreen, and a locker behind the right door.
		set.Hood = lid(at.pivots.Hood, v(-1, 0, 0), v(0, -0.19, 0.02), v(0, 0, 1), 9, 0.65, 78, 0)
		set.Boot = lid(at.pivots.Boot, v(0, 0, 1), v(0.01, -0.22, 0), v(1, 0, 0), 6, 0.23, 82, 0)
	else
		local deep = at.hood[4] - at.hood[3]
		set.Hood = lid(at.pivots.Hood, v(-1, 0, 0), v(0, -0.05, deep * 0.48), v(0, 1, 0), 14 * deep, at.hood[1] * 2 * deep, 54, 0.42)
		local pivot: vector = at.pivots.Boot
		if at.side_gate then
			-- Hinged at the left, with the spare wheel on it.
			set.Boot = { pivot = pivot, axis = v(0, 1, 0), center = v(-pivot.x, 0, 0), normal = v(0, 0, -1), mass = 48, area = 1.2, open = math.rad(82), strut = 0, friction = 16, lift = 0, hand = 95 }
		elseif at.is_gate then
			local drop, out = pivot.y - 0.5, pivot.z - at.tail
			set.Boot = lid(pivot, v(1, 0, 0), v(0, -drop * 0.5, -out * 0.72), vector.normalize(v(0, out, -drop)), 22, 1.1, 84, 0.05)
		else
			local long = at.lid[3] - at.lid[4]
			set.Boot = lid(pivot, v(1, 0, 0), v(0, -0.03, -long * 0.48), v(0, 1, 0), 16 * long, at.lid[1] * 2 * long, 62, 0.1)
		end
	end
	SETS[car] = set
end

local Panels = {}
Panels.__index = Panels

-- car: whose doors and lids, as in Garage/Cars.
function Panels.new(car: string?)
	local list: { [string]: Panel } = {}
	for name, spec in SETS[car or "coupe"] do
		list[name] = { spec = spec, angle = 0, speed = 0, isLatched = true, isBroken = false, push = 0, pushTime = 0 }
	end
	return setmetatable({ list = list, velocity = nil :: vector?, time = 0 }, Panels)
end

export type Panels = typeof(Panels.new())

function Panels.toggle(self: Panels, name: string)
	local panel = self.list[name]
	local closing = not panel.isLatched and panel.push >= 0
	panel.push = if closing then -1 else 1
	panel.pushTime = HAND_TIME
	panel.isLatched = false
end

function Panels.reset(self: Panels)
	self.velocity = nil
	for _, panel in self.list do
		panel.angle, panel.speed, panel.push, panel.isLatched = 0, 0, 0, true
		panel.isBroken = false
	end
end

-- Throws a panel open. With isBroken its latch and struts are gone for good.
function Panels.burst(self: Panels, name: string, speed: number, isBroken: boolean)
	local panel = self.list[name]
	panel.isBroken = panel.isBroken or isBroken
	panel.isLatched = false
	panel.push, panel.pushTime = 1, 0
	panel.speed = math.max(panel.speed, speed)
end

local function rotate(p: vector, axis: vector, angle: number): vector
	local c, s = math.cos(angle), math.sin(angle)
	return p * c + vector.cross(axis, p) * s + axis * (vector.dot(axis, p) * (1 - c))
end

local function simulatePanel(panel: Panel, pull: vector, spin: vector, wind: vector, gust: number, dt: number)
	local spec = panel.spec
	local arm = rotate(spec.center, spec.axis, panel.angle)
	local normal = rotate(spec.normal, spec.axis, panel.angle)

	-- Pull of gravity and of the car's own acceleration, plus the centrifugal pull at the hinge.
	local felt = pull - vector.cross(spin, vector.cross(spin, spec.pivot + arm))
	local force = felt * spec.mass
	-- The wind presses on the panel's face. The hinge moving through the air counts too.
	local through = vector.dot(wind - vector.cross(spec.axis * panel.speed, arm), normal)
	force += normal * (0.5 * AIR_DENSITY * 1.1 * spec.area * through * math.abs(through))
	local torque = vector.dot(spec.axis, vector.cross(arm, force))

	-- Gas struts lift once the panel is off its latch and over a small angle.
	if panel.isBroken then
		-- Wind gets in under the edge, in gusts, until the panel stands up in it.
		local pressure = 0.5 * AIR_DENSITY * wind.z * wind.z * (if wind.z < 0 then 1 else 0)
		local under = 1 - math.clamp(panel.angle / math.rad(35), 0, 1)
		torque += pressure * spec.area * spec.lift * under * (1 + gust) * vector.magnitude(arm)
	else
		torque += spec.strut * MathUtil.inverseLerp(math.rad(6), math.rad(22), panel.angle)
	end
	if panel.pushTime > 0 then
		panel.pushTime -= dt
		torque += panel.push * spec.hand
		torque -= panel.speed * spec.hand * 0.45 -- a hand guides, it does not throw
	end

	local inertia = spec.mass * vector.dot(arm, arm) * 1.33
	panel.speed += torque / inertia * dt
	panel.speed = MathUtil.moveTowards(panel.speed, 0, ((if panel.isBroken then spec.friction * 0.3 else spec.friction) + math.abs(panel.speed) * (if panel.isBroken then 1.5 else 4)) / inertia * dt)
	panel.angle += panel.speed * dt

	if panel.angle >= spec.open then
		panel.angle = spec.open
		panel.speed = if panel.speed > 0.3 then -0.25 * panel.speed else 0
	elseif panel.angle <= 0 then
		panel.angle = 0
		panel.speed = (if panel.isBroken then -0.38 else -0.2) * math.min(panel.speed, 0)
	end
	if panel.isBroken then
		return
	end
	-- Shuts if it is being closed, or slams hard enough on its own.
	if panel.angle < LATCH_ANGLE and panel.push < 0 then
		panel.angle, panel.speed, panel.push, panel.isLatched = 0, 0, 0, true
	elseif panel.angle == 0 and panel.speed > 0.35 then
		panel.speed, panel.push, panel.isLatched = 0, 0, true
	end
end

function Panels.simulate(self: Panels, state: Types.State, gravity: number, dt: number)
	local previous = self.velocity or state.velocity
	self.velocity = state.velocity
	local acceleration = (state.velocity - previous) / dt
	local size = vector.magnitude(acceleration)
	if size > MAX_ACCELERATION then
		acceleration *= MAX_ACCELERATION / size
	end
	local function toLocal(p: vector): vector
		return v(vector.dot(p, state.right), vector.dot(p, state.up), vector.dot(p, state.forward))
	end
	local pull = toLocal(v(0, -gravity, 0) - acceleration)
	local spin = toLocal(state.angularVelocity)
	local wind = -toLocal(state.velocity)
	self.time += dt
	for name, panel in self.list do
		if not panel.isLatched then
			local gust = math.noise(self.time * 2.7, #name) * 1.6
			simulatePanel(panel, pull, spin, wind, gust, dt)
		end
	end
end

return Panels
