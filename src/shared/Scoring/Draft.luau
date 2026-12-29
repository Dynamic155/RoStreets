--!strict
-- Slipstreaming. Close behind another car the air is already parted: less drag, and a charge that builds up.
-- Pull out of the wake with the foot down and the charge is thrown into a slingshot. No Roblox calls.
type Car = { x: number, z: number, h: number, v: number, half: number, width: number }

local Draft = {}
Draft.__index = Draft

local NOSE = 4 -- m of room from which there is no more to gain
Draft.REACH, Draft.BIG_REACH = 24, 36 -- m the wake reaches behind a car, and behind something tall
local BIG = 2.1 -- m wide
local STRAIGHT = 0.5 -- m off the middle of the wake that make no difference
local SLOW, FAST = 45 / 3.6, 75 / 3.6 -- m/s: where the air begins to matter, and where all of it does
local FILL = 1 / 2.2 -- of the charge in a second
local LEAK = 0.6 -- the same, once the car ahead has got away
local LEAST = 0.18 -- charge that is worth a slingshot
Draft.READY = 0.75 -- charge from which the player is told to go for it
local SHORT, LONG = 0.8, 2.6 -- s a slingshot lasts
local GRACE = 0.12 -- s out of the wake before it counts as pulling out

function Draft.new()
	return setmetatable({
		wake = 0, -- 0..1, how sheltered the car is
		charge = 0, -- 0..1
		sling = 0, -- 0..1, how hard the slingshot pushes
		lead = nil :: any, -- the car it hides behind
		left = 0, -- s of slingshot
		power = 0,
		away = 0,
		side = 0, -- where to pull out to, if somebody has worked it out: -1 left, 1 right, 0 not yet
	}, Draft)
end

export type Draft = typeof(Draft.new())

-- Where a is as seen from the tail of b: metres of room, and metres off its middle.
local function behind(a: Car, b: Car): (number, number)
	local s, c = math.sin(b.h), math.cos(b.h)
	local dx, dz = b.x - a.x, b.z - a.z
	return dx * s + dz * c - a.half - b.half, math.abs(dx * c - dz * s)
end

function Draft.reach(car: Car): number
	return if car.width > BIG then Draft.BIG_REACH else Draft.REACH
end

-- 0 to 1: how much of the wake of b reaches a.
function Draft.shelter(a: Car, b: Car): number
	if a.v < SLOW or b.v < SLOW * 0.5 or math.cos(a.h - b.h) < 0.9 then
		return 0
	end
	local room, off = behind(a, b)
	local reach = Draft.reach(b)
	if room < -1 or room > reach then
		return 0
	end
	local along = math.clamp((reach - room) / (reach - NOSE), 0, 1)
	local across = 1 - math.clamp((off - STRAIGHT) / (b.width * 0.5 + 0.3), 0, 1)
	return along * across * math.clamp((a.v - SLOW) / (FAST - SLOW), 0, 1)
end

-- Every frame. isPushing: on the throttle. Returns the charge if a slingshot has just begun.
function Draft.step(self: Draft, dt: number, me: Car, cars: { any }, isPushing: boolean): number?
	local best, lead = 0, nil
	for _, car in cars do
		if car.state == "Drive" and math.abs(car.x - me.x) + math.abs(car.z - me.z) < 70 then
			local shelter = Draft.shelter(me, car)
			if shelter > best then
				best, lead = shelter, car
			end
		end
	end
	self.wake += (best - self.wake) * (1 - math.exp(-9 * dt))
	self.left = math.max(0, self.left - dt)
	self.sling = self.power * math.min(1, self.left / 0.4)

	if lead then
		self.lead, self.away = lead, 0
		self.charge = math.min(1, self.charge + best * FILL * dt)
		return nil
	end
	local old = self.lead
	if not old then
		self.charge = math.max(0, self.charge - LEAK * dt)
		return nil
	end
	self.away += dt
	if self.away < GRACE then
		return nil
	end
	self.lead = nil
	-- Out to the side and still going for it, or simply left behind?
	local room, off = behind(me, old)
	local isOut = old.state == "Drive" and room < Draft.reach(old) and room > -(me.half + old.half) * 2 and off > 0.8
	if isOut and isPushing and self.charge >= LEAST then
		local charge = self.charge
		self.charge = 0
		self.power = 0.55 + 0.45 * charge
		self.left = SHORT + (LONG - SHORT) * charge
		return charge
	end
	return nil
end

-- After a knock or a new start.
function Draft.clear(self: Draft)
	self.wake, self.charge, self.sling, self.lead, self.left, self.power, self.away = 0, 0, 0, nil, 0, 0, 0
end

return Draft
