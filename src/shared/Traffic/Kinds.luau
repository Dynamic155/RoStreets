--!strict
-- The vehicles in traffic and the people driving them.
local Rng = require("../Road/Rng")

export type Kind = {
	name: string,
	model: string,
	length: number, -- m
	width: number,
	height: number,
	front: number, -- axles ahead of and behind the middle
	rear: number,
	wheel: number, -- radius
	mass: number, -- kg
	share: { City: number, Rural: number, Highway: number }, -- how common it is on each kind of road
	top: number, -- km/h
	pull: number, -- m/s2 it can manage
	isBig: boolean?,
}

local Kinds: { [string]: any } = {}

local function kind(name: string, length: number, width: number, height: number, front: number, rear: number, wheel: number, mass: number, share: { number }, top: number, pull: number, isBig: boolean?, model: string?): Kind
	return {
		name = name, model = model or name, length = length, width = width, height = height, front = front, rear = rear, wheel = wheel,
		mass = mass, share = { City = share[1], Rural = share[2], Highway = share[3] }, top = top, pull = pull, isBig = isBig,
	}
end

-- Sizes match tools/traffic.py.
local list: { Kind } = {
	kind("Hatch", 4.00, 1.74, 1.47, 1.26, -1.27, 0.31, 1080, { 26, 20, 16 }, 165, 2.6),
	kind("Sedan", 4.66, 1.81, 1.44, 1.40, -1.38, 0.325, 1420, { 22, 20, 26 }, 200, 3.0),
	kind("Suv", 4.62, 1.88, 1.70, 1.37, -1.36, 0.365, 1750, { 17, 20, 21 }, 185, 2.8),
	kind("Pickup", 5.24, 1.88, 1.80, 1.62, -1.58, 0.375, 1950, { 8, 20, 11 }, 160, 2.4),
	kind("Van", 5.10, 1.96, 2.18, 1.72, -1.46, 0.335, 2100, { 10, 9, 9 }, 140, 2.0),
	kind("Taxi", 4.66, 1.81, 1.44, 1.40, -1.38, 0.325, 1450, { 9, 1, 3 }, 170, 2.8, nil, "Sedan"),
	kind("Truck", 7.90, 2.36, 3.30, 2.35, -2.10, 0.46, 7800, { 5, 9, 14 }, 92, 1.1, true),
	kind("Bus", 10.60, 2.50, 3.12, 2.75, -2.95, 0.48, 11500, { 4, 1, 1 }, 95, 1.2, true),
}
Kinds.list = list

-- Not one that turns up by itself: see Chase.
Kinds.police = kind("Police", 4.66, 1.81, 1.44, 1.40, -1.38, 0.325, 1650, { 0, 0, 0 }, 260, 4.5, nil, "Sedan") :: Kind

-- Nor do these two: see client/Events. They look heavier than they are, so that ramming them is fun.
Kinds.money = kind("Money", 7.90, 2.36, 3.30, 2.35, -2.10, 0.46, 1500, { 0, 0, 0 }, 105, 1.8, true, "Truck") :: Kind
Kinds.runner = kind("Runner", 4.66, 1.81, 1.44, 1.40, -1.38, 0.325, 1000, { 0, 0, 0 }, 215, 5, nil, "Sedan") :: Kind

-- Somebody to tuck in behind, in the driving lesson: tall, wide, and faster than the rest of town.
Kinds.guide = kind("Guide", 7.90, 2.36, 3.30, 2.35, -2.10, 0.46, 7800, { 0, 0, 0 }, 90, 2.2, true, "Truck") :: Kind

export type Driver = {
	hurry: number, -- share of the speed limit they like to do
	headway: number, -- s kept to the car in front
	pull: number, -- m/s2
	brake: number, -- m/s2 they find comfortable
	bend: number, -- m/s2 sideways they accept
	nerve: number, -- 0..1, how small a gap they take
	keen: number, -- m/s2 to be gained before a lane change is worth it
	mood: string, -- Calm, Nervous, Pushy or Slow
}

function Kinds.pick(rng: Rng.Rng, profile: string): Kind
	local total = 0
	for _, k in list do
		total += (k.share :: any)[profile]
	end
	local at = rng:next() * total
	for _, k in list do
		at -= (k.share :: any)[profile]
		if at < 0 then
			return k
		end
	end
	return list[1]
end

function Kinds.driver(rng: Rng.Rng, k: Kind): Driver
	-- Most people are ordinary. A few crawl and a few race.
	local mood = (rng:next() + rng:next() + rng:next()) / 1.5 - 1
	if k.isBig then
		mood = mood * 0.4 - 0.2
	end
	local driver: Driver = {
		mood = "Calm",
		hurry = 1 + mood * 0.24,
		headway = 1.35 - mood * 0.5,
		pull = k.pull * (0.62 + 0.22 * mood),
		brake = 2.3 + 0.6 * mood,
		bend = if k.isBig then 1.9 else 3 + 0.9 * mood,
		nerve = 0.5 + 0.5 * mood,
		keen = 0.35 - 0.2 * mood,
	}
	-- And some have a way about them that others notice.
	local pick = rng:next()
	if pick < 0.15 then
		-- Brakes early, leaves a lot of room and jumps at everything.
		driver.mood = "Nervous"
		driver.headway *= 1.45
		driver.hurry *= 0.94
		driver.brake *= 0.8
		driver.nerve *= 0.4
	elseif pick < 0.31 and not k.isBig then
		-- Sits on the bumper of whoever is in the way, and flashes.
		driver.mood = "Pushy"
		driver.headway = math.max(driver.headway * 0.5, 0.55)
		driver.hurry = math.min(driver.hurry * 1.14, 1.32)
		driver.pull *= 1.2
		driver.brake *= 1.25
		driver.nerve = math.min(1, driver.nerve + 0.3)
		driver.keen *= 0.5
	elseif pick < 0.42 then
		-- Has all day, and has it in whatever lane they happen to be.
		driver.mood = "Slow"
		driver.hurry = math.min(driver.hurry, 1) * 0.78
		driver.pull *= 0.8
		driver.keen += 0.9
	end
	return driver
end

return Kinds
