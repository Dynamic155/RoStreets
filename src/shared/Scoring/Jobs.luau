--!strict
-- Deliveries: how far, what for, and how much of the load is still good when it gets there. No Roblox calls.
local Trailers = require("../Garage/Trailers")

local Jobs = {}
Jobs.__index = Jobs

Jobs.NEAR, Jobs.FAR, Jobs.STEP = 2000, 6000, 500 -- m
Jobs.FASTEST = 75 -- m/s; nobody tows anything quicker than that
local LEAST = 0.25 -- share of the pay for bringing back splinters

-- What the load feels: m/s2 it stands sideways without minding, and m/s of a bump.
local LEAN, BUMP = 4.5, 1.6

function Jobs.metres(random: () -> number): number
	local steps = (Jobs.FAR - Jobs.NEAR) // Jobs.STEP
	return Jobs.NEAR + math.min(math.floor(random() * (steps + 1)), steps) * Jobs.STEP
end

-- For a load without a scratch.
function Jobs.worth(trailer: Trailers.Trailer, metres: number): number
	return math.floor(trailer.pay * metres / 10000 + 0.5) * 10
end

function Jobs.pay(trailer: Trailers.Trailer, metres: number, good: number): number
	return math.floor(Jobs.worth(trailer, metres) * (LEAST + (1 - LEAST) * math.clamp(good, 0, 1)))
end

-- How much more points are worth with this behind the car. Heavier is harder.
function Jobs.bonus(trailer: Trailers.Trailer?): number
	return if trailer then 1.1 + 0.1 * math.min(trailer.mass / 2500, 1) + (if trailer.isSemi then 0.1 else 0) else 1
end

-- A load on its way.
function Jobs.new(metres: number)
	return setmetatable({ metres = metres, left = metres, good = 1, bumpIn = 0 }, Jobs)
end
export type Job = typeof(Jobs.new(0))

-- along: m/s. side: m/s2. slide: 0 to 1. jolt: m/s. Returns true when it is there.
function Jobs.step(self: Job, dt: number, along: number, side: number, slide: number, jolt: number): boolean
	self.left = math.max(0, self.left - math.max(along, 0) * dt)
	self.bumpIn -= dt
	local harm = math.clamp(math.abs(side) - LEAN, 0, 8) * 0.012 * dt + slide * 0.03 * dt
	if jolt > BUMP and self.bumpIn <= 0 then
		self.bumpIn = 0.4
		harm += math.min((jolt - BUMP) * 0.012, 0.05)
	end
	self.good = math.max(0, self.good - harm)
	return self.left <= 0
end

-- strength: 0 to 1, of a crash.
function Jobs.knock(self: Job, strength: number)
	self.good = math.max(0, self.good - 0.02 - 0.22 * math.clamp(strength, 0, 1))
end

return Jobs
