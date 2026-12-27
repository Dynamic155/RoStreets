--!strict
-- Ground too steep to drive up is a wall. The land beside the road has no solid parts of its own, only a height
-- everywhere, so the car's outside is held against that height here: it stops dead or slides along, and is never
-- lifted, tipped or let in.
local Settings = require("./Settings")
local Types = require("./Types")

local Banks = {}

local HIGH = 0.30 -- m above the wheels' feet where the body meets a bank; over every kerb
local GENTLE, STEEP = 1.0, 1.4 -- rise per metre that can still be climbed, and that is all wall
local APART = 0.25 -- m either side for the slope
local OUT = 3 -- m/s it is moved out with at most
local DEEP = 0.25 -- m; no tire gives as much, so the car is in the ground
local FASTEST = 8 -- rad/s, that count
local LIFT = 4 -- m/s upwards at most
local RUB = 0.15
local ROUNDS = 4

type Touch = { arm: vector, normal: vector, out: number, share: number, pushed: number }

-- The places round a car that can touch, seen from its origin. wide: half its width.
function Banks.corners(wide: number, nose: number, tail: number): { vector }
	local middle = (nose + tail) / 2
	local list = {}
	for _, x in { -wide, 0, wide } do
		for _, z in { nose, (nose + middle) / 2, middle, (tail + middle) / 2, tail } do
			if x ~= 0 or z == nose or z == tail then
				table.insert(list, vector.create(x, HIGH, z))
			end
		end
	end
	return list
end

-- What the ground does to the car in the coming step: force, torque about the centre of mass.
function Banks.push(corners: { vector }, body: Types.Body, state: Types.State, settings: Settings.Vehicle, mass: number, inertia: vector, dt: number): (vector, vector)
	local com = settings.centerOfMass
	-- How hard it is to turn round about the vertical the way it lies now; on its side that is much easier.
	local turning = 1 / (state.right.y ^ 2 / inertia.x + state.up.y ^ 2 / inertia.y + state.forward.y ^ 2 / inertia.z)
	local touches: { Touch }? = nil
	for _, c in corners do
		local arm = state.right * (c.x - com.x) + state.up * (c.y - com.y) + state.forward * (c.z - com.z)
		local at = state.position + state.right * c.x + state.up * c.y + state.forward * c.z
		local deep = body:ground(at.x, at.z, at.y + 1) - at.y
		if deep <= 0 then
			continue
		end
		local gx = (body:ground(at.x + APART, at.z, at.y + 1) - body:ground(at.x - APART, at.z, at.y + 1)) / (2 * APART)
		local gz = (body:ground(at.x, at.z + APART, at.y + 1) - body:ground(at.x, at.z - APART, at.y + 1)) / (2 * APART)
		local steep = math.sqrt(gx * gx + gz * gz)
		local share = math.clamp((steep - GENTLE) / (STEEP - GENTLE), 0, 1)
		if share > 0 then
			touches = touches or {}
			table.insert(touches :: { Touch }, {
				arm = vector.create(arm.x, 0, arm.z), normal = vector.create(-gx / steep, 0, -gz / steep),
				out = math.min(deep / steep * 8, OUT), share = share, pushed = 0,
			})
		end
	end
	local velocity, spin = vector.create(state.velocity.x, 0, state.velocity.z), math.clamp(state.angularVelocity.y, -FASTEST, FASTEST)
	local force, twist = vector.zero, 0
	if touches then
		-- All of them at once, each a little at a time, so that a car flat against a wall is not pushed twice.
		for _ = 1, ROUNDS do
			for _, t in touches do
				local speed = velocity + vector.cross(vector.create(0, spin, 0), t.arm)
				local lever = vector.cross(t.arm, t.normal).y
				local give = 1 / (1 / mass + lever * lever / turning)
				local want = (t.out - vector.dot(speed, t.normal)) * give * t.share
				local push = math.max(t.pushed + want, 0) - t.pushed
				t.pushed += push
				local along = speed - t.normal * vector.dot(speed, t.normal)
				local fast = vector.magnitude(along)
				local impulse = t.normal * push
				if fast > 0.1 then
					impulse -= along / fast * math.min(RUB * math.max(push, 0), fast * give * 0.2)
				end
				velocity += impulse / mass
				local turn = vector.cross(t.arm, impulse).y
				spin += turn / turning
				force += impulse
				twist += turn
			end
		end
	end

	local over = state.position
	local function slope(): vector
		return vector.create(
			body:ground(over.x + APART, over.z, over.y + 1) - body:ground(over.x - APART, over.z, over.y + 1), 0,
			body:ground(over.x, over.z + APART, over.y + 1) - body:ground(over.x, over.z - APART, over.y + 1)
		) / (2 * APART)
	end
	local bed = body:ground(over.x, over.z, over.y + 1)
	if bed > over.y then
		local rise = slope()
		local steep = vector.magnitude(rise)
		if steep > GENTLE then
			-- Come down on top of one, it slides down it rather than sinking in: no faster than it gets away from it.
			local slide = -rise / (1 + steep * steep) * body.gravity * dt
			local down = math.min(vector.dot(velocity + slide, rise), 0)
			force += (slide + vector.create(0, math.max(down - state.velocity.y + body.gravity * dt, 0), 0)) * mass
		elseif bed > over.y + DEEP then
			-- Half in the ground: back up into the air, gently. What is too fast to be turned upwards is lost.
			local climb = vector.dot(velocity, rise)
			if climb > LIFT then
				force -= rise * ((climb - LIFT) / (steep * steep)) * mass
			end
			force += vector.create(0, math.max(math.min(climb + (bed - over.y - DEEP) * 5, LIFT) - state.velocity.y + body.gravity * dt, 0) * mass, 0)
		end
	end
	local torque = vector.create(0, twist / dt, 0)
	-- On anything steep a hidden hand keeps it the right way up: along the ground, and in no hurry to turn over.
	local near = 1 - math.clamp((over.y - bed - 1) / 10, 0, 1)
	if near > 0 then
		local rise = slope()
		local help = math.clamp((vector.magnitude(rise) - 0.35) / 0.25, 0, 1) * near
		if help > 0 then
			local lie = vector.normalize(vector.create(0, 1, 0) - rise * math.min(1, 1 / vector.magnitude(rise)))
			local want = vector.cross(state.up, lie) * 30 - state.angularVelocity * 9
			torque += (state.right * (vector.dot(want, state.right) * inertia.x) + state.forward * (vector.dot(want, state.forward) * inertia.z)) * help
		end
	end
	return force / dt, torque
end

return Banks
