--!strict
--!native
--!optimize 2
-- Whatever lies loose in the bed of a pickup: barrels, crates, rocks, logs. Every piece is a body of its own that
-- slides, tips, rolls and bumps into the walls and the others. What it pushes the bed with goes back into the truck,
-- so a load weighs on the springs, leans out in bends and shoves from behind under braking.
-- Everything here is in the truck's own frame, in metres: x right, y up, z ahead, from the ground under the truck.
local Types = require("./Types")

export type Kind = {
	mass: number, -- kg
	turning: number, -- resistance to turning, kg m2 for every kg
	grip: number,
	corners: { vector }, -- what stands on the floor and leans on the walls
	balls: { { at: vector, r: number } }, -- what bumps into the other pieces
	reach: number, -- from the middle to the furthest point
	roll: number, -- 1/s, how soon it stops rolling
	shift: number, -- m from the middle of its weight up to the middle of its shape
}
export type Item = {
	kind: Kind,
	name: string,
	size: number, -- 1 as modelled
	mass: number,
	at: vector,
	right: vector,
	up: vector,
	ahead: vector,
	velocity: vector,
	spin: vector,
}
-- The bed: the inside of its walls, how high they are, and the arches over the wheels.
export type Bed = {
	half: number, floor: number, top: number, front: number, back: number,
	cab: number, -- height of what stands ahead of it
	gate: number, -- how long the gate is when it lies open
	arch: { x: number, y: number, z: number, r: number },
}
type Contact = {
	a: Item, b: Item?,
	ra: vector, rb: vector,
	normal: vector, -- away from b, or from the bed
	depth: number, grip: number, bounce: number,
	pushed: number, slidU: number, slidV: number,
	u: vector, v: vector,
	massN: number, massU: number, massV: number,
}

local v = vector.create
local STEPS = 4 -- small steps in every step of the car
local ROUNDS = 6
local SLOP = 0.003 -- m two things may overlap
local PUSH_OUT = 0.18 -- share of the rest that goes in one small step
local MOST_PUSH_OUT = 1.6 -- m/s
local BOUNCE = 0.16
local MOST_ACCELERATION, MOST_TWIST = 70, 45 -- of the truck, as far as the load is concerned
local SMOOTH = 0.05 -- s over which the push on the truck is spread

local function ring(radius: number, y: number, count: number, into: { vector })
	for i = 1, count do
		local a = 2 * math.pi * i / count
		table.insert(into, v(radius * math.cos(a), y, radius * math.sin(a)))
	end
end

local barrel: { vector }, crate: { vector }, crateBalls = {}, {}, { { at = vector.zero, r = 0.235 } }
-- A third full, so the weight sits low.
local FULL = 0.15
ring(0.28, -0.44 + FULL, 10, barrel)
ring(0.28, 0.44 + FULL, 10, barrel)
for _, x in { -1, 1 } do
	for _, y in { -1, 1 } do
		for _, z in { -1, 1 } do
			table.insert(crate, v(x, y, z) * 0.236)
			table.insert(crateBalls, { at = v(x, y, z) * 0.165, r = 0.07 })
		end
	end
end
local logBalls, logCorners = {}, {}
for i = -3, 3 do
	table.insert(logBalls, { at = v(0, 0, i * 0.205), r = 0.106 })
end
for _, z in { -0.72, 0.72 } do
	for i = 1, 8 do
		local a = 2 * math.pi * i / 8
		table.insert(logCorners, v(0.106 * math.cos(a), 0.106 * math.sin(a), z))
	end
end

local Cargo = {}
Cargo.__index = Cargo

Cargo.kinds = {
	Barrel = { mass = 74, turning = 0.068, grip = 0.42, corners = barrel, balls = { { at = v(0, FULL - 0.17, 0), r = 0.285 }, { at = v(0, FULL + 0.17, 0), r = 0.285 }, { at = v(0, FULL, 0), r = 0.285 } }, reach = 0.66, roll = 0.6, shift = FULL },
	Crate = { mass = 46, turning = 0.036, grip = 0.55, corners = crate, balls = crateBalls, reach = 0.42, roll = 0.4, shift = 0 },
	Rock = { mass = 1, turning = 0.4, grip = 0.7, corners = {}, balls = { { at = vector.zero, r = 0.94 } }, reach = 1, roll = 30, shift = 0 }, -- one metre across at size 0.5; turning grows with the size
	Log = { mass = 58, turning = 0.11, grip = 0.6, corners = logCorners, balls = logBalls, reach = 0.74, roll = 1.5, shift = 0 },
} :: { [string]: Kind }

