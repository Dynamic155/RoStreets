--!strict
-- Watches every car in traffic for one that the player only just missed. No Roblox calls.
type Box = { x: number, z: number, h: number, half: number, width: number, vx: number, vz: number }
type Pass = { least: number, speed: number }

local Passes = {}
Passes.__index = Passes

local CLOSE = 1.1 -- m of room that counts as a near miss
local OWN_SPEED, PASSING_SPEED = 45 / 3.6, 6 -- m/s: of the player, and between the two
local AGAIN = 5 -- s before the same car can count again

function Passes.new()
	return setmetatable({ passing = {} :: { [any]: Pass }, resting = {} :: { [any]: number } }, Passes)
end

export type Passes = typeof(Passes.new())

-- The room between two cars, m. Zero or less when they touch.
function Passes.gap(a: Box, b: Box): number
	local dx, dz = b.x - a.x, b.z - a.z
	local as, ac, bs, bc = math.sin(a.h), math.cos(a.h), math.sin(b.h), math.cos(b.h)
	local along, across = math.abs(as * bs + ac * bc), math.abs(as * bc - ac * bs)
	local aw, bw = a.width / 2, b.width / 2
	-- Along the length and the width of each: how far apart they are at least.
	local a1 = math.abs(dx * as + dz * ac) - a.half - b.half * along - bw * across
	local a2 = math.abs(dx * ac - dz * as) - aw - b.half * across - bw * along
	local b1 = math.abs(dx * bs + dz * bc) - b.half - a.half * along - aw * across
	local b2 = math.abs(dx * bc - dz * bs) - bw - a.half * across - aw * along
	local first = if a1 > 0 and a2 > 0 then math.sqrt(a1 * a1 + a2 * a2) else math.max(a1, a2)
	local second = if b1 > 0 and b2 > 0 then math.sqrt(b1 * b1 + b2 * b2) else math.max(b1, b2)
	return math.max(first, second)
end

-- Every frame. Calls onNear(gap, speed, car) for each car that has just been passed closely.
function Passes.step(self: Passes, dt: number, me: Box, cars: { any }, onNear: (number, number, any) -> ())
	local speed = math.sqrt(me.vx * me.vx + me.vz * me.vz)
	for car, left in self.resting do
		self.resting[car] = if left > dt then left - dt else nil
	end
	local seen: { [any]: boolean } = {}
	for _, car in cars do
		local reach = me.half + car.half + 4
		if (car.x - me.x) ^ 2 + (car.z - me.z) ^ 2 > reach * reach then
			continue
		end
		seen[car] = true
		if car.state ~= "Drive" then
			-- Hit, or already a wreck.
			self.passing[car] = nil
			self.resting[car] = AGAIN
			continue
		end
		local gap = Passes.gap(me, car)
		local between = math.sqrt((car.vx - me.vx) ^ 2 + (car.vz - me.vz) ^ 2)
		local pass = self.passing[car]
		if pass then
			pass.least = math.min(pass.least, gap)
			if gap > pass.least + 0.7 then
				self.passing[car] = nil
				self.resting[car] = AGAIN
				if pass.least > 0 then
					onNear(pass.least, speed, car)
				end
			end
		elseif gap < CLOSE and speed > OWN_SPEED and between > PASSING_SPEED and not self.resting[car] then
			self.passing[car] = { least = gap, speed = between }
		end
	end
	for car, pass in self.passing do
		if not seen[car] then
			self.passing[car] = nil
			if pass.least > 0 then
				onNear(pass.least, speed, car)
			end
		end
	end
end

-- After a crash or a reset: nothing under way counts.
function Passes.clear(self: Passes)
	table.clear(self.passing)
end

return Passes
