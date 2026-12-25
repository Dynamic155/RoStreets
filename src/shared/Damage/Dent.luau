--!strict
--!native
--!optimize 2
-- Bends metal. A dent presses a patch of the body inwards, squeezes what lies behind it and buckles the edges.
-- It is a formula in space rather than a change to one mesh, so paint, glass, lamps and trim all move together.
export type Dent = {
	point: vector, -- where it was hit, m in the car's frame
	push: vector, -- the way the metal goes, unit length
	depth: number, -- m
	width: number, -- m, half the size of what hit it
	seed: number,
}

local Dent = {}

local THRESHOLD = 1.2 -- m/s of sudden change that the paint shrugs off
local CRUSH = 0.027 -- m of crush for every m/s beyond that

-- How deep a hit goes. speed: the sudden change in the car's speed, m/s.
function Dent.depthFor(speed: number): number
	return math.min(math.max(0, speed - THRESHOLD) * CRUSH, 0.46)
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Beyond this from the point nothing moves.
function Dent.radius(dent: Dent): number
	return dent.width + 0.14 + dent.depth * 1.3 + 0.2 + dent.depth * 2.6
end

local function move(dent: Dent, x: vector): vector
	local r = x - dent.point
	local depth, push = dent.depth, dent.push
	local behind = vector.dot(r, push)
	local reach = 0.2 + depth * 2.6
	if behind > reach then
		return vector.zero
	end
	local aside = r - push * behind
	-- What hits a car is usually wider than it is tall.
	local off = math.sqrt(aside.x * aside.x + aside.z * aside.z + aside.y * aside.y * 1.7)
	local side = 1 - smooth((off - dent.width) / (0.14 + depth * 1.3))
	if side <= 0 then
		return vector.zero
	end
	local amount
	if behind <= 0 then
		amount = depth + math.min(-behind, 0.25) * 0.85
	else
		local t = 1 - behind / reach
		amount = depth * t * t
	end
	amount *= side
	-- Sheet metal stays flat between sharp folds, so the noise is bent into ridges.
	local s = dent.seed
	local coarse = 0.32 - math.abs(math.noise(x.x * 2.9 + s, x.y * 2.9 - s, x.z * 2.9 + 7.1)) * 2
	local fine = 0.3 - math.abs(math.noise(x.x * 7 - s, x.y * 7 + 3.3, x.z * 7 + s)) * 2
	local fold = amount * (0.42 * coarse + 0.13 * fine)
	-- Around the edge of the dent the metal has nowhere to go and buckles outwards.
	local rim = 4 * side * (1 - side)
	local buckle = vector.create(
		math.noise(x.y * 3.1 + s, x.z * 3.1, 1.7) * 0.5,
		0.25 - math.abs(math.noise(x.z * 4.4 - s, x.x * 2.2, 4.1)) * 1.1,
		math.noise(x.x * 3.1, x.y * 3.1 + s, 9.4) * 0.5
	)
	return push * (amount + fold) + buckle * (amount * (0.10 + 0.42 * rim))
end

-- How far metal can go in all: the ends are made to crumple, the cabin is a cage.
local function limit(x: vector, half: number): number
	return 0.09 + 0.36 * smooth((math.abs(x.z) / half - 0.42) / 0.4)
end

local STEP = 0.006

-- Bends positions and normals in place. from: the positions as built. Returns the largest move, in m.
function Dent.apply(dent: Dent, positions: { vector }, normals: { vector }, from: { vector }, half: number): number
	local radius = Dent.radius(dent)
	local reach = radius * radius
	local most = 0
	for i, x in positions do
		local r = x - dent.point
		if vector.dot(r, r) > reach then
			continue
		end
		local d = move(dent, x)
		local size = vector.magnitude(d)
		if size < 0.0004 then
			continue
		end
		-- The surface turns as the space around it is squeezed.
		local dx = (move(dent, x + vector.create(STEP, 0, 0)) - d) / STEP
		local dy = (move(dent, x + vector.create(0, STEP, 0)) - d) / STEP
		local dz = (move(dent, x + vector.create(0, 0, STEP)) - d) / STEP
		dx += vector.create(1, 0, 0)
		dy += vector.create(0, 1, 0)
		dz += vector.create(0, 0, 1)
		local n = normals[i]
		local turned = vector.cross(dy, dz) * n.x + vector.cross(dz, dx) * n.y + vector.cross(dx, dy) * n.z
		-- Where a fold would turn it inside out the old direction is the better guess.
		if vector.dot(turned, n) > 0.05 * vector.magnitude(turned) and vector.magnitude(turned) > 1e-4 then
			normals[i] = vector.normalize(turned)
		end
		local total = x + d - from[i]
		local far, most_ = vector.magnitude(total), limit(from[i], half)
		if far > most_ then
			total *= most_ / far
		end
		positions[i] = from[i] + total
		most = math.max(most, size)
	end
	return most
end

return Dent