-- What can be loaded: name, place and size of every piece, from the middle of the floor.
type Place = { string | number }
local rubble: { Place } = {}
for i = 1, 17 do
	-- Two layers, large ones below.
	local size = if i <= 9 then 0.17 + 0.05 * math.noise(i * 1.7, 0.3) else 0.12 + 0.03 * math.noise(i * 1.7, 0.9)
	local column, row = (i - 1) % 3 - 1, (i - 1) // 3 % 3 - 1
	table.insert(rubble, { `Rock{i % 3 + 1}`, column * 0.40 + 0.06 * math.noise(i * 2.3, 5.5), if i <= 9 then 0.24 else 0.62, row * 0.46 + 0.06 * math.noise(i * 3.1, 8.5), size })
end
Cargo.loads = {
	["load.barrels"] = { { "Barrel", -0.30, 0.30, 0.575 }, { "Barrel", 0.30, 0.30, 0.575 }, { "Barrel", -0.30, 0.30, 0 }, { "Barrel", 0.30, 0.30, 0 }, { "Barrel", -0.30, 0.30, -0.575 }, { "Barrel", 0.30, 0.30, -0.575 } },
	["load.crates"] = { { "Crate", -0.50, 0.25, 0.56 }, { "Crate", 0.0, 0.25, 0.56 }, { "Crate", 0.50, 0.25, 0.56 }, { "Crate", -0.26, 0.25, 0.04 }, { "Crate", 0.26, 0.25, 0.04 }, { "Crate", 0.02, 0.76, 0.52 }, { "Crate", -0.10, 0.25, -0.52 } },
	["load.rubble"] = rubble,
	["load.logs"] = { { "Log", -0.46, 0.13, 0 }, { "Log", -0.23, 0.13, 0 }, { "Log", 0, 0.13, 0 }, { "Log", 0.23, 0.13, 0 }, { "Log", 0.46, 0.13, 0 }, { "Log", -0.34, 0.33, 0 }, { "Log", -0.115, 0.33, 0 }, { "Log", 0.115, 0.33, 0 }, { "Log", 0.34, 0.33, 0 } },
	["load.mixed"] = { { "Barrel", -0.31, 0.30, 0.52 }, { "Barrel", 0.31, 0.30, 0.52 }, { "Crate", -0.27, 0.25, -0.05 }, { "Crate", 0.27, 0.25, -0.05 }, { "Rock1", -0.30, 0.22, -0.56, 0.17 }, { "Rock2", 0.05, 0.22, -0.56, 0.15 }, { "Rock3", 0.36, 0.22, -0.56, 0.18 } },
} :: { [string]: { Place } }

-- kg of a whole load.
function Cargo.weight(load: string): number
	local sum = 0
	for _, place in Cargo.loads[load] or {} do
		sum += Cargo.massOf(place[1] :: string, (place[5] or 1) :: number)
	end
	return sum
end

function Cargo.massOf(name: string, size: number): number
	return if name:find("^Rock") then 2500 * 3.6 * size ^ 3 else Cargo.kinds[name].mass
end

function Cargo.new(bed: Bed)
	return setmetatable({
		bed = bed,
		load = "",
		items = {} :: { Item },
		lost = {} :: { Item }, -- those that have left the bed since the last look
		force = vector.zero, -- on the truck, in its own frame
		torque = vector.zero, -- about the centre of mass
		velocity = nil :: vector?, -- of the truck, a step ago
		turned = nil :: vector?,
		knock = 0, -- m/s, the hardest bump in the last step, for the ears
		knockFrom = "",
	}, Cargo)
end

export type Cargo = typeof(Cargo.new(nil :: any))

-- Loads up. "" for an empty bed. front: how far forward there is room, if something else stands in the bed.
function Cargo.fill(self: Cargo, load: string)
	self.load = load
	self.items, self.lost = {}, {}
	self.force, self.torque, self.velocity, self.turned = vector.zero, vector.zero, nil, nil
	local bed = self.bed
	local middle = (bed.front + bed.back) / 2
	-- A shorter bed takes the front row off.
	local room = (bed.front - bed.back) / 2
	for i, place in Cargo.loads[load] or {} do
		local name, x, y, z = place[1] :: string, place[2] :: number, place[3] :: number, place[4] :: number
		local size = (place[5] or 1) :: number
		local isRock = name:find("^Rock") ~= nil
		local kind = Cargo.kinds[if isRock then "Rock" else name]
		local long = if isRock then size elseif name == "Barrel" then 0.28 elseif name == "Log" then 0.72 else 0.23
		if room < 0.80 and z > 0.3 and name ~= "Log" then
			continue
		elseif math.abs(z) + long > room + 0.08 then
			continue
		end
		local a = if isRock then i * 1.9 elseif name == "Log" then 0 else (i * 37 % 10 - 5) * 0.012
		table.insert(self.items, {
			kind = kind, name = name, size = if isRock then size else 1, mass = Cargo.massOf(name, size),
			at = v(x, bed.floor + y, middle + z), velocity = vector.zero, spin = vector.zero,
			right = v(math.cos(a), 0, -math.sin(a)), up = v(0, 1, 0), ahead = v(math.sin(a), 0, math.cos(a)),
		})
	end
end

-- Share of what was loaded that is still there, by weight.
function Cargo.left(self: Cargo): number
	local all, sum = Cargo.weight(self.load), 0
	for _, item in self.items do
		sum += item.mass
	end
	return if all > 0 then math.min(sum / all, 1) else 0
end

local function touch(list: { Contact }, a: Item, b: Item?, ra: vector, rb: vector, normal: vector, depth: number)
	local grip = if b then math.sqrt(a.kind.grip * (b :: Item).kind.grip) else a.kind.grip
	local u = if math.abs(normal.y) > 0.7 then vector.normalize(vector.cross(normal, v(0, 0, 1))) else vector.normalize(vector.cross(normal, v(0, 1, 0)))
	local w = vector.cross(normal, u)
	local va = a.velocity + vector.cross(a.spin, ra)
	if b then
		va -= b.velocity + vector.cross(b.spin, rb)
	end
	local closing = -vector.dot(va, normal)
	local ia = 1 / (a.mass * a.kind.turning * a.size * a.size)
	local function heavy(way: vector): number
		local c = vector.cross(ra, way)
		local sum = 1 / a.mass + vector.dot(c, c) * ia
		if b then
			local d = vector.cross(rb, way)
			sum += 1 / b.mass + vector.dot(d, d) / (b.mass * b.kind.turning * b.size * b.size)
		end
		return 1 / sum
	end
	table.insert(list, {
		a = a, b = b, ra = ra, rb = rb, normal = normal, depth = depth, grip = grip,
		bounce = if closing > 0.7 then closing * BOUNCE else 0,
		pushed = 0, slidU = 0, slidV = 0, u = u, v = w, massN = heavy(normal), massU = heavy(u), massV = heavy(w),
	})
end

local function push(item: Item, r: vector, impulse: vector)
	item.velocity += impulse / item.mass
	item.spin += vector.cross(r, impulse) / (item.mass * item.kind.turning * item.size * item.size)
end

-- Every place where a ball (or a corner, with r = 0) presses on the bed.
local function againstBed(list: { Contact }, bed: Bed, item: Item, p: vector, r: number, gateAngle: number)
	local offset = p - item.at
	local isInside = p.x > -bed.half - 0.30 and p.x < bed.half + 0.30
	local backEdge = if gateAngle > 1.2 then bed.back - bed.gate else bed.back - 0.05
	local over = item.at.z > backEdge and item.at.z < bed.front + 0.1 and math.abs(item.at.x) < bed.half + 0.08
	local floor = bed.floor + r - p.y
	if floor > 0 and floor < 0.35 and over then
		touch(list, item, nil, offset + v(0, -r, 0), vector.zero, v(0, 1, 0), floor)
	end
	-- Walls hold what is lower than they are high.
	if p.y < bed.top and item.at.z > bed.back - 0.1 then
		local out = math.abs(p.x) + r - bed.half
		if out > 0 and isInside and math.abs(item.at.x) < bed.half then
			local side = math.sign(p.x)
			touch(list, item, nil, offset + v(side * r, 0, 0), vector.zero, v(-side, 0, 0), out)
		end
	end
	if p.y < bed.cab then
		local out = p.z + r - bed.front
		if out > 0 and out < 0.5 then
			touch(list, item, nil, offset + v(0, 0, r), vector.zero, v(0, 0, -1), out)
		end
	end
	if p.y < bed.top and gateAngle < 0.3 then
		local out = bed.back - (p.z - r)
		if out > 0 and out < 0.4 and item.at.z > bed.back - 0.05 then
			touch(list, item, nil, offset + v(0, 0, -r), vector.zero, v(0, 0, 1), out)
		end
	end
	local arch = bed.arch
	local inner = math.abs(p.x) + r - arch.x
	if inner > 0 then
		local dy, dz = p.y - arch.y, p.z - arch.z
		local distance = math.sqrt(dy * dy + dz * dz)
		local deep = arch.r + r - distance
		if deep > 0 and distance > 0.05 then
			if inner < deep then
				local side = math.sign(p.x)
				touch(list, item, nil, offset + v(side * r, 0, 0), vector.zero, v(-side, 0, 0), inner)
			else
				local n = v(0, dy / distance, dz / distance)
				touch(list, item, nil, offset - n * r, vector.zero, n, deep)
			end
		end
	end
end

local function between(list: { Contact }, a: Item, b: Item)
	local apart = a.at - b.at
	local most = a.kind.reach * a.size + b.kind.reach * b.size
	if vector.dot(apart, apart) > most * most then
		return
	end
	for _, one in a.kind.balls do
		local pa = a.at + (a.right * one.at.x + a.up * one.at.y + a.ahead * one.at.z) * a.size
		for _, two in b.kind.balls do
			local pb = b.at + (b.right * two.at.x + b.up * two.at.y + b.ahead * two.at.z) * b.size
			local ra, rb = one.r * a.size, two.r * b.size
			local d = pa - pb
			local distance = vector.magnitude(d)
			local depth = ra + rb - distance
			if depth > 0 and distance > 1e-4 then
				local n = d / distance
				touch(list, a, b, pa - a.at - n * ra, pb - b.at + n * rb, n, depth)
			end
		end
	end
end

local function solve(list: { Contact }, h: number)
	for _ = 1, ROUNDS do
		for _, c in list do
			local a, b = c.a, c.b
			local moving = a.velocity + vector.cross(a.spin, c.ra)
			if b then
				moving -= b.velocity + vector.cross(b.spin, c.rb)
			end
			-- Apart, but never pulling.
			local wanted = math.max(c.bounce, math.min(math.max(c.depth - SLOP, 0) * PUSH_OUT / h, MOST_PUSH_OUT))
			local sum = math.max(c.pushed + (wanted - vector.dot(moving, c.normal)) * c.massN, 0)
			local impulse = c.normal * (sum - c.pushed)
			c.pushed = sum
			-- Rubbing, at most as hard as it is pressed.
			local most = c.grip * sum
			local su = math.clamp(c.slidU - vector.dot(moving, c.u) * c.massU, -most, most)
			local sv = math.clamp(c.slidV - vector.dot(moving, c.v) * c.massV, -most, most)
			impulse += c.u * (su - c.slidU) + c.v * (sv - c.slidV)
			c.slidU, c.slidV = su, sv
			push(a, c.ra, impulse)
			if b then
				push(b, c.rb, -impulse)
			end
		end
	end
end

local function short(p: vector, most: number): vector
	local size = vector.magnitude(p)
	return if size > most then p * (most / size) else p
end

-- gateAngle: how far the tailgate is open, rad. com: the truck's centre of mass.
function Cargo.simulate(self: Cargo, state: Types.State, com: vector, gravity: number, gateAngle: number, dt: number)
	local items, bed = self.items, self.bed
	self.knock = 0
	if #items == 0 then
		self.force, self.torque = vector.zero, vector.zero
		self.velocity, self.turned = state.velocity, state.angularVelocity
		return
	end
	local function toLocal(p: vector): vector
		return v(vector.dot(p, state.right), vector.dot(p, state.up), vector.dot(p, state.forward))
	end
	-- What the truck did since the last step is what its load feels.
	local moved = toLocal(state.velocity - (self.velocity or state.velocity)) / dt
	local twisted = toLocal(state.angularVelocity - (self.turned or state.angularVelocity)) / dt
	self.velocity, self.turned = state.velocity, state.angularVelocity
	local pull = toLocal(v(0, -gravity, 0)) - short(moved, MOST_ACCELERATION)
	local twist, spin = short(twisted, MOST_TWIST), short(toLocal(state.angularVelocity), 9)
	local h = dt / STEPS
	local force, torque = vector.zero, vector.zero

	for _ = 1, STEPS do
		for _, item in items do
			local r = item.at - com
			local felt = pull - vector.cross(twist, r) - vector.cross(spin, vector.cross(spin, r)) - vector.cross(spin, item.velocity) * 2
			item.velocity += felt * h
			item.spin -= (twist + vector.cross(spin, item.spin)) * h
		end
		local list: { Contact } = {}
		for i, item in items do
			local kind = item.kind
			if #kind.corners > 0 then
				for _, corner in kind.corners do
					againstBed(list, bed, item, item.at + item.right * corner.x + item.up * corner.y + item.ahead * corner.z, 0, gateAngle)
				end
			else
				againstBed(list, bed, item, item.at, kind.balls[1].r * item.size, gateAngle)
			end
			for k = i + 1, #items do
				between(list, item, items[k])
			end
		end
		solve(list, h)
		for _, c in list do
			if c.bounce > 0 and c.bounce / BOUNCE > self.knock then
				self.knock, self.knockFrom = c.bounce / BOUNCE, c.a.name
			end
			if not c.b then
				local back = -(c.normal * c.pushed + c.u * c.slidU + c.v * c.slidV)
				force += back
				torque += vector.cross(c.a.at + c.ra - com, back)
				-- What touches the bed soon stops rolling about.
				c.a.spin *= 1 - math.min(c.a.kind.roll * h / 2, 0.5)
			end
		end
		for _, item in items do
			item.velocity = short(item.velocity, 40)
			item.spin = short(item.spin, 30)
			item.at += item.velocity * h
			local up = item.up + vector.cross(item.spin, item.up) * h
			item.ahead = vector.normalize(item.ahead + vector.cross(item.spin, item.ahead) * h)
			item.right = vector.normalize(vector.cross(up, item.ahead))
			item.up = vector.cross(item.ahead, item.right)
		end
	end

	-- Smoothed, because the truck only hears of it a step later.
	local share = 1 - math.exp(-dt / SMOOTH)
	self.force += (force / dt - self.force) * share
	self.torque += (torque / dt - self.torque) * share

	for i = #items, 1, -1 do
		local at = items[i].at
		local isOver = at.y > bed.top + 0.12 and (math.abs(at.x) > bed.half + 0.12 or at.z < bed.back - 0.12 or at.z > bed.front + 0.4)
		local isOut = math.abs(at.x) > bed.half + 0.16 or at.z < bed.back - (if gateAngle > 1.2 then bed.gate else 0.10) or at.y > bed.top + 1.3 or at.y < bed.floor - 0.4
		if isOver or isOut then
			table.insert(self.lost, table.remove(items, i) :: Item)
		end
	end
end

-- The push on the truck in world axes.
function Cargo.pushOn(self: Cargo, state: Types.State): (vector, vector)
	local f, t = self.force, self.torque
	return state.right * f.x + state.up * f.y + state.forward * f.z, state.right * t.x + state.up * t.y + state.forward * t.z
end

return Cargo
